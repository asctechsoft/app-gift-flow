// Chụp màn hình các màn hình đã thiết kế lại với dữ liệu mẫu (SQLite thật qua ffi),
// font thật (Roboto của Flutter SDK) -> phát hiện tràn bố cục (overflow) và lỗi runtime.
// Ảnh nằm ở test/_shots/*.png (không commit).
import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:asc_common/asc_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:gift_flow/controller/language_controller.dart';
import 'package:gift_flow/presentation/dialogs/rate_app_dialog.dart';
import 'package:gift_flow/presentation/screens_iap/premium_screen.dart';
import 'package:gift_flow/presentation/screens_onboarding/language_screen.dart';
import 'package:gift_flow/services/storage/pref_store.dart';
import 'package:gift_flow/utils/app_localize.dart';
import 'package:gift_flow/controller/event_controller.dart';
import 'package:gift_flow/controller/gift_controller.dart';
import 'package:gift_flow/controller/gift_list_controller.dart';
import 'package:gift_flow/controller/settings_controller.dart';
import 'package:gift_flow/models/data_models/gift_event.dart';
import 'package:gift_flow/models/data_models/gift_record.dart';
import 'package:gift_flow/models/ui_models/gift_status.dart';
import 'package:gift_flow/presentation/common_components/ui_kit.dart';
import 'package:gift_flow/presentation/screen_events/event_detail_screen.dart';
import 'package:gift_flow/repository/gift_filter.dart';
import 'package:gift_flow/presentation/screen_events/events_tab.dart';
import 'package:gift_flow/presentation/screen_gifts/gift_filter_sheet.dart';
import 'package:gift_flow/presentation/screen_gifts/gifts_tab.dart';
import 'package:gift_flow/presentation/screen_home/home_tab.dart';
import 'package:gift_flow/presentation/screen_shell/shell_screen.dart';
import 'package:gift_flow/presentation/screens_settings/settings_tab.dart';
import 'package:gift_flow/repository/event_repository.dart';
import 'package:gift_flow/repository/gift_repository.dart';
import 'package:gift_flow/repository/invitation_repository.dart';
import 'package:gift_flow/repository/outbox_repository.dart';
import 'package:gift_flow/repository/plan_repository.dart';
import 'package:gift_flow/controller/plan_controller.dart';
import 'package:gift_flow/presentation/screen_plan/plan_screen.dart';
import 'package:gift_flow/presentation/screen_recording/recording_screen.dart';
import 'package:gift_flow/controller/recording_controller.dart';
import 'package:gift_flow/presentation/screen_plan/plan_sheets.dart';
import 'package:gift_flow/services/application/api_client.dart';
import 'package:gift_flow/services/application/feedback_service.dart';
import 'package:gift_flow/services/application/sync_service.dart';
import 'package:gift_flow/values/app_theme.dart';
import 'package:gift_flow/values/app_colors.dart';
import 'package:gift_flow/controller/invitation_controller.dart';
import 'package:gift_flow/models/data_models/invitation.dart';
import 'package:gift_flow/presentation/screen_invitations/invitations_screen.dart';
import 'package:gift_flow/presentation/screen_invitations/invitation_sheet.dart';
import 'package:gift_flow/presentation/screens_settings/widgets_screen.dart';
import 'package:gift_flow/services/application/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _loadFont(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final p in paths) {
    final f = File(p);
    if (f.existsSync()) {
      loader.addFont(Future.value(ByteData.view(f.readAsBytesSync().buffer)));
    }
  }
  await loader.load();
}

