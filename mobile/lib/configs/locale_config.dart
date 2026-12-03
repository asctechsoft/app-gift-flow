import 'dart:ui';

import 'package:asc_common/asc_common.dart';

import 'pref_const.dart';

/// Cấu hình ngôn ngữ cho [AscLocale], cùng bộ 16 ngôn ngữ với muvik: mỗi
/// locale một thư mục `lib/xml_strings/values*/`. Ngôn ngữ chưa dịch dùng
/// chuỗi tiếng Anh làm dự phòng.
class AppLocaleConfig {
  AppLocaleConfig._();

  static const Locale fallbackLocale = Locale('en', 'US');

  static const List<Locale> supportedLocales = <Locale>[
    Locale('en', 'US'),
    Locale('vi', 'VN'),
    Locale('ko', 'KR'),
    Locale('ja', 'JP'),
    Locale('zh', 'CN'),
    Locale('zh', 'TW'),
    Locale('id', 'ID'),
    Locale('fr', 'FR'),
    Locale('de', 'DE'),
    Locale('es', 'ES'),
    Locale('pt', 'PT'),
    Locale('it', 'IT'),
    Locale('ru', 'RU'),
    Locale('tr', 'TR'),
    Locale('ar', 'SA'),
    Locale('fa', 'IR'),
  ];

  /// Gọi một lần lúc khởi động, trước khi dùng [AscLocale].
  static void configure() => AscLocale.configure(
    supportedLocales: supportedLocales,
    languagePrefKey: PrefConst.language,
    followSystemPrefKey: PrefConst.followSystemLanguage,
  );
}
