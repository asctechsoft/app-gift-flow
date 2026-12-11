class RouteName {
  RouteName._();

  static const String splash = '/splash';
  static const String onboarding = '/onboarding';
  static const String login = '/login';
  static const String shell = '/shell';
  static const String recording = '/recording';
  static const String recordResult = '/record-result';
  static const String giftEdit = '/gift-edit'; // S08 + X02 (thêm tay)
  static const String statistics = '/statistics';
  static const String export = '/export';
  static const String eventEdit = '/event-edit'; // X01
  static const String eventDetail = '/event-detail';
  static const String plan = '/plan';
  static const String invitations = '/invitations';
  static const String scan = '/scan';
  static const String language = '/language';
  static const String premium = '/premium';
  /// Tên route của màn native toàn màn hình (chỉ để GetX/banner nhận biết, không phải trang đăng ký).
  static const String fullScreenAd = '/full-screen-ad';
  static const String scanGallery = '/scan/gallery';
  static const String scanConfirm = '/scan/confirm';
  static const String widgets = '/settings/widgets';
  static const String notifSettings = '/settings/notifications';
  static const String notifSound = '/settings/notifications/sound';
  static const String notifQuiet = '/settings/notifications/quiet';
  static const String privacy = '/settings/privacy';
  static const String terms = '/settings/terms';
  static const String profile = '/settings/profile';
  static const String recordingOptions = '/settings/recording';
  static const String backup = '/settings/backup'; // X07
  static const String about = '/settings/about';
  static const String feedback = '/settings/feedback';
}
