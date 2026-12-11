import 'dart:async';

import 'package:dsp_base/dsp_base.dart';
import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;
import 'package:get/get.dart';

typedef AnalyticsEventSink = void Function(String name, Map<String, Object>? parameters);
typedef AnalyticsPropSink = void Function(String name, String value);

/// Cổng analytics duy nhất của GiftFlow (cùng thiết kế với Muvik / smart_drink): mọi event đi qua đây,
/// màn hình và controller không bao giờ gọi Firebase trực tiếp.
///
/// * **Kiểm tên event.** Firebase âm thầm bỏ tên sai; ở dev thì assert, ở release thì bỏ event (không crash user).
/// * **Tham số chỉ là chuỗi.** GA4 custom dimension chỉ nhận text, nên số được gom thành dải (bucket) trước.
/// * **Sink thay được** để test host kiểm tên event mà không cần platform channel.
/// * **An toàn khi chưa có Firebase.** Chưa khởi tạo xong / thiếu cấu hình thì bỏ event, không lỗi.
/// * **Không dữ liệu cá nhân.** Không gửi tên khách, số tiền, email, địa điểm, ghi chú.
///
/// Danh sách event ở `docs/analytics_spec.md`. GA4 không đổi tên được event: đổi tên = tạo chuỗi mới.
class Analytics {
  Analytics._();

  static final RegExp _validEventName = RegExp(r'^[A-Za-z][A-Za-z0-9_]{0,39}$');
  static const List<String> _reservedEventPrefixes = ['firebase_', 'google_', 'ga_'];

  static AnalyticsEventSink _eventSink = _sendToFirebase;
  static AnalyticsPropSink _propSink = _sendPropToFirebase;

  static bool get _ready => DspFirebaseService.isCoreReady && Get.isRegistered<DspAnalytics>();

  static void _log(String name, [Map<String, Object>? params]) {
    assert(isValidEventName(name), 'Invalid Firebase Analytics event name: $name');
    assert(_hasOnlyStringParams(params), 'Analytics event $name has a non-String parameter; bucket it first');
    if (!isValidEventName(name) || !_hasOnlyStringParams(params)) return;
    try {
      _eventSink(name, params);
    } catch (e) {
      debugPrint('Analytics($name) failed: $e');
    }
  }

  static void _sendToFirebase(String name, Map<String, Object>? params) {
    if (!_ready) return;
    unawaited(
      DspAnalytics.to.log(DspAnalyticsEvent(name, params)).catchError((Object e) {
        debugPrint('Analytics.log($name) failed: $e');
      }),
    );
  }

  static void _sendPropToFirebase(String name, String value) {
    if (!_ready) return;
    unawaited(
      DspAnalytics.to.setUserProperty(name, value).catchError((Object e) {
        debugPrint('Analytics.setUserProperty($name) failed: $e');
      }),
    );
  }

  /// Gửi event có trong spec khi chưa có helper riêng. Ưu tiên helper có tên bên dưới để danh sách dễ grep.
  static void track(String name, [Map<String, Object>? parameters]) => _log(name, parameters);

  static void setProperty(String name, String value) => _propSink(name, value);

  @visibleForTesting
  static bool isValidEventName(String name) =>
      _validEventName.hasMatch(name) && !_reservedEventPrefixes.any(name.startsWith);

  static bool _hasOnlyStringParams(Map<String, Object>? params) =>
      params == null || params.values.every((value) => value is String);

  @visibleForTesting
  static void setEventSinkForTest(AnalyticsEventSink eventSink, {AnalyticsPropSink? propSink}) {
    _eventSink = eventSink;
    _propSink = propSink ?? (_, _) {};
  }

  @visibleForTesting
  static void resetEventSinkForTest() {
    _eventSink = _sendToFirebase;
    _propSink = _sendPropToFirebase;
  }

  // ============================== Dải (bucket) ==============================

  static String countBucket(int count) {
    if (count <= 0) return '0';
    if (count <= 10) return '1-10';
    if (count <= 50) return '11-50';
    if (count <= 200) return '51-200';
    if (count <= 1000) return '201-1000';
    return '1000+';
  }

  static String _flag(bool value) => value ? '1' : '0';

  // ============================== User property ==============================

  static void userLanguage(String language) => setProperty('language', language);
  static void userTheme(String theme) => setProperty('theme', theme);

