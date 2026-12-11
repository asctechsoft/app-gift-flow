import 'controller/envelope_scan_controller.dart';
import 'presentation/common_components/app_banner_host.dart';
import 'services/application/envelope_ai_service.dart';
import 'dart:async';

import 'package:asc_common/asc_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:get/get.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'services/application/app_lifecycle_service.dart';
import 'services/application/billing_service.dart';
import 'services/application/plan_service.dart';
import 'services/storage/pref_store.dart';
import 'tour/tour_controller.dart';
import 'tour/tour_overlay.dart';
import 'utils/analytics.dart';
import 'utils/app_localize.dart';
import 'utils/keyboard_inset.dart';
import 'controller/event_controller.dart';
import 'controller/gift_list_controller.dart';
import 'controller/invitation_controller.dart';
import 'controller/plan_controller.dart';
import 'controller/gift_controller.dart';
import 'controller/recording_controller.dart';
import 'controller/settings_controller.dart';
import 'presentation/screen_shell/shell_screen.dart';
import 'repository/event_repository.dart';
import 'repository/gift_repository.dart';
import 'repository/outbox_repository.dart';
import 'repository/invitation_repository.dart';
import 'repository/plan_repository.dart';
import 'services/application/api_client.dart';
import 'services/application/app_ads.dart';
import 'services/application/app_check_service.dart';
import 'services/application/notification_service.dart';
import 'services/application/surface_updater.dart';
import 'services/application/google_auth_service.dart';
import 'services/application/sync_service.dart';
import 'services/application/theme_service.dart';
import 'values/app_colors.dart';
import 'values/app_pages.dart';
import 'values/app_theme.dart';
import 'values/route_name.dart';

final AscLogger _log = AscLogger();

Future<void> main() async {
  runZonedGuarded(
    () async {
      WidgetsFlutterBinding.ensureInitialized();
      await SystemChrome.setPreferredOrientations(
          [DeviceOrientation.portraitUp]);
      SystemChrome.setSystemUIOverlayStyle(
        const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
        ),
      );
      await PrefStore.init();
      await initializeDateFormatting();
      await _setupLocale();
      _hideNavigationBar();
      await ApiClient.loadBaseUrl();
      await _setupDependencies();
      runApp(const GiftFlowApp());
    },
    (error, stack) => _log.error('Uncaught error', error, stack),
  );
}

/// Ngôn ngữ: lựa chọn đã lưu -> ngôn ngữ máy -> tiếng Anh (xem AppLocalize).
Future<void> _setupLocale() async {
  await AppLocalize.ensureConfigured();
  await AppLocalize.loadTranslations();
}

/// Đăng ký repository / service / controller dùng toàn app.
Future<void> _setupDependencies() async {
  await AppCheckService.init(); // Firebase + App Check (không chặn app nếu lỗi)
  await AppAds.init(); // AdMob + UMP + Remote Config (không chặn app quá 6s, không ném lỗi)
  Get.put(AppLifecycleService(), permanent: true);
  Get.put(TourController(), permanent: true);
  final api = Get.put(ApiClient(), permanent: true);
  // Thanh toán: nghe giao dịch Play (mua dở / gia hạn) + đồng bộ gói từ server. Không chặn khởi động.
  unawaited(BillingService.init().then((_) => PlanService.syncFromServer()));
  Get.put(EnvelopeScanController(EnvelopeAiService(api)), permanent: true);
  final outbox = Get.put(OutboxRepository(), permanent: true);
  final events = Get.put(EventRepository(outbox), permanent: true);
  final gifts = Get.put(GiftRepository(outbox), permanent: true);
  final plan = Get.put(PlanRepository(outbox), permanent: true);
  final invitations = Get.put(InvitationRepository(outbox), permanent: true);

  final settings = await Get.put(SettingsController(), permanent: true).init();
  ThemeService.apply(settings.themeMode.value);
  Analytics.userPlan(PlanService.plan); // gói đang cache (sau đó đồng bộ từ server sẽ cập nhật lại)
  final sync = await Get.put(
    SyncService(api, outbox, events, gifts, plan, invitations),
    permanent: true,
  ).init();
  final eventC = Get.put(
    EventController(events, gifts, settings, sync),
    permanent: true,
  );
  final giftC = Get.put(GiftController(gifts, eventC, sync), permanent: true);
  Get.put(
    RecordingController(api, gifts, eventC, giftC, settings),
    permanent: true,
  );
  Get.put(
    GiftListController(gifts, giftC, eventC, sync, followActive: true),
    permanent: true,
  );
  Get.put(PlanController(plan, eventC, sync), permanent: true);
  await Get.put(NotificationService(), permanent: true).init();
  final inviteC = Get.put(InvitationController(invitations, sync), permanent: true);
  Get.put(
    SurfaceUpdater(eventC, giftC, inviteC, settings, gifts),
    permanent: true,
  );
  Get.put(GoogleAuthService(api, settings, sync), permanent: true);
  Get.put(ShellController(), permanent: true);
  _bindSystemUi(settings);
}

class GiftFlowApp extends StatelessWidget {
  const GiftFlowApp({super.key});

  @override
  Widget build(BuildContext context) => GetMaterialApp(
        title: 'Gift Voice',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.current,
        themeMode: ThemeMode.light,
        locale: AscLocale.getAppLocale(),
        fallbackLocale: AppLocalize.fallbackLocale,
        supportedLocales: AppLocalize.translatedLocales,
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        initialRoute: RouteName.splash,
        getPages: AppPages.pages,
        // Banner chung: bật/ẩn theo màn hiện tại (xem AppBanner).
        // Banner chung (ẩn theo màn) + interstitial sau khi xong việc / quay về Trang chủ.
        routingCallback: AppAds.onRoute,
        // Hỗ trợ chữ lớn tới 1.3x nhưng không phá layout.
        builder: (context, child) {
          // Sửa viewInsets bàn phím bị cộng đôi khi Android đã thu nhỏ cửa sổ (C-01).
          final mq = KeyboardInsetFix.apply(MediaQuery.of(context));
          return MediaQuery(
            data: mq.copyWith(
              textScaler: mq.textScaler.clamp(
                minScaleFactor: 0.9,
                maxScaleFactor: 1.3,
              ),
            ),
            child: TourOverlay(
              child: AppBannerHost(
                backgroundColor: AppColors.background,
                child: child ?? const SizedBox.shrink(),
              ),
            ),
          );
        },
      );
}

/// Ẩn thanh điều hướng của máy (3 nút); thanh trạng thái vẫn giữ để xem giờ/pin.
void _hideNavigationBar() {
  SystemChrome.setEnabledSystemUIMode(
    SystemUiMode.manual,
    overlays: [SystemUiOverlay.top],
  );
}

/// Thanh điều hướng / giao diện hệ thống: gắn vào AppLifecycleService (một observer duy nhất).
void _bindSystemUi(SettingsController settings) {
  final life = AppLifecycleService.to;
  life.addResumedListener(_hideNavigationBar);
  life.addMetricsListener(_hideNavigationBar); // bàn phím đóng/mở có thể làm thanh điều hướng hiện lại
  life.addBrightnessListener(() {
    if (settings.themeMode.value == ThemeModeKey.system) ThemeService.change(ThemeModeKey.system);
  });
}
