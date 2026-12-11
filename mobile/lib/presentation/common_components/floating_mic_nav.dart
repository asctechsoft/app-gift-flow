import 'package:asc_common/asc_common.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../utils/analytics.dart';
import '../../values/app_colors.dart';

/// Bottom nav 5 vị trí: [Trang chủ] [Sự kiện] [MIC nổi] [Danh sách] [Cá nhân].
/// Mic là hành động mở màn ghi âm, không phải tab.
class FloatingMicNav extends StatelessWidget {
  const FloatingMicNav({
    super.key,
    required this.index,
    required this.onTab,
    required this.onMic,
  });

  /// 0 Trang chủ, 1 Sự kiện, 2 Danh sách, 3 Cá nhân.
  final int index;
  final ValueChanged<int> onTab;
  final VoidCallback onMic;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).padding.bottom;
    return SizedBox(
      height: 72 + bottom + 14,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
          // Bóng đổ nằm ở lớp ngoài; nền là `Material` để hiệu ứng chạm (ink) vẽ TRÊN nền, không bị nền che.
          Container(
            height: 64 + bottom,
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  blurRadius: 20,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: Material(
              color: AppColors.surface,
              clipBehavior: Clip.antiAlias,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              child: Padding(
                padding: EdgeInsets.only(bottom: bottom),
                child: Row(
                  children: [
                    _item(0, Icons.home_rounded, 'nav_home'.tr),
                    _item(1, Icons.event_note_rounded, 'nav_events'.tr),
                    const Expanded(child: SizedBox()), // chỗ của mic
                    _item(2, Icons.format_list_bulleted_rounded, 'nav_list'.tr),
                    _item(3, Icons.person_rounded, 'nav_me'.tr),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 20 + bottom,
            child: Semantics(
              button: true,
              label: 'nav_mic'.tr,
              child: _PulsingMic(
                onTap: () {
                  Analytics.micFabTap();
                  onMic();
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  static const _slugs = ['home', 'events', 'list', 'me'];

  Widget _item(int i, IconData icon, String label) {
    final sel = index == i;
    final color = sel ? AppColors.primary : AppColors.textSecondary;
    return Expanded(
      child: InkResponse(
        onTap: () {
          if (i != index) Analytics.navTap(_slugs[i]);
          onTab(i);
        },
        radius: 40,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 26),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Nút mic nổi có hiệu ứng nhấp nháy: hai vòng sáng lan ra rồi tan dần, nút phập phồng nhẹ.
class _PulsingMic extends StatefulWidget {
  const _PulsingMic({required this.onTap});
  final VoidCallback onTap;

  @override
  State<_PulsingMic> createState() => _PulsingMicState();
}

class _PulsingMicState extends State<_PulsingMic> with SingleTickerProviderStateMixin {
  late final AnimationController _ctl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat();

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  Widget _ring(double t) {
    // t: 0..1; vòng nở từ 68 -> 108px và mờ dần.
    final size = 68 + 40 * t;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.primary.withValues(alpha: 0.28 * (1 - t)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 68,
      height: 68,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          IgnorePointer(
            child: AnimatedBuilder(
              animation: _ctl,
              builder: (_, _) => Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [_ring(_ctl.value), _ring((_ctl.value + 0.5) % 1)],
              ),
            ),
          ),
          AnimatedBuilder(
            animation: _ctl,
            builder: (_, child) {
              final pulse = 1 + 0.05 * Curves.easeInOut.transform(_ctl.value < 0.5 ? _ctl.value * 2 : (1 - _ctl.value) * 2);
              return Transform.scale(scale: pulse, child: child);
            },
            child: AppTouchable(
              onTap: widget.onTap,
              borderRadius: BorderRadius.circular(40),
              pressedScale: 0.92,
              child: Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 4),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.4),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: const Icon(Icons.mic_rounded, color: Colors.white, size: 32),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
