/// Id các điểm neo mà tour làm nổi bật. Mỗi màn bọc widget cần chỉ vào bằng
/// `TourAnchor` với đúng id.
class TourAnchors {
  TourAnchors._();

  // Tab Trang chủ
  static const String homeEvent = 'home_event';
  static const String actVoice = 'act_voice';
  static const String actManual = 'act_manual';
  static const String actScan = 'act_scan';
  static const String actGallery = 'act_gallery';
  static const String navMic = 'nav_mic';
  // Tab Sự kiện
  static const String eventsOverview = 'events_overview';
  static const String eventsCreate = 'events_create';
  // Tab Danh sách
  static const String giftsSearch = 'gifts_search';
  // Tab Cá nhân
  static const String settingsPremium = 'settings_premium';
  static const String settingsAccount = 'settings_account';
  static const String settingsWidgets = 'settings_widgets';
  static const String settingsLanguage = 'settings_language';
  // Màn Kế hoạch sự kiện
  static const String planTabs = 'plan_tabs';
  static const String planBudget = 'plan_budget';
  static const String planAdd = 'plan_add';
  static const String planMenu = 'plan_menu';
  // Màn tạo sự kiện đầu tiên (sau đăng nhập / onboarding)
  static const String eventFirstCreate = 'event_first_create';
}

class TourStep {
  const TourStep({
    required this.tab,
    required this.anchorId,
    required this.titleKey,
    required this.textKey,
    this.radius = 20,
  });

  /// Tab dưới cùng chứa điểm neo.
  final int tab;
  final String anchorId;
  final String titleKey;
  final String textKey;
  final double radius;
}

/// Số nhóm tour: 0-3 là bốn tab dưới cùng, [planTourGroup] là màn Kế hoạch sự kiện.
const int planTourGroup = 4;

/// Màn tạo sự kiện đầu tiên (thay cho đoạn chữ giới thiệu cũ).
const int eventFirstTourGroup = 5;
const int tourGroupCount = 6;

/// Tour chạy THEO TỪNG TAB: chỉ khi người dùng mở tab đó lần đầu mới giới thiệu
/// các bước của tab đó, không chạy một lèo qua nhiều tab.
const List<TourStep> tourSteps = [
  // Trang chủ: sự kiện -> từng thao tác nhanh -> nút micro
  TourStep(tab: 0, anchorId: TourAnchors.homeEvent, titleKey: 'tour_event_t', textKey: 'tour_event', radius: 22),
  TourStep(tab: 0, anchorId: TourAnchors.actVoice, titleKey: 'tour_voice_t', textKey: 'tour_voice', radius: 18),
  TourStep(tab: 0, anchorId: TourAnchors.actManual, titleKey: 'tour_manual_t', textKey: 'tour_manual', radius: 18),
  TourStep(tab: 0, anchorId: TourAnchors.actScan, titleKey: 'tour_scan_t', textKey: 'tour_scan', radius: 18),
  TourStep(tab: 0, anchorId: TourAnchors.actGallery, titleKey: 'tour_gallery_t', textKey: 'tour_gallery', radius: 18),
  TourStep(tab: 0, anchorId: TourAnchors.navMic, titleKey: 'tour_mic_t', textKey: 'tour_mic', radius: 40),
  // Sự kiện
  TourStep(
      tab: 1,
      anchorId: TourAnchors.eventsOverview,
      titleKey: 'tour_events_ov_t',
      textKey: 'tour_events_ov',
      radius: 22),
  TourStep(tab: 1, anchorId: TourAnchors.eventsCreate, titleKey: 'tour_events_t', textKey: 'tour_events', radius: 18),
  TourStep(tab: 1, anchorId: TourAnchors.navMic, titleKey: 'tour_mic_t', textKey: 'tour_mic', radius: 40),
  // Danh sách tiền mừng
  TourStep(tab: 2, anchorId: TourAnchors.giftsSearch, titleKey: 'tour_gifts_t', textKey: 'tour_gifts', radius: 18),
  // Cá nhân / Cài đặt
  TourStep(tab: 3, anchorId: TourAnchors.settingsPremium, titleKey: 'tour_premium_t', textKey: 'tour_premium'),
  TourStep(tab: 3, anchorId: TourAnchors.settingsAccount, titleKey: 'tour_account_t', textKey: 'tour_account'),
  TourStep(tab: 3, anchorId: TourAnchors.settingsWidgets, titleKey: 'tour_widget_t', textKey: 'tour_widget'),
  TourStep(tab: 3, anchorId: TourAnchors.settingsLanguage, titleKey: 'tour_lang_t', textKey: 'tour_lang'),
  // Kế hoạch sự kiện (màn trong chi tiết sự kiện)
  TourStep(
      tab: planTourGroup,
      anchorId: TourAnchors.planTabs,
      titleKey: 'tour_plan_tabs_t',
      textKey: 'tour_plan_tabs',
      radius: 22),
  TourStep(
      tab: planTourGroup,
      anchorId: TourAnchors.planBudget,
      titleKey: 'tour_plan_budget_t',
      textKey: 'tour_plan_budget',
      radius: 24),
  TourStep(
      tab: planTourGroup,
      anchorId: TourAnchors.planAdd,
      titleKey: 'tour_plan_add_t',
      textKey: 'tour_plan_add',
      radius: 30),
  // Màn tạo sự kiện đầu tiên
  TourStep(
      tab: eventFirstTourGroup,
      anchorId: TourAnchors.eventFirstCreate,
      titleKey: 'tour_event_first_t',
      textKey: 'tour_event_first',
      radius: 16),
  TourStep(
      tab: planTourGroup,
      anchorId: TourAnchors.planMenu,
      titleKey: 'tour_plan_menu_t',
      textKey: 'tour_plan_menu',
      radius: 24),
];
