import 'dart:ui';

/// Tiền tệ hỗ trợ (F-17). Số tiền luôn là số nguyên theo đơn vị chính của tiền (không xu/cent).
class CurrencyInfo {
  const CurrencyInfo(this.code, this.maxAmount);

  /// Mã ISO 4217.
  final String code;

  /// Trần một khoản (xấp xỉ 40.000 USD); backend giữ trần cứng 2 tỷ ngoài cùng.
  final int maxAmount;
}

class CurrencyConfig {
  CurrencyConfig._();

  static const String fallback = 'VND';

  /// Danh sách chọn được trong form sự kiện / Cài đặt (thứ tự hiển thị).
  static const List<CurrencyInfo> all = [
    CurrencyInfo('VND', 1000000000),
    CurrencyInfo('USD', 50000),
    CurrencyInfo('EUR', 50000),
    CurrencyInfo('KRW', 50000000),
    CurrencyInfo('JPY', 5000000),
    CurrencyInfo('CNY', 1000000),
    CurrencyInfo('TWD', 1000000),
    CurrencyInfo('HKD', 1000000),
    CurrencyInfo('IDR', 1000000000),
    CurrencyInfo('SGD', 50000),
    CurrencyInfo('MYR', 200000),
    CurrencyInfo('THB', 1000000),
    CurrencyInfo('PHP', 2000000),
    CurrencyInfo('GBP', 50000),
    CurrencyInfo('AUD', 50000),
    CurrencyInfo('CAD', 50000),
    CurrencyInfo('RUB', 3000000),
    CurrencyInfo('TRY', 1000000),
    CurrencyInfo('SAR', 200000),
    CurrencyInfo('IRR', 1000000000),
  ];

  static final Map<String, CurrencyInfo> _byCode = {for (final c in all) c.code: c};

  static bool isSupported(String? code) => code != null && _byCode.containsKey(code);

  /// Mã hợp lệ hoặc [fallback] (dữ liệu cũ / giá trị lạ).
  static String normalize(String? code) {
    final c = code?.trim().toUpperCase();
    return isSupported(c) ? c! : fallback;
  }

  /// Trần một khoản theo tiền tệ.
  static int maxAmount(String? code) => _byCode[normalize(code)]!.maxAmount;

  /// Tiền gợi ý theo ngôn ngữ (BR-48).
  static String forLocale(Locale? l) {
    switch (l?.languageCode) {
      case 'vi':
        return 'VND';
      case 'ko':
        return 'KRW';
      case 'ja':
        return 'JPY';
      case 'zh':
        return (l?.countryCode == 'TW' || l?.scriptCode == 'Hant') ? 'TWD' : 'CNY';
      case 'id':
        return 'IDR';
      case 'fr':
      case 'de':
      case 'es':
      case 'it':
      case 'pt':
        return 'EUR';
      case 'ru':
        return 'RUB';
      case 'tr':
        return 'TRY';
      case 'ar':
        return 'SAR';
      case 'fa':
        return 'IRR';
      default:
        return 'USD';
    }
  }

  /// Hệ đếm theo nghìn (K/M/B) hay theo vạn (万/億, 만/억) khi rút gọn số tiền.
  static bool usesMyriad(String? languageCode) =>
      languageCode == 'ko' || languageCode == 'ja' || languageCode == 'zh';
}
