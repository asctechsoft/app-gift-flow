import 'dart:async';

import 'package:asc_common/asc_common.dart';
import 'package:dsp_base/dsp_base.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../utils/route_analytics.dart';
import '../../configs/ads_config.dart';
import '../../configs/app_figs.dart';
import '../../configs/pref_const.dart';
import '../../configs/pref_defaults.dart';
import '../../values/route_name.dart';
import '../storage/pref_store.dart';
import 'app_banner.dart';

/// Phần riêng của GiftFlow trên nền ads dùng chung (`dsp_base`): ad unit, danh sách route, điều kiện Pro.
/// Banner / native / interstitial sau thao tác là các lớp `Dsp*` trong `dsp_base`.
///
/// - Id: bản product dùng id thật, flavor khác dùng id test của Google (`useTestAdIds`).
/// - Ẩn toàn bộ ads khi: flavor alpha, đã mua Pro, Remote Config `ads_enabled` = false,
///   người dùng EEA từ chối đồng ý, hoặc SDK chưa khởi động xong (`extraHideCondition`).
class AppAds {
  AppAds._();

  /// Remote Config: tắt/bật toàn bộ ads từ xa (mặc định bật).
  static const String rcAdsEnabledKey = 'ads_enabled';

  static const Duration _startTimeout = Duration(seconds: 6);
  static const Duration _splashAdWait = Duration(seconds: 5);

  static final AscLogger _log = AscLogger();

  /// Một bộ đếm tần suất dùng chung cho mọi interstitial: vừa hiện ở splash thì chưa hiện ngay
  /// interstitial "sau thao tác" (khoảng cách tối thiểu [AdsConfig.interstitialMinInterval]).
  static final DspAdFrequencyTracker _frequency = DspAdFrequencyTracker(
    minInterval: AdsConfig.interstitialMinInterval,
  );

  static final DspInterstitialAdService splashInterstitial =
      DspInterstitialAdService(
    adUnitId: AdsConfig.splashInterstitialAdUnitId,
    frequencyTracker: _frequency,
  );

  /// Interstitial SAU khi xong việc: quay về Trang chủ từ một màn hoàn thành. Không có ghi âm /
  /// quét phong bì: người dùng đang bận, tuyệt đối không chen ads.
  static final DspActionInterstitial actionInterstitial = DspActionInterstitial(
    adUnitId: AdsConfig.actionInterstitialAdUnitId,
    homeRoute: RouteName.shell,
    doneRoutes: const {
      RouteName.giftEdit,
      RouteName.eventEdit,
      RouteName.eventDetail,
      RouteName.statistics,
      RouteName.export,
      RouteName.plan,
      RouteName.invitations,
    },
    frequencyTracker: _frequency,
    dailyCap: AdsConfig.actionInterstitialDailyCap,
  );

  /// Màn không hiện banner (splash, ngôn ngữ, onboarding, Premium, đăng nhập).
  static const Set<String> bannerHiddenRoutes = {
    RouteName.splash,
    RouteName.language,
    RouteName.onboarding,
    RouteName.premium,
    RouteName.login,
    RouteName.fullScreenAd,
  };

