import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../configs/pref_const.dart';
import '../../configs/pref_defaults.dart';
import '../../services/storage/pref_store.dart';
import '../../utils/toast_utils.dart';
import '../../values/app_colors.dart';
import '../../values/route_name.dart';
import '../common_components/components.dart';
import 'iap_video_header.dart';

/// Màn IAP DEMO (chưa nối Google Play Billing): giao diện gói Pro để duyệt luồng mua.
/// Bấm "Tiếp tục" chỉ lưu gói giả lập trên máy, không tính tiền. (F-15)
class PremiumScreen extends StatefulWidget {
  const PremiumScreen({super.key});

  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _Plan {
  const _Plan(this.id, this.titleKey, this.price, this.unitKey, this.subKey, {this.badgeKey});
  final String id;
  final String titleKey;
  final String price;
  final String unitKey;
  final String subKey;
  final String? badgeKey;
}

class _PremiumScreenState extends State<PremiumScreen> {
  // Gói tháng đứng trước gói năm (theo thiết kế).
  static const _plans = [
    _Plan('monthly', 'iap_plan_month', '59.000đ', 'iap_unit_month', 'iap_per_month'),
    _Plan('yearly', 'iap_plan_year', '399.000đ', 'iap_unit_year', 'iap_per_year', badgeKey: 'iap_best'),
  ];
  static const _perks = [
    (Icons.event_available_rounded, 'iap_perk_event'),
    (Icons.mic_rounded, 'iap_perk_voice'),
    (Icons.insert_chart_rounded, 'iap_perk_stats'),
  ];

  /// Chiều cao phần video theo bề ngang màn hình (chưa tính vùng status bar).
  static const _videoRatio = 0.64;
  static const _waveHeight = 46.0;

  late String _selected = 'yearly';
  late String _owned = _knownPlan(PrefStore.getString(PrefConst.iapDemoPlan, PrefDefaults.iapDemoPlan));
  bool _busy = false;

  /// Gói demo cũ (vd. "lifetime") không còn trong danh sách thì coi như chưa mua.
  static String _knownPlan(String id) => _plans.any((p) => p.id == id) ? id : '';

