import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../repository/gift_filter.dart';
import '../../values/app_colors.dart';
import '../common_components/components.dart';
import '../common_components/illustrations.dart';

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