  /// Native toàn màn hình (FSN) có TÊN route: `DspFullScreenNativeAdScreen.pushOrSkip` đẩy route không tên
  /// nên banner toàn cục (nằm ngoài Navigator) không biết và vẫn hiện đè lên màn quảng cáo.
  /// Ads tắt (Pro / Remote Config) thì bỏ qua, gọi [onContinue] ngay.
  static void pushFullScreenNative(
    BuildContext context, {
    required String adUnitId,
    required VoidCallback onContinue,
  }) {
    if (DspAdsConfig.isHideAd) {
      onContinue();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: RouteName.fullScreenAd),
        builder: (_) => DspFullScreenNativeAdScreen(
          adUnitId: adUnitId,
          factoryId: AdsConfig.fsnNativeAdFactoryId,
          countdownSeconds: AdsConfig.fullScreenNativeCountdown,
          onContinue: onContinue,
        ),
      ),
    );
  }

  /// Cờ "tắt ads": chỉ gói **Pro** (BR-47); gói Basic vẫn hiện quảng cáo. Gói demo lưu cục bộ -
  /// khi nối Play Billing thật thì đọc quyền Pro đã xác minh từ backend.
  static bool get isPremium =>
      PrefStore.getString(PrefConst.iapDemoPlan, PrefDefaults.iapDemoPlan) ==
      'pro';

  static bool get _rcAdsEnabled {
    try {
      if (!DspFirebaseService.isCoreReady ||
          !DspRemoteConfigRepository.to.isReady.value) {
        return true;
      }
      return DspRemoteConfigRepository.to.getBool(rcAdsEnabledKey);
    } catch (_) {
      return true;
    }
  }

  static bool get _sdkReady {
    try {
      return DspAdsController.to.isSdkInitialized.value;
    } catch (_) {
      return false;
    }
  }

  /// Gắn vào `GetMaterialApp.routingCallback`.
  static void onRoute(Routing? routing) {
    RouteAnalytics.onRouting(routing);
    AppBanner.onRoute(routing?.current);
    actionInterstitial.onRoute(routing);
  }

  /// Gọi một lần lúc khởi động, SAU `AppCheckService.init` (Firebase đã lên). Không bao giờ ném lỗi.
  static Future<void> init() async {
    AppBanner.configure(
      adUnitId: AdsConfig.bannerAdUnitId,
      hiddenRoutes: bannerHiddenRoutes,
    );
    // Điều kiện ẩn riêng của app, được DspAdsController tính lại mỗi lần refreshHidden.
    DspAdsConfig.extraHideCondition =
        () => !_sdkReady || isPremium || !_rcAdsEnabled;
    DspAdsConfig.isHideAd = true; // chưa sẵn sàng thì chưa tải gì
    try {
      await DspBase.start(
        // App Check do AppCheckService quản lý; Crashlytics chưa bật cho app này.
        enableAppCheck: false,
        enableCrashlytics: false,
        remoteConfigDefaults: const {rcAdsEnabledKey: true},
        hideAds: AppFigs.isAlpha,
        useTestAdIds: kDebugMode || !AppFigs.isProduct,
        registerTestAdDevice: AppFigs.isShowTestOption,
        debugEeaConsent: false,
      ).timeout(_startTimeout);
    } catch (e, st) {
      _log.error('ads start failed/timeout', e, st);
    }
    // Đổi trạng thái: SDK xong muộn / Remote Config đổi / consent đổi => tính lại.
    try {
      ever<bool>(DspAdsController.to.isSdkInitialized, (_) => refreshHidden());
      ever<int>(DspRemoteConfigRepository.to.revision, (_) => refreshHidden());
    } catch (_) {}
    refreshHidden();
  }

  /// Tính lại việc ẩn ads - gọi sau khi mua/huỷ Pro; tải trước interstitial khi ads được bật.
  static void refreshHidden() {
    try {
      DspAdsController.to.refreshHidden();
    } catch (_) {
      DspAdsConfig.isHideAd = true;
    }
    if (DspAdsConfig.isHideAd) return;
    if (splashInterstitial.state is AdIdle) {
      unawaited(splashInterstitial.load());
    }
    actionInterstitial.ensureLoaded();
  }

  /// Interstitial sau splash: chờ tối đa vài giây cho ad tải xong rồi hiện; không có thì bỏ qua.
  static Future<void> showSplashInterstitial() async {
    if (DspAdsConfig.isHideAd) return;
    // Như ez_ai: yêu cầu ad, hỏi lại giữa chừng nếu chưa tải/đã lỗi, chờ tới hạn rồi bỏ qua.
    if (splashInterstitial.state is! AdLoaded) {
      unawaited(splashInterstitial.load());
    }
    final start = DateTime.now();
    var retried = false;
    while (splashInterstitial.state is! AdLoaded &&
        DateTime.now().difference(start) < _splashAdWait) {
      await Future<void>.delayed(const Duration(milliseconds: 150));
      if (!retried &&
          DateTime.now().difference(start) > _splashAdWait ~/ 2 &&
          splashInterstitial.state is! AdLoaded &&
          splashInterstitial.state is! AdLoading) {
        retried = true;
        unawaited(splashInterstitial.load());
      }
    }
    try {
      await splashInterstitial.showIfReady();
    } catch (e, st) {
      _log.error('splash interstitial failed', e, st);
    }
  }
}
