import 'package:flutter/material.dart';

import '../../values/app_colors.dart';

/// Hình minh hoạ vẽ bằng widget (không cần file ảnh): lịch + hộp quà.
class CalendarGiftArt extends StatelessWidget {
  const CalendarGiftArt({super.key, this.size = 96});
  final double size;

  @override
  Widget build(BuildContext context) {
    final s = size;
    return SizedBox(
      width: s,
      height: s * 0.9,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: s * 0.06,
            top: s * 0.08,
            child: Transform.rotate(
              angle: -0.08,
              child: Container(
                width: s * 0.62,
                height: s * 0.68,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(s * 0.1),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF7B3FE4).withValues(alpha: 0.18),
                      blurRadius: 10,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Container(
                      height: s * 0.2,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF5DA2),
                        borderRadius: BorderRadius.vertical(top: Radius.circular(s * 0.1)),
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: Text(
                          '17',
                          style: TextStyle(
                            color: const Color(0xFF6A5B93),
                            fontSize: s * 0.3,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(left: s * 0.17, top: -s * 0.02, child: _ring(s)),
          Positioned(left: s * 0.42, top: -s * 0.02, child: _ring(s)),
          Positioned(right: 0, bottom: s * 0.02, child: Text('🎁', style: TextStyle(fontSize: s * 0.42))),
          Positioned(right: s * 0.02, top: s * 0.04, child: Text('✨', style: TextStyle(fontSize: s * 0.2))),
        ],
      ),
    );
  }

  Widget _ring(double s) => Container(
    width: s * 0.09,
    height: s * 0.16,
    decoration: BoxDecoration(
      color: const Color(0xFFFF8CBF),
      borderRadius: BorderRadius.circular(s),
      border: Border.all(color: const Color(0xFFFF5DA2), width: 1.5),
    ),
  );
}

/// Hình minh hoạ vẽ bằng widget: phong bì có trái tim trên nền mây tím nhạt.
class EnvelopeArt extends StatelessWidget {
  const EnvelopeArt({super.key, this.size = 130});
  final double size;

  @override
  Widget build(BuildContext context) {
    final s = size;
    return SizedBox(
      width: s * 1.3,
      height: s,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Container(
            width: s * 1.15,
            height: s * 0.8,
            decoration: BoxDecoration(
              color: AppColors.chip,
              borderRadius: BorderRadius.circular(s * 0.4),
            ),
          ),
          Positioned(left: 0, bottom: s * 0.12, child: Text('🌿', style: TextStyle(fontSize: s * 0.3))),
          Positioned(right: 0, bottom: s * 0.12, child: Text('🌿', style: TextStyle(fontSize: s * 0.3))),
          Positioned(top: s * 0.02, left: s * 0.16, child: Text('✨', style: TextStyle(fontSize: s * 0.2))),
          Positioned(top: s * 0.0, right: s * 0.2, child: Text('✨', style: TextStyle(fontSize: s * 0.26))),
          Container(
            width: s * 0.72,
            height: s * 0.5,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFD9C8FA), Color(0xFFB89CF2)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              borderRadius: BorderRadius.circular(s * 0.08),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withValues(alpha: 0.25),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Container(
              width: s * 0.22,
              height: s * 0.22,
              decoration: const BoxDecoration(color: Color(0xFFFF7FB0), shape: BoxShape.circle),
              child: Icon(Icons.favorite_rounded, color: Colors.white, size: s * 0.14),
            ),
          ),
        ],
      ),
    );
  }
}
