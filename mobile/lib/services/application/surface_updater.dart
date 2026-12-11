import 'dart:async';
import 'dart:io';

import 'package:asc_common/asc_common.dart';
import 'package:get/get.dart';
import 'package:home_widget/home_widget.dart';

import '../../controller/event_controller.dart';
import '../../controller/gift_controller.dart';
import '../../controller/invitation_controller.dart';
import '../../controller/settings_controller.dart';
import '../../models/data_models/gift_event.dart';
import '../../models/data_models/invitation.dart';
import '../../models/data_models/plan_models.dart';
import '../../repository/gift_repository.dart';
import '../../repository/plan_repository.dart';
import '../../utils/date_fmt.dart';
import '../../utils/money.dart';
import 'notification_service.dart';

/// Một dòng "công việc hôm nay" (widget + thông báo).
class TodayTask {
  const TodayTask(this.title, this.done);
  final String title;
  final bool done;
}

/// Loại widget trên màn hình chính.
enum WidgetKind { countdown, tasks, stats }

/// Kích thước widget trên màn hình chính.
enum WidgetSize { small, medium }

/// Dữ liệu tóm tắt dùng chung cho thông báo cố định + widget màn hình chính.
class SurfaceSnapshot {
  SurfaceSnapshot({
    required this.eventName,
    required this.totalVnd,
    required this.envelopes,
    required this.guests,
    required this.pending,
    required this.todayVnd,
    required this.top,
    this.next,
    this.nextDaysLeft,
    this.eventDaysLeft,
    this.eventDate = '',
    this.tasks = const [],
    this.expenseVnd = 0,
    this.currency = 'VND',
  });

  final String eventName; // rỗng = chưa có sự kiện
  final int totalVnd;
  final int envelopes;
  final int guests;
  final int pending;
  final int todayVnd;
  final List<GuestStat> top;
  final Invitation? next;
  final int? nextDaysLeft;

  /// Số ngày tới sự kiện đang chọn (0 = hôm nay, null = đã qua / chưa có).
  final int? eventDaysLeft;
  final String eventDate;

  /// Công việc hôm nay: khoản chi đến hạn/quá hạn + lời mời đi mừng hôm nay.
  final List<TodayTask> tasks;

  /// Đã chi thật cho kế hoạch (tổng các khoản đã thanh toán).
  final int expenseVnd;

  /// Tiền tệ của sự kiện đang chọn (F-17): mọi số tiền của snapshot (trừ lời mời, có tiền riêng).
  final String currency;

  bool get hasEvent => eventName.isNotEmpty;
  int get balanceVnd => totalVnd - expenseVnd;
  int get openTasks => tasks.where((t) => !t.done).length;

  String get nextWhen {
    final n = next;
    if (n == null) return '';
    final d = DateTime.tryParse(n.eventDate);
    final date = d == null
        ? n.eventDate
        : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
    final t = n.eventTime == null ? '' : ' · ${n.eventTime}';
    final left = nextDaysLeft;
    final lbl = left == null
        ? ''
        : (left == 0
            ? ' · ${'inv_today'.tr}'
            : ' · ${'inv_days_left'.trParams({'args1': '$left'})}');
    return '$date$t$lbl';
  }

  /// Thông báo cố định: nội dung thu gọn (1 dòng).
  String get collapsedText {
    if (!hasEvent) return 'notif_no_event'.tr;
    return '${Money.format(totalVnd, currency: currency)} · $envelopes ${'kpi_envelopes'.tr.toLowerCase()} · $guests ${'kpi_guests'.tr.toLowerCase()}';
  }

