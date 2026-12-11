// QA toàn app (ma trận màn hình): dựng từng màn với dữ liệu SQLite thật, ở nhiều cỡ máy / chế độ sáng-tối /
// cỡ chữ lớn, và kiểm tra KHÔNG có ngoại lệ (crash, tràn bố cục, lỗi dựng widget).
// Báo cáo kết quả ở docs/qa/qa-report.md.
import 'dart:io';
import 'dart:typed_data';

import 'package:asc_common/asc_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:gift_flow/presentation/screens_settings/widgets_screen.dart';
import 'package:gift_flow/controller/event_controller.dart';
import 'package:gift_flow/controller/gift_controller.dart';
import 'package:gift_flow/controller/gift_list_controller.dart';
import 'package:gift_flow/controller/invitation_controller.dart';
import 'package:gift_flow/controller/language_controller.dart';
import 'package:gift_flow/controller/plan_controller.dart';
import 'package:gift_flow/controller/settings_controller.dart';
import 'package:gift_flow/models/data_models/gift_event.dart';
import 'package:gift_flow/models/data_models/gift_record.dart';
import 'package:gift_flow/models/ui_models/gift_status.dart';
import 'package:gift_flow/presentation/screen_events/event_detail_screen.dart';
import 'package:gift_flow/presentation/screen_events/event_edit_screen.dart';
import 'package:gift_flow/presentation/screen_events/events_tab.dart';
import 'package:gift_flow/presentation/screen_export/export_screen.dart';
import 'package:gift_flow/presentation/screen_gifts/gift_edit_screen.dart';
import 'package:gift_flow/presentation/screen_gifts/gifts_tab.dart';
import 'package:gift_flow/presentation/screen_home/home_tab.dart';
import 'package:gift_flow/presentation/screen_invitations/invitations_screen.dart';
import 'package:gift_flow/presentation/screen_plan/plan_screen.dart';
import 'package:gift_flow/presentation/screen_shell/shell_screen.dart';
import 'package:gift_flow/presentation/screen_statistics/statistics_screen.dart';
import 'package:gift_flow/presentation/screens_iap/premium_screen.dart';
import 'package:gift_flow/presentation/screens_onboarding/language_screen.dart';
import 'package:gift_flow/presentation/screens_settings/settings_tab.dart';
import 'package:gift_flow/presentation/screens_settings/notification_settings_screen.dart';
import 'package:gift_flow/presentation/screens_settings/settings_sub_screens.dart';
import 'package:gift_flow/presentation/screens_onboarding/onboarding_screen.dart';
import 'package:gift_flow/presentation/screens_onboarding/login_screen.dart';
import 'package:gift_flow/presentation/screen_recording/record_result_screen.dart';
import 'package:gift_flow/repository/event_repository.dart';
import 'package:gift_flow/repository/gift_repository.dart';
import 'package:gift_flow/repository/invitation_repository.dart';
import 'package:gift_flow/repository/outbox_repository.dart';
import 'package:gift_flow/repository/plan_repository.dart';
import 'package:gift_flow/services/application/api_client.dart';
import 'package:gift_flow/services/application/google_auth_service.dart';
import 'package:gift_flow/services/application/envelope_ai_service.dart';
import 'package:gift_flow/controller/recording_controller.dart';
import 'package:gift_flow/controller/envelope_scan_controller.dart';
import 'package:gift_flow/services/application/notification_service.dart';
import 'package:gift_flow/services/application/surface_updater.dart';
import 'package:gift_flow/services/application/sync_service.dart';
import 'package:gift_flow/services/storage/pref_store.dart';
import 'package:gift_flow/tour/tour_controller.dart';
import 'package:gift_flow/values/app_colors.dart';
import 'package:gift_flow/values/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _loadFont(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final p in paths) {
    final f = File(p);
    if (f.existsSync()) loader.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
  }
  await loader.load();
}

/// Một cấu hình thiết bị để thử: kích thước logic, chế độ tối, cỡ chữ.
class _Cfg {
  const _Cfg(this.name, this.w, this.h, {this.dark = false, this.scale = 1.0});
  final String name;
  final double w;
  final double h;
  final bool dark;
  final double scale;
}

