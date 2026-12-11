import 'package:dsp_base/dsp_base.dart' show DspAdsConfig;
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../configs/ads_config.dart';
import '../../controller/settings_controller.dart';
import '../../utils/analytics.dart';
import '../../values/app_assets.dart';
import '../../values/app_colors.dart';
import '../../values/route_name.dart';
import '../common_components/components.dart';
import '../common_components/lang_native_ad.dart';
import '../common_components/video_bg.dart';

/// S01-S03 - 3 trang onboarding (video nền + chữ bên dưới). Không xin quyền micro ở đây.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pc = PageController();
  int _page = 0;

  /// Native ad đáy trang cuối đang chiếm chỗ (đã tải xong) -> nội dung bỏ đệm đáy hệ thống.
  bool _adShown = false;

  static const _pages = [
    (AppAssets.onboarding1, 'onb1_title', 'onb1_desc'),
    (AppAssets.onboarding2, 'onb2_title', 'onb2_desc'),
    (AppAssets.onboarding3, 'onb3_title', 'onb3_desc'),
  ];

  @override
  void initState() {
    super.initState();
    Analytics.onboardingView(1);
    // Tải trước native ad của trang 3 trong lúc người dùng xem trang 1-2 để vào trang 3 là hiện ngay.
    LangNativeAdPreloader.start(
      adUnitId: AdsConfig.onboardingNativeAdUnitId,
      factoryId: AdsConfig.langNativeAdFactoryId,
    );
  }

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  /// Xong onboarding: sang thẳng màn Premium -> (đóng; có native toàn màn hình FSN_open) -> Đăng nhập -> Home.
  Future<void> _finish() async {
    Analytics.onboardingComplete();
    await Get.find<SettingsController>().markOnboardingSeen();
    if (!mounted) return;
    Get.offAllNamed(
      RouteName.premium,
      arguments: {'next': RouteName.login, 'source': 'onboarding'},
    );
  }

  void _next() {
    Analytics.onboardingNext(_page + 1);
    if (_page >= _pages.length - 1) {
      _finish();
    } else {
      _pc.nextPage(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOut,
      );
    }
  }

  // Video nền sáng (tím nhạt) => chữ đậm cố định, không theo theme tối.
  // Màu nền khớp viền dưới của video (tím nhạt) để phần dưới video liền mạch.
  static const _bg = Color(0xFFF0EAFB);
  static const _ink = Color(0xFF1F1A33);
  static const _inkSoft = Color(0xFF5B5675);

  Widget _dots() => Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < _pages.length; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: i == _page ? 20 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: i == _page
                    ? AppColors.primary
                    : AppColors.primary.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(8),
              ),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final last = _page == _pages.length - 1;
    final mq = MediaQuery.of(context);
    final showAd = last;
    // Có quảng cáo sát đáy thì nội dung phía trên không cần chừa thanh điều hướng nữa.
    // Trang cuối có ads (bật) thì dùng bố cục 1 hàng NGAY từ đầu, không đợi ad tải xong mới đổi kiểu
    // (tránh nháy bố cục cũ rồi mới nhảy sang mới). Ad chưa/không hiện thì chỉ còn đệm đáy hệ thống.
    final compact = showAd && !DspAdsConfig.isHideAd;
    final pad =
        (compact && _adShown) ? mq.padding.copyWith(bottom: 0) : mq.padding;
    return Scaffold(
      backgroundColor: _bg,
      body: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Mỗi trang: video phủ toàn màn hình + chữ nằm đè lên phần trống phía dưới.
                PageView.builder(
                  controller: _pc,
                  itemCount: _pages.length,
                  onPageChanged: (i) {
                    setState(() => _page = i);
                    Analytics.onboardingView(i + 1);
                  },
                  itemBuilder: (_, i) {
                    final p = _pages[i];
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        VideoBg(
                          asset: p.$1,
                          active: i == _page,
                          fadeColor: _bg,
                          topOffset: pad.top + 28,
                        ),
                        Positioned(
                          left: 28,
                          right: 28,
                          bottom: pad.bottom + (compact ? 96 : 128),
                          child: _PageText(
                            active: i == _page,
                            title: p.$2.tr,
                            desc: p.$3.tr,
                            titleColor: _ink,
                            descColor: _inkSoft,
                          ),
                        ),
                      ],
                    );
                  },
                ),
                Positioned(
                  left: 32,
                  right: 32,
                  bottom: compact ? pad.bottom + 20 : pad.bottom + 24,
                  child: compact
                      // Gọn 1 hàng: 3 chấm (25%) + nút Bắt đầu (75%), để chữ phía trên không bị đè.
                      ? Row(
                          children: [
                            Expanded(flex: 1, child: Center(child: _dots())),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 3,
                              child: PrimaryButton(
                                label: last ? 'start'.tr : 'next'.tr,
                                onPressed: _next,
                              ),
                            ),
                          ],
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _dots(),
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              child: PrimaryButton(
                                label: last ? 'start'.tr : 'next'.tr,
                                onPressed: _next,
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
          // Trang cuối: native ad sát đáy (như màn chọn ngôn ngữ). Chưa tải xong thì không chiếm chỗ.
          if (showAd)
            LangNativeAd(
              adUnitId: AdsConfig.onboardingNativeAdUnitId,
              factoryId: AdsConfig.langNativeAdFactoryId,
              onVisibleChanged: (v) {
                if (mounted && _adShown != v) setState(() => _adShown = v);
              },
            ),
        ],
      ),
    );
  }
}

/// Chữ của một trang onboarding: khi trang được chọn thì tiêu đề hiện dần (mờ -> rõ, trượt nhẹ lên),
/// xong mới tới phần mô tả. Rời trang thì về trạng thái ẩn để vào lại sẽ chạy lại hiệu ứng.
class _PageText extends StatefulWidget {
  const _PageText({
    required this.active,
    required this.title,
    required this.desc,
    required this.titleColor,
    required this.descColor,
  });

  final bool active;
  final String title;
  final String desc;
  final Color titleColor;
  final Color descColor;

  @override
  State<_PageText> createState() => _PageTextState();
}

class _PageTextState extends State<_PageText>
    with SingleTickerProviderStateMixin {
  // Tổng 1100ms: tiêu đề 0-500ms, mô tả 450-1000ms (bắt đầu ngay khi tiêu đề gần xong).
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1100));
  late final Animation<double> _title = CurvedAnimation(
      parent: _c, curve: const Interval(0, 0.46, curve: Curves.easeOutCubic));
  late final Animation<double> _desc = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.41, 0.92, curve: Curves.easeOutCubic));

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.forward();
  }

  @override
  void didUpdateWidget(covariant _PageText old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) {
      _c.forward(from: 0);
    } else if (!widget.active && old.active) {
      _c.value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _reveal(Animation<double> a, double dy, Widget child) =>
      AnimatedBuilder(
        animation: a,
        builder: (_, w) => Opacity(
          opacity: a.value,
          child: Transform.translate(
              offset: Offset(0, dy * (1 - a.value)), child: w),
        ),
        child: child,
      );

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _reveal(
            _title,
            18,
            Text(
              widget.title,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  height: 1.25,
                  color: widget.titleColor),
            ),
          ),
          const SizedBox(height: 12),
          _reveal(
            _desc,
            14,
            Text(
              widget.desc,
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 16, height: 1.45, color: widget.descColor),
            ),
          ),
        ],
      );
}
