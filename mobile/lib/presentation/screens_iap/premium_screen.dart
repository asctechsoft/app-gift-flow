import 'package:asc_common/asc_common.dart';
import '../../services/application/legal_links.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../configs/ads_config.dart';
import '../../configs/app_figs.dart';
import '../../services/application/app_ads.dart';
import '../../services/application/billing_service.dart';
import '../../services/application/plan_service.dart';
import '../../utils/analytics.dart';
import '../../utils/toast_utils.dart';
import '../../values/app_colors.dart';
import '../../values/route_name.dart';
import '../common_components/components.dart';
import 'iap_video_header.dart';

/// Màn chọn gói + thanh toán Google Play Billing (đăng ký tháng). Server xác minh giao dịch rồi cấp gói. (F-15)
/// Bản dev/alpha không có sản phẩm trên Play -> dùng gói demo (không tính tiền) để test giao diện.
class PremiumScreen extends StatefulWidget {
  const PremiumScreen({super.key});

  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _Plan {
  const _Plan(this.id, this.titleKey, this.price, this.unitKey, this.subKey,
      {this.badgeKey});
  final String id;
  final String titleKey;
  final String price;
  final String unitKey;
  final String subKey;
  final String? badgeKey;
}

class _PremiumScreenState extends State<PremiumScreen> {
  // Ba gói theo BR-47: Free (dùng thử 20 ngày), Basic (có ads) và Pro (không ads).
  static const _plans = [
    _Plan('free', 'iap_plan_free', '0đ', 'iap_unit_month', 'iap_free_sub'),
    _Plan('basic', 'iap_plan_basic', '39.000đ', 'iap_unit_month',
        'iap_basic_sub'),
    _Plan('pro', 'iap_plan_pro', '69.000đ', 'iap_unit_month', 'iap_pro_sub',
        badgeKey: 'iap_best'),
  ];

  /// Quyền lợi từng gói (BR-47): (1 = có, 0 = không/hạn chế, khoá chuỗi, tham số số lượng nếu có).
  /// Cả 3 gói đều đủ tính năng, chỉ khác hạn mức và quảng cáo.
  static const _features = <String, List<(int, String, String?)>>{
    'free': [
      (0, 'iap_f_ads_on', null),
      (1, 'iap_f_env_n', '30'),
      (1, 'iap_f_scan_n', '5'),
      (1, 'iap_f_voice_n', '15'),
    ],
    'basic': [
      (0, 'iap_f_ads_on', null),
      (1, 'iap_f_env_n', '150'),
      (1, 'iap_f_scan_n', '10'),
      (1, 'iap_f_voice_n', '30'),
    ],
    'pro': [
      (1, 'iap_f_ads_off', null),
      (1, 'iap_f_env_n', '500'),
      (1, 'iap_f_scan_n', '30'),
      (1, 'iap_f_voice_unl', null),
    ],
  };

  /// Chiều cao phần video theo bề ngang màn hình (chưa tính vùng status bar).
  static const _videoRatio = 0.64;
  static const _waveHeight = 60.0;

  /// Mở từ luồng onboarding: đóng màn này thì sang màn `next` (Đăng nhập) thay vì quay lại.
  String? get _next {
    final a = Get.arguments;
    return a is Map && a['next'] is String ? a['next'] as String : null;
  }

  /// Nơi mở màn Premium (truyền qua arguments {'source': ...}); mặc định 'unknown'.
  String get _source {
    final a = Get.arguments;
    return a is Map && a['source'] is String ? a['source'] as String : 'unknown';
  }

  void _close() {
    Analytics.premiumClose();
    final n = _next;
    if (n != null) {
      // Đóng Premium trong luồng onboarding: native toàn màn hình (FSN_open; bỏ qua nếu ads tắt) rồi sang bước kế.
      AppAds.pushFullScreenNative(
        context,
        adUnitId: AdsConfig.openFullScreenNativeAdUnitId,
        onContinue: () => Get.offAllNamed(n),
      );
    } else {
      Get.back();
    }
  }

  late String _selected = 'pro';
  late String _owned = PlanService.plan;

  Worker? _outcomeWorker;
  Worker? _busyWorker;

  @override
  void initState() {
    super.initState();
    Analytics.premiumView(_source);
    BillingService.lastOutcome.value = null;
    _outcomeWorker = ever<PurchaseOutcome?>(BillingService.lastOutcome, _onOutcome);
    _busyWorker = ever<bool>(BillingService.busy, (_) {
      if (mounted) setState(() {});
    });
    BillingService.init().then((_) {
      if (mounted) setState(() {}); // có giá thật từ Play
    });
    PlanService.syncFromServer().then((_) {
      if (mounted) setState(() => _owned = PlanService.plan);
    });
  }

  @override
  void dispose() {
    _outcomeWorker?.dispose();
    _busyWorker?.dispose();
    super.dispose();
  }

