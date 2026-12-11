import '../configs/currency_config.dart';
import 'dart:ui';

import 'package:asc_common/asc_common.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../configs/pref_const.dart';
import '../models/data_models/notif_prefs.dart';
import '../utils/analytics.dart';

/// Cài đặt người dùng (permanent): ngôn ngữ, tuỳ chọn ghi âm, onboarding.
class SettingsController extends GetxController {
  late SharedPreferences _p;

  final RxString displayName = ''.obs;
  final RxString accountEmail = ''.obs;
  final RxBool autoSilenceCut = true.obs;
  final RxInt silenceMs = 5000.obs;

  /// Tự lưu khi AI đọc rõ ràng (tên + số tiền, không nghi trùng).
  final RxBool autoSave = true.obs;

  /// Thông báo cố định (thu gọn/mở rộng) hiện khi dùng app.
  final RxBool statusNotification = true.obs;
  // ---- Cài đặt thông báo ----
  final RxBool notifEnabled = true.obs;
  final RxBool remindEvent = true.obs;
  final RxBool remindTask = true.obs;
  final RxBool remindEnvelope = true.obs;
  final RxBool periodicReport = false.obs;
  final RxBool vibrate = true.obs;
  final RxString notifSound = NotifSound.system.obs;
  final Rx<QuietHours> quiet = const QuietHours().obs;

  NotifPrefs get notifPrefs => NotifPrefs(
    enabled: notifEnabled.value,
    remindEvent: remindEvent.value,
    remindTask: remindTask.value,
    remindEnvelope: remindEnvelope.value,
    periodicReport: periodicReport.value,
    vibrate: vibrate.value,
    sound: notifSound.value,
    quiet: quiet.value,
  );

  /// system | light | dark
  final RxString themeMode = 'system'.obs;
  final Rx<Locale> locale = const Locale('vi', 'VN').obs;

  /// Tiền tệ mặc định người dùng đã chọn; rỗng = theo ngôn ngữ app (F-17).
  final RxString defaultCurrencyPref = ''.obs;

  /// Tiền tệ dùng cho sự kiện / lời mời mới: lựa chọn của người dùng, không có thì theo ngôn ngữ.
  String get defaultCurrency => defaultCurrencyPref.value.isNotEmpty
      ? CurrencyConfig.normalize(defaultCurrencyPref.value)
      : CurrencyConfig.forLocale(locale.value);

  Future<SettingsController> init() async {
    _p = await SharedPreferences.getInstance();
    displayName.value = _p.getString(PrefConst.displayName) ?? '';
    accountEmail.value = _p.getString(PrefConst.accountEmail) ?? '';
    autoSilenceCut.value = _p.getBool(PrefConst.autoSilenceCut) ?? true;
    silenceMs.value = _p.getInt(PrefConst.silenceMs) ?? 5000;
    autoSave.value = _p.getBool(PrefConst.autoSave) ?? true;
    statusNotification.value = _p.getBool(PrefConst.statusNotification) ?? true;
    themeMode.value = _p.getString(PrefConst.themeMode) ?? 'system';
    notifEnabled.value = _p.getBool(PrefConst.notifEnabled) ?? true;
    remindEvent.value = _p.getBool(PrefConst.remindEvent) ?? true;
    remindTask.value = _p.getBool(PrefConst.remindTask) ?? true;
    remindEnvelope.value = _p.getBool(PrefConst.remindEnvelope) ?? true;
    periodicReport.value = _p.getBool(PrefConst.periodicReport) ?? false;
    vibrate.value = _p.getBool(PrefConst.notifVibrate) ?? true;
    notifSound.value = _p.getString(PrefConst.notifSound) ?? NotifSound.system;
    quiet.value = QuietHours(
      enabled: _p.getBool(PrefConst.quietOn) ?? false,
      startMin: _p.getInt(PrefConst.quietStart) ?? 22 * 60,
      endMin: _p.getInt(PrefConst.quietEnd) ?? 7 * 60,
      days: (_p.getStringList(PrefConst.quietDays) ?? const ['1', '2', '3', '4', '5', '6', '7'])
          .map(int.parse)
          .toSet(),
    );
    locale.value = AscLocale.getAppLocale();
    defaultCurrencyPref.value = _p.getString(PrefConst.defaultCurrency) ?? '';
    // User property lúc khởi động (không chặn luồng).
    Analytics.userLanguage(locale.value.toLanguageTag());
    Analytics.userTheme(themeMode.value);
    Analytics.userSignedIn(isSignedIn);
    return this;
  }

  bool get onboardingSeen => _p.getBool(PrefConst.onboardingSeen) ?? false;

  Future<void> markOnboardingSeen() =>
      _p.setBool(PrefConst.onboardingSeen, true);

  String? get activeEventId => _p.getString(PrefConst.activeEventId);

  Future<void> setActiveEventId(String? id) async {
    if (id == null) {
      await _p.remove(PrefConst.activeEventId);
    } else {
      await _p.setString(PrefConst.activeEventId, id);
    }
  }

  /// true = người dùng tự chọn sự kiện hiện hành (BR-43); false = tự chọn theo `pickDefaultEvent`.
  bool get activeEventPinned => _p.getBool(PrefConst.activeEventPinned) ?? false;