  /// Thông báo cố định: nội dung mở rộng (nhiều dòng).
  String get expandedText {
    if (!hasEvent) return 'notif_no_event_long'.tr;
    final l = <String>[
      '${'home_total'.tr}: ${Money.format(totalVnd, currency: currency)}',
      '${'kpi_envelopes'.tr}: $envelopes · ${'kpi_guests'.tr}: $guests',
      if (todayVnd > 0)
        '${'notif_today'.tr}: +${Money.format(todayVnd, currency: currency)}',
      if (pending > 0) '${'notif_pending'.tr}: $pending',
      if (eventDaysLeft != null)
        '${'notif_countdown'.tr}: ${eventDaysLeft == 0 ? 'inv_today'.tr : 'inv_days_left'.trParams({
                'args1': '$eventDaysLeft'
              })}',
      if (openTasks > 0)
        '${'wg_tasks_title'.tr}: ${'wg_tasks_count'.trParams({
              'args1': '$openTasks'
            })}',
      if (top.isNotEmpty)
        '${'top_givers'.tr}: ${top.take(3).map((g) => '${g.name} ${Money.format(g.totalVnd, currency: currency)}').join(' · ')}',
      if (next != null)
        '${'notif_next'.tr}: ${next!.personName} · $nextWhen${next!.plannedVnd > 0 ? ' · ${Money.format(next!.plannedVnd, currency: next!.currency)}' : ''}',
    ];
    return l.join('\n');
  }

  /// Tính công việc hôm nay (thuần, test được): khoản chi hạn hôm nay hoặc quá hạn chưa trả đủ
  /// + lời mời đi mừng diễn ra hôm nay.
  static List<TodayTask> computeTasks(
    List<PlanItem> items,
    List<Invitation> invites,
    DateTime now, {
    String Function(String name)? inviteLabel,
  }) {
    final today = DateFmt.iso(now);
    final out = <TodayTask>[];
    final due = items.where((i) {
      if (i.deletedAt != null || i.dueDate == null) return false;
      final d = i.dueDate!;
      return d == today ||
          (d.compareTo(today) < 0 && i.status != PayStatus.paid);
    }).toList()
      ..sort((a, b) {
        final c = a.dueDate!.compareTo(b.dueDate!);
        return c != 0 ? c : a.name.compareTo(b.name);
      });
    for (final i in due) {
      out.add(TodayTask(i.name, i.status == PayStatus.paid));
    }
    for (final v in invites) {
      if (v.eventDate == today && v.status != InviteState.skipped) {
        out.add(
          TodayTask(
            inviteLabel == null ? v.personName : inviteLabel(v.personName),
            v.status == InviteState.attended,
          ),
        );
      }
    }
    // Việc chưa xong lên trước.
    final open = out.where((t) => !t.done).toList();
    final done = out.where((t) => t.done).toList();
    return [...open, ...done];
  }
}

/// Cập nhật thông báo cố định và widget mỗi khi dữ liệu đổi (gộp trong 1 giây).
class SurfaceUpdater extends GetxService {
  SurfaceUpdater(
      this._events, this._gifts, this._invites, this._settings, this._giftRepo);

  final EventController _events;
  final GiftController _gifts;
  final InvitationController _invites;
  final SettingsController _settings;
  final GiftRepository _giftRepo;
  static final AscLogger _log = AscLogger();

  Timer? _debounce;
  bool _started = false;

  void start() {
    if (_started) return;
    _started = true;
    ever(_gifts.stats, (_) => schedule());
    ever(_gifts.todayVnd, (_) => schedule());
    ever(_events.active, (_) => schedule());
    ever(_events.events, (_) => schedule());
    ever(_invites.stats, (_) => schedule());
    ever(_settings.statusNotification, (_) => schedule());
    // Đổi cài đặt thông báo -> đặt lại nhắc.
    everAll([
      _settings.notifEnabled,
      _settings.remindEvent,
      _settings.remindTask,
      _settings.remindEnvelope,
      _settings.periodicReport,
      _settings.vibrate,
      _settings.notifSound,
      _settings.quiet,
    ], (_) => schedule());
    schedule();
  }

