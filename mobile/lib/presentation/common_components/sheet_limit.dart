import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Giới hạn chiều cao bottom sheet: luôn chừa một khoảng dưới thanh trạng thái (thanh công cụ máy) để người
/// dùng chạm ra ngoài là đóng được sheet, sheet không bao giờ dính sát mép trên màn hình.
/// `Get.bottomSheet` đã nâng sheet theo bàn phím nên [LayoutBuilder] cho đúng phần cao còn lại phía trên
/// bàn phím. Bọc nội dung truyền vào `Get.bottomSheet(..., isScrollControlled: true)`.
class SheetLimit extends StatelessWidget {
  const SheetLimit({super.key, required this.child});
  final Widget child;

  /// Khoảng chừa bên dưới thanh trạng thái.
  static const double topGap = 56;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final avail = box.maxHeight.isFinite ? box.maxHeight : Get.height;
          final max = (avail - Get.mediaQuery.padding.top - topGap).clamp(240.0, double.infinity);
          return ConstrainedBox(constraints: BoxConstraints(maxHeight: max), child: child);
        },
      );
}
