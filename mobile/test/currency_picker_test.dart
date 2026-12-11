import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:gift_flow/presentation/common_components/currency_picker.dart';

void main() {
  Widget host(void Function(String?) onResult) => GetMaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Center(
              child: ElevatedButton(
                onPressed: () async => onResult(await showCurrencyPicker(selected: 'VND')),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );

  testWidgets('cờ emoji đúng từng nước', (t) async {
    expect(currencyFlag('VND'), '🇻🇳');
    expect(currencyFlag('USD'), '🇺🇸');
    expect(currencyFlag('EUR'), '🇪🇺');
    expect(currencyFlag('KRW'), '🇰🇷');
  });

  testWidgets('hiện nhóm Phổ biến/Khác, chọn USD rồi Xác nhận trả về USD', (t) async {
    String? result = 'none';
    await t.pumpWidget(host((v) => result = v));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(find.text('currency_popular'), findsOneWidget);
    expect(find.text('currency_others'), findsOneWidget);
    await t.tap(find.text('USD').first);
    await t.pumpAndSettle();
    await t.tap(find.text('confirm'));
    await t.pumpAndSettle();
    expect(result, 'USD');
  });

  testWidgets('tìm theo mã lọc danh sách, bỏ tiêu đề nhóm', (t) async {
    await t.pumpWidget(host((_) {}));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'krw');
    await t.pumpAndSettle();
    expect(find.text('KRW'), findsWidgets);
    expect(find.text('USD'), findsNothing);
    expect(find.text('currency_popular'), findsNothing);
    await t.enterText(find.byType(TextField), 'zzz');
    await t.pumpAndSettle();
    expect(find.text('currency_no_result'), findsOneWidget);
  });

  testWidgets('đóng bằng X không trả về giá trị', (t) async {
    String? result = 'none';
    await t.pumpWidget(host((v) => result = v));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.close_rounded));
    await t.pumpAndSettle();
    expect(result, isNull);
  });

  testWidgets('nút Xác nhận rộng hết hàng (bằng ô tìm kiếm)', (t) async {
    await t.pumpWidget(host((_) {}));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    final btn = t.getSize(find.ancestor(of: find.text('confirm'), matching: find.byType(Container)).first);
    final search = t.getSize(find.byType(TextField));
    expect(btn.width, closeTo(search.width, 1));
  });

  testWidgets('bàn phím mở: không hiện nút Xác nhận; chọn dòng đóng bàn phím rồi nút hiện lại', (t) async {
    await t.pumpWidget(host((_) {}));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(find.text('confirm'), findsOneWidget);
    t.view.viewInsets = const FakeViewPadding(bottom: 600);
    addTearDown(t.view.resetViewInsets);
    await t.pumpAndSettle();
    expect(find.text('confirm'), findsNothing);
    t.view.resetViewInsets();
    await t.pumpAndSettle();
    expect(find.text('confirm'), findsOneWidget);
  });
}
