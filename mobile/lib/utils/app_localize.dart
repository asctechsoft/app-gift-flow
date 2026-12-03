import 'dart:ui';

import 'package:asc_common/asc_common.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../configs/locale_config.dart';
import '../configs/pref_const.dart';

/// Chính sách ngôn ngữ trên nền [AscLocale] (như muvik): ưu tiên lựa chọn đã
/// lưu, rồi ngôn ngữ máy, cuối cùng tiếng Anh. Lần đầu mở app máy tiếng Việt
/// sẽ ra tiếng Việt.
class AppLocalize {
  AppLocalize._();

  static const Locale fallbackLocale = AppLocaleConfig.fallbackLocale;
  static const List<Locale> translatedLocales = AppLocaleConfig.supportedLocales;

  static Future<Locale> ensureConfigured() async {
    AppLocaleConfig.configure();
    final prefs = await SharedPreferences.getInstance();
    final saved = _parse(prefs.getString(PrefConst.language));
    final locale = saved != null && translatedLocales.contains(saved)
        ? saved
        : resolve(AscLocale.getSystemLocale());
    await AscLocale.setAppLocale(locale);
    return locale;
  }

  static Future<void> loadTranslations() => AscLocale.loadTranslations();

  /// Locale đã dịch phù hợp nhất với [device], mặc định tiếng Anh.
  static Locale resolve(Locale? device) {
    if (device == null) return fallbackLocale;
    for (final l in translatedLocales) {
      if (l.languageCode == device.languageCode && l.countryCode == device.countryCode) return l;
    }
    return translatedLocales.firstWhere(
      (l) => l.languageCode == device.languageCode,
      orElse: () => fallbackLocale,
    );
  }

  static Locale? _parse(String? v) {
    if (v == null || v.isEmpty) return null;
    final p = v.split('_');
    return p.length == 2 ? Locale(p[0], p[1]) : Locale(p[0]);
  }
}