  Future<void> setActiveEventPinned(bool v) async {
    if (v) {
      await _p.setBool(PrefConst.activeEventPinned, true);
    } else {
      await _p.remove(PrefConst.activeEventPinned);
    }
  }

  bool get isSignedIn => accountEmail.value.isNotEmpty;

  /// Lưu/xoá thông tin tài khoản Google (null = đăng xuất).
  Future<void> setAccount({String? email, String? name}) async {
    if (email == null) {
      accountEmail.value = '';
      await _p.remove(PrefConst.accountEmail);
      Analytics.userSignedIn(false);
      return;
    }
    accountEmail.value = email;
    await _p.setString(PrefConst.accountEmail, email);
    Analytics.userSignedIn(true);
    if (displayName.value.isEmpty && (name ?? '').isNotEmpty) {
      await setDisplayName(name!);
    }
  }

  Future<void> setDisplayName(String v) async {
    displayName.value = v.trim();
    await _p.setString(PrefConst.displayName, displayName.value);
  }

  Future<void> setAutoSilenceCut(bool v) async {
    autoSilenceCut.value = v;
    await _p.setBool(PrefConst.autoSilenceCut, v);
    Analytics.settingsToggle('auto_silence_cut', v);
  }

  /// Số phong bì dự kiến của một sự kiện (thanh tiến độ). Lưu cục bộ trên máy.
  int expectedFor(String eventId) => _p.getInt('expected_$eventId') ?? 0;

  Future<void> setExpected(String eventId, int n) async {
    if (n <= 0) {
      await _p.remove('expected_$eventId');
    } else {
      await _p.setInt('expected_$eventId', n);
      Analytics.eventExpectedSet();
    }
  }

  Future<void> setThemeMode(String m) async {
    themeMode.value = m;
    await _p.setString(PrefConst.themeMode, m);
    Analytics.settingsThemeSelect(m);
    Analytics.userTheme(m);
  }

  Future<void> setStatusNotification(bool v) async {
    statusNotification.value = v;
    await _p.setBool(PrefConst.statusNotification, v);
    Analytics.settingsToggle('status_notification', v);
  }

  Future<void> setNotifFlag(String key, bool v) async {
    switch (key) {
      case PrefConst.notifEnabled:
        notifEnabled.value = v;
      case PrefConst.remindEvent:
        remindEvent.value = v;
      case PrefConst.remindTask:
        remindTask.value = v;
      case PrefConst.remindEnvelope:
        remindEnvelope.value = v;
      case PrefConst.periodicReport:
        periodicReport.value = v;
      case PrefConst.notifVibrate:
        vibrate.value = v;
    }
    await _p.setBool(key, v);
    final slug = switch (key) {
      PrefConst.notifEnabled => 'notif_enabled',
      PrefConst.remindEvent => 'remind_event',
      PrefConst.remindTask => 'remind_task',
      PrefConst.remindEnvelope => 'remind_envelope',
      PrefConst.periodicReport => 'periodic_report',
      PrefConst.notifVibrate => 'notif_vibrate',
      _ => null,
    };
    if (slug != null) Analytics.settingsToggle(slug, v);
  }

  Future<void> setNotifSound(String id) async {
    notifSound.value = id;
    await _p.setString(PrefConst.notifSound, id);
    Analytics.settingsSelect('notif_sound', id);
  }

  Future<void> setQuiet(QuietHours q) async {
    final wasEnabled = quiet.value.enabled;
    quiet.value = q;
    await _p.setBool(PrefConst.quietOn, q.enabled);
    await _p.setInt(PrefConst.quietStart, q.startMin);
    await _p.setInt(PrefConst.quietEnd, q.endMin);
    await _p.setStringList(
      PrefConst.quietDays,
      (q.days.toList()..sort()).map((e) => '$e').toList(),
    );
    if (wasEnabled != q.enabled) {
      Analytics.settingsToggle('quiet_hours', q.enabled);
    } else if (q.enabled) {
      Analytics.settingsSelect('quiet_hours', 'edit');
    }
  }

  bool get notifPermissionAsked => _p.getBool(PrefConst.notifAsked) ?? false;
  Future<void> markNotifPermissionAsked() => _p.setBool(PrefConst.notifAsked, true);

  Future<void> setAutoSave(bool v) async {
    autoSave.value = v;
    await _p.setBool(PrefConst.autoSave, v);
    Analytics.settingsToggle('auto_save', v);
  }

  Future<void> setSilenceMs(int v) async {
    silenceMs.value = v;
    await _p.setInt(PrefConst.silenceMs, v);
    Analytics.settingsSelect('silence_ms', '$v');
  }

  /// Đặt tiền tệ mặc định; null = quay về theo ngôn ngữ app.
  Future<void> setDefaultCurrency(String? code) async {
    if (code == null) {
      defaultCurrencyPref.value = '';
      await _p.remove(PrefConst.defaultCurrency);
    } else {
      defaultCurrencyPref.value = CurrencyConfig.normalize(code);
      await _p.setString(PrefConst.defaultCurrency, defaultCurrencyPref.value);
    }
    Analytics.settingsSelect('currency', code ?? 'auto');
  }

  Future<void> setLanguage(Locale l) async {
    await _p.setBool(PrefConst.followSystemLanguage, false);
    await AscLocale.setAppLocale(l);
    locale.value = l;
  }
}
