import 'dart:async';
import 'dart:io';

import 'package:asc_common/asc_common.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../models/data_models/gift_event.dart';
import '../../models/data_models/invitation.dart';
import '../../models/data_models/notif_prefs.dart';
import '../../models/data_models/plan_models.dart';
import '../../utils/date_fmt.dart';
import '../../utils/money.dart';

/// Nội dung thông báo trạng thái (thu gọn + mở rộng).
class StatusSnapshot {
  StatusSnapshot({
    required this.title,
    required this.collapsed,
    required this.expanded,
  });

  /// Dòng tiêu đề (tên sự kiện).
  final String title;

  /// Nội dung khi thu gọn (1 dòng): tổng tiền, số phong bì...
  final String collapsed;

  /// Nội dung khi mở rộng (nhiều dòng).
  final String expanded;
}

enum ReminderKind { invitation, event, task, envelope, report }

/// Một lần nhắc đã tính xong (thuần dữ liệu, test được).
class ReminderPlan {
  ReminderPlan(
    this.id,
    this.at,
    this.title,
    this.body, {
    this.kind = ReminderKind.invitation,
    this.payload = 'invitations',
    this.weekly = false,
  });
  final int id;
  final DateTime at;
  final String title;
  final String body;
  final ReminderKind kind;

  /// Màn hình mở khi chạm vào thông báo.
  final String payload;

  /// Lặp lại hằng tuần vào đúng thứ + giờ của [at] (báo cáo định kỳ).
  final bool weekly;
}

/// Dữ liệu đầu vào cho bộ lập lịch nhắc.
class ReminderInput {
  ReminderInput({
    this.invitations = const [],
    this.events = const [],
    this.planItems = const [],
    this.pendingCount = 0,
  });
  final List<Invitation> invitations;
  final List<GiftEvent> events;
  final List<PlanItem> planItems;

  /// Số phong bì AI ghi nhưng chưa được xác nhận.
  final int pendingCount;
}

/// Thông báo native Android:
///  - Trạng thái cố định (ongoing): thu gọn hiện tổng tiền; mở rộng hiện chi tiết + nút
///    Ghi âm / Nhập nhanh / Lịch đi mừng.
///  - Nhắc: lịch sự kiện / lịch đi mừng, công việc kế hoạch, kiểm tra phong bì, báo cáo
///    định kỳ. Tôn trọng công tắc, âm báo, rung và khoảng thời gian im lặng.
///  - "Có tiền mừng mới": thu gọn một dòng, mở rộng chi tiết.
class NotificationService extends GetxService {
  static NotificationService get to => Get.find<NotificationService>();
  static final AscLogger _log = AscLogger();

  static const int statusId = 1001;
  static const int giftAddedId = 1002;
  static const int _reminderBase = 100000;
  static const int _eventBase = 20000000;
  static const int _taskBase = 40000000;
  static const int _envelopeId = 60000001;
  static const int _reportId = 60000002;

  static const String _statusChannel = 'giftflow_status';
  static const MethodChannel _soundChannel = MethodChannel('giftflow/sound');

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _ready = false;
  bool get ready => _ready;

  /// Hành động chờ xử lý khi app được mở từ thông báo (khởi động nguội).
  String? _pendingRoute;

  /// Router do UI cung cấp (tránh service phụ thuộc màn hình).
  void Function(String route)? onRoute;