  /// [plan] là `free`, `basic` hoặc `pro`.
  static void userPlan(String plan) => setProperty('plan', plan);
  static void userSignedIn(bool signedIn) => setProperty('signed_in', _flag(signedIn));
  static void userEventCount(int n) => setProperty('events_bucket', countBucket(n));

  // ============================== Vòng đời / màn hình ==============================

  /// Một `screen_view` cho mỗi route có tên (xem `RouteAnalytics`).
  static void screenView(String route) => _log('screen_view', {'screen_name': route});

  static void splashView() => _log('splash_view');

  /// [destination] là `shell`, `onboarding`, `language`, `login`...
  static void splashEnd(String destination) => _log('splash_end', {'destination': destination});

  // ============================== Ngôn ngữ / onboarding / đăng nhập ==============================

  static void languageSelect(String language, {required bool fromSettings}) =>
      _log('language_select', {'language': language, 'source': fromSettings ? 'settings' : 'first_run'});

  static void onboardingView(int step) => _log('onboarding_view', {'step': '$step'});
  static void onboardingNext(int step) => _log('onboarding_next_tap', {'step': '$step'});
  static void onboardingComplete() => _log('onboarding_complete');

  /// [source] là `onboarding` hoặc `settings`.
  static void loginView(String source) => _log('login_view', {'source': source});
  static void loginTap(String source) => _log('login_tap', {'source': source});

  /// [result] là `success`, `cancelled`, `failed`, `network`, `not_configured`.
  static void loginResult(String result, {required String source}) =>
      _log('login_result', {'result': result, 'source': source});
  static void loginSkip() => _log('login_skip');
  static void logout() => _log('logout');

  // ============================== Điều hướng ==============================

  /// [tab] là `home`, `events`, `list`, `me`.
  static void navTap(String tab) => _log('nav_${tab}_tap');
  static void tabView(String tab) => _log('main_tab_view', {'tab': tab});
  static void micFabTap() => _log('mic_fab_tap');

  /// Nút / hàng bấm không có event riêng. [screen] và [target] là slug ổn định (vd `home`, `quick_scan`).
  static void buttonTap(String screen, String target) => _log('button_tap', {'screen': screen, 'target': target});

  // ============================== Sự kiện (đám cưới...) ==============================

  static void eventCreate(String type) => _log('event_create', {'type': type});
  static void eventEdit() => _log('event_edit');
  static void eventDelete() => _log('event_delete');
  static void eventClose({required bool closed}) => _log('event_close', {'closed': _flag(closed)});
  static void eventSwitch() => _log('event_switch');
  static void eventBudgetSet() => _log('event_budget_set');
  static void eventExpectedSet() => _log('event_expected_set');

  /// [tab] là slug tab trong chi tiết sự kiện (`overview`, `gifts`, `plan`, `stats`...).
  static void eventDetailTab(String tab) => _log('event_detail_tab', {'tab': tab});

  // ============================== Tiền mừng (quà) ==============================

  /// [method] là `voice`, `manual`, `quick`, `scan`.
  static void giftAdd(String method) => _log('gift_add', {'method': method});
  static void giftEdit() => _log('gift_edit');
  static void giftDelete({required bool bulk}) => _log('gift_delete', {'bulk': _flag(bulk)});
  static void giftUndoDelete() => _log('gift_undo_delete');
  static void giftConfirm({required bool bulk}) => _log('gift_confirm', {'bulk': _flag(bulk)});
  static void giftSearch() => _log('gift_search');
  static void giftFilterApply() => _log('gift_filter_apply');
  static void giftFilterReset() => _log('gift_filter_reset');
  static void giftSort(String sort) => _log('gift_sort_select', {'sort': sort});
  static void giftSelectMode(int n) => _log('gift_select_mode', {'count_bucket': countBucket(n)});
  static void giftView(String source) => _log('gift_view', {'source': source});

  // ============================== Ghi âm / quét phong bì ==============================

  static void recordStart() => _log('record_start');

  /// [result] là `saved`, `empty`, `aborted`, `permission_denied`, `error`.
  static void recordResult(String result, int items) =>
      _log('record_result', {'result': result, 'items_bucket': countBucket(items)});
  static void recordRetry() => _log('record_retry');
  static void recordOpenSettings() => _log('record_open_settings');

  /// [source] là `camera` hoặc `gallery`.
  static void scanStart(String source) => _log('scan_start', {'source': source});