const _cfgs = <_Cfg>[
  _Cfg('sáng 390x844', 390, 844),
  _Cfg('tối 360x640 chữ 1.3x (máy nhỏ)', 360, 640, dark: true, scale: 1.3),
  _Cfg('sáng 430x932 chữ 0.9x', 430, 932, scale: 0.9),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final root = Platform.environment['FLUTTER_ROOT'] ?? 'C:/Users/Asus/AppData/Local/Flutter_sdk/flutter';
    final fonts = '$root/bin/cache/artifacts/material_fonts';
    await _loadFont('Roboto', ['$fonts/Roboto-Regular.ttf', '$fonts/Roboto-Bold.ttf', '$fonts/Roboto-Medium.ttf']);
    await _loadFont('MaterialIcons', ['$fonts/MaterialIcons-Regular.otf']);

    // Plugin quảng cáo không có trên máy test: trả về rỗng để màn có NativeAd không ném MissingPluginException.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMessageHandler(
      'plugins.flutter.io/google_mobile_ads',
      (message) async => const StandardMethodCodec().encodeSuccessEnvelope(null),
    );

    // Kho khóa bảo mật (token) không có trên máy test: coi như chưa lưu gì.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (call) async => null,
    );

    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final dir = Directory.systemTemp.createTempSync('giftflow_qa');
    await databaseFactory.setDatabasesPath(dir.path);
    SharedPreferences.setMockInitialValues({});
    await PrefStore.init();

    AscLocale.configure(
      supportedLocales: const [Locale('vi', 'VN'), Locale('en', 'US')],
      languagePrefKey: 'language',
      followSystemPrefKey: 'follow_system',
    );
    await AscLocale.setAppLocale(const Locale('vi', 'VN'));
    await AscLocale.loadTranslations();

    final outbox = Get.put(OutboxRepository());
    final events = Get.put(EventRepository(outbox));
    final gifts = Get.put(GiftRepository(outbox));
    final plan = Get.put(PlanRepository(outbox));
    final settings = await Get.put(SettingsController()).init();
    final invRepo = InvitationRepository(outbox);
    final api = Get.put(ApiClient());
    final sync = Get.put(SyncService(api, outbox, events, gifts, plan, invRepo));
    Get.put(NotificationService());
    final eventC = Get.put(EventController(events, gifts, settings, sync));
    Get.put(GiftController(gifts, eventC, sync));
    Get.put(GiftListController(gifts, Get.find<GiftController>(), eventC, sync, followActive: true));
    Get.put(PlanController(plan, eventC, sync));
    Get.put(ShellController());
    Get.put(InvitationController(invRepo, sync));
    Get.put(LanguageController());
    Get.put(TourController());
    Get.put(GoogleAuthService(api, settings, sync));
    Get.put(RecordingController(api, gifts, eventC, Get.find<GiftController>(), settings));
    Get.put(EnvelopeScanController(EnvelopeAiService(api)));
    Get.put(SurfaceUpdater(eventC, Get.find<GiftController>(), Get.find<InvitationController>(), settings, gifts));

    final now = DateTime.now();
    String iso(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final wedding = GiftEvent(id: 'e1', name: 'Đám Cưới', type: 'wedding', eventDate: iso(now.subtract(const Duration(days: 1))));
    final bday = GiftEvent(id: 'e2', name: 'Sinh Nhật Bảo An', type: 'birthday', eventDate: iso(now.add(const Duration(days: 30))));
    for (final e in [wedding, bday]) {
      await events.save(e);
    }
    var i = 0;
    for (final r in <(String, String, String, int, GiftStatus)>[
      ('Chị Thi', 'Bạn cô dâu', 'e1', 250000, GiftStatus.confirmed),
      ('Anh Quang', 'Bạn cơ quan', 'e1', 12000000, GiftStatus.confirmed),
      ('Anh Hùng', 'Họ hàng', 'e1', 0, GiftStatus.pendingReview),
      ('Em Mai', 'Gia đình', 'e2', 500000, GiftStatus.confirmed),
    ]) {
      await gifts.save(
        GiftRecord(
          id: 'g${i++}', eventId: r.$3, guestName: r.$1, relationship: r.$2, amountVnd: r.$4, status: r.$5,
          source: GiftSource.manual, createdAt: now.subtract(Duration(days: i, minutes: i * 7)),
        ),
        enqueue: false,
      );
    }
    final eventW = wedding.copyWith(budgetVnd: 300000000);
    await events.save(eventW);
    final pc = Get.find<PlanController>();
    await eventC.load();
    await pc.open('e1');
    await pc.saveItem(pc.newItem(category: 'venue', name: 'Nhà hàng Hoa Sen', planned: 100000000, paid: 30000000, vendor: 'Hoa Sen'));
    await pc.saveGuest(pc.newGuest(name: 'Anh Long', relationship: 'Bạn thân', partySize: 2, side: 'mine', status: 'confirmed'));
    await eventC.setActive('e1');
    await Get.find<GiftController>().reload();
    await Get.find<GiftListController>().reload();
    final ic = Get.find<InvitationController>();
    final inv = ic.newInvitation(personName: 'Minh Anh', eventDate: iso(now.add(const Duration(days: 3))), eventTime: '10:30', plannedVnd: 500000, relationship: 'Bạn bè', location: 'Nhà hàng Hoa Sen');
    await ic.save(inv);
  });

  tearDown(() => AppColors.dark = false);

  Future<void> openScreen(WidgetTester t, Widget Function() build, _Cfg c, {Map<String, dynamic>? args, int settleMs = 1500}) async {
    Get.testMode = true;
    final prev = FlutterError.onError;
    FlutterError.onError = (d) {
      debugPrint('### LỖI: ${d.toString(minLevel: DiagnosticLevel.info).split("\n").take(40).join(" | ")}');
      prev?.call(d);
    };
    addTearDown(() => FlutterError.onError = prev);
    AppColors.dark = c.dark;
    t.view.physicalSize = Size(c.w * 3, c.h * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      GetMaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.current.copyWith(textTheme: AppTheme.current.textTheme.apply(fontFamily: 'Roboto')),
        locale: const Locale('vi', 'VN'),
        builder: (ctx, child) {
          final mq = MediaQuery.of(ctx);
          return MediaQuery(data: mq.copyWith(textScaler: TextScaler.linear(c.scale)), child: child!);
        },
        home: Builder(
          builder: (ctx) {
            Get.routing.args = args;
            return Scaffold(backgroundColor: AppColors.background, body: build());
          },
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));
    await t.runAsync(() => Future<void>.delayed(Duration(milliseconds: settleMs)));
    await t.pump(const Duration(milliseconds: 700));
  }

  Future<void> finish(WidgetTester t, String what) async {
    final ex = t.takeException();
    if (ex != null) debugPrint('### $what :: ${ex is FlutterError ? ex.toStringDeep() : ex}');
    expect(ex, isNull, reason: 'Ngoại lệ / tràn bố cục ở: $what');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 12));
    expect(t.takeException(), isNull, reason: 'Ngoại lệ khi đóng màn: $what');
  }

  final screens = <(String, Widget Function(), Map<String, dynamic>?)>[
    ('Trang chủ', () => const HomeTab(), null),
    ('Tab Sự kiện', () => const EventsTab(), null),
    ('Tab Danh sách tiền mừng', () => const GiftsTab(), null),
    ('Tab Cá nhân (Cài đặt)', () => const SettingsTab(), null),
    ('Chi tiết sự kiện - Tổng quan', () => const EventDetailScreen(), {'id': 'e1', 'tab': 0}),
    ('Chi tiết sự kiện - Danh sách', () => const EventDetailScreen(), {'id': 'e1', 'tab': 1}),
    ('Chi tiết sự kiện - Khách', () => const EventDetailScreen(), {'id': 'e1', 'tab': 2}),
    ('Chi tiết sự kiện - Thống kê', () => const EventDetailScreen(), {'id': 'e1', 'tab': 3}),
    ('Tạo sự kiện mới', () => const EventEditScreen(), null),
    ('Sửa sự kiện', () => const EventEditScreen(), {'id': 'e1'}),
    ('Thêm tiền mừng thủ công', () => const GiftEditScreen(), null),
    ('Sửa tiền mừng', () => const GiftEditScreen(), {'id': 'g0'}),
    ('Kế hoạch - Ngân sách', () => const PlanScreen(), {'id': 'e1', 'tab': 0}),
    ('Kế hoạch - Khách mời', () => const PlanScreen(), {'id': 'e1', 'tab': 1}),
    ('Lịch đi mừng', () => const InvitationsScreen(), null),
    ('Thống kê', () => const StatisticsScreen(), null),
    ('Xuất file', () => const ExportScreen(), null),
    ('Widget & thông báo', () => const WidgetsScreen(), null),
    ('Premium', () => const PremiumScreen(), null),
    ('Chọn ngôn ngữ', () => const LanguageScreen(), null),
    ('Shell (thanh điều hướng + tab)', () => const ShellScreen(), null),
    ('Cài đặt thông báo', () => const NotificationSettingsScreen(), null),
    ('Âm báo', () => const NotificationSoundScreen(), null),
    ('Giờ im lặng', () => const QuietHoursScreen(), null),
    ('Chính sách bảo mật', () => const PrivacyScreen(), null),
    ('Điều khoản', () => const TermsScreen(), null),
    ('Hồ sơ', () => const ProfileScreen(), null),
    ('Tùy chọn ghi âm', () => const RecordingOptionsScreen(), null),
    ('Sao lưu & đồng bộ', () => const BackupScreen(), null),
    ('Giới thiệu', () => const AboutScreen(), null),
    ('Onboarding', () => const OnboardingScreen(), null),
    ('Đăng nhập', () => const LoginScreen(), null),
    ('Kết quả ghi âm', () => const RecordResultScreen(), null),
  ];

  for (final s in screens) {
    for (final c in _cfgs) {
      testWidgets('${s.$1} | ${c.name}', (t) async {
        await openScreen(t, s.$2, c, args: s.$3);
        await finish(t, '${s.$1} (${c.name})');
      });
    }
  }
}
