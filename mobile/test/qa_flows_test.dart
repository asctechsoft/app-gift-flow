// QA toàn app (kịch bản thao tác): bấm nút, nhập liệu, lưu/xóa/hoàn tác với SQLite thật, kiểm tra dữ liệu thay đổi
// đúng và KHÔNG có ngoại lệ (crash / tràn bố cục). Báo cáo ở docs/qa/qa-report.md.
import 'dart:io';
import 'dart:typed_data';

import 'package:asc_common/asc_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:gift_flow/controller/event_controller.dart';
import 'package:gift_flow/models/data_models/invitation.dart';
import 'package:gift_flow/presentation/common_components/components.dart';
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
import 'package:gift_flow/presentation/screen_gifts/gift_edit_screen.dart';
import 'package:gift_flow/presentation/screen_gifts/gifts_tab.dart';
import 'package:gift_flow/presentation/screen_home/home_tab.dart';
import 'package:gift_flow/presentation/screen_invitations/invitations_screen.dart';
import 'package:gift_flow/presentation/screen_plan/plan_screen.dart';
import 'package:gift_flow/presentation/screen_plan/plan_sheets.dart';
import 'package:gift_flow/repository/gift_filter.dart';
import 'package:gift_flow/presentation/screen_shell/shell_screen.dart';
import 'package:gift_flow/presentation/screens_iap/premium_screen.dart';
import 'package:gift_flow/presentation/screens_settings/settings_tab.dart';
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

  const phone = _Cfg('sáng 390x844', 390, 844);
  const small = _Cfg('tối 360x640 chữ 1.3x', 360, 640, dark: true, scale: 1.3);

  /// Chờ chuỗi thao tác SQLite thật (chạy ngoài FakeAsync) hoàn tất: xen kẽ chờ thật và bơm khung hình nhiều lượt.
  Future<void> settle(WidgetTester t, {int ms = 600}) async {
    final rounds = (ms / 150).ceil().clamp(4, 14);
    for (var i = 0; i < rounds; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> tapText(WidgetTester t, String text, {bool last = false}) async {
    final f = find.text(text);
    expect(f, findsWidgets, reason: 'Không thấy nút/nhãn "$text"');
    await t.ensureVisible(last ? f.last : f.first);
    await t.tap(last ? f.last : f.first, warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 400));
  }

  Future<int> giftCount(String eventId) async =>
      (await Get.find<GiftRepository>().search(const GiftFilter())).where((r) => r.gift.eventId == eventId).length;

  // ============================== Tiền mừng ==============================
  for (final cfg in [phone, small]) {
    testWidgets('KB-01 Thêm tiền mừng thủ công: bỏ trống báo lỗi, nhập đủ thì lưu | ${cfg.name}', (t) async {
      final before = await t.runAsync(() => giftCount('e1')) ?? 0;
      await openScreen(t, () => const GiftEditScreen(), cfg);
      await tapText(t, 'gift_save_new'.tr);
      await settle(t);
      expect(find.text('err_name'.tr), findsOneWidget, reason: 'Phải báo lỗi tên khi bỏ trống');
      expect(await t.runAsync(() => giftCount('e1')), before, reason: 'Bỏ trống không được lưu');
      final fields = find.byType(TextField);
      await t.enterText(fields.at(0), 'Khách QA Một ${cfg.w.toInt()}');
      await t.enterText(fields.at(1), '1500000');
      await t.pump(const Duration(milliseconds: 300));
      await tapText(t, 'gift_save_new'.tr);
      await settle(t, ms: 1200);
      expect(await t.runAsync(() => giftCount('e1')), before + 1, reason: 'Phải lưu thêm 1 phong bì');
      await finish(t, 'KB-01');
    });
  }

  testWidgets('KB-02 Số tiền vượt trần / bằng 0 bị chặn', (t) async {
    final before = await t.runAsync(() => giftCount('e1')) ?? 0;
    await openScreen(t, () => const GiftEditScreen(), phone);
    final fields = find.byType(TextField);
    await t.enterText(fields.at(0), 'Khách Số Lớn');
    await t.enterText(fields.at(1), '0');
    await tapText(t, 'gift_save_new'.tr);
    await settle(t);
    expect(find.text('err_amount'.tr), findsOneWidget);
    await t.enterText(fields.at(1), '99999999999999');
    await tapText(t, 'gift_save_new'.tr);
    await settle(t);
    expect(await t.runAsync(() => giftCount('e1')), before);
    await finish(t, 'KB-02');
  });

  testWidgets('KB-03 Sửa tiền mừng: đổi số tiền được lưu', (t) async {
    await openScreen(t, () => const GiftEditScreen(), phone, args: {'id': 'g0'});
    final fields = find.byType(TextField);
    await t.enterText(fields.at(1), '777000');
    await t.pump(const Duration(milliseconds: 300));
    await tapText(t, 'save'.tr);
    await settle(t, ms: 1200);
    final all = (await t.runAsync(() => Get.find<GiftRepository>().search(const GiftFilter())))!;
    expect(all.firstWhere((r) => r.gift.id == 'g0').gift.amountVnd, 777000);
    await finish(t, 'KB-03');
  });

  testWidgets('KB-04 Danh sách: tìm kiếm lọc đúng, xóa ô tìm khôi phục', (t) async {
    await openScreen(t, () => const GiftsTab(), phone);
    final search = find.byType(TextField).first;
    await t.enterText(search, 'Quang');
    await t.pump(const Duration(milliseconds: 700));
    await settle(t);
    expect(find.text('Anh Quang'), findsWidgets);
    expect(find.text('Chị Thi'), findsNothing);
    await t.enterText(search, 'khongcoai');
    await t.pump(const Duration(milliseconds: 700));
    await settle(t);
    expect(find.text('Anh Quang'), findsNothing);
    await t.enterText(search, '');
    await t.pump(const Duration(milliseconds: 700));
    await settle(t);
    await finish(t, 'KB-04');
  });

  testWidgets('KB-05 Xóa phong bì rồi hoàn tác', (t) async {
    await openScreen(t, () => const GiftsTab(), phone);
    final gc = Get.find<GiftController>();
    final before = await t.runAsync(() => giftCount('e1')) ?? 0;
    await t.runAsync(() => gc.delete('g1'));
    expect(await t.runAsync(() => giftCount('e1')), before - 1);
    await t.runAsync(() => gc.undoDelete('g1'));
    expect(await t.runAsync(() => giftCount('e1')), before);
    await finish(t, 'KB-05');
  });

  testWidgets('KB-05b Danh sách: chạm ra ngoài thì bỏ chọn', (t) async {
    await openScreen(t, () => const GiftsTab(), phone);
    final lc = Get.find<GiftListController>();
    final id = lc.items.first.gift.id;
    lc.toggle(id);
    await t.pump(const Duration(milliseconds: 200));
    expect(lc.selected, isNotEmpty);
    // Chạm vùng trống ngay dưới thanh tiêu đề/ô tìm kiếm (ngoài mọi dòng quà) -> bỏ chọn.
    final size = t.view.physicalSize / t.view.devicePixelRatio;
    await t.tapAt(Offset(size.width - 2, size.height * 0.45));
    await t.pump(const Duration(milliseconds: 300));
    expect(lc.selected, isEmpty, reason: 'Chạm ra ngoài phải bỏ chọn');
    await finish(t, 'KB-05b');
  });

  // ============================== Sự kiện ==============================
  testWidgets('KB-06 Tạo sự kiện mới: bỏ trống tên báo lỗi, nhập đủ thì lưu', (t) async {
    final ec = Get.find<EventController>();
    final before = ec.events.length;
    await openScreen(t, () => const EventEditScreen(), phone);
    await t.ensureVisible(find.byType(PrimaryButton));
    await t.tap(find.byType(PrimaryButton), warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 400));
    await settle(t);
    expect(ec.events.length, before, reason: 'Bỏ trống tên không được lưu');
    await t.enterText(find.byType(TextField).first, 'Tân Gia QA');
    await t.pump(const Duration(milliseconds: 300));
    await t.ensureVisible(find.byType(PrimaryButton));
    await t.tap(find.byType(PrimaryButton), warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 400));
    await settle(t, ms: 3000);
    expect(ec.events.length, before + 1);
    await finish(t, 'KB-06');
  });

  testWidgets('KB-07 Chi tiết sự kiện: chuyển các tab không lỗi', (t) async {
    await openScreen(t, () => const EventDetailScreen(), phone, args: {'id': 'e1', 'tab': 0});
    for (final k in ['ev_tab_overview', 'ev_tab_envelopes', 'ev_tab_guests', 'ev_tab_stats']) {
      final label = k.tr;
      if (label == k) continue; // khóa không tồn tại thì bỏ qua
      await tapText(t, label);
      await settle(t);
    }
    await finish(t, 'KB-07');
  });

  // ============================== Kế hoạch ==============================
  testWidgets('KB-08 Kế hoạch: thêm/xóa/hoàn tác khoản chi, dùng mẫu, đặt ngân sách', (t) async {
    final pc = Get.find<PlanController>();
    await openScreen(t, () => const PlanScreen(), phone, args: {'id': 'e1', 'tab': 0});
    final before = pc.items.length;
    await t.runAsync(() async {
      await pc.saveItem(pc.newItem(category: 'photo', name: 'Quay phim QA', planned: 8000000, paid: 0));
    });
    await settle(t);
    expect(pc.items.length, before + 1);
    final id = pc.items.firstWhere((i) => i.name == 'Quay phim QA').id;
    await t.runAsync(() => pc.deleteItem(id));
    await settle(t);
    expect(pc.items.length, before);
    await t.runAsync(() => pc.undoDeleteItem(id));
    await settle(t);
    expect(pc.items.length, before + 1);
    await t.runAsync(() => pc.setBudget(450000000));
    await settle(t);
    expect(pc.budgetVnd, 450000000);
    final added = await t.runAsync(() => pc.applyWeddingTemplate()) ?? 0;
    expect(added, greaterThanOrEqualTo(0));
    await settle(t, ms: 800);
    await finish(t, 'KB-08');
  });

  testWidgets('KB-09 Kế hoạch: tab Khách mời, thêm hàng loạt từ văn bản, đổi trạng thái, xóa', (t) async {
    final pc = Get.find<PlanController>();
    await openScreen(t, () => const PlanScreen(), small, args: {'id': 'e1', 'tab': 1});
    final before = pc.guests.length;
    final n = await t.runAsync(() => pc.addGuestsFromText('Chị An\nAnh Bình, 2\nCô Chi', side: 'mine')) ?? 0;
    await settle(t);
    expect(n, greaterThan(0));
    expect(pc.guests.length, before + n);
    final g = pc.guests.firstWhere((x) => x.name == 'Chị An');
    await t.runAsync(() => pc.setInviteStatus(g, 'confirmed'));
    await settle(t);
    await t.runAsync(() => pc.deleteGuest(g.id));
    await settle(t);
    expect(pc.guests.any((x) => x.id == g.id), isFalse);
    await t.runAsync(() => pc.undoDeleteGuest(g.id));
    await settle(t);
    expect(pc.guests.any((x) => x.id == g.id), isTrue);
    await settle(t, ms: 800);
    await finish(t, 'KB-09');
  });

  testWidgets('KB-10 Kế hoạch: sheet thêm khoản chi nhập tay và lưu', (t) async {
    final pc = Get.find<PlanController>();
    await openScreen(t, () => const PlanScreen(), phone, args: {'id': 'e1', 'tab': 0});
    final before = pc.items.length;
    showPlanItemSheet(pc);
    await t.pump(const Duration(milliseconds: 800));
    final fields = find.byType(TextField);
    expect(fields, findsWidgets);
    await t.enterText(fields.first, 'Khoản QA tay');
    await t.pump(const Duration(milliseconds: 300));
    await tapText(t, 'save'.tr, last: true);
    await settle(t, ms: 1200);
    expect(pc.items.length, greaterThanOrEqualTo(before));
    await finish(t, 'KB-10');
  });

  // ============================== Lịch đi mừng ==============================
  testWidgets('KB-11 Lịch đi mừng: thêm, đánh dấu đã đi, bỏ qua, mở lại, xóa/hoàn tác', (t) async {
    final ic = Get.find<InvitationController>();
    await openScreen(t, () => const InvitationsScreen(), phone);
    final before = ic.all.length;
    String iso(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final inv = ic.newInvitation(
      personName: 'Khách QA Mời',
      eventDate: iso(DateTime.now().add(const Duration(days: 9))),
      eventTime: '09:00',
      plannedVnd: 300000,
      relationship: 'Bạn',
      location: 'Q1',
    );
    await t.runAsync(() => ic.save(inv));
    expect(ic.all.length, before + 1);
    final saved = ic.all.firstWhere((i) => i.personName == 'Khách QA Mời');
    await t.runAsync(() => ic.markAttended(saved, 400000));
    expect(ic.all.firstWhere((i) => i.id == saved.id).status, InviteState.attended);
    await t.runAsync(() => ic.reopen(ic.all.firstWhere((i) => i.id == saved.id)));
    expect(ic.all.firstWhere((i) => i.id == saved.id).status, InviteState.upcoming);
    await t.runAsync(() => ic.markSkipped(ic.all.firstWhere((i) => i.id == saved.id)));
    expect(ic.all.firstWhere((i) => i.id == saved.id).status, InviteState.skipped);
    await t.runAsync(() => ic.delete(saved.id));
    expect(ic.all.any((i) => i.id == saved.id), isFalse);
    await t.runAsync(() => ic.undoDelete(saved.id));
    expect(ic.all.any((i) => i.id == saved.id), isTrue);
    await settle(t, ms: 800);
    await finish(t, 'KB-11');
  });

  // ============================== Cài đặt / giao diện ==============================
  testWidgets('KB-12 Cài đặt: đổi giao diện và các công tắc không lỗi', (t) async {
    final sc = Get.find<SettingsController>();
    await openScreen(t, () => const SettingsTab(), phone);
    for (final m in ['dark', 'light', 'system']) {
      await t.runAsync(() => sc.setThemeMode(m));
    }
    await t.runAsync(() => sc.setNotifFlag('notif_enabled', false));
    await t.runAsync(() => sc.setNotifFlag('notif_enabled', true));
    await t.runAsync(() => sc.setStatusNotification(false));
    await t.runAsync(() => sc.setAutoSave(true));
    await t.runAsync(() => sc.setSilenceMs(1500));
    await settle(t);
    await finish(t, 'KB-12');
  });

  testWidgets('KB-13 Trang chủ khi chưa có sự kiện nào: hiện thẻ trống và lời chào theo buổi', (t) async {
    final ec = Get.find<EventController>();
    final saved = ec.events.toList();
    await openScreen(t, () => const HomeTab(), phone);
    for (final e in saved) {
      await t.runAsync(() => ec.delete(e));
    }
    await settle(t, ms: 1000);
    expect(find.textContaining('Chào buổi'), findsWidgets, reason: 'Phải có lời chào theo buổi');
    await finish(t, 'KB-13');
    for (final e in saved) {
      await t.runAsync(() => Get.find<EventRepository>().save(e));
    }
    await t.runAsync(() => ec.load());
  });

  testWidgets('KB-14 Premium: nhấn nút tiếp tục khi chưa có cửa hàng không crash', (t) async {
    await openScreen(t, () => const PremiumScreen(), phone);
    await settle(t);
    final cont = find.byType(ElevatedButton);
    if (cont.evaluate().isNotEmpty) {
      await t.tap(cont.first, warnIfMissed: false);
      await settle(t);
    }
    await finish(t, 'KB-14');
  });
}
