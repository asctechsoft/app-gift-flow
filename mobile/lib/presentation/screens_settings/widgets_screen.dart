import 'package:asc_common/asc_common.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controller/settings_controller.dart';
import '../../services/application/notification_service.dart';
import '../../services/application/surface_updater.dart';
import '../../utils/analytics.dart';
import '../../utils/toast_utils.dart';
import '../../values/app_colors.dart';
import '../common_components/components.dart';

/// Màn "Widget": chọn loại (đếm ngược / công việc / thống kê), chọn cỡ (nhỏ / vừa),
/// xem trước; chạm vào widget xem trước để thêm ra màn hình chính. Cũng bật/tắt thông báo trạng thái cố định.
class WidgetsScreen extends StatefulWidget {
  const WidgetsScreen({super.key});

  @override
  State<WidgetsScreen> createState() => _WidgetsScreenState();
}

class _WidgetsScreenState extends State<WidgetsScreen> {
  WidgetKind _kind = WidgetKind.countdown;
  WidgetSize _size = WidgetSize.small;

  Future<void> _toggleNotif(SettingsController s, bool v) async {
    if (v) {
      final ok = await NotificationService.to.requestPermission();
      await s.markNotifPermissionAsked();
      if (!ok) {
        Toast.show('notif_perm_denied'.tr);
        return;
      }
    }
    await s.setStatusNotification(v);
  }

  Future<void> _pin() async {
    Analytics.widgetPin(_kind.name);
    if (!Platform.isAndroid) {
      Toast.show('widget_manual'.tr);
      return;
    }
    final ok = await Get.find<SurfaceUpdater>().pinWidget(_kind, _size);
    Toast.show(ok ? 'widget_pin_sent'.tr : 'widget_manual'.tr);
  }

