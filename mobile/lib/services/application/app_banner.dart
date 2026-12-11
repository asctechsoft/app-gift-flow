import 'dart:async';

import 'package:dsp_base/dsp_base.dart' show DspAdsConfig, DspTestAdIds;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Banner dùng chung của GiftFlow, dán sát đáy, nằm ngoài Navigator (như `DspGlobalBanner` của dsp_base).
///
/// Dùng anchored adaptive full bề ngang màn (như `DspGlobalBanner`) để banner tràn sát hai mép.
/// Lưu ý: quảng cáo THỬ NGHIỆM (468x60) nhỏ hơn ô nên có thể lộ nền đen của view quảng cáo; ads thật lấp kín.
class AppBanner {
  AppBanner._();

  static String _adUnitId = '';
  static Set<String> _hiddenRoutes = const {};

  static final ValueNotifier<bool> isLoaded = ValueNotifier<bool>(false);
  static final ValueNotifier<bool> isRouteAllowed = ValueNotifier<bool>(false);

  static BannerAd? _ad;
  static bool _loading = false;
  static bool _started = false;
  static int _generation = 0;
  static int _retryAttempt = 0;
  static Timer? _retryTimer;
  static Worker? _hideWorker;

  static void configure(
      {required String adUnitId, Set<String> hiddenRoutes = const {}}) {
    _adUnitId = adUnitId;
    _hiddenRoutes = hiddenRoutes;
  }

  static bool get isShowing =>
      isRouteAllowed.value && isLoaded.value && !DspAdsConfig.isHideAd;

  static void onRoute(String? route) {
    final allowed = route != null && !_hiddenRoutes.contains(route);
    WidgetsBinding.instance
        .addPostFrameCallback((_) => isRouteAllowed.value = allowed);
    if (allowed) _start();
  }

  static void _start() {
    if (_started || _adUnitId.isEmpty) return;
    _started = true;
    _hideWorker = ever<bool>(DspAdsConfig.isHideAdRx, (hidden) {
      if (hidden) {
        _clear();
      } else {
        _request();
        _scheduleRetry();
      }
    });
    _request();
    _scheduleRetry();
  }

  static Future<void> _request() async {
    if (DspAdsConfig.isHideAd || _loading || isLoaded.value) return;
    final generation = ++_generation;
    _loading = true;
    final view = WidgetsBinding.instance.platformDispatcher.views.first;
    final width = (view.physicalSize.width / view.devicePixelRatio).truncate();
    final size =
        await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(width) ??
            AdSize.banner;
    if (generation != _generation) return;
    final unitId = DspAdsConfig.resolveAdUnitId(
      adUnitId: _adUnitId,
      androidTestId: DspTestAdIds.androidBanner,
      iosTestId: DspTestAdIds.iosBanner,
    );
    _ad = BannerAd(
      adUnitId: unitId,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (generation != _generation || ad != _ad || DspAdsConfig.isHideAd) {
            ad.dispose();
            return;
          }
          _loading = false;
          isLoaded.value = true;
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          if (generation != _generation) return;
          _ad = null;
          _loading = false;
          isLoaded.value = false;
          debugPrint('AppBanner: load failed ${error.code} ${error.message}');
        },
      ),
    )..load();
  }

  static void _clear() {
    _generation++;
    _loading = false;
    _ad?.dispose();
    _ad = null;
    isLoaded.value = false;
  }

  static void _scheduleRetry() {
    _retryTimer?.cancel();
    final seconds =
        isLoaded.value ? 60 : (30 << _retryAttempt.clamp(0, 3)).clamp(30, 300);
    _retryTimer = Timer(Duration(seconds: seconds), () {
      if (isLoaded.value) {
        _retryAttempt = 0;
      } else if (isRouteAllowed.value) {
        _retryAttempt++;
        _request();
      }
      _scheduleRetry();
    });
  }

  static Widget render() {
    final ad = _ad;
    if (ad == null) return const SizedBox.shrink();
    return SizedBox(
      width: ad.size.width.toDouble(),
      height: ad.size.height.toDouble(),
      child: AdWidget(ad: ad),
    );
  }

  static void dispose() {
    _retryTimer?.cancel();
    _hideWorker?.dispose();
    _clear();
    _started = false;
  }
}
