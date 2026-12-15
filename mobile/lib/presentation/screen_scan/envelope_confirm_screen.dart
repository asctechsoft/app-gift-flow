import 'package:asc_common/asc_common.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../configs/currency_config.dart';
import '../../controller/envelope_scan_controller.dart';
import '../../controller/event_controller.dart';
import '../../controller/gift_controller.dart';
import '../../models/ui_models/gift_status.dart';
import '../../utils/money.dart';
import '../../utils/scan_crop.dart';
import '../../utils/analytics.dart';
import '../../utils/toast_utils.dart';
import '../../values/app_colors.dart';
import '../../values/route_name.dart';
import '../common_components/components.dart';
import '../common_components/dialogs.dart';
import '../common_components/money_input_formatter.dart';
import '../common_components/ui_kit.dart';
import '../screen_shell/shell_screen.dart';

/// Màn "Xác nhận ảnh": ảnh phong bì + công cụ xoay/lật, kết quả AI (tên) và form lưu vào danh sách.
/// AI đọc tên + gợi ý số tiền (nếu thấy); người dùng kiểm tra/sửa rồi mới lưu.
class EnvelopeConfirmScreen extends StatefulWidget {
  const EnvelopeConfirmScreen({super.key});

  @override
  State<EnvelopeConfirmScreen> createState() => _EnvelopeConfirmScreenState();
}

class _EnvelopeConfirmScreenState extends State<EnvelopeConfirmScreen> {
  final EnvelopeScanController _scan = Get.find<EnvelopeScanController>();
  final GiftController _gifts = Get.find<GiftController>();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _amount = TextEditingController();
  final TextEditingController _note = TextEditingController();
  final TextEditingController _rel = TextEditingController();
  String? _nameErr;
  String? _amountErr;
  bool _saving = false;

  /// Chuỗi số tiền AI điền sẵn; hiện ghi chú "AI gợi ý" chỉ khi người dùng chưa sửa.
  String? _aiAmountText;
  Worker? _w;