  void schedule() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 1), refresh);
  }

  Future<List<PlanItem>> _planItems(String eventId) async {
    try {
      return await Get.find<PlanRepository>().items(eventId);
    } catch (_) {
      return const [];
    }
  }

  Future<SurfaceSnapshot> snapshot() async {
    final GiftEvent? ev = _events.active.value;
    final st = _gifts.stats.value;
    var top = const <GuestStat>[];
    var items = const <PlanItem>[];
    if (ev != null) {
      try {
        top = (await _giftRepo.stats(ev.id)).topGuests;
      } catch (_) {}
      items = await _planItems(ev.id);
    }
    final now = DateTime.now();
    final n = _invites.stats.value.next;
    int? daysLeft;
    var dateLabel = '';
    if (ev != null) {
      final d = DateTime.tryParse(ev.eventDate);
      if (d != null) {
        final diff = DateTime(d.year, d.month, d.day)
            .difference(DateTime(now.year, now.month, now.day))
            .inDays;
        daysLeft = diff >= 0 ? diff : null;
        dateLabel = DateFmt.display(ev.eventDate);
      }
    }
    return SurfaceSnapshot(
      eventName: ev?.name ?? '',
      totalVnd: st.totalVnd,
      envelopes: st.envelopes,
      guests: st.guests,
      pending: st.pendingCount,
      todayVnd: _gifts.todayVnd.value,
      top: top,
      next: n,
      nextDaysLeft: n?.daysUntil(now),
      eventDaysLeft: daysLeft,
      eventDate: dateLabel,
      tasks: SurfaceSnapshot.computeTasks(
        items,
        _invites.all.toList(),
        now,
        inviteLabel: (name) => 'wg_task_invite'.trParams({'args1': name}),
      ),
      expenseVnd: items
          .where((i) => i.deletedAt == null)
          .fold<int>(0, (a, i) => a + i.paidVnd),
      currency: ev?.currency ?? _settings.defaultCurrency,
    );
  }

  Future<void> refresh() async {
    if (!Platform.isAndroid) return;
    final s = await snapshot();
    await _updateNotification(s);
    await _updateWidgets(s);
    await _updateReminders(s);
  }

  Future<void> _updateReminders(SurfaceSnapshot s) async {
    final ev = _events.active.value;
    final items = ev == null ? const <PlanItem>[] : await _planItems(ev.id);
    await NotificationService.to.scheduleAll(
      ReminderInput(
        invitations: _invites.all.toList(),
        events: _events.events.toList(),
        planItems: items,
        pendingCount: s.pending,
      ),
      _settings.notifPrefs,
    );
  }

  Future<void> _updateNotification(SurfaceSnapshot s) async {
    final ns = NotificationService.to;
    if (!_settings.statusNotification.value) {
      await ns.cancelStatus();
      return;
    }
    await ns.showStatus(
      StatusSnapshot(
        title: s.hasEvent ? 'Gift Voice · ${s.eventName}' : 'Gift Voice',
        collapsed: s.collapsedText,
        expanded: s.expandedText,
      ),
    );
  }

  static const _pkg = 'com.asc.gift_flow.widget.';

  /// Tên lớp provider Android cho (loại, kích thước).
  static String providerName(WidgetKind k, WidgetSize s) {
    final kind = switch (k) {
      WidgetKind.countdown => 'Countdown',
      WidgetKind.tasks => 'Tasks',
      WidgetKind.stats => 'Stats',
    };
    return '$_pkg$kind${s == WidgetSize.small ? 'Small' : 'Medium'}Provider';
  }

  Future<void> _updateWidgets(SurfaceSnapshot s) async {
    try {
      Future<void> put(String k, String v) =>
          HomeWidget.saveWidgetData<String>(k, v);

      // --- Đếm ngược sự kiện
      final days = s.eventDaysLeft;
      await put('w_cd_title', s.hasEvent ? s.eventName : 'wg_no_event'.tr);
      await put(
          'w_cd_days',
          !s.hasEvent
              ? '—'
              : (days == null ? '✓' : (days == 0 ? '🎉' : '$days')));
      await put(
        'w_cd_unit',
        !s.hasEvent
            ? ''
            : (days == null
                ? 'wg_event_passed'.tr
                : (days == 0 ? 'inv_today'.tr : 'wg_days_left'.tr)),
      );
      await put('w_cd_date', s.eventDate);

      // --- Công việc hôm nay
      await put('w_tk_title', 'wg_tasks_title'.tr);
      await put('w_tk_count', '${s.openTasks}');
      await put('w_tk_unit', 'wg_tasks_unit'.tr);
      await put(
        'w_tk_sub',
        s.tasks.isEmpty
            ? 'wg_tasks_none'.tr
            : 'wg_tasks_count'.trParams({'args1': '${s.openTasks}'}),
      );
      for (var i = 0; i < 3; i++) {
        await put('w_tk${i + 1}', i < s.tasks.length ? s.tasks[i].title : '');
        await put('w_tk${i + 1}_done',
            i < s.tasks.length && s.tasks[i].done ? '1' : '0');
      }

      // --- Thống kê tiền mừng
      await put('w_st_title', 'wg_stats_title'.tr);
      await put('w_st_in_label', 'wg_in'.tr);
      await put('w_st_out_label', 'wg_out'.tr);
      await put('w_st_bal_label', 'wg_balance'.tr);
      await put('w_st_in', Money.format(s.totalVnd, currency: s.currency));
      await put('w_st_out', Money.format(s.expenseVnd, currency: s.currency));
      await put('w_st_bal', Money.format(s.balanceVnd, currency: s.currency));
      await put(
          'w_st_bal_short', Money.compact(s.balanceVnd, currency: s.currency));

      for (final k in WidgetKind.values) {
        for (final z in WidgetSize.values) {
          await HomeWidget.updateWidget(
              qualifiedAndroidName: providerName(k, z));
        }
      }
    } catch (e, st) {
      _log.error('update widgets failed', e, st);
    }
  }

  /// Thêm widget ra màn hình chính (Android 8+ và launcher hỗ trợ). false = phải thêm thủ công.
  Future<bool> pinWidget(WidgetKind kind, WidgetSize size) async {
    try {
      final ok = await HomeWidget.isRequestPinWidgetSupported() ?? false;
      if (!ok) return false;
      await HomeWidget.requestPinWidget(
          qualifiedAndroidName: providerName(kind, size));
      await refresh();
      return true;
    } catch (e, st) {
      _log.error('pin widget failed', e, st);
      return false;
    }
  }

  /// "dd/MM" cho giao diện (dùng chung nơi khác).
  static String shortDate(String iso) {
    final d = DateTime.tryParse(iso);
    return d == null
        ? DateFmt.display(iso)
        : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
  }
}
