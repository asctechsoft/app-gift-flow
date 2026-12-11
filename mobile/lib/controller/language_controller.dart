import 'dart:ui';

import 'package:asc_common/asc_common.dart';
import 'package:get/get.dart';

import '../configs/pref_const.dart';
import '../configs/pref_defaults.dart';
import '../services/storage/pref_store.dart';
import '../utils/analytics.dart';
import '../utils/app_localize.dart';
import '../values/route_name.dart';
import 'settings_controller.dart';

/// Chọn ngôn ngữ: dùng 2 lần - lần đầu mở app (giữa Splash và Onboarding, nút
/// "Tiếp tục") và trong Cài đặt (chọn là đổi ngay, Back để quay lại).
class LanguageController extends GetxController {
  LanguageController({this.fromSettings = false});
  final bool fromSettings;

  List<Locale> get languages => AppLocalize.translatedLocales;
  late final Rx<Locale> selected = AppLocalize.resolve(AscLocale.getAppLocale()).obs;

  /// Áp dụng ngay: toàn bộ UI đổi ngôn ngữ, lưu làm lựa chọn cố định.
  Future<void> select(Locale locale) async {
    if (locale == selected.value) return;
    selected.value = locale;
    await Get.find<SettingsController>().setLanguage(locale);
  }

  /// Lần đầu: ghi nhận đã chọn rồi sang Onboarding.
  Future<void> confirm() async {
    await PrefStore.setBool(PrefConst.languageChosen, true);
    final tag = selected.value.toLanguageTag();
    Analytics.languageSelect(tag, fromSettings: fromSettings);
    Analytics.userLanguage(tag);
    if (fromSettings) {
      Get.back<void>();
    } else {
      Get.offNamed<void>(RouteName.onboarding);
    }
  }

  static bool get chosen =>
      PrefStore.getBool(PrefConst.languageChosen, PrefDefaults.languageChosen);
}
