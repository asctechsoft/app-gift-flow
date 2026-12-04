/// Đường dẫn asset (ASCII snake_case), cùng quy ước với muvik:
/// ảnh nền / minh họa dùng WebP trong `assets/images/webp/`, PNG chỉ giữ cho
/// ảnh nguồn của icon launcher.
class AppAssets {
  AppAssets._();

  static const String _webp = 'assets/images/webp';

  /// Logo trong app (WebP). Ảnh PNG gốc `img_logo_app.png` chỉ để tạo icon launcher.
  static const String logo = '$_webp/img_brand_logo.webp';
  static const String onboarding1 = 'assets/videos/bg_onboarding_1.mp4';
  static const String onboarding2 = 'assets/videos/bg_onboarding_2.mp4';
  static const String onboarding3 = 'assets/videos/bg_onboarding_3.mp4';
  static const String emptyEvent = '$_webp/img_empty_calendar.webp';
  static const String emptyStats = '$_webp/img_empty_chart.webp';
  static const String bellRing = '$_webp/img_notif_bell_ring.webp';
  static const String bellTilt = '$_webp/img_notif_bell_tilt.webp';

  /// Màn Premium: video nền (mp4, 16:9, ~5s) và ảnh tĩnh hiện khi video chưa sẵn sàng.
  static const String iapVideo = 'assets/videos/bg_iap.mp4';
  static const String iapPoster = '$_webp/img_iap_poster.webp';
}
