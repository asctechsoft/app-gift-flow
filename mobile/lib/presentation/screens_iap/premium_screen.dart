import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../configs/pref_const.dart';
import '../../configs/pref_defaults.dart';
import '../../services/storage/pref_store.dart';
import '../../utils/toast_utils.dart';
import '../../values/app_colors.dart';
import '../common_components/components.dart';

/// Màn IAP DEMO (chưa nối Google Play Billing): giao diện gói Premium để duyệt
/// luồng mua. Bấm "Mua" chỉ lưu gói giả lập trên máy, không tính tiền.
class PremiumScreen extends StatefulWidget {
  const PremiumScreen({super.key});

  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _Plan {
  const _Plan(this.id, this.titleKey, this.price, this.subKey, {this.badgeKey});
  final String id;
  final String titleKey;
  final String price;
  final String subKey;
  final String? badgeKey;
}

class _PremiumScreenState extends State<PremiumScreen> {
  static const _plans = [
    _Plan('monthly', 'iap_plan_month', '49.000đ', 'iap_per_month'),
    _Plan('yearly', 'iap_plan_year', '399.000đ', 'iap_per_year', badgeKey: 'iap_best'),
    _Plan('lifetime', 'iap_plan_life', '899.000đ', 'iap_once'),
  ];
  static const _perks = [
    (Icons.auto_awesome_rounded, 'iap_perk_ai'),
    (Icons.cloud_done_rounded, 'iap_perk_sync'),
    (Icons.widgets_rounded, 'iap_perk_widget'),
    (Icons.file_download_rounded, 'iap_perk_export'),
    (Icons.block_rounded, 'iap_perk_noads'),
  ];

  late String _selected = 'yearly';
  late String _owned = PrefStore.getString(PrefConst.iapDemoPlan, PrefDefaults.iapDemoPlan);
  bool _busy = false;

  Future<void> _buy() async {
    setState(() => _busy = true);
    await Future<void>.delayed(const Duration(milliseconds: 900)); // giả lập thanh toán
    await PrefStore.setString(PrefConst.iapDemoPlan, _selected);
    if (!mounted) return;
    setState(() {
      _owned = _selected;
      _busy = false;
    });
    Toast.show('iap_demo_done'.tr);
  }

  Future<void> _restore() async {
    Toast.show(_owned.isEmpty ? 'iap_restore_none'.tr : 'iap_restore_ok'.tr);
  }

  Future<void> _reset() async {
    await PrefStore.remove(PrefConst.iapDemoPlan);
    if (mounted) setState(() => _owned = '');
  }

  @override
  Widget build(BuildContext context) => GradientScaffold(
    appBar: AppHeader(title: 'iap_title'.tr),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          Center(
            child: Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(gradient: AppColors.primaryGradient, shape: BoxShape.circle),
              child: const Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 52),
            ),
          ),
          const SizedBox(height: 14),
          Text('iap_headline'.tr, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('iap_sub'.tr, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: AppColors.chip, borderRadius: BorderRadius.circular(12)),
            child: Text('iap_demo_note'.tr, style: TextStyle(color: AppColors.primary, fontSize: 12.5, fontWeight: FontWeight.w600)),
          ),
          const SizedBox(height: 16),
          SoftCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                for (final p in _perks)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Icon(p.$1, color: AppColors.primary, size: 22),
                        const SizedBox(width: 12),
                        Expanded(child: Text(p.$2.tr, style: const TextStyle(fontWeight: FontWeight.w600))),
                        Icon(Icons.check_rounded, color: AppColors.primary, size: 20),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          for (final p in _plans) _planTile(p),
          const SizedBox(height: 12),
          if (_owned.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                'iap_owned'.trParams({'args1': _plans.firstWhere((p) => p.id == _owned).titleKey.tr}),
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w800),
              ),
            ),
          PrimaryButton(
            label: _owned == _selected ? 'iap_current'.tr : 'iap_buy'.tr,
            loading: _busy,
            onPressed: _owned == _selected ? null : _buy,
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton(onPressed: _restore, child: Text('iap_restore'.tr)),
              if (_owned.isNotEmpty) TextButton(onPressed: _reset, child: Text('iap_reset'.tr)),
            ],
          ),
          Text('iap_terms'.tr, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5)),
        ],
      ),
    ),
  );

  Widget _planTile(_Plan p) {
    final on = _selected == p.id;
    return GestureDetector(
      onTap: () => setState(() => _selected = p.id),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: on ? AppColors.primary : AppColors.border, width: on ? 1.8 : 1),
        ),
        child: Row(
          children: [
            Icon(on ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: on ? AppColors.primary : AppColors.textSecondary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(child: Text(p.titleKey.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
                      if (p.badgeKey != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(gradient: AppColors.primaryGradient, borderRadius: BorderRadius.circular(8)),
                          child: Text(p.badgeKey!.tr, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                        ),
                      ],
                    ],
                  ),
                  Text(p.subKey.tr, style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
                ],
              ),
            ),
            Text(p.price, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }
}