  Color get _cream => AppColors.dark ? AppColors.background : const Color(0xFFFFF4EF);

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
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final width = mq.size.width;
    final top = mq.padding.top;
    final headerH = width * _videoRatio + top;
    final owned = _plans.where((p) => p.id == _owned).firstOrNull;
    return Scaffold(
      backgroundColor: _cream,
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: EdgeInsets.only(bottom: mq.padding.bottom + 16),
            child: Column(
              children: [
                SizedBox(
                  height: headerH,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      const IapVideoHeader(),
                      // Sóng che viền dưới của video.
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: -1,
                        height: _waveHeight,
                        child: CustomPaint(painter: _WavePainter(_cream)),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: _content(owned),
                ),
              ],
            ),
          ),
          Positioned(
            top: top + 8,
            right: 16,
            child: GestureDetector(
              onTap: () => Get.back(),
              child: Semantics(
                button: true,
                label: 'back'.tr,
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.9),
                    shape: BoxShape.circle,
                    boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 10, offset: Offset(0, 3))],
                  ),
                  child: const Icon(Icons.close_rounded, color: Color(0xFF3B0A57), size: 24),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(_Plan? owned) {
    final titleColor = AppColors.dark ? AppColors.text : const Color(0xFF3B0A57);
    return Column(
      children: [
        Text(
          'GiftFlow Pro',
          textAlign: TextAlign.center,
          style: TextStyle(fontFamily: 'serif', fontSize: 32, fontWeight: FontWeight.w800, color: titleColor, height: 1.1),
        ),
        const SizedBox(height: 2),
        CustomPaint(size: const Size(150, 10), painter: _SwooshPainter(AppColors.accent)),
        const SizedBox(height: 6),
        Text(
          'iap_tagline'.tr,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, color: AppColors.textSecondary, fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 16),
        for (final p in _perks) _perkTile(p.$1, p.$2.tr),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < _plans.length; i++) ...[
                  if (i > 0) const SizedBox(width: 12),
                  Expanded(child: _planTile(_plans[i])),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (owned != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'iap_owned'.trParams({'args1': owned.titleKey.tr}),
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w800, fontSize: 13),
            ),
          ),
        SizedBox(
          width: double.infinity,
          child: PrimaryButton(
            label: _owned == _selected ? 'iap_current'.tr : 'iap_continue'.tr,
            loading: _busy,
            radius: 30,
            onPressed: _owned == _selected ? null : _buy,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TextButton(
              onPressed: _restore,
              child: Text(
                'iap_restore'.tr,
                style: TextStyle(
                  fontSize: 13,
                  color: titleColor,
                  decoration: TextDecoration.underline,
                  decorationColor: AppColors.primary,
                ),
              ),
            ),
            if (_owned.isNotEmpty) TextButton(onPressed: _reset, child: Text('iap_reset'.tr, style: const TextStyle(fontSize: 13))),
          ],
        ),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _linkText('terms_title'.tr, RouteName.terms),
            Text('  ·  ', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
            _linkText('privacy_title'.tr, RouteName.privacy),
          ],
        ),
        const SizedBox(height: 10),
        Text('iap_terms'.tr, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary, fontSize: 10.5)),
        const SizedBox(height: 4),
        Text('iap_demo_note'.tr, textAlign: TextAlign.center, style: TextStyle(color: AppColors.primary, fontSize: 10.5, fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _linkText(String text, String route) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => Get.toNamed(route),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(text, style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
    ),
  );

  Widget _perkTile(IconData icon, String text) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
    decoration: BoxDecoration(
      color: AppColors.surface.withValues(alpha: 0.8),
      borderRadius: BorderRadius.circular(22),
      boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: 0.08), blurRadius: 14, offset: const Offset(0, 5))],
    ),
    child: Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            gradient: LinearGradient(
              colors: [AppColors.chip, AppColors.accent.withValues(alpha: 0.35)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Icon(icon, color: AppColors.primary, size: 22),
        ),
        const SizedBox(width: 14),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700))),
      ],
    ),
  );

  Widget _planTile(_Plan p) {
    final on = _selected == p.id;
    return GestureDetector(
      onTap: () => setState(() => _selected = p.id),
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.passthrough,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(14, 14, 12, 12),
            decoration: BoxDecoration(
              color: on ? AppColors.chip : AppColors.surface.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: on ? AppColors.primary : AppColors.border, width: on ? 2 : 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(p.titleKey.tr, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(p.price, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                      const SizedBox(width: 3),
                      Text(p.unitKey.tr, style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Text(p.subKey.tr, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
              ],
            ),
          ),
          if (on)
            Positioned(
              top: 10,
              right: 10,
              child: Container(
                width: 22,
                height: 22,
                decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                child: const Icon(Icons.check_rounded, color: Colors.white, size: 15),
              ),
            ),
          if (p.badgeKey != null)
            Positioned(
              top: -10,
              left: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(gradient: AppColors.primaryGradient, borderRadius: BorderRadius.circular(8)),
                child: Text(p.badgeKey!.tr, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800)),
              ),
            ),
        ],
      ),
    );
  }
}

/// Hai lớp sóng ở đáy video: lớp mờ phía sau, lớp màu nền phía trước (che viền video).
class _WavePainter extends CustomPainter {
  const _WavePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final back = Path()
      ..moveTo(0, h * 0.35)
      ..cubicTo(w * 0.25, h * 0.85, w * 0.5, h * 0.05, w * 0.78, h * 0.3)
      ..cubicTo(w * 0.9, h * 0.42, w * 0.96, h * 0.2, w, h * 0.08)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(back, Paint()..color = color.withValues(alpha: 0.5));
    final front = Path()
      ..moveTo(0, h * 0.62)
      ..cubicTo(w * 0.2, h * 0.2, w * 0.42, h * 0.95, w * 0.68, h * 0.62)
      ..cubicTo(w * 0.82, h * 0.45, w * 0.92, h * 0.5, w, h * 0.34)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(front, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.color != color;
}

/// Nét lượn nhỏ gạch chân tiêu đề.
class _SwooshPainter extends CustomPainter {
  const _SwooshPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, size.height * 0.7)
      ..quadraticBezierTo(size.width * 0.5, -size.height * 0.2, size.width, size.height * 0.45);
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_SwooshPainter old) => old.color != color;
}
