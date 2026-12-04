import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controller/event_controller.dart';
import '../../models/data_models/gift_event.dart';
import '../../repository/gift_filter.dart';
import '../../utils/date_fmt.dart';
import '../../values/app_colors.dart';
import '../../values/route_name.dart';
import '../common_components/components.dart';
import '../common_components/illustrations.dart';
import '../common_components/ui_kit.dart';

/// Hành động trong sheet "Tùy chọn" của màn Danh sách.
enum GiftOption { sort, export, refresh, guide }

/// Khung bottom sheet chung: tiêu đề có icon + nút đóng.
class _SheetFrame extends StatelessWidget {
  const _SheetFrame({required this.icon, required this.title, required this.child, this.footer});
  final IconData icon;
  final String title;
  final Widget child;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.88),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 10, 8),
            child: Row(
              children: [
                Icon(icon, color: AppColors.primary, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                ),
                IconButton(
                  tooltip: 'close'.tr,
                  icon: const Icon(Icons.close_rounded),
                  onPressed: Get.back,
                ),
              ],
            ),
          ),
          Flexible(child: child),
          if (footer != null) footer!,
        ],
      ),
    ),
  );
}

const _sheetShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
);

/// Sheet "Tùy chọn": sắp xếp, xuất Excel, làm mới, hướng dẫn.
Future<GiftOption?> showGiftOptionsSheet({required bool hasData}) {
  Widget row(IconData i, String t, GiftOption v, {String? sub, bool enabled = true}) => Opacity(
    opacity: enabled ? 1 : 0.5,
    child: InkWell(
      onTap: enabled ? () => Get.back(result: v) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          children: [
            Icon(i, color: enabled ? AppColors.primary : AppColors.textSecondary),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  if (sub != null)
                    Text(sub, style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                ],
              ),
            ),
            if (enabled) Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
          ],
        ),
      ),
    ),
  );

  return Get.bottomSheet<GiftOption>(
    _SheetFrame(
      icon: Icons.tune_rounded,
      title: 'opt_title'.tr,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: 14),
        children: [
          row(Icons.swap_vert_rounded, 'opt_sort'.tr, GiftOption.sort),
          row(
            Icons.table_view_rounded,
            'opt_export'.tr,
            GiftOption.export,
            sub: hasData ? null : 'opt_export_empty'.tr,
            enabled: hasData,
          ),
          row(Icons.refresh_rounded, 'opt_refresh'.tr, GiftOption.refresh),
          row(Icons.help_outline_rounded, 'opt_guide'.tr, GiftOption.guide),
        ],
      ),
    ),
    backgroundColor: AppColors.surface,
    shape: _sheetShape,
  );
}

/// Sheet "Sắp xếp danh sách": chọn một kiểu rồi bấm Áp dụng.
Future<GiftSort?> showGiftSortSheet(GiftSort current) {
  var picked = current;
  final options = <(GiftSort, IconData, String)>[
    (GiftSort.newest, Icons.schedule_rounded, 'sort_newest'.tr),
    (GiftSort.oldest, Icons.history_rounded, 'sort_oldest'.tr),
    (GiftSort.amountDesc, Icons.arrow_downward_rounded, 'sort_amount_desc'.tr),
    (GiftSort.amountAsc, Icons.arrow_upward_rounded, 'sort_amount_asc'.tr),
    (GiftSort.nameAsc, Icons.sort_by_alpha_rounded, 'sort_name'.tr),
    (GiftSort.nameDesc, Icons.sort_by_alpha_rounded, 'sort_name_desc'.tr),
  ];
  return Get.bottomSheet<GiftSort>(
    StatefulBuilder(
      builder: (ctx, setState) => _SheetFrame(
        icon: Icons.swap_vert_rounded,
        title: 'sort_title'.tr,
        footer: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: PrimaryButton(
            label: 'filter_apply'.tr,
            icon: Icons.check_rounded,
            onPressed: () => Get.back(result: picked),
          ),
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          children: [
            for (final o in options)
              Container(
                margin: const EdgeInsets.only(bottom: 4),
                decoration: BoxDecoration(
                  color: picked == o.$1 ? AppColors.chip : Colors.transparent,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => setState(() => picked = o.$1),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                    child: Row(
                      children: [
                        Icon(
                          picked == o.$1
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_off_rounded,
                          color: picked == o.$1 ? AppColors.primary : AppColors.textSecondary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            o.$3,
                            style: TextStyle(
                              fontWeight: picked == o.$1 ? FontWeight.w800 : FontWeight.w600,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        Icon(o.$2, color: AppColors.textSecondary, size: 20),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
    backgroundColor: AppColors.surface,
    shape: _sheetShape,
    isScrollControlled: true,
  );
}

/// Hướng dẫn sử dụng nhanh màn Danh sách.
Future<void> showGiftGuide() => Get.bottomSheet<void>(
  _SheetFrame(
    icon: Icons.help_outline_rounded,
    title: 'guide_title'.tr,
    child: ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      children: [
        for (final k in const ['guide_1', 'guide_2', 'guide_3', 'guide_4'])
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.check_circle_rounded, color: AppColors.primary, size: 20),
                const SizedBox(width: 10),
                Expanded(child: Text(k.tr, style: const TextStyle(height: 1.4, fontSize: 14))),
              ],
            ),
          ),
      ],
    ),
  ),
  backgroundColor: AppColors.surface,
  shape: _sheetShape,
  isScrollControlled: true,
);

/// Sheet "Đổi sự kiện": chọn sự kiện hiện hành (được ghim, BR-43) hoặc tạo sự kiện mới.
Future<void> showEventSwitcherSheet() {
  final ec = Get.find<EventController>();
  final now = DateTime.now();
  return Get.bottomSheet<void>(
    SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: Get.height * 0.8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10),
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 2),
              child: Text(
                'gifts_switch_event'.tr,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Text(
                'gifts_switch_event_sub'.tr,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13.5),
              ),
            ),
            Flexible(
              child: Obx(() {
                final activeId = ec.active.value?.id;
                return ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  children: [
                    for (final e in ec.events)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _EventPickTile(
                          event: e,
                          selected: e.id == activeId,
                          phase: phaseStyle(e.phaseOn(now)),
                          onTap: () async {
                            await ec.setActive(e.id);
                            Get.back<void>();
                          },
                        ),
                      ),
                  ],
                );
              }),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: SecondaryButton(
                label: 'event_create'.tr,
                icon: Icons.add_rounded,
                onPressed: () {
                  Get.back<void>();
                  Get.toNamed<void>(RouteName.eventEdit);
                },
              ),
            ),
          ],
        ),
      ),
    ),
    backgroundColor: AppColors.surface,
    shape: _sheetShape,
    isScrollControlled: true,
  );
}

