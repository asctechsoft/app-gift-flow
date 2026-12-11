import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../values/app_colors.dart';

/// Hàng vuốt sang trái để lộ nút Sửa / Xóa (hiệu ứng trượt). Chỉ lộ NỬA bề rộng hàng, không có
/// vuốt-hết-để-xóa nên không xóa nhầm. Chạm hàng khi đang mở sẽ đóng lại. Một lúc chỉ mở một hàng.
class SwipeActionRow extends StatefulWidget {
  const SwipeActionRow({
    super.key,
    required this.child,
    required this.onEdit,
    required this.onDelete,
    this.enabled = true,
  });

  final Widget child;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  /// false: không cho vuốt (vd bản ghi đang xử lý).
  final bool enabled;

  @override
  State<SwipeActionRow> createState() => _SwipeActionRowState();
}

class _SwipeActionRowState extends State<SwipeActionRow>
    with SingleTickerProviderStateMixin {
  static _SwipeActionRowState? _opened;

  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );

  bool get _isOpen => _c.value > 0.5;

  @override
  void dispose() {
    if (identical(_opened, this)) _opened = null;
    _c.dispose();
    super.dispose();
  }

  void _open() {
    if (!identical(_opened, this)) _opened?._close();
    _opened = this;
    _c.animateTo(1, curve: Curves.easeOutCubic);
  }

  void _close() {
    if (identical(_opened, this)) _opened = null;
    _c.animateTo(0, curve: Curves.easeOutCubic);
  }

  void _run(VoidCallback cb) {
    _close();
    cb();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final sign = rtl ? 1.0 : -1.0; // vuốt về phía "cuối" hàng
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth / 2; // chỉ một nửa
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragStart: (_) {
            if (!identical(_opened, this)) _opened?._close();
          },
          onHorizontalDragUpdate: (d) {
            _c.value = (_c.value + (d.delta.dx * sign) / w).clamp(0.0, 1.0);
          },
          onHorizontalDragEnd: (d) {
            final v = d.velocity.pixelsPerSecond.dx * sign;
            if (v > 300) {
              _open();
            } else if (v < -300) {
              _close();
            } else {
              _isOpen ? _open() : _close();
            }
          },
          child: Stack(
            children: [
              // Nút nằm dưới, lộ dần khi hàng trượt đi.
              Positioned.fill(
                child: Align(
                  alignment: rtl ? Alignment.centerLeft : Alignment.centerRight,
                  child: SizedBox(
                    width: w,
                    child: Row(
                      children: [
                        Expanded(
                          child: _ActionButton(
                            icon: Icons.edit_rounded,
                            label: 'edit'.tr,
                            color: AppColors.primary,
                            onTap: () => _run(widget.onEdit),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _ActionButton(
                            icon: Icons.delete_outline_rounded,
                            label: 'delete'.tr,
                            color: AppColors.danger,
                            onTap: () => _run(widget.onDelete),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              AnimatedBuilder(
                animation: _c,
                builder: (context, child) => Transform.translate(
                  offset: Offset(sign * w * _c.value, 0),
                  child: child,
                ),
                // Khi đang mở: chạm vào hàng chỉ để đóng.
                child: AnimatedBuilder(
                  animation: _c,
                  builder: (context, child) => _c.value > 0.02
                      ? GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: _close,
                          child: AbsorbPointer(child: child),
                        )
                      : child!,
                  child: SizedBox(width: double.infinity, child: widget.child),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: color,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: Colors.white, size: 22),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