Future<void> _shot(WidgetTester t, GlobalKey key, String name) async {
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await t.runAsync(() => boundary.toImage(pixelRatio: 1.5));
  final data = await t.runAsync(() => image!.toByteData(format: ui.ImageByteFormat.png));
  final dir = Directory('test/_shots')..createSync(recursive: true);
  File('${dir.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late GiftRepository gifts;
  late EventRepository events;
  final key = GlobalKey();

  setUpAll(() async {
    final root = Platform.environment['FLUTTER_ROOT'] ??
        'C:/Users/Asus/AppData/Local/Flutter_sdk/flutter';
    final fonts = '$root/bin/cache/artifacts/material_fonts';
    await _loadFont('Roboto', [
      '$fonts/Roboto-Regular.ttf',
      '$fonts/Roboto-Bold.ttf',
      '$fonts/Roboto-Medium.ttf',
    ]);
    await _loadFont('MaterialIcons', ['$fonts/MaterialIcons-Regular.otf']);

    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final dir = Directory.systemTemp.createTempSync('giftflow_ui');
    await databaseFactory.setDatabasesPath(dir.path);
    SharedPreferences.setMockInitialValues({});

    AscLocale.configure(
      supportedLocales: const [Locale('vi', 'VN'), Locale('en', 'US')],
      languagePrefKey: 'language',
      followSystemPrefKey: 'follow_system',
    );
    await AscLocale.setAppLocale(const Locale('vi', 'VN'));
    await AscLocale.loadTranslations();

    final outbox = Get.put(OutboxRepository());
    events = Get.put(EventRepository(outbox));
    gifts = Get.put(GiftRepository(outbox));
    final plan = Get.put(PlanRepository(outbox));
    final settings = await Get.put(SettingsController()).init();
    final invRepo = InvitationRepository(outbox);
    final sync = Get.put(SyncService(ApiClient(), outbox, events, gifts, plan, invRepo));
    Get.put(NotificationService());
    final eventC = Get.put(EventController(events, gifts, settings, sync));
    Get.put(GiftController(gifts, eventC, sync));
    Get.put(GiftListController(gifts, Get.find<GiftController>(), eventC, sync, followActive: true));
    Get.put(PlanController(plan, eventC, sync));
    Get.put(ShellController());
    Get.put(InvitationController(invRepo, sync));

    // ---- dữ liệu mẫu giống bản vẽ
    final now = DateTime.now();
    String iso(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final wedding = GiftEvent(
      id: 'e1', name: 'Đám Cưới', type: 'wedding',
      eventDate: iso(now.subtract(const Duration(days: 1))),
    );
    final bday = GiftEvent(
      id: 'e2', name: 'Sinh Nhật Bảo An', type: 'birthday',
      eventDate: iso(now.add(const Duration(days: 30))),
    );
    final baby = GiftEvent(
      id: 'e3', name: 'Thôi Nôi Minh Khang', type: 'baby_month',
      eventDate: iso(now.subtract(const Duration(days: 90))),
    );
    for (final e in [wedding, bday, baby]) {
      await events.save(e);
    }
    final rows = <(String, String, String, int, GiftStatus, int)>[
      ('Chị Thi', 'Bạn cô dâu', 'e1', 250000, GiftStatus.confirmed, 0),
      ('Anh Nam', 'Bạn chú rể', 'e1', 500000, GiftStatus.confirmed, 0),
      ('Anh Quang', 'Bạn cơ quan', 'e1', 12000000, GiftStatus.confirmed, 0),
      ('Anh Hùng', 'Họ hàng', 'e1', 0, GiftStatus.pendingReview, 0),
      ('Chị Phương', 'Bạn cô dâu', 'e1', 5000000, GiftStatus.confirmed, 1),
      ('Chị Phương', 'Đồng nghiệp', 'e1', 4950000, GiftStatus.confirmed, 1),
      ('Cô Lan', 'Đồng nghiệp', 'e1', 1000000, GiftStatus.confirmed, 2),
      ('Bác Hùng', 'Bạn bố', 'e1', 5000000, GiftStatus.confirmed, 3),
      ('Em Mai', 'Gia đình', 'e2', 500000, GiftStatus.confirmed, 1),
    ];
    var i = 0;
    for (final r in rows) {
      await gifts.save(
        GiftRecord(
          id: 'g${i++}', eventId: r.$3, guestName: r.$1, relationship: r.$2,
          amountVnd: r.$4, status: r.$5,
          source: i.isEven ? GiftSource.voice : GiftSource.manual,
          createdAt: now.subtract(Duration(days: r.$6, minutes: i * 7)),
        ),
        enqueue: false,
      );
    }
    await events.save(wedding.copyWith(budgetVnd: 300000000));
    final pc = Get.find<PlanController>();
    await eventC.load();
    await pc.open('e1');
    for (final r in <(String, String, int, int, String?)>[
      ('venue', 'Nhà hàng Hoa Sen', 100000000, 30000000, 'Hoa Sen'),
      ('catering', 'Tiệc cưới 30 bàn', 120000000, 0, null),
      ('catering', 'Rượu & nước uống', 20000000, 0, null),
      ('attire', 'Váy cưới', 25000000, 25000000, 'Áo cưới Anna'),
      ('photo', 'Chụp ảnh cưới', 15000000, 5000000, 'Studio A'),
      ('decor', 'Hoa & sân khấu', 22000000, 0, null),
    ]) {
      await pc.saveItem(pc.newItem(category: r.$1, name: r.$2, planned: r.$3, paid: r.$4, vendor: r.$5));
    }
    for (final g in <(String, String, int, String, String)>[
      ('Anh Long', 'Bạn thân', 2, 'mine', 'confirmed'),
      ('Chị Mai', 'Đồng nghiệp', 1, 'mine', 'invited'),
      ('Bác Hùng', 'Bạn bố', 4, 'parents', 'planned'),
      ('Cô Lan', 'Họ hàng', 3, 'parents', 'declined'),
    ]) {
      await pc.saveGuest(pc.newGuest(name: g.$1, relationship: g.$2, partySize: g.$3, side: g.$4, status: g.$5));
    }
    await eventC.load();
    await Get.find<GiftController>().reload();
    await Get.find<GiftListController>().reload();
    final ic = Get.find<InvitationController>();
    for (final s in <(String, int, String?, int, String, int)>[
      ('Minh Anh', 3, '10:30', 500000, InviteState.upcoming, 0),
      ('Thu Hà', 12, null, 1000000, InviteState.upcoming, 0),
      ('Văn Long', 40, '18:00', 700000, InviteState.upcoming, 0),
      ('Bảo Ngọc', -20, '11:00', 500000, InviteState.attended, 600000),
      ('Đức Anh', -45, null, 300000, InviteState.skipped, 0),
    ]) {
      final d = now.add(Duration(days: s.$2));
      final inv = ic.newInvitation(personName: s.$1, eventDate: iso(d), eventTime: s.$3, plannedVnd: s.$4, relationship: 'Bạn bè', location: 'Nhà hàng Hoa Sen, Q1');
      await ic.save(inv.copyWith(status: s.$5, givenVnd: s.$6));
    }
  });

  tearDown(() => AppColors.dark = false);

  Future<void> pumpShot(
    WidgetTester t,
    Widget child,
    String name, {
    Future<void> Function()? after,
    int settleMs = 500,
  }) async {
    t.view.physicalSize = const Size(390 * 3, 844 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: GetMaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light.copyWith(
            textTheme: AppTheme.light.textTheme.apply(fontFamily: 'Roboto'),
          ),
          locale: const Locale('vi', 'VN'),
          home: Scaffold(
            backgroundColor: AppColors.background,
            body: child,
          ),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));
    // cho các truy vấn SQLite thật (ngoài FakeAsync) chạy xong rồi dựng lại
    await t.runAsync(() => Future<void>.delayed(Duration(milliseconds: settleMs)));
    await t.pump(const Duration(milliseconds: 600));
    if (after != null) {
      await after();
      await t.pump(const Duration(milliseconds: 600));
    }
    await _shot(t, key, name);
    expect(t.takeException(), isNull, reason: 'tràn bố cục / lỗi ở $name');
    // xả các timer chờ khóa của sqflite (tạo trong FakeAsync)
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 12));
  }

  testWidgets('Màn ghi âm: trạng thái "đang bật micro" dựng không lỗi', (t) async {
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(const MethodChannel('flutter.baseflow.com/permissions/methods'), (call) async {
      if (call.method == 'requestPermissions') return <int, int>{7: 1};
      return 1;
    });
    // khởi tạo nhận dạng giọng nói "treo" -> giữ trạng thái starting
    final hang = Completer<Object?>();
    m.setMockMethodCallHandler(const MethodChannel('plugin.csdcorp.com/speech_to_text'), (call) => hang.future);
    final ec = Get.find<EventController>();
    ec.active.value = ec.events.first;
    final rc = Get.put(RecordingController(
      ApiClient(), gifts, ec, Get.find<GiftController>(), Get.find<SettingsController>(),
    ));
    await pumpShot(t, const RecordingScreen(), 'recording_starting', after: () async {
      expect(rc.state.value, RecState.starting);
    });
    Get.delete<RecordingController>();
  });

  test('Truy vấn danh sách/khách/xu hướng/lọc trả đúng dữ liệu', () async {
    final all = await gifts.search(const GiftFilter());
    expect(all.length, 9);
    // lọc theo loại sự kiện + khoảng tiền
    final wedding = await gifts.search(
      const GiftFilter(eventType: 'wedding', minAmount: 1000000, maxAmount: 6000000),
    );
    expect(wedding.map((r) => r.gift.guestName).toSet(), {'Chị Phương', 'Cô Lan', 'Bác Hùng'});
    expect((await gifts.search(const GiftFilter(eventType: 'birthday'))).length, 1);
    // tìm không dấu
    expect((await gifts.search(const GiftFilter(query: 'phuong'))).length, 2);
    // sắp xếp theo tiền giảm dần
    final sorted = await gifts.search(const GiftFilter(sort: GiftSort.amountDesc));
    expect(sorted.first.gift.guestName, 'Anh Quang');
    // gộp khách (Chị Phương 2 phong bì)
    final guests = await gifts.guests('e1');
    final phuong = guests.firstWhere((g) => g.name == 'Chị Phương');
    expect(phuong.count, 2);
    expect(phuong.totalVnd, 9950000);
    expect(guests.first.name, 'Anh Quang'); // nhiều tiền nhất
    // chờ xác nhận không cộng vào tổng khách
    expect(guests.firstWhere((g) => g.name == 'Anh Hùng').totalVnd, 0);
    // xu hướng cộng dồn = tổng đã xác nhận
    final trend = await gifts.trend('e1');
    expect(trend.last.cumulativeVnd, 28700000);
    expect(trend.length, greaterThanOrEqualTo(2));
  });

  testWidgets('Trang chủ', (t) async {
    await t.runAsync(() async {
      await Get.find<EventController>().setActive('e1');
      await Get.find<GiftController>().reload();
    });
    await pumpShot(
      t,
      const HomeTab(),
      'home',
      after: () async {
        // Trang chủ: hiển thị sự kiện đang diễn ra; "Trung bình/khách" không còn ký hiệu Ø.
        expect(find.text('Đám Cưới'), findsWidgets);
        expect(find.textContaining('Ø'), findsNothing);
      },
    );
  });

  testWidgets('Sự kiện', (t) async {
    await pumpShot(t, const EventsTab(), 'events');
  });

  testWidgets('Danh sách tiền mừng', (t) async {
    await pumpShot(
      t,
      const GiftsTab(),
      'gifts',
      after: () async {
        // F-01 AC2 / F-05: tự hiển thị sự kiện đang diễn ra; chỉ liệt kê phong bì của sự kiện đó.
        final ev = Get.find<EventController>().active.value!;
        expect(ev.id, 'e1');
        expect(find.text('Đám Cưới'), findsWidgets);
        expect(find.text('Em Mai'), findsNothing, reason: 'phong bì của sự kiện khác');
        // F-05 AC8: chưa chọn -> không có thanh thao tác.
        expect(find.textContaining('Đã chọn'), findsNothing);
        expect(find.text('Xác nhận'), findsNothing);
      },
    );
  });

  testWidgets('Danh sách: chọn dòng -> thanh Đã chọn / Chỉnh sửa / Xóa (không có Xác nhận)', (t) async {
    final c = Get.find<GiftListController>();
    await pumpShot(
      t,
      const GiftsTab(),
      'gifts_selected',
      after: () async {
        c.toggle(c.items.first.gift.id);
        await t.pump(const Duration(milliseconds: 400));
        expect(find.textContaining('Đã chọn: 1'), findsOneWidget);
        expect(find.text('Chỉnh sửa'), findsOneWidget);
        expect(find.text('Xóa'), findsOneWidget);
        expect(find.text('Xác nhận'), findsNothing);
      },
    );
    c.clearSelection();
  });

  testWidgets('Danh sách: chưa có sự kiện -> trạng thái trống, không có nút +', (t) async {
    final eventC = Get.find<EventController>();
    final saved = eventC.active.value;
    await t.runAsync(() async {
      eventC.active.value = null;
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await pumpShot(
      t,
      const GiftsTab(),
      'gifts_empty',
      after: () async {
        expect(find.byType(AddFab), findsNothing);
        expect(find.text('home_no_event'.tr), findsWidgets);
      },
    );
    await t.runAsync(() async {
      eventC.active.value = saved;
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
  });

  testWidgets('Bộ lọc', (t) async {
    await pumpShot(
      t,
      const GiftsTab(),
      'filter',
      after: () async {
        showGiftFilterSheet(Get.find<GiftListController>());
        await t.pump(const Duration(milliseconds: 700));
      },
    );
  });

  testWidgets('Chọn ngôn ngữ', (t) async {
    await t.runAsync(PrefStore.init);
    Get.put(LanguageController(fromSettings: true));
    await pumpShot(t, const LanguageScreen(), 'language');
    expect(Get.find<LanguageController>().languages.length, 16);
    Get.delete<LanguageController>();
  });

  testWidgets('Premium (IAP demo)', (t) async {
    await t.runAsync(PrefStore.init);
    await pumpShot(
      t,
      const PremiumScreen(),
      'premium',
      after: () async {
        // F-15 / BR-47: tiêu đề Pro, 2 gói Basic (trước) và Pro, giá 39.000đ/69.000đ, không còn trọn đời.
        expect(find.text('Gift Voice Pro'), findsOneWidget);
        expect(find.text('Gói Basic'), findsOneWidget);
        expect(find.text('Gói Pro'), findsOneWidget);
        expect(find.text('39.000đ'), findsOneWidget);
        expect(find.text('69.000đ'), findsOneWidget);
        expect(find.text('Trọn đời'), findsNothing);
        expect(
          t.getTopLeft(find.text('Gói Basic')).dx,
          lessThan(t.getTopLeft(find.text('Gói Pro')).dx),
        );
        // Quyền lợi gói đang chọn (mặc định Pro): 500 phong bì, quét 30/ngày, voice không giới hạn, không ads.
        expect(find.text('Tối đa 500 phong bì'), findsOneWidget);
        expect(find.text('Quét phong bì AI (30 lần mỗi ngày)'), findsOneWidget);
        expect(find.text('Ghi tiền mừng bằng giọng AI không giới hạn'), findsOneWidget);
        expect(find.text('Không hiển thị quảng cáo'), findsOneWidget);
        // Basic: 150 phong bì, quét 10/ngày, 30 lượt voice/ngày, có ads.
        await t.tap(find.text('Gói Basic'));
        await t.pump(const Duration(milliseconds: 200));
        expect(find.text('Gift Voice Basic'), findsOneWidget); // tiêu đề đổi theo gói đang chọn
        expect(find.text('Tối đa 150 phong bì'), findsOneWidget);
        expect(find.text('Quét phong bì AI (10 lần mỗi ngày)'), findsOneWidget);
        expect(find.text('30 lượt ghi tiền mừng bằng giọng AI mỗi ngày'), findsOneWidget);
        // Thẻ quyền lợi vẽ sẵn mọi gói (chỉ gói chọn là hit-testable) nên lọc theo hitTestable.
        expect(find.text('Có hiển thị quảng cáo').hitTestable(), findsOneWidget);
        expect(find.text('Tiếp tục'), findsOneWidget);
        expect(find.byIcon(Icons.close_rounded), findsOneWidget);
        // Free: 30 phong bì, quét 5/ngày, 15 lượt voice/ngày, có ads (dùng thử 20 ngày).
        await t.tap(find.text('Gói Free'));
        await t.pump(const Duration(milliseconds: 200));
        expect(find.text('Gift Voice Free'), findsOneWidget);
        expect(find.text('Tối đa 30 phong bì'), findsOneWidget);
        expect(find.text('Quét phong bì AI (5 lần mỗi ngày)'), findsOneWidget);
        expect(find.text('15 lượt ghi tiền mừng bằng giọng AI mỗi ngày'), findsOneWidget);
        expect(find.text('Dùng thử 20 ngày'), findsWidgets);
        // Video lỗi/không có nền tảng trong test -> vẫn hiện ảnh tĩnh, không ném lỗi.
        expect(find.byType(Image), findsWidgets);
      },
    );
  });

  testWidgets('Dialog đánh giá app', (t) async {
    await t.runAsync(PrefStore.init);
    await pumpShot(
      t,
      const HomeTab(),
      'rate',
      after: () async {
        showRateAppDialog();
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
        await t.pump(const Duration(milliseconds: 100)); // dựng route
        await t.pump(const Duration(milliseconds: 1500)); // sao nhảy 1 -> 5
        // F-14 AC3: không còn dòng nhận xét theo số sao; sao chạy đủ 5 vàng.
        expect(find.text('Tuyệt vời!'), findsNothing);
        expect(find.byIcon(Icons.star_rounded), findsNWidgets(5));
      },
    );
  });

  testWidgets('Bottom sheet đánh giá app (sau tour Trang chủ)', (t) async {
    await t.runAsync(PrefStore.init);
    await pumpShot(
      t,
      const HomeTab(),
      'rate_sheet',
      after: () async {
        showRateAppSheet();
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
        await t.pump(const Duration(milliseconds: 100)); // dựng route
        await t.pump(const Duration(milliseconds: 1500)); // sao nhảy 1 -> 5
        expect(find.text('Tuyệt vời!'), findsNothing);
        expect(find.byIcon(Icons.star_rounded), findsNWidgets(5));
        expect(find.text('Đánh giá'), findsWidgets);
        // BR-44: đã hiện thì đánh dấu để không hiện lại.
        expect(FeedbackService.shouldShowRateSheet(), isFalse);
      },
    );
  });

  test('AppLocalize.resolve chọn đúng ngôn ngữ', () {
    expect(AppLocalize.resolve(const Locale('zh', 'TW')), const Locale('zh', 'TW'));
    expect(AppLocalize.resolve(const Locale('zh', 'HK')).languageCode, 'zh');
    expect(AppLocalize.resolve(const Locale('xx')), const Locale('en', 'US'));
    expect(AppLocalize.translatedLocales.length, 16);
  });

  test('Kế hoạch: tổng hợp ngân sách + khách từ SQLite', () async {
    final pc = Get.find<PlanController>();
    await pc.open('e1');
    final s = pc.summary.value;
    expect(s.budgetVnd, 300000000);
    expect(s.plannedVnd, 302000000);
    expect(s.paidVnd, 60000000);
    expect(s.overBudget, isTrue);
    expect(s.budgetLeftVnd, -2000000);
    expect(s.byCategory.first.category, 'catering');
    expect(s.guestCount, 4);
    expect(s.headcount, 10);
    expect(s.headcountExpected, 7); // bỏ khách từ chối
    expect(s.byStatus['confirmed'], 1);
    // lọc khách theo nhóm
    pc.guestSide.value = 'parents';
    await pc.reload();
    expect(pc.guests.length, 2);
    pc.guestSide.value = null;
    pc.guestStatus.value = 'declined';
    await pc.reload();
    expect(pc.guests.single.name, 'Cô Lan');
    pc.guestStatus.value = null;
    // dán danh sách: bỏ tên trùng, đọc quan hệ + số người
    await pc.reload();
    final n = await pc.addGuestsFromText(
      'Em Nam - Bạn - 2\nanh long\n- Chị Hoa, đồng nghiệp\n\n',
      side: 'mine',
    );
    expect(n, 2); // "anh long" trùng Anh Long
    final all = (await Get.find<PlanRepository>().guests('e1')).map((g) => g.name).toSet();
    expect(all, containsAll(['Em Nam', 'Chị Hoa']));
    // xoá mềm + hoàn tác
    final nam = (await Get.find<PlanRepository>().guests('e1')).firstWhere((g) => g.name == 'Em Nam');
    expect(nam.partySize, 2);
    await pc.deleteGuest(nam.id);
    expect((await Get.find<PlanRepository>().guests('e1')).any((g) => g.id == nam.id), isFalse);
    await pc.undoDeleteGuest(nam.id);
    expect((await Get.find<PlanRepository>().guests('e1')).any((g) => g.id == nam.id), isTrue);
    // mẫu kế hoạch không nhân đôi
    final added = await pc.applyWeddingTemplate();
    expect(added, greaterThan(0));
    expect(await pc.applyWeddingTemplate(), 0);
    // kế hoạch KHÔNG ảnh hưởng thống kê tiền mừng
    expect((await Get.find<GiftRepository>().stats('e1')).totalVnd, 28700000);
    await pc.reload();
  });

  for (final which in ['item', 'guest', 'bulk']) {
    testWidgets('Sheet kế hoạch: $which', (t) async {
      Get.testMode = true;
      final pc = Get.find<PlanController>();
      await pumpShot(
        t,
        Builder(
          builder: (ctx) {
            Get.routing.args = {'id': 'e1'};
            return const PlanScreen();
          },
        ),
        'plan_sheet_$which',
        settleMs: 1500,
        after: () async {
          if (which == 'item') showPlanItemSheet(pc);
          if (which == 'guest') showPlanGuestSheet(pc);
          if (which == 'bulk') showPlanBulkGuestSheet(pc);
          await t.pump(const Duration(milliseconds: 700));
        },
      );
    });
  }

  testWidgets('Lịch đi mừng', (t) async {
    await pumpShot(t, const InvitationsScreen(), 'invitations');
  });

  testWidgets('Sheet lời mời', (t) async {
    await pumpShot(t, Align(alignment: Alignment.bottomCenter, child: Material(color: AppColors.surface, child: InvitationSheet(Get.find<InvitationController>(), item: Get.find<InvitationController>().all.first))), 'invitation_sheet');
  });

  testWidgets('Widget & thông báo', (t) async {
    await pumpShot(t, const WidgetsScreen(), 'widgets');
  });

  for (final e in <(String, Widget Function())>[
    ('home', () => const HomeTab()),
    ('events', () => const EventsTab()),
    ('gifts', () => const GiftsTab()),
    ('settings', () => const SettingsTab()),
    ('invitations', () => const InvitationsScreen()),
    ('widgets', () => const WidgetsScreen()),
  ]) {
    testWidgets('Dark: ${e.$1}', (t) async {
      AppColors.dark = true;
      await pumpShot(t, e.$2(), 'dark_${e.$1}');
    });
  }

  testWidgets('Cài đặt', (t) async {
    await pumpShot(t, const SettingsTab(), 'settings');
  });

  for (final tab in [0, 1]) {
    testWidgets('Kế hoạch cưới tab $tab', (t) async {
      Get.testMode = true;
      await pumpShot(
        t,
        Builder(
          builder: (ctx) {
            Get.routing.args = {'id': 'e1', 'tab': tab};
            return const PlanScreen();
          },
        ),
        'plan_$tab',
        settleMs: 2000,
      );
    });
  }

  testWidgets('Biểu đồ xu hướng + donut', (t) async {
    await pumpShot(
      t,
      Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            TrendChart(
              points: [
                TrendPoint(DateTime(2026, 11, 1), 2000000, 2000000),
                TrendPoint(DateTime(2026, 11, 2), 8000000, 10000000),
                TrendPoint(DateTime(2026, 11, 3), 3000000, 13000000),
                TrendPoint(DateTime(2026, 11, 4), 8000000, 21000000),
                TrendPoint(DateTime(2026, 11, 5), 6000000, 27000000),
              ],
            ),
            const SizedBox(height: 20),
            const DonutChart(values: [2, 1, 1], centerTop: '4', centerBottom: 'Khách'),
          ],
        ),
      ),
      'charts',
    );
  });

  for (final tab in [0, 1, 2, 3]) {
    testWidgets('Chi tiết sự kiện tab $tab', (t) async {
      Get.testMode = true;
      await pumpShot(
        t,
        Builder(
          builder: (ctx) {
            Get.routing.args = {'id': 'e1', 'tab': tab};
            return const EventDetailScreen();
          },
        ),
        'event_detail_$tab',
        settleMs: 2500,
      );
    });
  }
}