  void _onOutcome(PurchaseOutcome? o) {
    if (!mounted || o == null) return;
    switch (o) {
      case PurchaseOutcome.success:
        setState(() => _owned = PlanService.plan);
        Toast.show('iap_success'.tr);
      case PurchaseOutcome.cancelled:
        Toast.show('iap_cancelled'.tr);
      case PurchaseOutcome.pending:
        Toast.show('iap_pending'.tr);
      case PurchaseOutcome.failed:
        Toast.show('iap_failed'.tr);
    }
  }

  bool _busy = false;

  /// Giá theo store nếu có, không thì giá mặc định của UI.
  String _price(_Plan p) => BillingService.priceOf(p.id) ?? p.price;

  Color get _cream =>
      AppColors.dark ? AppColors.background : const Color(0xFFFFF4EF);

  Future<void> _buy() async {
    if (_selected == PlanService.free) {
      // Về Free = huỷ đăng ký trên Google Play (gói tự về Free khi hết kỳ).
      await BillingService.manageSubscription();
      return;
    }
    if (BillingService.available) {
      await BillingService.buy(_selected); // kết quả về qua _onOutcome
      return;
    }
    if (!AppFigs.isProduct) {
      // Bản test chưa có sản phẩm trên Play: gói demo, không tính tiền.
      setState(() => _busy = true);
      await PlanService.setDemoPlan(_selected);
      if (!mounted) return;
      setState(() {
        _owned = _selected;
        _busy = false;
      });
      Toast.show('iap_demo_done'.tr);
      return;
    }
    Toast.show('iap_store_unavailable'.tr);
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final width = mq.size.width;
    final top = mq.padding.top;
    final headerH = width * _videoRatio + top;
    final owned = _plans.where((p) => p.id == _owned).firstOrNull;
    return PopScope(
      canPop: _next == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        backgroundColor: _cream,
        body: Stack(
          children: [
            Padding(
              padding: EdgeInsets.only(bottom: mq.padding.bottom + 12),
              child: Column(
                children: [
                  SizedBox(
                    height: headerH,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        const IapVideoHeader(),
                        // Viền dưới video lượn sóng nhiều lớp + bóng đổ mềm.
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
                  // Không cuộn: nếu màn thấp thì thu nhỏ nội dung cho vừa.
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.topCenter,
                        child:
                            SizedBox(width: width - 40, child: _content(owned)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              top: top + 8,
              right: 16,
              child: AppTouchable(borderRadius: BorderRadius.circular(60), 
                onTap: _close,
                child: Semantics(
                  button: true,
                  label: 'back'.tr,
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.9),
                      shape: BoxShape.circle,
                      boxShadow: const [
                        BoxShadow(
                            color: Color(0x26000000),
                            blurRadius: 10,
                            offset: Offset(0, 3))
                      ],
                    ),
                    child: const Icon(Icons.close_rounded,
                        color: Color(0xFF3B0A57), size: 24),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _content(_Plan? owned) {
    final titleColor =
        AppColors.dark ? AppColors.text : const Color(0xFF3B0A57);
    return Column(
      children: [
        // Tên gói theo gói đang chọn: Gift Voice Free / Basic / Pro.
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: Text(
            'Gift Voice ${_selected[0].toUpperCase()}${_selected.substring(1)}',
            key: ValueKey(_selected),
            textAlign: TextAlign.center,
            style: TextStyle(
                fontFamily: 'serif',
                fontSize: 32,
                fontWeight: FontWeight.w800,
                color: titleColor,
                height: 1.1),
          ),
        ),
        const SizedBox(height: 2),
        CustomPaint(
            size: const Size(150, 10),
            painter: _SwooshPainter(AppColors.accent)),
        const SizedBox(height: 6),
        Text(
          'iap_tagline'.tr,
          textAlign: TextAlign.center,
          style: TextStyle(
              fontSize: 14,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < _plans.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(child: _planTile(_plans[i])),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        _featureCard(),
        const SizedBox(height: 14),
        if (owned != null && owned.id != PlanService.free)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'iap_owned'.trParams({'args1': owned.titleKey.tr}),
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w800,
                  fontSize: 13),
            ),
          ),
        SizedBox(
          width: double.infinity,
          child: PrimaryButton(
            label: _owned == _selected ? 'iap_current'.tr : 'iap_continue'.tr,
            loading: _busy || BillingService.busy.value,
            radius: 30,
            onPressed: _owned == _selected ? null : _buy,
          ),
        ),
        const SizedBox(height: 6),
        if (_owned != PlanService.free)
          TextButton(
              onPressed: () {
                Analytics.buttonTap('premium', 'manage');
                BillingService.manageSubscription();
              },
              child:
                  Text('iap_manage'.tr, style: const TextStyle(fontSize: 13))),
        TextButton(
            onPressed: BillingService.restore,
            child: Text('iap_restore'.tr, style: const TextStyle(fontSize: 13))),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _linkText('terms_title'.tr, RouteName.terms),
            Text('  ·  ',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                Analytics.legalOpen('privacy');
                openPrivacyPolicy();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text('privacy_title'.tr,
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text('iap_terms'.tr,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 10.5)),
      ],
    );
  }

  Widget _linkText(String text, String route) => AppTouchable(borderRadius: BorderRadius.circular(22), onTap: () {
          Analytics.legalOpen(route == RouteName.terms ? 'terms' : 'privacy');
          Get.toNamed(route);
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(text,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
        ),
      );

  /// Danh sách quyền lợi của gói đang chọn (BR-47): người dùng thấy ngay Basic có gì, Pro có gì.
  /// Thẻ quyền lợi: vẽ đủ nội dung của mọi gói chồng lên nhau, chỉ hiện gói đang chọn.
  /// Chiều cao = gói cao nhất nên bấm đổi tab không làm cả màn co/giãn khác nhau.
  Widget _featureCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.08),
              blurRadius: 14,
              offset: const Offset(0, 5))
        ],
      ),
      child: Stack(
        children: [
          for (final p in _plans)
            Visibility(
              visible: p.id == _selected,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: _featureBody(p),
            ),
        ],
      ),
    );
  }

  Widget _featureBody(_Plan plan) {
    final items = _features[plan.id] ?? const [];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'iap_compare_title'.trParams({'args1': plan.titleKey.tr}),
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        for (final f in items)
          _featureRow(f.$1, f.$3 == null ? f.$2.tr : f.$2.trParams({'args1': f.$3!})),
        if (plan.id == PlanService.free && _owned == PlanService.free)
          Obx(() {
            PlanService.aiPhotoLeft.value; // cập nhật sau khi đồng bộ /me
            final d = PlanService.trialDaysLeft;
            if (d == null) return const SizedBox.shrink();
            return d <= 0
                ? _featureRow(2, 'iap_trial_ended'.tr)
                : _featureRow(2, 'iap_trial_left'.trParams({'args1': '$d'}));
          }),
        if (plan.id == _owned)
          Obx(() {
            final p = PlanService.aiPhotoLeft.value;
            final v = PlanService.aiVoiceLeft.value;
            final unl = PlanService.aiVoiceUnlimited.value;
            if (p == null || (v == null && !unl)) return const SizedBox.shrink();
            return unl
                ? _featureRow(1, 'iap_quota_left_unl'.trParams({'args1': '$p'}))
                : _featureRow(1, 'iap_quota_left'.trParams({'args1': '$p', 'args2': '$v'}));
          }),
      ],
    );
  }

  Widget _featureRow(int kind, String text) {
    final icon = switch (kind) {
      1 => Icons.check_circle_rounded,
      2 => Icons.info_outline_rounded,
      _ => Icons.remove_circle_outline_rounded,
    };
    final color = switch (kind) {
      1 => AppColors.primary,
      2 => AppColors.textSecondary,
      _ => AppColors.textSecondary.withValues(alpha: 0.8),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                height: 1.3,
                fontWeight: kind == 1 ? FontWeight.w700 : FontWeight.w500,
                color: kind == 1 ? null : AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _planTile(_Plan p) {
    final on = _selected == p.id;
    return AppTouchable(borderRadius: BorderRadius.circular(20), 
      onTap: () {
        if (_selected != p.id) Analytics.premiumPlanSelect(p.id);
        setState(() => _selected = p.id);
      },
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.passthrough,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(14, 14, 12, 12),
            decoration: BoxDecoration(
              color: on
                  ? AppColors.chip
                  : AppColors.surface.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color: on ? AppColors.primary : AppColors.border,
                  width: on ? 2 : 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(p.titleKey.tr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(_price(p),
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w800)),
                      const SizedBox(width: 3),
                      Text(p.unitKey.tr,
                          style: TextStyle(
                              fontSize: 11.5, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Text(p.subKey.tr,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 10.5, color: AppColors.textSecondary)),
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
                decoration: const BoxDecoration(
                    color: AppColors.primary, shape: BoxShape.circle),
                child: const Icon(Icons.check_rounded,
                    color: Colors.white, size: 15),
              ),
            ),
          if (p.badgeKey != null)
            Positioned(
              top: -10,
              left: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                    gradient: AppColors.primaryGradient,
                    borderRadius: BorderRadius.circular(8)),
                child: Text(p.badgeKey!.tr,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800)),
              ),
            ),
        ],
      ),
    );
  }
}

/// Viền dưới video: hai lớp sóng (lớp mờ phía sau, lớp màu nền phía trước) và bóng đổ
/// mềm trên đường cong để tạo cảm giác nổi, lượn sóng.
class _WavePainter extends CustomPainter {
  const _WavePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final back = Path()
      ..moveTo(0, h * 0.30)
      ..cubicTo(w * 0.25, h * 0.85, w * 0.5, h * 0.0, w * 0.78, h * 0.28)
      ..cubicTo(w * 0.9, h * 0.42, w * 0.96, h * 0.18, w, h * 0.05)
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
    // Bóng đổ: bản sao của lớp trước, dịch lên và làm mờ, vẽ trước lớp màu nền.
    canvas.save();
    canvas.translate(0, -5);
    canvas.drawPath(
      front,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.28)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    canvas.restore();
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
      ..quadraticBezierTo(
          size.width * 0.5, -size.height * 0.2, size.width, size.height * 0.45);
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