  /// [result] là `success`, `no_text`, `ai_failed`, `quota`, `cancelled`, `permission_denied`, `error`.
  static void scanResult(String result) => _log('scan_result', {'result': result});
  static void scanConfirm() => _log('scan_confirm');

  // ============================== Kế hoạch ==============================

  static void planView(String tab) => _log('plan_tab_view', {'tab': tab});
  static void planItemSave({required bool isNew}) => _log('plan_item_save', {'is_new': _flag(isNew)});
  static void planItemDelete() => _log('plan_item_delete');
  static void planBudgetSet() => _log('plan_budget_set');
  static void planTemplateApply() => _log('plan_template_apply');
  static void planGuestSave({required bool isNew}) => _log('plan_guest_save', {'is_new': _flag(isNew)});
  static void planGuestDelete() => _log('plan_guest_delete');
  static void planGuestsBulkAdd(int n) => _log('plan_guests_bulk_add', {'count_bucket': countBucket(n)});
  static void planGuestStatus(String status) => _log('plan_guest_status', {'status': status});
  static void planMenuTap(String action) => _log('plan_menu_tap', {'action': action});

  // ============================== Lịch đi mừng ==============================

  static void inviteSave({required bool isNew}) => _log('invite_save', {'is_new': _flag(isNew)});
  static void inviteDelete() => _log('invite_delete');

  /// [status] là `attended`, `skipped`, `reopen`.
  static void inviteStatus(String status) => _log('invite_status', {'status': status});
  static void inviteFilter(String filter) => _log('invite_filter', {'filter': filter});

  // ============================== Thống kê / xuất file ==============================

  static void statisticsTab(String tab) => _log('statistics_tab', {'tab': tab});

  /// [format] là `xlsx`, `csv`, `pdf`...
  static void exportBuild(String format) => _log('export_build', {'format': format});
  static void exportShare() => _log('export_share');

  // ============================== Premium / thanh toán ==============================

  /// [source] là slug nơi mở màn Premium (`settings_banner`, `quota_gift`, `onboarding`...).
  static void premiumView(String source) => _log('premium_view', {'source': source});
  static void premiumClose() => _log('premium_close');
  static void premiumPlanSelect(String plan) => _log('premium_plan_select', {'plan': plan});
  static void purchaseStart(String plan) => _log('purchase_start', {'plan': plan});

  /// [result] là `success`, `cancelled`, `pending`, `failed`, `unavailable`.
  static void purchaseResult(String plan, String result) =>
      _log('purchase_result', {'plan': plan, 'result': result});
  static void restoreTap() => _log('purchase_restore_tap');
  static void manageSubscriptionTap() => _log('manage_subscription_tap');

  /// Chạm trần gói: [kind] là `envelope`, `ai_photo`, `ai_voice`.
  static void quotaReached(String kind) => _log('quota_reached', {'kind': kind});

  // ============================== Cài đặt ==============================

  static void settingsThemeSelect(String theme) => _log('settings_theme_select', {'theme': theme});

  /// [setting] là slug ổn định như `status_notification`, `auto_save`, `remind_event`.
  static void settingsToggle(String setting, bool enabled) =>
      _log('settings_toggle', {'setting': setting, 'enabled': _flag(enabled)});
  static void settingsSelect(String setting, String value) =>
      _log('settings_select', {'setting': setting, 'value': value});
  static void settingsRowTap(String row) => _log('settings_row_tap', {'row': row});
  static void backupSyncTap() => _log('backup_sync_tap');
  static void backupRestoreTap() => _log('backup_restore_tap');
  static void widgetPin(String kind) => _log('widget_pin', {'kind': kind});
  static void legalOpen(String doc) => _log('legal_open', {'doc': doc});

  static void rateSubmit(int stars, {required bool storeOpened}) =>
      _log('settings_rate_submit', {'stars': '$stars', 'store_opened': _flag(storeOpened)});
  static void rateDismiss() => _log('rate_dismiss');
  static void feedbackSubmit({required bool opened}) => _log('feedback_submit', {'mail_app_opened': _flag(opened)});

  // ============================== Hướng dẫn (tour) ==============================

  static void tourStepView(int tab, int step) => _log('tour_step_view', {'tab': '$tab', 'step': '$step'});

  /// [action] là `next`, `previous`, `done`, `close`.
  static void tourAction(int tab, int step, String action) =>
      _log('tour_action', {'tab': '$tab', 'step': '$step', 'action': action});
}
