import 'package:get/get.dart';
import 'package:intl/intl.dart';

/// Ngày giờ theo ngôn ngữ đang dùng. Tiếng Việt giữ dd/MM/yyyy; ngôn ngữ khác dùng
/// mẫu chuẩn của locale đó. Lưu trữ luôn là ISO (yyyy-MM-dd).
class DateFmt {
  DateFmt._();

  static String? get _locale {
    final l = Get.locale;
    if (l == null || l.languageCode == 'vi') return null; // dùng mẫu Việt cố định
    return l.toString();
  }

  static DateFormat _date() {
    final loc = _locale;
    if (loc == null) return DateFormat('dd/MM/yyyy');
    try {
      return DateFormat.yMd(loc);
    } catch (_) {
      return DateFormat('dd/MM/yyyy');
    }
  }

  static DateFormat _time() => DateFormat.Hm(_locale);

  /// yyyy-MM-dd (lưu) -> ngày hiển thị theo locale
  static String display(String isoDate) {
    final d = DateTime.tryParse(isoDate);
    return d == null ? isoDate : _date().format(d);
  }

  static String date(DateTime d) => _date().format(d);
  static String time(DateTime d) => _time().format(d);

  static String iso(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

  static String dateTime(DateTime d) => '${_date().format(d)} ${_time().format(d)}';

  /// "HH:mm - ngày" (giờ trước, dùng cho dòng nhật ký).
  static String timeThenDate(DateTime d) => '${_time().format(d)} - ${_date().format(d)}';
}
