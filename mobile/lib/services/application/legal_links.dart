import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../configs/app_config.dart';
import '../../values/route_name.dart';

/// Mở chính sách quyền riêng tư trên website; không mở được trình duyệt thì dùng màn nội bộ.
Future<void> openPrivacyPolicy() async {
  try {
    final ok = await launchUrl(Uri.parse(AppConfig.privacyPolicyUrl),
        mode: LaunchMode.externalApplication);
    if (ok) return;
  } catch (_) {}
  Get.toNamed(RouteName.privacy);
}
