import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../services/application/feedback_service.dart';
import '../../utils/analytics.dart';
import '../../utils/toast_utils.dart';
import '../../values/app_assets.dart';
import '../../values/app_colors.dart';
import '../common_components/components.dart';

/// Đánh giá app: chọn sao rồi "Đánh giá" (mở cửa hàng) / "Để sau". Mọi số sao
/// đều mở cửa hàng; chỉ ghi nhận "đã mở cửa hàng", không bao giờ "đã đánh giá".
Future<void> showRateAppDialog() async {
  await FeedbackService.markRatePrompted();
  await Get.dialog<void>(const _RateDialog());
}

/// Bottom sheet đánh giá: hiện một lần sau khi tour tab Trang chủ kết thúc (BR-44).
Future<void> showRateAppSheet() async {
  await FeedbackService.markRateSheetShown();
  await Get.bottomSheet<void>(
    const _RateSheet(),
    backgroundColor: AppColors.surface,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
  );
}

/// 5 sao: khi mở nhảy lần lượt từ 1 đến 5 rồi sáng vàng đủ 5; chạm sao để chọn số sao khác.
class RateStars extends StatefulWidget {
  const RateStars({super.key, required this.onChanged, this.autoPlay = true});

  /// Gọi mỗi khi số sao sáng thay đổi (cả lúc chạy hiệu ứng).
  final ValueChanged<int> onChanged;
  final bool autoPlay;

  @override
  State<RateStars> createState() => _RateStarsState();
}

class _RateStarsState extends State<RateStars> {
  static const _gold = Color(0xFFFFB800);
  int _stars = 0;
  Timer? _intro;

  @override
  void initState() {
    super.initState();
    if (widget.autoPlay) {
      _intro = Timer(const Duration(milliseconds: 250), () {
        if (!mounted) return;
        _set(1);
        _intro = Timer.periodic(const Duration(milliseconds: 170), (t) {
          if (!mounted || _stars >= 5) {
            t.cancel();
            return;
          }
          _set(_stars + 1);
        });
      });
    }
  }

  @override
  void dispose() {
    _intro?.cancel();
    super.dispose();
  }

  void _set(int v) {
    setState(() => _stars = v);
    widget.onChanged(v);
  }

  void _pick(int i) {
    _intro?.cancel();
    _set(i);
  }

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _pick(i),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: TweenAnimationBuilder<double>(
                // Đổi key khi sao vừa sáng -> chạy lại một nhịp nhảy.
                key: ValueKey('$i-${i <= _stars}'),
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 420),
                builder: (_, t, child) {
                  final lit = i <= _stars;
                  final wave = lit ? math.sin(math.pi * t) : 0.0;
                  return Transform.translate(
                    offset: Offset(0, -14 * wave),
                    child: Transform.scale(scale: 1 + 0.35 * wave, child: child),
                  );
                },
                child: Icon(
                  i <= _stars ? Icons.star_rounded : Icons.star_outline_rounded,
                  size: 42,
                  color: i <= _stars ? _gold : AppColors.textSecondary,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Nội dung dùng chung của dialog và bottom sheet (không có dòng nhận xét theo số sao).
class _RateBody extends StatefulWidget {
  const _RateBody();

  @override
  State<_RateBody> createState() => _RateBodyState();
}

class _RateBodyState extends State<_RateBody> {
  int _stars = 0;

  Future<void> _submit() async {
    final ok = await FeedbackService.openStoreReview();
    Analytics.rateSubmit(_stars, storeOpened: ok);
    Get.back<void>();
    if (!ok) Toast.show('error_no_store_app'.tr);
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Image.asset(AppAssets.rateStar, width: 112, height: 112, fit: BoxFit.contain),
      const SizedBox(height: 8),
      Text(
        'rate_title'.tr,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 6),
      Text(
        'rate_desc'.tr,
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.textSecondary),
      ),
      const SizedBox(height: 18),
      RateStars(onChanged: (v) => setState(() => _stars = v)),
      const SizedBox(height: 20),
      // Hai nút dài, căn giữa theo bề ngang.
      SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: PrimaryButton(label: 'rate_cta'.tr, onPressed: _stars == 0 ? null : _submit),
        ),
      ),
      const SizedBox(height: 10),
      SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: OutlinedButton(
            onPressed: () {
              Analytics.rateDismiss();
              Get.back();
            },
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              foregroundColor: AppColors.textSecondary,
              side: BorderSide(color: AppColors.border),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            child: Text('action_later'.tr),
          ),
        ),
      ),
    ],
  );
}

class _RateDialog extends StatelessWidget {
  const _RateDialog();

  @override
  Widget build(BuildContext context) => Dialog(
    // Cách mép trái/phải màn hình 24px.
    insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
    backgroundColor: AppColors.surface,
    child: const Padding(
      padding: EdgeInsets.fromLTRB(22, 22, 22, 14),
      child: _RateBody(),
    ),
  );
}

class _RateSheet extends StatelessWidget {
  const _RateSheet();

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 4,
            margin: const EdgeInsets.only(bottom: 18),
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const _RateBody(),
        ],
      ),
    ),
  );
}
