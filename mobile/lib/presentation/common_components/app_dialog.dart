import 'package:asc_common/asc_common.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../values/app_assets.dart';
import '../../values/app_colors.dart';

/// Bộ khung hộp thoại kiểu mới (nền tím nhạt có sóng, minh họa nhô lên đầu thẻ, nút X, hai nút Hủy / Lưu).
/// Dùng chung cho hộp thoại nhập liệu và hộp chọn ngày.

/// Thẻ nền của hộp thoại: bo 32, gradient tím nhạt + sóng ở trên/dưới + tim nhỏ góc dưới phải.
/// [child] nằm trên các lớp trang trí; minh họa nhô ra ngoài thẻ do người dùng tự đặt (Stack không cắt).
class AppDialogCard extends StatelessWidget {
  const AppDialogCard({super.key, required this.child, this.waveHeight = 120});

  final Widget child;

  /// Chiều cao vùng sóng tím nhạt ở đầu thẻ.
  final double waveHeight;

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.dark;
    final radius = BorderRadius.circular(32);
    return Container(
      width: double.infinity, // chiếm hết bề ngang cho phép (nếu không, Dialog co theo nội dung)
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? [AppColors.surface, AppColors.surface]
              : const [Color(0xFFF3ECFF), Colors.white, Colors.white, Color(0xFFF1E9FF)],
          stops: dark ? null : const [0, 0.3, 0.8, 1],
        ),
        border: Border.all(color: dark ? AppColors.border : Colors.white, width: 1.5),
        boxShadow: [
          BoxShadow(color: AppColors.primary.withValues(alpha: 0.18), blurRadius: 30, offset: const Offset(0, 12)),
        ],
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: radius,
              child: CustomPaint(painter: _WavePainter(AppColors.accent.withValues(alpha: dark ? 0.14 : 0.16), waveHeight)),
            ),
          ),
          Positioned(
            right: 22,
            bottom: 9,
            child: IgnorePointer(
              child: SizedBox(
                width: 36,
                height: 28,
                child: Stack(
                  children: [
                    Positioned(right: 0, bottom: 0, child: Icon(Icons.favorite_border_rounded, size: 20, color: AppColors.accent.withValues(alpha: 0.5))),
                    Positioned(left: 0, top: 0, child: Icon(Icons.favorite_border_rounded, size: 24, color: AppColors.accent.withValues(alpha: 0.6))),
                  ],
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.color, this.topHeight);
  final Color color;
  final double topHeight;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final top = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, topHeight * 0.55)
      ..cubicTo(size.width * 0.75, topHeight * 0.95, size.width * 0.45, topHeight * 0.25, 0, topHeight * 0.85)
      ..close();
    canvas.drawPath(top, paint);
    final bottom = Path()
      ..moveTo(0, size.height)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width, size.height - 36)
      ..cubicTo(size.width * 0.7, size.height - 6, size.width * 0.35, size.height - 52, 0, size.height - 26)
      ..close();
    canvas.drawPath(bottom, paint);
  }

  @override
  bool shouldRepaint(covariant _WavePainter old) => old.color != color || old.topHeight != topHeight;
}

/// Nút tròn "X" đóng hộp thoại.
class DialogCloseButton extends StatelessWidget {
  const DialogCloseButton({super.key, this.onTap});
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: MaterialLocalizations.of(context).closeButtonLabel,
        child: AppTouchable(
          onTap: onTap ?? () => Navigator.of(context).maybePop(),
          borderRadius: BorderRadius.circular(24),
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.dark ? AppColors.chip : Colors.white.withValues(alpha: 0.9),
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.border),
            ),
            child: Icon(Icons.close_rounded, size: 22, color: AppColors.text),
          ),
        ),
      );
}

/// Hàng hai nút: "Hủy" (nền tím nhạt) và nút xác nhận (gradient tím, có dấu ✓).
class DialogButtons extends StatelessWidget {
  const DialogButtons({
    super.key,
    required this.cancelLabel,
    required this.confirmLabel,
    required this.onCancel,
    required this.onConfirm,
  });

  final String cancelLabel;
  final String confirmLabel;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    Widget btn({required Widget child, required VoidCallback onTap, Gradient? gradient, Color? color, Border? border}) => Expanded(
          child: Material(
            color: Colors.transparent,
            child: Ink(
              height: 52,
              decoration: BoxDecoration(gradient: gradient, color: color, borderRadius: BorderRadius.circular(18), border: border),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: onTap,
                child: Center(child: child),
              ),
            ),
          ),
        );
    return Row(
      children: [
        btn(
          onTap: onCancel,
          color: AppColors.chip,
          border: Border.all(color: AppColors.border),
          child: Text(cancelLabel, style: TextStyle(color: AppColors.dark ? AppColors.text : AppColors.primary, fontWeight: FontWeight.w800, fontSize: 17)),
        ),
        const SizedBox(width: 12),
        btn(
          onTap: onConfirm,
          gradient: AppColors.primaryGradient,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.check_rounded, color: Colors.white, size: 22),
              const SizedBox(width: 8),
              Text(confirmLabel, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 17)),
            ],
          ),
        ),
      ],
    );
  }
}

