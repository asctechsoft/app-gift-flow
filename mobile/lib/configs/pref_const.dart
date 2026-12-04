/// Mọi key SharedPreferences nằm ở đây - không gõ string rải rác trong code.
class PrefConst {
  PrefConst._();

  static const String language = 'language';
  static const String followSystemLanguage = 'follow_system_language';
  static const String languageChosen = 'language_chosen';
  static const String tourSeen = 'tour_seen';
  static const String rateLastPromptAt = 'rate_last_prompt_at';
  static const String rateStoreOpenedAt = 'rate_store_opened_at';
  static const String appOpenCount = 'app_open_count';
  static const String iapDemoPlan = 'iap_demo_plan';
  static const String onboardingSeen = 'onboarding_seen';
  static const String activeEventId = 'active_event_id';
  static const String activeEventPinned = 'active_event_pinned';
  static const String rateSheetShown = 'rate_sheet_shown';
  static const String deviceId = 'device_id';
  static const String displayName = 'display_name';
  static const String accessToken = 'access_token';
  static const String refreshToken = 'refresh_token';
  static const String autoSilenceCut = 'rec_auto_silence_cut';
  static const String silenceMs = 'rec_silence_ms';
  static const String autoSave = 'rec_auto_save';
  static const String statusNotification = 'status_notification';
  static const String themeMode = 'theme_mode';
  static const String notifAsked = 'notif_permission_asked';
  static const String serverUrl = 'server_url';
  static const String accountEmail = 'account_email';
  static const String lastSyncAt = 'last_sync_at';
  static const String notifEnabled = 'notif_enabled';
  static const String remindEvent = 'notif_remind_event';
  static const String remindTask = 'notif_remind_task';
  static const String remindEnvelope = 'notif_remind_envelope';
  static const String periodicReport = 'notif_periodic_report';
  static const String notifVibrate = 'notif_vibrate';
  static const String notifSound = 'notif_sound';
  static const String quietOn = 'notif_quiet_on';
  static const String quietStart = 'notif_quiet_start';
  static const String quietEnd = 'notif_quiet_end';
  static const String quietDays = 'notif_quiet_days';
}