class _EventPickTile extends StatelessWidget {
  const _EventPickTile({
    required this.event,
    required this.selected,
    required this.phase,
    required this.onTap,
  });
  final GiftEvent event;
  final bool selected;
  final ({String label, Color color, Color bg}) phase;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: selected ? AppColors.chip : AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: selected ? AppColors.primary : AppColors.border,
          width: selected ? 1.6 : 1,
        ),
      ),
      child: Row(
        children: [
          EventThumb(type: event.type, size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        DateFmt.display(event.eventDate),
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusPill(label: phase.label, color: phase.color, bg: phase.bg),
                  ],
                ),
              ],
            ),
          ),
          Icon(
            selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
            color: selected ? AppColors.primary : AppColors.border,
          ),
        ],
      ),
    ),
  );
}

/// Lựa chọn trong menu "+" của tab Danh sách.
enum GiftAddAction { voice, scan, quick }

/// Menu "+": nền mờ, 3 lựa chọn (Giọng nói, AI Scan, Nhập nhanh), nút "X" đúng chỗ nút "+".
Future<GiftAddAction?> showGiftAddMenu() => Get.generalDialog<GiftAddAction>(
  barrierDismissible: true,
  barrierLabel: 'close'.tr,
  barrierColor: Colors.black.withValues(alpha: 0.5),
  transitionDuration: const Duration(milliseconds: 180),
  pageBuilder: (ctx, a, b) => const _GiftAddMenu(),
  transitionBuilder: (ctx, anim, _, child) =>
      FadeTransition(opacity: anim, child: child),
);

class _GiftAddMenu extends StatelessWidget {
  const _GiftAddMenu();

  @override
  Widget build(BuildContext context) {
    Widget item(IconData i, String t, String s, GiftAddAction v) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.surface,
        elevation: 4,
        shadowColor: AppColors.primary.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () => Get.back<GiftAddAction>(result: v),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 22, 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(color: AppColors.chip, shape: BoxShape.circle),
                  child: Icon(i, color: AppColors.primary),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(t, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      Text(s, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          Positioned(
            right: 16,
            left: 56,
            bottom: 178 + 58 + 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                item(Icons.mic_rounded, 'gift_menu_voice'.tr, 'gift_menu_voice_sub'.tr, GiftAddAction.voice),
                item(Icons.document_scanner_outlined, 'gift_menu_scan'.tr, 'gift_menu_scan_sub'.tr, GiftAddAction.scan),
                item(Icons.add_rounded, 'gift_menu_quick'.tr, 'gift_menu_quick_sub'.tr, GiftAddAction.quick),
              ],
            ),
          ),
          Positioned(
            right: 16,
            bottom: 178,
            child: AddFab(icon: Icons.close_rounded, onTap: Get.back),
          ),
        ],
      ),
    );
  }
}

/// Màn trống của Danh sách: minh hoạ + 3 cách thêm phong bì đầu tiên.
class GiftsEmptyState extends StatelessWidget {
  const GiftsEmptyState({
    super.key,
    required this.onVoice,
    required this.onManual,
    required this.onScan,
  });
  final VoidCallback onVoice;
  final VoidCallback onManual;
  final VoidCallback onScan;

  @override
  Widget build(BuildContext context) {
    Widget option(IconData icon, Color tint, Color bg, String title, String sub, VoidCallback onTap) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: SoftCard(
            onTap: onTap,
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
                  child: Icon(icon, color: tint),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      Text(sub, style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
              ],
            ),
          ),
        );

    return Column(
      children: [
        const SizedBox(height: 6),
        const EnvelopeArt(size: 130),
        const SizedBox(height: 10),
        Text(
          'gifts_empty_title'.tr,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'gifts_empty_msg'.tr,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, height: 1.4),
          ),
        ),
        const SizedBox(height: 16),
        option(Icons.mic_rounded, const Color(0xFFE0457B), const Color(0xFFFFE7F1), 'gifts_empty_voice'.tr,
            'gifts_empty_voice_sub'.tr, onVoice),
        option(Icons.edit_rounded, AppColors.primary, AppColors.chip, 'gifts_empty_manual'.tr,
            'gifts_empty_manual_sub'.tr, onManual),
        option(Icons.document_scanner_outlined, const Color(0xFF3A6FE0), const Color(0xFFDDEBFF),
            'gifts_empty_scan'.tr, 'gifts_empty_scan_sub'.tr, onScan),
        const SizedBox(height: 6),
        PrimaryButton(label: 'gifts_empty_cta'.tr, icon: Icons.add_rounded, onPressed: onManual),
      ],
    );
  }
}
