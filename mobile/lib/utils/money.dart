import 'package:get/get.dart';
import 'package:intl/intl.dart';

/// Định dạng/parse tiền theo ngôn ngữ đang dùng.
/// - Tiếng Việt: 2.000.000 đ (dấu chấm nghìn, hậu tố "đ").
/// - Ngôn ngữ khác: 2,000,000 VND (định dạng số theo locale, hậu tố `currency_suffix`).
class Money {
  Money._();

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

  static String get suffix {
    final t = 'currency_suffix'.tr;
    // Chưa nạp chuỗi (vd. test): dự phòng theo ngôn ngữ.
    return t == 'currency_suffix' ? (_vi ? 'đ' : 'VND') : t;
  }

  static String format(int vnd, {bool symbol = true}) {
    final neg = vnd < 0;
    return '${neg ? '-' : ''}${_group(vnd.abs())}${symbol ? ' $suffix' : ''}';
  }

  /// Rút gọn cho widget nhỏ: 125 triệu, 1,2 tỷ, 850 nghìn (hoặc 125 M, 1.2 B, 850 K).
  static String compact(int vnd) {
    final a = vnd.abs();
    String n(double v) {
      final t = v >= 100 ? v.round().toString() : v.toStringAsFixed(1);
      final clean = t.replaceAll(RegExp(r'\.0$'), '');
      return _vi ? clean.replaceAll('.', ',') : clean;
    }

    final sign = vnd < 0 ? '-' : '';
    if (a >= 1000000000) return '$sign${n(a / 1e9)} ${'unit_billion'.tr}';
    if (a >= 1000000) return '$sign${n(a / 1e6)} ${'unit_million'.tr}';
    if (a >= 1000) return '$sign${n(a / 1e3)} ${'unit_thousand'.tr}';
    return '$sign$a $suffix';
  }

  /// "2.000.000", "2,000,000 đ", "2000000" -> 2000000. Không hợp lệ -> null.
  static int? parse(String input) {
    final digits = input.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty || digits.length > 12) return null;
    return int.tryParse(digits);
  }
}
