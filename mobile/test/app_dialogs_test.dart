import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:gift_flow/presentation/common_components/app_date_picker.dart';
import 'package:gift_flow/presentation/common_components/app_dialog.dart';

Widget _host(Future<void> Function(BuildContext) open, {Locale locale = const Locale('vi')}) => GetMaterialApp(
      locale: locale,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('vi'), Locale('en')],
      home: Builder(builder: (ctx) => Scaffold(body: Center(child: ElevatedButton(onPressed: () => open(ctx), child: const Text('open'))))),
    );

void main() {
  void phone(WidgetTester t) {
    t.view.physicalSize = const Size(400, 860);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  testWidgets('hộp chọn ngày: chọn ngày khác rồi OK trả đúng ngày', (t) async {
    phone(t);
    DateTime? result;
    await t.pumpWidget(_host((ctx) async {
      result = await showAppDatePicker(
        context: ctx,
        initialDate: DateTime(2026, 12, 7),
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
      );
    }));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(tester(t), isNull); // không có lỗi layout
    await t.tap(find.text('15'));
    await t.pump();
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
    expect(result, DateTime(2026, 12, 15));
  });

  testWidgets('hộp chọn ngày: chuyển tháng, chọn năm và nhập tay', (t) async {
    phone(t);
    DateTime? result;
    await t.pumpWidget(_host((ctx) async {
      result = await showAppDatePicker(
        context: ctx,
        initialDate: DateTime(2026, 12, 7),
        firstDate: DateTime(2026, 11, 20),
        lastDate: DateTime(2027, 2, 10),
      );
    }));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.chevron_right_rounded));
    await t.pump();
    expect(find.textContaining('2027'), findsWidgets); // sang tháng 1/2027
    await t.tap(find.byIcon(Icons.edit_outlined));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '09/01/2027');
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
    expect(result, DateTime(2027, 1, 9));
  });

  testWidgets('hộp thoại nhập liệu: hiển thị, trả giá trị khi Lưu và Hủy trả null', (t) async {
    phone(t);
    final ctl = TextEditingController(text: '5');
    int? res = -1;
    await t.pumpWidget(_host((ctx) async {
      res = await Get.dialog<int>(AppInputDialog(
        title: 'Tổng ngân sách dự kiến',
        subtitle: 'Mô tả',
        illustration: DialogArt.budget,
        cancelLabel: 'Hủy',
        confirmLabel: 'Lưu',
        onConfirm: () => Get.back(result: int.tryParse(ctl.text) ?? 0),
        child: DialogInputField(controller: ctl, label: 'Tổng ngân sách', keyboardType: TextInputType.number),
      ));
    }));
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    expect(find.text('Tổng ngân sách dự kiến'), findsOneWidget);
    await t.tap(find.text('Lưu'));
    await t.pumpAndSettle();
    expect(res, 5);
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    await t.tap(find.text('Hủy'));
    await t.pumpAndSettle();
    expect(res, isNull);
  });
}

Object? tester(WidgetTester t) => t.takeException();
