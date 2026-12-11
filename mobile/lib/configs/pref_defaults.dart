/// Giá trị mặc định cho các key trong PrefConst (đọc qua PrefStore, không để
/// rơi vào ''/0/false ngầm định).
class PrefDefaults {
  PrefDefaults._();

  static const bool languageChosen = false;
  static const bool tourSeen = false;
  static const int rateLastPromptAt = 0;
  static const int rateStoreOpenedAt = 0;
  static const int appOpenCount = 0;
  static const bool rateSheetShown = false;
  static const bool activeEventPinned = false;
  static const String iapDemoPlan = '';
  static const int trialEndsAtMs = 0;
}
