import 'dart:io';

import 'package:flutter/services.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../configs/app_config.dart';
import '../../configs/pref_const.dart';
import '../../configs/pref_defaults.dart';
import '../../utils/analytics.dart';
import '../storage/pref_store.dart';

/// Gửi phản hồi qua email và đánh giá trên cửa hàng (như FeedbackService của
/// muvik). App chỉ biết "đã mở" email/cửa hàng, không bao giờ khẳng định
/// "đã gửi" hay "đã đánh giá".
class FeedbackService {
  FeedbackService._();

  static const int promptAfterOpens = 5;
  static const Duration promptCooldown = Duration(days: 30);

  static const MethodChannel _mail = MethodChannel('giftflow/mail');

  /// Gửi góp ý tới email hỗ trợ kèm ảnh (Android: intent email có đính kèm; nền tảng khác: mailto, không ảnh).
  static Future<bool> sendFeedback({
    required String type,
    required String message,
    List<String> imagePaths = const [],
  }) async {
    final info = await PackageInfo.fromPlatform();
    final subject = '[${AppConfig.appName}] $type';
    if (!Platform.isAndroid)
      return composeEmail(subject: subject, body: message);
    final footer =
        '\n\n---\n${AppConfig.appName} ${info.version} (${info.buildNumber})\n'
        'Android ${Platform.operatingSystemVersion}';
    var ok = false;
    try {
      ok = await _mail.invokeMethod<bool>('send', {
            'to': AppConfig.supportEmail,
            'subject': subject,
            'body': '$message$footer',
            'paths': imagePaths,
          }) ??
          false;
    } on PlatformException {
      ok = false;
    }
    Analytics.feedbackSubmit(opened: ok);
    return ok;
  }

  /// Mở app email với người nhận, tiêu đề, nội dung và thông tin tối thiểu về app/máy.
  static Future<bool> composeEmail(
      {required String subject, required String body}) async {
    final info = await PackageInfo.fromPlatform();
    final footer =
        '\n---\n${AppConfig.appName} ${info.version} (${info.buildNumber})\n'
        '${Platform.operatingSystem} ${Platform.operatingSystemVersion}';
    final uri = Uri(
      scheme: 'mailto',
      path: AppConfig.supportEmail,
      query:
          'subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent('$body$footer')}',
    );
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on PlatformException {
      opened = false;
    }
    Analytics.feedbackSubmit(opened: opened);
    return opened;
  }

  /// Mở trang đánh giá trên cửa hàng cho mọi số sao; chỉ ghi nhận "đã mở cửa hàng".
  static Future<bool> openStoreReview() async {
    var opened = false;
    try {
      if (Platform.isAndroid) {
        opened = await launchUrl(
          Uri.parse('market://details?id=${AppConfig.androidPackage}'),
          mode: LaunchMode.externalApplication,
        );
        if (!opened) {
          opened = await launchUrl(Uri.parse(AppConfig.playStoreUrl),
              mode: LaunchMode.externalApplication);
        }
      } else {
        await InAppReview.instance.openStoreListing();
        opened = true;
      }
    } catch (_) {
      opened = false;
    }
    if (opened) {
      await PrefStore.setInt(
          PrefConst.rateStoreOpenedAt, DateTime.now().millisecondsSinceEpoch);
    }
    return opened;
  }

  /// Bottom sheet đánh giá sau tour Trang chủ: chỉ một lần và chưa từng mở cửa hàng (BR-44).
  static bool rateSheetDue({required bool shown, required int storeOpenedAt}) =>
      !shown && storeOpenedAt <= 0;

  static bool shouldShowRateSheet() => rateSheetDue(
        shown: PrefStore.getBool(
            PrefConst.rateSheetShown, PrefDefaults.rateSheetShown),
        storeOpenedAt: PrefStore.getInt(
            PrefConst.rateStoreOpenedAt, PrefDefaults.rateStoreOpenedAt),
      );

  /// Đánh dấu đã hiện bottom sheet (không hiện lại) và tính như một lần hỏi (cooldown của BR-34).
  static Future<void> markRateSheetShown() async {
    await PrefStore.setBool(PrefConst.rateSheetShown, true);
    await markRatePrompted();
  }

  static Future<void> markRatePrompted() => PrefStore.setInt(
      PrefConst.rateLastPromptAt, DateTime.now().millisecondsSinceEpoch);

  /// Đếm lần mở app (gọi một lần mỗi lần vào màn chính).
  static Future<int> countOpen() async {
    final n =
        PrefStore.getInt(PrefConst.appOpenCount, PrefDefaults.appOpenCount) + 1;
    await PrefStore.setInt(PrefConst.appOpenCount, n);
    return n;
  }

  /// Hỏi đánh giá tự động: đủ số lần mở, chưa từng mở cửa hàng, cách lần hỏi trước đủ lâu.
  static bool shouldAutoPrompt() {
    if (PrefStore.getInt(
            PrefConst.rateStoreOpenedAt, PrefDefaults.rateStoreOpenedAt) >
        0) return false;
    if (PrefStore.getInt(PrefConst.appOpenCount, PrefDefaults.appOpenCount) <
        promptAfterOpens) return false;
    final last = PrefStore.getInt(
        PrefConst.rateLastPromptAt, PrefDefaults.rateLastPromptAt);
    if (last == 0) return true;
    return DateTime.now()
            .difference(DateTime.fromMillisecondsSinceEpoch(last)) >
        promptCooldown;
  }
}