  Future<NotificationService> init() async {
    if (!Platform.isAndroid) return this;
    try {
      tzdata.initializeTimeZones();
      // Thị trường Việt Nam: UTC+7 cố định (không có giờ mùa hè).
      tz.setLocalLocation(tz.getLocation('Asia/Ho_Chi_Minh'));
      await _plugin.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_gift'),
        ),
        onDidReceiveNotificationResponse: _onResponse,
      );
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        final r = launch!.notificationResponse;
        _pendingRoute =
            (r?.actionId?.isNotEmpty ?? false) ? r!.actionId : r?.payload;
      }
      _ready = true;
    } catch (e, st) {
      _log.error('notification init failed', e, st);
    }
    return this;
  }

  void _onResponse(NotificationResponse r) {
    final route =
        (r.actionId?.isNotEmpty ?? false) ? r.actionId! : (r.payload ?? '');
    if (route.isEmpty || route == 'dismiss') return;
    final h = onRoute;
    if (h == null) {
      _pendingRoute = route;
    } else {
      h(route);
    }
  }

  /// Gọi khi UI chính đã sẵn sàng: xử lý hành động từ thông báo đã mở app.
  void flushPendingRoute() {
    final r = _pendingRoute;
    if (r == null) return;
    _pendingRoute = null;
    onRoute?.call(r);
  }

  /// Quyền thông báo đang được cấp ở hệ thống? (không hiện hộp thoại). Không phải Android / chưa sẵn sàng -> true.
  Future<bool> hasPermission() async {
    if (!_ready) return true;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return await android?.areNotificationsEnabled() ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Android 13+ cần xin quyền thông báo. Trả về true nếu được phép.
  Future<bool> requestPermission() async {
    if (!_ready) return false;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final granted = await android?.requestNotificationsPermission();
      return granted ?? true;
    } catch (_) {
      return false;
    }
  }

  // ------------------------------------------------------------ âm thanh

  /// Phát thử một âm (màn "Chọn nhạc chuông"). [id] = NotifSound.id.
  Future<void> previewSound(String id) async {
    if (!Platform.isAndroid) return;
    try {
      await _soundChannel.invokeMethod<void>('play', {'id': id});
    } catch (e) {
      _log.error('preview sound failed', e);
    }
  }

  Future<void> stopPreview() async {
    if (!Platform.isAndroid) return;
    try {
      await _soundChannel.invokeMethod<void>('stop');
    } catch (_) {}
  }

  /// Kênh nhắc theo (âm, rung). Kênh Android bất biến nên mỗi tổ hợp một kênh.
  AndroidNotificationDetails _reminderDetails(NotifPrefs p, String body,
      {List<String>? lines, String? title}) {
    final none = p.sound == NotifSound.none;
    final custom = p.sound != NotifSound.system && !none;
    return AndroidNotificationDetails(
      'giftflow_rem_${p.sound}_${p.vibrate ? 1 : 0}',
      'reminder_channel_name'.tr,
      channelDescription: 'reminder_channel_desc'.tr,
      importance: Importance.high,
      priority: Priority.high,
      playSound: !none,
      sound:
          custom ? RawResourceAndroidNotificationSound('snd_${p.sound}') : null,
      enableVibration: p.vibrate,
      icon: 'ic_stat_gift',
      color: const Color(0xFF7837E8),
      styleInformation: lines == null
          ? BigTextStyleInformation(body)
          : InboxStyleInformation(
              lines,
              contentTitle: title,
              summaryText: 'Gift Voice',
            ),
    );
  }

  // ------------------------------------------------------ trạng thái cố định

  Future<void> showStatus(StatusSnapshot s) async {
    if (!_ready) return;
    try {
      await _plugin.show(
        statusId,
        s.title,
        s.collapsed,
        NotificationDetails(
          android: AndroidNotificationDetails(
            _statusChannel,
            'status_channel_name'.tr,
            channelDescription: 'status_channel_desc'.tr,
            importance: Importance.low,
            priority: Priority.low,
            ongoing: true,
            autoCancel: false,
            onlyAlertOnce: true,
            showWhen: false,
            silent: true,
            channelShowBadge: false,
            visibility: NotificationVisibility
                .private, // ẩn tổng tiền/tên khách ở màn hình khoá
            category: AndroidNotificationCategory.status,
            icon: 'ic_stat_gift',
            color: const Color(0xFF7837E8),
            styleInformation: BigTextStyleInformation(
              s.expanded,
              contentTitle: s.title,
              summaryText: 'Gift Voice',
            ),
            actions: <AndroidNotificationAction>[
              AndroidNotificationAction(
                'voice',
                'notif_act_voice'.tr,
                showsUserInterface: true,
                cancelNotification: false,
              ),
              AndroidNotificationAction(
                'quick',
                'notif_act_quick'.tr,
                showsUserInterface: true,
                cancelNotification: false,
              ),
              AndroidNotificationAction(
                'invitations',
                'notif_act_invitations'.tr,
                showsUserInterface: true,
                cancelNotification: false,
              ),
            ],
          ),
        ),
        // Chạm vào thân thông báo: mở app (màn Trang chủ).
        payload: 'home',
      );
    } catch (e, st) {
      _log.error('show status failed', e, st);
    }
  }

  Future<void> cancelStatus() async {
    if (!_ready) return;
    try {
      await _plugin.cancel(statusId);
    } catch (_) {}
  }

  // ----------------------------------------------------- tiền mừng mới

  /// "Có tiền mừng mới": thu gọn 1 dòng, mở rộng hiện tổng tiền / số khách / sự kiện.
  /// Bỏ qua khi tắt thông báo hoặc đang trong khoảng im lặng.
  Future<void> showGiftAdded({
    required NotifPrefs prefs,
    required String eventName,
    required int count,
    required int totalVnd,
    required int guests,
    String? currency,
    DateTime? now,
  }) async {
    if (!_ready || !prefs.enabled || count <= 0) return;
    if (prefs.quiet.contains(now ?? DateTime.now())) return;
    try {
      final body = 'notif_gift_added_body'
          .trParams({'args1': '$count', 'args2': eventName});
      final lines = <String>[
        '${'notif_gift_total'.tr}: ${Money.format(totalVnd, currency: currency)}',
        '${'kpi_guests'.tr}: $guests',
        '${'notif_gift_event'.tr}: $eventName',
      ];
      await _plugin.show(
        giftAddedId,
        'notif_gift_added'.tr,
        body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            'giftflow_gift_${prefs.sound}_${prefs.vibrate ? 1 : 0}',
            'gift_channel_name'.tr,
            channelDescription: 'gift_channel_desc'.tr,
            importance: Importance.high,
            priority: Priority.high,
            playSound: prefs.sound != NotifSound.none,
            sound: prefs.sound != NotifSound.system &&
                    prefs.sound != NotifSound.none
                ? RawResourceAndroidNotificationSound('snd_${prefs.sound}')
                : null,
            enableVibration: prefs.vibrate,
            icon: 'ic_stat_gift',
            color: const Color(0xFF7837E8),
            styleInformation: InboxStyleInformation(
              lines,
              contentTitle: 'notif_gift_added'.tr,
              summaryText: 'Gift Voice',
            ),
            actions: <AndroidNotificationAction>[
              AndroidNotificationAction(
                'gifts',
                'notif_act_details'.tr,
                showsUserInterface: true,
                cancelNotification: true,
              ),
              AndroidNotificationAction(
                'dismiss',
                'notif_act_ok'.tr,
                cancelNotification: true,
              ),
            ],
          ),
        ),
        payload: 'gifts',
      );
    } catch (e, st) {
      _log.error('show gift added failed', e, st);
    }
  }

  // ------------------------------------------------------------- nhắc lịch

  /// Đặt lại toàn bộ nhắc theo dữ liệu và cài đặt hiện tại.
  Future<void> scheduleAll(ReminderInput input, NotifPrefs prefs,
      {DateTime? now}) async {
    if (!_ready) return;
    try {
      for (final p in await _plugin.pendingNotificationRequests()) {
        if (p.id >= _reminderBase) await _plugin.cancel(p.id);
      }
      final plans = planAll(input, prefs, now ?? DateTime.now());
      for (final r in plans) {
        await _plugin.zonedSchedule(
          r.id,
          r.title,
          r.body,
          tz.TZDateTime.from(r.at, tz.local),
          NotificationDetails(android: _reminderDetails(prefs, r.body)),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents:
              r.weekly ? DateTimeComponents.dayOfWeekAndTime : null,
          payload: r.payload,
        );
      }
    } catch (e, st) {
      _log.error('schedule reminders failed', e, st);
    }
  }

  /// Chỉ nhắc lịch đi mừng (giữ cho test cũ và nơi chỉ có danh sách lời mời).
  static List<ReminderPlan> planReminders(List<Invitation> all, DateTime now) =>
      planAll(ReminderInput(invitations: all), const NotifPrefs(), now);

  /// Tính mọi lần nhắc (thuần, test được). Mọi mốc giờ đều được lùi ra khỏi khoảng im lặng.
  static List<ReminderPlan> planAll(
      ReminderInput input, NotifPrefs prefs, DateTime now) {
    if (!prefs.enabled) return const [];
    final out = <ReminderPlan>[];

    if (prefs.remindEvent) {
      out.addAll(_invitationPlans(input.invitations, now));
      out.addAll(_eventPlans(input.events, now));
    }
    if (prefs.remindTask) out.addAll(_taskPlans(input.planItems, now));
    if (prefs.remindEnvelope && input.pendingCount > 0) {
      var at = DateTime(now.year, now.month, now.day, 20);
      if (!at.isAfter(now)) at = DateTime(now.year, now.month, now.day + 1, 20);
      out.add(
        ReminderPlan(
          _envelopeId,
          at,
          'notif_envelope_title'.tr,
          'notif_envelope_body'.trParams({'args1': '${input.pendingCount}'}),
          kind: ReminderKind.envelope,
          payload: 'gifts',
        ),
      );
    }
    if (prefs.periodicReport) {
      // Thứ Hai tiếp theo, 09:00 (lặp hằng tuần).
      var d = DateTime(now.year, now.month, now.day, 9);
      while (d.weekday != DateTime.monday || !d.isAfter(now)) {
        d = DateTime(d.year, d.month, d.day + 1, 9);
      }
      out.add(
        ReminderPlan(
          _reportId,
          d,
          'notif_report_title'.tr,
          'notif_report_body'.tr,
          kind: ReminderKind.report,
          payload: 'stats',
          weekly: true,
        ),
      );
    }

    // Lùi ra khỏi khoảng im lặng, bỏ mốc đã qua.
    final res = <ReminderPlan>[];
    for (final r in out) {
      final at = prefs.quiet.adjust(r.at);
      if (!at.isAfter(now)) continue;
      res.add(
        ReminderPlan(
          r.id,
          at,
          r.title,
          r.body,
          kind: r.kind,
          payload: r.payload,
          weekly: r.weekly,
        ),
      );
    }
    return res;
  }

  /// Lịch đi mừng: 20:00 tối hôm trước + (3 giờ trước giờ diễn ra | 08:00 nếu không có giờ).
  static List<ReminderPlan> _invitationPlans(
      List<Invitation> all, DateTime now) {
    final out = <ReminderPlan>[];
    for (final i in all) {
      if (!i.isUpcoming) continue;
      final when = i.when;
      if (when == null) continue;
      final base = _reminderBase + (i.id.hashCode & 0x7fffff) * 2;
      final where = (i.location ?? '').trim();
      final amount = i.plannedVnd > 0
          ? ' · ${'notif_planned'.tr} ${Money.format(i.plannedVnd, currency: i.currency)}'
          : '';
      final timeStr = i.eventTime == null ? '' : ' ${i.eventTime}';
      final detail =
          '${i.personName} · ${DateFmt.display(i.eventDate)}$timeStr${where.isEmpty ? '' : ' · $where'}$amount';

      final eve = DateTime(when.year, when.month, when.day - 1, 20);
      if (eve.isAfter(now)) {
        out.add(ReminderPlan(base, eve, 'notif_remind_tomorrow'.tr, detail,
            kind: ReminderKind.invitation));
      }
      final day = i.eventTime == null
          ? DateTime(when.year, when.month, when.day, 8)
          : when.subtract(const Duration(hours: 3));
      if (day.isAfter(now)) {
        out.add(
          ReminderPlan(
            base + 1,
            day,
            i.eventTime == null
                ? 'notif_remind_today'.tr
                : 'notif_remind_soon'.tr,
            detail,
            kind: ReminderKind.invitation,
          ),
        );
      }
    }
    return out;
  }

  /// Sự kiện của chính mình (cưới, ăn hỏi, sinh nhật...): 20:00 tối hôm trước + 08:00 ngày diễn ra.
  static List<ReminderPlan> _eventPlans(List<GiftEvent> events, DateTime now) {
    final out = <ReminderPlan>[];
    for (final e in events) {
      if (e.isClosed || e.deletedAt != null) continue;
      final d = DateTime.tryParse(e.eventDate);
      if (d == null) continue;
      final base = _eventBase + (e.id.hashCode & 0x7fffff) * 2;
      final detail = e.location == null || e.location!.trim().isEmpty
          ? e.name
          : '${e.name} · ${e.location!.trim()}';
      final eve = DateTime(d.year, d.month, d.day - 1, 20);
      if (eve.isAfter(now)) {
        out.add(ReminderPlan(base, eve, 'notif_event_tomorrow'.tr, detail,
            kind: ReminderKind.event, payload: 'home'));
      }
      final day = DateTime(d.year, d.month, d.day, 8);
      if (day.isAfter(now)) {
        out.add(ReminderPlan(base + 1, day, 'notif_event_today'.tr, detail,
            kind: ReminderKind.event, payload: 'home'));
      }
    }
    return out;
  }

  /// Công việc kế hoạch (khoản chi có hạn, chưa thanh toán đủ): 20:00 hôm trước + 08:00 ngày đến hạn.
  static List<ReminderPlan> _taskPlans(List<PlanItem> items, DateTime now) {
    final out = <ReminderPlan>[];
    for (final it in items) {
      if (it.deletedAt != null || it.status == PayStatus.paid) continue;
      final d = it.dueDate == null ? null : DateTime.tryParse(it.dueDate!);
      if (d == null) continue;
      final base = _taskBase + (it.id.hashCode & 0x7fffff) * 2;
      final due = DateFmt.display(it.dueDate!);
      final detail = '${it.name} · $due';
      final eve = DateTime(d.year, d.month, d.day - 1, 20);
      if (eve.isAfter(now)) {
        out.add(ReminderPlan(base, eve, 'notif_task_tomorrow'.tr, detail,
            kind: ReminderKind.task, payload: 'plan'));
      }
      final day = DateTime(d.year, d.month, d.day, 8);
      if (day.isAfter(now)) {
        out.add(ReminderPlan(base + 1, day, 'notif_task_today'.tr, detail,
            kind: ReminderKind.task, payload: 'plan'));
      }
    }
    return out;
  }
}