  @override
  void initState() {
    super.initState();
    _fill();
    // Mỗi lần AI trả kết quả mới (xoay/lật rồi đọc lại) điền lại tên + quan hệ gợi ý.
    _w = ever(_scan.resultVersion, (_) => _fill());
    _amount.addListener(() {
      if (_aiAmountText != null && mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _w?.dispose();
    _name.dispose();
    _amount.dispose();
    _note.dispose();
    _rel.dispose();
    super.dispose();
  }

  void _fill() {
    final r = _scan.result.value;
    if (r == null) return;
    setState(() {
      if (r.found) _name.text = r.bestName!;
      final g = (r.relationshipGuess ?? '').trim();
      if (g.isNotEmpty) {
        _rel.text = kRelationshipPresets
                .firstWhereOrNull((o) => o.toLowerCase() == g.toLowerCase()) ??
            g;
      }
      // Số tiền AI gợi ý: chỉ điền khi người dùng chưa nhập gì.
      final amt = r.amount;
      if (amt != null && _amount.text.trim().isEmpty) {
        _amount.text = Money.format(amt, symbol: false);
        _aiAmountText = _amount.text;
      }
    });
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final amount = Money.parse(_amount.text);
    setState(() {
      _nameErr = name.isEmpty ? 'err_name'.tr : null;
      _amountErr =
          (amount != null && amount > CurrencyConfig.maxAmount(Money.current))
              ? 'err_amount_max'.tr
              : null;
    });
    if (_nameErr != null || _amountErr != null) return;
    if (Get.find<EventController>().active.value == null) {
      Toast.show('need_event_first'.tr);
      return;
    }
    setState(() => _saving = true);
    try {
      if (amount != null && amount > 0) {
        final dups = await _gifts.duplicatesOf(name, amount);
        if (dups.isNotEmpty) {
          final keep = await confirmDialog(
            title: 'dup_title'.tr,
            message: 'dup_msg'.tr,
            confirmLabel: 'dup_keep'.tr,
          );
          if (!keep) return;
        }
        if (!await _gifts.ensureCapacity()) return;
        await _gifts.addManual(
          name: name,
          amount: amount,
          relationship: _rel.text.trim().isEmpty ? null : _rel.text.trim(),
          note: _note.text,
          warnings: dups.isNotEmpty ? const ['possible_duplicate'] : const [],
        );
        Analytics.scanConfirm();
        Analytics.giftAdd('scan');
        Toast.show('saved'.tr);
      } else {
        // Chưa có số tiền: lưu tên vào danh sách (chờ xác nhận) để nhập tiền sau.
        if (!await _gifts.ensureCapacity()) return;
        await _gifts.addNameOnly(
            name: name,
            relationship: _rel.text.trim().isEmpty ? null : _rel.text.trim(),
            note: _note.text);
        Toast.show('scan_saved_pending'.tr);
      }
      Get.find<ShellController>().go(2);
      Get.until((r) => r.settings.name == RouteName.shell || r.isFirst);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => GradientScaffold(
        appBar: AppHeader(title: 'scan_confirm_title'.tr),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    _image(),
                    const SizedBox(height: 10),
                    _tools(),
                    const SizedBox(height: 14),
                    _resultCard(),
                    const SizedBox(height: 12),
                    _noteField(),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: SecondaryButton(
                        label: 'scan_retake'.tr,
                        icon: Icons.photo_camera_outlined,
                        onPressed: () {
                          Analytics.buttonTap('scan', 'retake');
                          Get.back();
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 3,
                      child: PrimaryButton(
                        label: 'scan_save'.tr,
                        icon: Icons.check_rounded,
                        loading: _saving,
                        onPressed: _save,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  Widget _image() => Obx(() {
        final bytes = _scan.original.value;
        final turns = _scan.quarterTurns.value;
        final flip = _scan.flipped.value;
        // Ảnh camera đã cắt đúng khung quét (tỉ lệ ngang) -> vẽ đầy khung; ảnh thư viện giữ nguyên tỉ lệ.
        final framed = _scan.framed.value;
        final fill = framed && turns.isEven;
        final box = Container(
          height: framed ? null : 220,
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(22),
          ),
          // Viền vẽ ĐÈ lên ảnh (foreground): viền ở decoration bị ảnh che mất ở 4 góc bo.
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.primary, width: 2),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (bytes != null)
                Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..rotateZ(turns * math.pi / 2)
                    ..scaleByDouble(flip ? -1.0 : 1.0, 1.0, 1.0, 1.0),
                  child: Image.memory(
                    bytes,
                    fit: fill ? BoxFit.cover : BoxFit.contain,
                    gaplessPlayback: true,
                  ),
                ),
              if (_scan.busy.value)
                Container(
                  color: Colors.black54,
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(color: Colors.white),
                      const SizedBox(height: 10),
                      Text('scan_ai_reading'.tr,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
            ],
          ),
        );
        return framed
            ? AspectRatio(aspectRatio: kScanFrameRatio, child: box)
            : box;
      });

  Widget _tools() {
    Widget tool(IconData i, String slug, String label, VoidCallback onTap) =>
        Expanded(
          child: AppTouchable(
            borderRadius: BorderRadius.circular(14),
            onTap: _scan.busy.value
                ? null
                : () {
                    Analytics.buttonTap('scan', slug);
                    onTap();
                  },
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              margin: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  Icon(i, color: AppColors.primary, size: 22),
                  const SizedBox(height: 4),
                  Text(label,
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
          ),
        );
    return Obx(
      () => Row(
        children: [
          tool(Icons.auto_awesome_rounded, 'tool_read', 'scan_tool_read'.tr,
              _scan.process),
          tool(Icons.rotate_right_rounded, 'tool_rotate', 'scan_tool_rotate'.tr,
              _scan.rotate),
          tool(
              Icons.flip_rounded, 'tool_flip', 'scan_tool_flip'.tr, _scan.flip),
          tool(Icons.restart_alt_rounded, 'tool_reset', 'scan_tool_reset'.tr,
              _scan.resetTransforms),
        ],
      ),
    );
  }

  Widget _resultCard() => SoftCard(
        padding: const EdgeInsets.all(14),
        child: Obx(() {
          final r = _scan.result.value;
          final err = _scan.errorKey.value;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.auto_awesome_rounded,
                      color: AppColors.primary),
                  const SizedBox(width: 8),
                  Text('scan_result_title'.tr,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(width: 6),
                  const AiBadge(),
                ],
              ),
              if (err != null) ...[
                const SizedBox(height: 8),
                Text(err.tr,
                    style: TextStyle(color: AppColors.warning, fontSize: 12.5)),
              ] else if (r != null && !r.found && !_scan.busy.value) ...[
                const SizedBox(height: 8),
                Text('scan_not_found'.tr,
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12.5)),
              ] else if (r != null && !r.fromAi && r.found) ...[
                const SizedBox(height: 8),
                Text('scan_offline_hint'.tr,
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12.5)),
              ],
              FieldLabel('scan_f_name'.tr),
              IconField(
                controller: _name,
                icon: Icons.person_outline_rounded,
                hint: 'hint_guest'.tr,
                errorText: _nameErr,
              ),
              if (r != null && r.names.length > 1) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final n in r.names)
                      ActionChip(
                        label: Text(n.name),
                        onPressed: () {
                          Analytics.buttonTap('scan', 'name_suggestion');
                          setState(() => _name.text = n.name);
                        },
                        backgroundColor: AppColors.chip,
                        side: BorderSide.none,
                        labelStyle: const TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                            fontSize: 13),
                      ),
                  ],
                ),
              ],
              FieldLabel('scan_f_rel'.tr),
              IconField(
                controller: _rel,
                icon: Icons.diversity_3_rounded,
                hint: 'hint_relationship'.tr,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final o in kRelationshipPresets)
                    ActionChip(
                      label: Text(o),
                      onPressed: () {
                        Analytics.buttonTap('scan', 'relationship_chip');
                        setState(() => _rel.text = o);
                      },
                      backgroundColor: AppColors.chip,
                      side: BorderSide.none,
                      labelStyle: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                          fontSize: 13),
                    ),
                ],
              ),
              FieldLabel('scan_f_amount'.tr),
              IconField(
                controller: _amount,
                icon: Icons.payments_outlined,
                hint: 'scan_amount_hint'.tr,
                keyboardType: TextInputType.number,
                inputFormatters: [MoneyInputFormatter()],
                errorText: _amountErr,
                suffix: Padding(
                  padding: EdgeInsets.only(right: 16),
                  child: Center(
                      widthFactor: 1,
                      child: Text('currency_suffix'.tr,
                          style: const TextStyle(fontWeight: FontWeight.w800))),
                ),
              ),
              if (_aiAmountText != null && _amount.text == _aiAmountText)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('scan_amount_ai'.tr,
                      style: TextStyle(
                          color: AppColors.textSecondary, fontSize: 12)),
                )
              else if (r?.hasAmountText ?? false)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('scan_amount_seen'.tr,
                      style: TextStyle(
                          color: AppColors.textSecondary, fontSize: 12)),
                ),
            ],
          );
        }),
      );

  Widget _noteField() => SoftCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('scan_f_note'.tr,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            IconField(
              controller: _note,
              hint: 'hint_note'.tr,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
            ),
          ],
        ),
      );
}
