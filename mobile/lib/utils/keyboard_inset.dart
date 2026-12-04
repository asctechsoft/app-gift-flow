import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Phần bàn phím thực sự che nội dung Flutter (C-01).
///
/// Với `adjustResize`, Android có thể đã thu nhỏ cửa sổ đúng bằng chiều cao bàn phím
/// trong khi `MediaQuery.viewInsets.bottom` vẫn báo đủ chiều cao đó. Scaffold / bottom sheet
/// cộng thêm inset nữa -> khoảng trống thừa giữa nội dung và bàn phím, tiêu đề bị đẩy lên cao.
/// [baselineHeight] là chiều cao cửa sổ lúc bàn phím đóng; phần cửa sổ đã bị thu nhỏ được trừ khỏi inset.
double effectiveKeyboardInset({
  required double inset,
  required double windowHeight,
  required double? baselineHeight,
}) {
  if (inset <= 0) return 0;
  if (baselineHeight == null) return inset;
  final shrink = (baselineHeight - windowHeight).clamp(0.0, inset);
  return inset - shrink;
}

/// Theo dõi chiều cao cửa sổ khi bàn phím đóng và sửa `viewInsets` của [MediaQueryData].
class KeyboardInsetFix {
  KeyboardInsetFix._();

  static double? _baselineHeight;
  static double? _baselineWidth;

  @visibleForTesting
  static void reset() {
    _baselineHeight = null;
    _baselineWidth = null;
  }

  static MediaQueryData apply(MediaQueryData mq) {
    final inset = mq.viewInsets.bottom;
    if (inset <= 0) {
      _baselineHeight = mq.size.height;
      _baselineWidth = mq.size.width;
      return mq;
    }
    // Xoay màn hình khi bàn phím đang mở: không đoán, giữ nguyên số liệu hệ thống.
    if (_baselineWidth != mq.size.width) return mq;
    final eff = effectiveKeyboardInset(
      inset: inset,
      windowHeight: mq.size.height,
      baselineHeight: _baselineHeight,
    );
    if (eff == inset) return mq;
    return mq.copyWith(viewInsets: mq.viewInsets.copyWith(bottom: eff));
  }
}

/// Bọc cây widget để mọi Scaffold / bottom sheet bên dưới dùng inset bàn phím đã sửa.
class KeyboardInsetFixer extends StatelessWidget {
  const KeyboardInsetFixer({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: KeyboardInsetFix.apply(MediaQuery.of(context)),
    child: child,
  );
}
