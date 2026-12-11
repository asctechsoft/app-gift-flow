/// AdMob ad unit ids (app GiftFlow AI, publisher 2444258853804467). Id thật chỉ được dùng ở bản product:
/// `DspAdsConfig.isAdTestIds` đổi sang id test của Google ở mọi flavor còn lại (xem `AppAds.init`).
class AdsConfig {
  AdsConfig._();

  /// Banner_all: banner cố định dưới màn chính.
  static const String bannerAdUnitId = 'ca-app-pub-2444258853804467/3668896547';

  /// Inter_Splash: interstitial sau splash (người dùng cũ).
  static const String splashInterstitialAdUnitId =
      'ca-app-pub-2444258853804467/8020747083';

  /// Inter_Action: interstitial sau khi hoàn thành việc / quay về danh sách.
  static const String actionInterstitialAdUnitId =
      'ca-app-pub-2444258853804467/5394583743';

  /// Khoảng cách tối thiểu giữa hai interstitial (tính cả interstitial splash).
  static const Duration interstitialMinInterval = Duration(minutes: 3);

  /// Số interstitial "sau thao tác" tối đa mỗi ngày.
  static const int actionInterstitialDailyCap = 5;

  /// FSN_open_6s: native toàn màn hình sau onboarding, trước màn Premium.
  static const String openFullScreenNativeAdUnitId =
      'ca-app-pub-2444258853804467/2768420405';

  /// NA_Language: native ở đáy màn chọn ngôn ngữ lần đầu.
  static const String languageNativeAdUnitId =
      'ca-app-pub-2444258853804467/9575829349';

  /// NA_Onboarding: native đáy trang 3 onboarding (cùng layout `lang_native_ad` với màn ngôn ngữ).
  static const String onboardingNativeAdUnitId =
      'ca-app-pub-2444258853804467/8074281072';

  /// Phải khớp `MainActivity.FSN_NATIVE_AD_FACTORY_ID` (layout toàn màn hình).
  static const String fsnNativeAdFactoryId = 'fsn_native_ad';

  /// Phải khớp `MainActivity.LANG_NATIVE_AD_FACTORY_ID` (layout native đáy màn chọn ngôn ngữ).
  static const String langNativeAdFactoryId = 'lang_native_ad';

  /// Số giây đếm ngược trước khi hiện nút đóng ở màn native toàn màn hình.
  static const int fullScreenNativeCountdown = 6;
}
