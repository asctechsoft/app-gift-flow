/// Đường dẫn asset (ASCII snake_case), cùng quy ước với muvik:
/// ảnh nền / minh họa dùng WebP trong `assets/images/webp/`, PNG chỉ giữ cho
/// ảnh nguồn của icon launcher.
class AppAssets {
  AppAssets._();

  static const String _webp = 'assets/images/webp';

  /// Logo trong app (WebP). Ảnh PNG gốc `img_logo_app.png` chỉ để tạo icon launcher.
  static const String logo = '$_webp/img_brand_logo.webp';
  static const String onboarding1 = '$_webp/bg_on_01.webp';
  static const String onboarding2 = '$_webp/bg_on_02.webp';
  static const String onboarding3 = '$_webp/bg_on_03.webp';
  static const String emptyEvent = '$_webp/img_empty_calendar.webp';
  static const String emptyStats = '$_webp/img_empty_chart.webp';
  static const String bellRing = '$_webp/img_notif_bell_ring.webp';
  static const String bellTilt = '$_webp/img_notif_bell_tilt.webp';
}
