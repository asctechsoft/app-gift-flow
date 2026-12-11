import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:gift_flow/presentation/common_components/swipe_actions.dart';

void main() {
  int edits = 0, dels = 0, taps = 0;
  Widget host({bool enabled = true}) => GetMaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 400,
              child: SwipeActionRow(
                enabled: enabled,
                onEdit: () => edits++,
                onDelete: () => dels++,
                child: GestureDetector(
                  onTap: () => taps++,
                  child: Container(
                      height: 72,
                      color: Colors.white,
                      child: const Text('ROW')),
                ),
              ),
            ),
          ),
        ),
      );

  setUp(() => edits = dels = taps = 0);

  testWidgets('vuốt trái lộ nút Sửa/Xóa, chỉ một nửa bề rộng', (t) async {
    await t.pumpWidget(host());
    final x0 = t.getTopLeft(find.text('ROW')).dx;
    await t.drag(find.text('ROW'), const Offset(-300, 0));
    await t.pumpAndSettle();
    final shift = x0 - t.getTopLeft(find.text('ROW')).dx;
    expect(shift, closeTo(200, 1)); // đúng nửa của 400
    await t.tap(find.text('delete'));
    expect(dels, 1);
  });

  testWidgets('nút Sửa gọi onEdit và hàng tự đóng', (t) async {
    await t.pumpWidget(host());
    final x0 = t.getTopLeft(find.text('ROW')).dx;
    await t.drag(find.text('ROW'), const Offset(-300, 0));
    await t.pumpAndSettle();
    await t.tap(find.text('edit'));
    await t.pumpAndSettle();
    expect(edits, 1);
    expect(t.getTopLeft(find.text('ROW')).dx, x0);
  });

  testWidgets('đang mở: chạm hàng chỉ để đóng, không kích hoạt onTap',
      (t) async {
    await t.pumpWidget(host());
    await t.drag(find.text('ROW'), const Offset(-300, 0));
    await t.pumpAndSettle();
    final p0 = t.getTopLeft(find.text('ROW'));
    await t.tapAt(p0 + const Offset(250, 5));
    await t.pumpAndSettle();
    expect(taps, 0);
    await t.tap(find.text('ROW'));
    expect(taps, 1);
  });

  testWidgets('vuốt nhẹ (dưới ngưỡng) tự đóng lại', (t) async {
    await t.pumpWidget(host());
    final x0 = t.getTopLeft(find.text('ROW')).dx;
    await t.drag(find.text('ROW'), const Offset(-40, 0));
    await t.pumpAndSettle();
    expect(t.getTopLeft(find.text('ROW')).dx, x0);
  });

  testWidgets('enabled=false: không vuốt được', (t) async {
    await t.pumpWidget(host(enabled: false));
    await t.drag(find.text('ROW'), const Offset(-300, 0));
    await t.pumpAndSettle();
    expect(find.text('delete'), findsNothing);
  });
}
