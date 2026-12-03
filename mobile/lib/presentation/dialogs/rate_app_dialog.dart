import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../services/application/feedback_service.dart';
import '../../utils/toast_utils.dart';
import '../../values/app_colors.dart';
import '../common_components/components.dart';

/// Đánh giá app: chọn sao rồi "Đánh giá" (mở cửa hàng) / "Để sau". Mọi số sao
/// đều mở cửa hàng; chỉ ghi nhận "đã mở cửa hàng", không bao giờ "đã đánh giá".
Future<void> showRateAppDialog() async {
  await FeedbackService.markRatePrompted();
  await Get.dialog<void>(const _RateDialog());
}

class _RateDialog extends StatefulWidget {
  const _RateDialog();
  @override
  State<_RateDialog> createState() => _RateDialogState();
}

class _RateDialogState extends State<_RateDialog> {
  int _stars = 0;
  Timer? _intro;

  @override
  void initState() {
    super.initState();
    // Hiệu ứng mở: 5 sao sáng lần lượt; chạm vào sao sẽ dừng và giữ lựa chọn.
    _intro = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      setState(() => _stars = 1);
      _intro = Timer.periodic(const Duration(milliseconds: 160), (t) {
        if (!mounted || _stars >= 5) {
          t.cancel();
          return;
        }
        setState(() => _stars++);
      });
    });
  }

  @override
  void dispose() {
    _intro?.cancel();
    super.dispose();
  }

  void _pick(int i) {
    _intro?.cancel();
    setState(() => _stars = i);
  }

  Future<void> _submit() async {
    final ok = await FeedbackService.openStoreReview();
    Get.back<void>();
    if (!ok) Toast.show('error_no_store_app'.tr);
  }

  @override
  Widget build(BuildContext context) => Dialog(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
    backgroundColor: AppColors.surface,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(gradient: AppColors.primaryGradient, shape: BoxShape.circle),
            child: const Icon(Icons.favorite_rounded, color: Colors.white, size: 38),
          ),
          const SizedBox(height: 14),
          Text('rate_title'.tr, textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('rate_desc'.tr, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 16),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 1; i <= 5; i++)
                  GestureDetector(
                    onTap: () => _pick(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: TweenAnimationBuilder<double>(
                        key: ValueKey(i <= _stars),
                        tween: Tween(begin: i <= _stars ? 0.6 : 1, end: 1),
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutBack,
                        builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
                        child: Icon(
                          i <= _stars ? Icons.star_rounded : Icons.star_outline_rounded,
                          size: 40,
                          color: i <= _stars ? const Color(0xFFFFB800) : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          SizedBox(
            height: 28,
            child: _stars == 0
                ? null
                : Center(child: Text('rate_label_$_stars'.tr, style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700))),
          ),
          const SizedBox(height: 10),
          PrimaryButton(label: 'rate_cta'.tr, onPressed: _stars == 0 ? null : _submit),
          TextButton(onPressed: Get.back, child: Text('action_later'.tr)),
        ],
      ),
    ),
  );
}
