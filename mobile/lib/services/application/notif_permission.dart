import 'package:get/get.dart';

import '../../controller/settings_controller.dart';
import 'notification_service.dart';
import 'surface_updater.dart';

/// Case 1: vào màn nhập thông tin sự kiện lần đầu -> xin quyền thông báo (Android 13+).
/// Đánh dấu "đã hỏi" CHỈ khi hộp thoại thật sự được gọi (không đánh dấu khi chưa sẵn sàng),
/// để lần sau vẫn được hỏi. Đã được cấp từ trước thì khỏi hỏi. Từ chối thì tắt thông báo trạng thái;
/// vào Cài đặt thông báo sẽ được hỏi lại (case 2).
Future<void> askNotifPermissionOnce() async {
  final s = Get.find<SettingsController>();
  if (s.notifPermissionAsked) return;
  final n = NotificationService.to;
  if (!n.ready) return;
  if (await n.hasPermission()) {
    await s.markNotifPermissionAsked();
    return;
  }
  await s.markNotifPermissionAsked();
  final ok = await n.requestPermission();
  if (!ok) await s.setStatusNotification(false);
  Get.find<SurfaceUpdater>().schedule();
}
