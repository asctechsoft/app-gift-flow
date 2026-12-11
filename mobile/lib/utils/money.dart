import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../configs/currency_config.dart';

/// Định dạng/parse tiền theo ngôn ngữ và tiền tệ (F-17, BR-48).
/// Số tiền luôn là số nguyên theo đơn vị chính của tiền (không xu/cent).
/// - Tiếng Việt + VND: 2.000.000 đ (dấu chấm nghìn, hậu tố "đ").
/// - Còn lại: định dạng theo locale + ký hiệu tiền (₩30,000, ¥30,000, $20, 2,000,000 ₫...).
/// Không bao giờ quy đổi giữa các tiền.
class Money {
  Money._();

  /// Tiền của ngữ cảnh hiện tại (sự kiện đang xem). Các màn có phạm vi nhiều sự kiện/lịch đi mừng
  /// truyền `currency` riêng thay vì dựa vào giá trị này.
  static final RxString _current = CurrencyConfig.fallback.obs;

  /// Reactive: đọc trong `Obx` thì tự dựng lại khi đổi tiền ngữ cảnh (đổi sự kiện hiện hành).
  static String get current => _current.value;
  static set current(String v) => _current.value = CurrencyConfig.normalize(v);

  static String get _lang => Get.locale?.languageCode ?? 'vi';
  static bool get _vi => _lang == 'vi';

  static String _group(int v) {
    if (_vi) {
      final s = v.toString();
      final buf = StringBuffer();
      for (var i = 0; i < s.length; i++) {
        if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
        buf.write(s[i]);
      }
      return buf.toString();
    }
    final loc = Get.locale;
    try {
      return NumberFormat.decimalPattern(loc?.toString()).format(v);
    } catch (_) {
      return NumberFormat.decimalPattern('en').format(v);
    }
  }

  /// Ký hiệu của [currency] theo ngôn ngữ đang dùng.
  static String symbolOf([String? currency]) {
    final c = CurrencyConfig.normalize(currency ?? current);
    if (_vi && c == 'VND') return 'đ';
    try {
      return NumberFormat.simpleCurrency(locale: Get.locale?.toString(), name: c, decimalDigits: 0).currencySymbol;
    } catch (_) {
      return c;
    }
  }

  /// Ký hiệu tiền hiện tại (tương thích chỗ cũ).
  static String get suffix => symbolOf();

  static String format(int amount, {bool symbol = true, String? currency}) {
    final neg = amount < 0;
    final body = _group(amount.abs());
    if (!symbol) return '${neg ? '-' : ''}$body';
    final c = CurrencyConfig.normalize(currency ?? current);
    final sym = symbolOf(c);
    // Tiếng Việt và các ký hiệu chữ (VND, CHF...): đặt sau số; ký hiệu đơn (₩ ¥ $ €): theo locale.
    final suffixStyle = _vi || c == 'VND' || sym.length > 1 && RegExp(r'^[A-Za-z]').hasMatch(sym) && !sym.contains(r'$');
    final out = suffixStyle ? '$body $sym' : _localePlaced(body, sym);
    return '${neg ? '-' : ''}$out';
  }

  /// Ký hiệu đứng trước số trừ các ngôn ngữ châu Âu dùng đặt sau (fr, de, es, it, pt, ru, tr).
  static String _localePlaced(String body, String sym) {
    const after = {'fr', 'de', 'es', 'it', 'pt', 'ru', 'tr'};
    return after.contains(_lang) ? '$body $sym' : '$sym$body';
  }

  /// Rút gọn cho widget nhỏ: 125 triệu, 1,2 tỷ, 850 nghìn / 125 M, 1.2 B, 850 K / 12만, 3억 / 12万, 3億.
  static String compact(int amount, {String? currency}) {
    final a = amount.abs();
    String n(double v) {
      final t = v >= 100 ? v.round().toString() : v.toStringAsFixed(1);
      final clean = t.replaceAll(RegExp(r'\.0$'), '');
      return _vi ? clean.replaceAll('.', ',') : clean;
    }

    final sign = amount < 0 ? '-' : '';
    if (CurrencyConfig.usesMyriad(_lang)) {
      final big = _lang == 'ko' ? '억' : (_lang == 'ja' ? '億' : '亿');
      final small = _lang == 'ko' ? '만' : '万';
      if (a >= 100000000) return '$sign${n(a / 1e8)}$big';
      if (a >= 10000) return '$sign${n(a / 1e4)}$small';
      return '$sign$a ${symbolOf(currency)}';
    }
    if (a >= 1000000000) return '$sign${n(a / 1e9)} ${'unit_billion'.tr}';
    if (a >= 1000000) return '$sign${n(a / 1e6)} ${'unit_million'.tr}';
    if (a >= 1000) return '$sign${n(a / 1e3)} ${'unit_thousand'.tr}';
    return '$sign$a ${symbolOf(currency)}';
  }

  /// "2.000.000", "2,000,000 đ", "2000000" -> 2000000. Không hợp lệ -> null.
  static int? parse(String input) {
    final digits = input.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty || digits.length > 12) return null;
    return int.tryParse(digits);
  }
}