/// Hộp thoại nhập liệu kiểu mới: minh họa nhô lên đầu, tiêu đề có cành lá hai bên, mô tả, nội dung, hai nút.
/// [extra] là hành động phụ nằm trên hàng nút (vd. "Xóa ngân sách"). Trả giá trị qua `Navigator.pop`.
class AppInputDialog extends StatelessWidget {
  const AppInputDialog({
    super.key,
    required this.title,
    required this.child,
    required this.cancelLabel,
    required this.confirmLabel,
    required this.onConfirm,
    this.subtitle,
    this.illustration,
    this.illustrationWidth = 190,
    this.icon,
    this.extra,
  });

  final String title;
  final String? subtitle;
  final Widget child;
  final String cancelLabel;
  final String confirmLabel;
  final VoidCallback onConfirm;

  /// Asset minh họa (WebP trong suốt) nhô lên đầu thẻ; null thì dùng [icon] trong vòng tròn.
  final String? illustration;
  final double illustrationWidth;
  final IconData? icon;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final illH = illustration == null ? 64.0 : illustrationWidth * 0.687;
    final overlap = illH * 0.55; // phần nhô ra ngoài thẻ
    Widget leaf(bool flip) => Transform(
          alignment: Alignment.center,
          transform: Matrix4.diagonal3Values(flip ? -1 : 1, 1, 1),
          child: Transform.rotate(angle: -0.5, child: Icon(Icons.eco_rounded, size: 24, color: AppColors.accent.withValues(alpha: 0.55))),
        );
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: EdgeInsets.fromLTRB(22, overlap + 16, 22, 16),
      child: SingleChildScrollView(
        clipBehavior: Clip.none,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            AppDialogCard(
              child: Padding(
                padding: EdgeInsets.fromLTRB(22, illH - overlap + 14, 22, 42),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(height: overlap * 0.5),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        leaf(false),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            title,
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.text, height: 1.2),
                          ),
                        ),
                        const SizedBox(width: 8),
                        leaf(true),
                      ],
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        subtitle!,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 14.5, height: 1.4),
                      ),
                    ],
                    const SizedBox(height: 18),
                    child,
                    if (extra != null) ...[const SizedBox(height: 8), extra!],
                    const SizedBox(height: 18),
                    DialogButtons(
                      cancelLabel: cancelLabel,
                      confirmLabel: confirmLabel,
                      onCancel: () => Navigator.of(context).pop(),
                      onConfirm: onConfirm,
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              top: -overlap,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                  child: illustration != null
                      ? Image.asset(illustration!, width: illustrationWidth, fit: BoxFit.contain)
                      : Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(gradient: AppColors.primaryGradient, shape: BoxShape.circle),
                          child: Icon(icon ?? Icons.edit_rounded, color: Colors.white, size: 30),
                        ),
                ),
              ),
            ),
            const Positioned(top: 14, right: 14, child: DialogCloseButton()),
          ],
        ),
      ),
    );
  }
}

/// Ô nhập kiểu mới: viền tím dày, nhãn có biểu tượng nằm trên viền, ô trong nền tím nhạt.
class DialogInputField extends StatelessWidget {
  const DialogInputField({
    super.key,
    required this.controller,
    required this.label,
    this.labelIcon = Icons.account_balance_wallet_rounded,
    this.hint,
    this.suffix,
    this.keyboardType,
    this.inputFormatters,
    this.autofocus = true,
  });

  final TextEditingController controller;
  final String label;
  final IconData labelIcon;
  final String? hint;
  final String? suffix;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder border() => OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.6),
        );
    return TextField(
      controller: controller,
      autofocus: autofocus,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: AppColors.text),
      decoration: InputDecoration(
        filled: true,
        fillColor: AppColors.chip.withValues(alpha: AppColors.dark ? 0.6 : 0.5),
        floatingLabelBehavior: FloatingLabelBehavior.always,
        label: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(labelIcon, size: 22, color: AppColors.primary),
            const SizedBox(width: 6),
            Text(label, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w800, fontSize: 16)),
          ],
        ),
        hintText: hint,
        suffixText: suffix,
        suffixStyle: TextStyle(color: AppColors.textSecondary, fontSize: 20),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        border: border(),
        enabledBorder: border(),
        focusedBorder: border(),
      ),
    );
  }
}

/// Đường dẫn minh họa dùng cho hộp thoại (để màn khác không phải nhớ tên file).
class DialogArt {
  DialogArt._();
  static const String budget = AppAssets.dialogBudget;
  static const String calendar = AppAssets.dialogCalendar;
}
