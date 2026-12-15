/// Cấu hình môi trường. Mặc định dùng backend trên VPS (domain, không hardcode IP).
/// Ghi đè khi cần: `--dart-define=API_BASE_URL=...`
/// (vd. Android emulator + backend local => http://10.0.2.2:3000).
class AppConfig {
  AppConfig._();

  static const String appName = 'Gift Voice';
  static const String androidPackage = 'com.asc.gift_flow';
  static const String playStoreUrl =
      'https://play.google.com/store/apps/details?id=$androidPackage';
  /// Chính sách quyền riêng tư trên website AscTechSoft (cùng mẫu với Muvik: /privacy/policy-<app>).
  static const String privacyPolicyUrl = 'https://asctechsoft.com/privacy/policy-giftvoiceai';
  /// Product id đăng ký trên Google Play Console (phải khớp PLAY_BASIC_PRODUCT_ID / PLAY_PRO_PRODUCT_ID của backend).
  static const String playBasicProductId = 'giftflow_basic_monthly';
  static const String playProProductId = 'giftflow_pro_monthly';
  static const String supportEmail = 'contact.support@asctechsoft.com';

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://giftflow-api.dspentertainment.cloud',
  );

  /// Token debug App Check cho bản nội bộ (dev/alpha/claude). Không commit; truyền lúc build.
  static const String appCheckDebugToken = String.fromEnvironment(
    'APPCHECK_DEBUG_TOKEN',
  );

  static const Duration apiTimeout = Duration(seconds: 20);
  static const Duration voiceTimeout = Duration(seconds: 45);

  /// Trần số tiền một phong bì (VND) - khớp backend `MAX_AMOUNT_VND`.
  static const int maxAmountVnd = 1000000000;

  /// Ngưỡng dBFS coi là có tiếng nói khi ghi âm.
  static const double speechThresholdDb = -40;

  /// Một lượt nói ngắn hơn mức này bị bỏ (tiếng ồn).
  static const int minSegmentMs = 900;

  /// Một lượt dài hơn mức này tự cắt (giới hạn backend).
  static const int maxSegmentMs = 20000;

  /// Cảnh báo trùng nếu cùng tên + số tiền trong khoảng này (BR06).
  static const Duration duplicateWindow = Duration(minutes: 10);
}
