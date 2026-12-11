import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_flow/utils/keyboard_inset.dart';

void main() {
  setUp(KeyboardInsetFix.reset);

  // C-01: adjustResize + viewInsets bị cộng đôi.
  group('effectiveKeyboardInset', () {
    test('bàn phím đóng -> 0', () {
      expect(effectiveKeyboardInset(inset: 0, windowHeight: 800, baselineHeight: 800), 0);
    });

    test('cửa sổ không bị thu nhỏ -> giữ nguyên inset', () {
      expect(effectiveKeyboardInset(inset: 300, windowHeight: 800, baselineHeight: 800), 300);
    });

    test('cửa sổ đã thu nhỏ đúng bằng bàn phím -> inset hiệu lực 0', () {
      expect(effectiveKeyboardInset(inset: 300, windowHeight: 500, baselineHeight: 800), 0);
    });

    test('thu nhỏ một phần (từ nửa bàn phím trở lên) -> chỉ trừ phần đã thu nhỏ', () {
      expect(effectiveKeyboardInset(inset: 300, windowHeight: 650, baselineHeight: 800), 150);
    });

    test('không biết chiều cao gốc -> không đoán', () {
      expect(effectiveKeyboardInset(inset: 300, windowHeight: 500, baselineHeight: null), 300);
    });

    test('không bao giờ âm hoặc vượt inset gốc', () {
      expect(effectiveKeyboardInset(inset: 100, windowHeight: 200, baselineHeight: 800), 0);
      expect(effectiveKeyboardInset(inset: 100, windowHeight: 900, baselineHeight: 800), 100);
    });
  });

  group('KeyboardInsetFix.apply', () {
    MediaQueryData mq(double h, double inset, {double w = 400}) =>
        MediaQueryData(size: Size(w, h), viewInsets: EdgeInsets.only(bottom: inset));

    test('ghi nhớ chiều cao lúc đóng bàn phím rồi sửa inset khi mở', () {
      expect(KeyboardInsetFix.apply(mq(800, 0)).viewInsets.bottom, 0);
      expect(KeyboardInsetFix.apply(mq(500, 300)).viewInsets.bottom, 0);
    });

    test('cửa sổ co lại TRƯỚC khi viewInsets báo bàn phím -> vẫn sửa đúng', () {
      KeyboardInsetFix.apply(mq(800, 0));
      KeyboardInsetFix.apply(mq(500, 0)); // co trước, inset còn 0
      expect(KeyboardInsetFix.apply(mq(500, 300)).viewInsets.bottom, 0);
    });

    test('thanh điều hướng hiện lại cùng lúc với bàn phím -> inset hiệu lực 0', () {
      KeyboardInsetFix.apply(mq(800, 0));
      expect(KeyboardInsetFix.apply(mq(452, 300)).viewInsets.bottom, 0);
    });

    test('chỉ thanh điều hướng đổi (48px) mà bàn phím không co cửa sổ -> giữ inset', () {
      KeyboardInsetFix.apply(mq(800, 0));
      expect(KeyboardInsetFix.apply(mq(752, 300)).viewInsets.bottom, 300);
    });

    test('bàn phím mở mà cửa sổ không thu nhỏ (edge-to-edge) -> giữ inset', () {
      KeyboardInsetFix.apply(mq(800, 0));
      expect(KeyboardInsetFix.apply(mq(800, 300)).viewInsets.bottom, 300);
    });

    test('xoay màn hình khi bàn phím đang mở -> giữ số liệu hệ thống', () {
      KeyboardInsetFix.apply(mq(800, 0));
      expect(KeyboardInsetFix.apply(mq(300, 200, w: 800)).viewInsets.bottom, 200);
    });
  });

  // Hồi quy: không sửa thì hộp nhập bị đẩy lên cao gấp đôi (như ảnh lỗi).
  group('Hồi quy khoảng trống thừa trên bàn phím', () {
    Future<double> pumpSheet(WidgetTester t, {required bool fix}) async {
      KeyboardInsetFix.reset();
      const baseline = Size(400, 800);
      const keyboard = 300.0;
      Widget app(Size size, double inset) {
        final data = MediaQueryData(size: size, viewInsets: EdgeInsets.only(bottom: inset));
        return MediaQuery(
          data: data,
          child: Builder(
            builder: (c) => MediaQuery(
              data: fix ? KeyboardInsetFix.apply(MediaQuery.of(c)) : MediaQuery.of(c),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Material(
                  child: Scaffold(
                    body: Column(
                      children: [
                        const SizedBox(height: 48, child: Placeholder()),
                        Expanded(child: Container(key: const Key('rest'))),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }

      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      t.view.physicalSize = baseline;
      await t.pumpWidget(app(baseline, 0));
      // Android adjustResize: cửa sổ thu nhỏ đúng bằng bàn phím, viewInsets vẫn báo đủ.
      t.view.physicalSize = const Size(400, 800 - keyboard);
      await t.pumpWidget(app(const Size(400, 800 - keyboard), keyboard));
      return t.getSize(find.byKey(const Key('rest'))).height;
    }

    // Cửa sổ 500px (đã co vì bàn phím 300px), ô nhập cao 48px.
    testWidgets('không sửa: bàn phím bị trừ hai lần (bug tái hiện)', (t) async {
      expect(await pumpSheet(t, fix: false), closeTo(500 - 300 - 48, 1));
    });

    testWidgets('có sửa: nội dung chiếm đủ vùng nhìn thấy trên bàn phím', (t) async {
      expect(await pumpSheet(t, fix: true), closeTo(500 - 48, 1));
    });
  });
}