  @override
  Widget build(BuildContext context) {
    final s = Get.find<SettingsController>();
    return GradientScaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 12, 0),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'back'.tr,
                    icon: const Icon(Icons.arrow_back_rounded),
                    onPressed: Get.back,
                  ),
                  Text(
                    'widgets_title'.tr,
                    style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                children: [
                  Text(
                    'widgets_intro'.tr,
                    style: TextStyle(color: AppColors.textSecondary, height: 1.4),
                  ),
                  const SizedBox(height: 14),
                  Text('widgets_available'.tr, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 8),
                  for (final k in WidgetKind.values) ...[_kindRow(k), const SizedBox(height: 8)],
                  const SizedBox(height: 8),
                  Text('widgets_size'.tr, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: _sizeCard(WidgetSize.small, 'widget_small'.tr, '2 × 2')),
                      const SizedBox(width: 10),
                      Expanded(child: _sizeCard(WidgetSize.medium, 'widget_medium'.tr, '4 × 2')),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text('widgets_preview'.tr, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 8),
                  // Chạm vào widget xem trước = thêm đúng widget (loại + cỡ đang chọn) ra màn hình chính.
                  GestureDetector(
                    onTap: _pin,
                    behavior: HitTestBehavior.opaque,
                    child: SoftCard(
                      child: Stack(
                        children: [
                          Center(child: WidgetPreview(kind: _kind, size: _size)),
                          Positioned(
                            top: 0,
                            right: 0,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(color: AppColors.chip, shape: BoxShape.circle),
                              child: Icon(Icons.add_to_home_screen_rounded, size: 18, color: AppColors.primary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Text(
                      'widget_tap_add'.tr,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SoftCard(
                    child: Obx(
                      () => Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'set_status_notif'.tr,
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'set_status_notif_sub'.tr,
                                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: s.statusNotification.value,
                            onChanged: (v) => _toggleNotif(s, v),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kindRow(WidgetKind k) {
    final sel = _kind == k;
    final (icon, title, sub) = switch (k) {
      WidgetKind.countdown => (Icons.favorite_rounded, 'wg_kind_countdown', 'wg_kind_countdown_sub'),
      WidgetKind.tasks => (Icons.checklist_rounded, 'wg_tasks_title', 'wg_kind_tasks_sub'),
      WidgetKind.stats => (Icons.bar_chart_rounded, 'wg_stats_title', 'wg_kind_stats_sub'),
    };
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: sel ? AppColors.primary : AppColors.border, width: sel ? 1.6 : 1),
      ),
      child: AppTouchable(pressedScale: 1, 
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          if (_kind != k) Analytics.settingsSelect('widget_kind', k.name);
          setState(() => _kind = k);
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: AppColors.chip, borderRadius: BorderRadius.circular(14)),
                child: Icon(icon, color: AppColors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title.tr, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                    const SizedBox(height: 2),
                    Text(sub.tr, style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
                  ],
                ),
              ),
              Icon(
                sel ? Icons.check_circle_rounded : Icons.radio_button_off_rounded,
                color: sel ? AppColors.primary : AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sizeCard(WidgetSize z, String title, String dim) {
    final sel = _size == z;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: sel ? AppColors.primary : AppColors.border, width: sel ? 1.6 : 1),
      ),
      child: AppTouchable(pressedScale: 1, 
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          if (_size != z) Analytics.settingsSelect('widget_size', z.name);
          setState(() => _size = z);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
          child: Column(
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
              const SizedBox(height: 2),
              Text(dim, style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bản xem trước widget (mô phỏng giao diện native, dữ liệu mẫu).
class WidgetPreview extends StatelessWidget {
  const WidgetPreview({super.key, required this.kind, required this.size});
  final WidgetKind kind;
  final WidgetSize size;

  static const _card = LinearGradient(
    colors: [Color(0xFFFFFFFF), Color(0xFFF0E8FF)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const _text = Color(0xFF2B1B4D);
  static const _text2 = Color(0xFF7A6F99);
  static const _accent = Color(0xFF7B3FE4);
  static const _chip = Color(0xFFEDE4FF);
  static const _panel = Color(0xFFF4EFFF);

  @override
  Widget build(BuildContext context) {
    final small = size == WidgetSize.small;
    return Container(
      width: small ? 150 : double.infinity,
      height: small ? 150 : 150,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: _card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE6DFF7)),
      ),
      child: switch (kind) {
        WidgetKind.countdown => small ? _cdSmall() : _cdMedium(),
        WidgetKind.tasks => small ? _tkSmall() : _tkMedium(),
        WidgetKind.stats => small ? _stSmall() : _stMedium(),
      },
    );
  }

  Widget _cdSmall() => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      const Text('💍', style: TextStyle(fontSize: 30)),
      const Text('12', style: TextStyle(color: _accent, fontSize: 34, fontWeight: FontWeight.w800, height: 1.1)),
      Text('wg_days_left'.tr, style: const TextStyle(color: _text2, fontSize: 12)),
    ],
  );

  Widget _cdMedium() => Row(
    children: [
      const Text('💍', style: TextStyle(fontSize: 44)),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('wg_sample_event'.tr,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _text, fontWeight: FontWeight.w800, fontSize: 14)),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                const Text('12', style: TextStyle(color: _accent, fontSize: 34, fontWeight: FontWeight.w800)),
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('wg_days_left'.tr, style: const TextStyle(color: _text2, fontSize: 14)),
                ),
              ],
            ),
            const Text('20/12/2026', style: TextStyle(color: _text2, fontSize: 12)),
          ],
        ),
      ),
    ],
  );

  Widget _tkSmall() => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: const BoxDecoration(color: _chip, shape: BoxShape.circle),
        child: const Text('✓', style: TextStyle(color: _accent, fontSize: 22, fontWeight: FontWeight.w800)),
      ),
      const SizedBox(height: 4),
      const Text('3', style: TextStyle(color: _text, fontSize: 28, fontWeight: FontWeight.w800, height: 1.1)),
      Text('wg_tasks_unit'.tr, style: const TextStyle(color: _text2, fontSize: 12)),
    ],
  );

  Widget _tkMedium() {
    Widget row(String t, bool done) => Container(
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          Text(done ? '✔' : '○', style: TextStyle(color: done ? const Color(0xFF23A566) : _text2, fontSize: 14)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(t,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: done ? _text2 : _text, fontSize: 13)),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('wg_tasks_title'.tr, style: const TextStyle(color: _text, fontWeight: FontWeight.w800, fontSize: 14)),
        Text('wg_tasks_count'.trParams({'args1': '3'}), style: const TextStyle(color: _text2, fontSize: 12)),
        row('wg_sample_task1'.tr, false),
        row('wg_sample_task2'.tr, false),
        row('wg_sample_task3'.tr, true),
      ],
    );
  }

  Widget _stSmall() => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: const BoxDecoration(color: _chip, shape: BoxShape.circle),
        child: const Text('📊', style: TextStyle(fontSize: 22)),
      ),
      const SizedBox(height: 4),
      FittedBox(
        child: Text('125 ${'unit_million'.tr}',
            style: const TextStyle(color: _accent, fontSize: 22, fontWeight: FontWeight.w800)),
      ),
      Text('wg_balance'.tr, style: const TextStyle(color: _text2, fontSize: 12)),
    ],
  );

  Widget _stMedium() {
    Widget line(String sym, Color c, String label, String v) => Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Row(
        children: [
          Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: _chip, shape: BoxShape.circle),
            child: Text(sym, style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(color: _text2, fontSize: 12)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(v,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: _text, fontWeight: FontWeight.w800, fontSize: 13)),
          ),
        ],
      ),
    );
    return Row(
      children: [
        Expanded(
          flex: 135,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('wg_stats_title'.tr, style: const TextStyle(color: _text, fontWeight: FontWeight.w800, fontSize: 14)),
              line('↑', const Color(0xFF23A566), 'wg_in'.tr, '128.500.000 đ'),
              line('↓', const Color(0xFFE0457B), 'wg_out'.tr, '3.500.000 đ'),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 100,
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(16)),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('wg_balance'.tr, style: const TextStyle(color: _text2, fontSize: 12)),
                const FittedBox(
                  child: Text('125.000.000 đ',
                      style: TextStyle(color: _accent, fontSize: 18, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
