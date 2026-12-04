import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_flow/presentation/dialogs/rate_app_dialog.dart';
import 'package:gift_flow/services/application/feedback_service.dart';

void main() {
  // BR-44: bottom sheet đánh giá chỉ hiện một lần và không hiện nếu đã mở cửa hàng.
  group('FeedbackService.rateSheetDue', () {
    test('chưa hiện, chưa mở cửa hàng -> đến hạn', () {
      expect(FeedbackService.rateSheetDue(shown: false, storeOpenedAt: 0), isTrue);
    });
    test('đã hiện một lần -> không hiện lại', () {
      expect(FeedbackService.rateSheetDue(shown: true, storeOpenedAt: 0), isFalse);
    });
    test('đã mở cửa hàng -> không hiện', () {
      expect(FeedbackService.rateSheetDue(shown: false, storeOpenedAt: 1700000000000), isFalse);
    });
  });

  // F-14 AC3-4: sao nhảy lần lượt 1 -> 5 rồi sáng đủ; chạm để đổi.
  group('RateStars', () {
    Widget host(List<int> log, {bool autoPlay = true}) => MaterialApp(
      home: Scaffold(body: Center(child: RateStars(onChanged: log.add, autoPlay: autoPlay))),
    );

    int filled(WidgetTester t) => t
        .widgetList<Icon>(find.byIcon(Icons.star_rounded))
        .where((i) => i.color != null && i.color!.toARGB32() == 0xFFFFB800)
        .length;

    testWidgets('tự chạy 1,2,3,4,5 rồi giữ đủ 5 sao vàng', (t) async {
      final log = <int>[];
      await t.pumpWidget(host(log));
      expect(filled(t), 0);
      await t.pump(const Duration(milliseconds: 260));
      await t.pump(const Duration(milliseconds: 180 * 5));
      await t.pumpAndSettle();
      expect(log, [1, 2, 3, 4, 5]);
      expect(filled(t), 5);
    });

    testWidgets('chạm sao 3 chọn 3 sao và dừng hiệu ứng', (t) async {
      final log = <int>[];
      await t.pumpWidget(host(log));
      await t.pump(const Duration(milliseconds: 260));
      await t.tap(find.byType(GestureDetector).at(2));
      await t.pumpAndSettle();
      expect(log.last, 3);
      expect(filled(t), 3);
      await t.pump(const Duration(seconds: 2));
      expect(log.last, 3);
    });

    testWidgets('autoPlay=false: không tự chạy', (t) async {
      final log = <int>[];
      await t.pumpWidget(host(log, autoPlay: false));
      await t.pump(const Duration(seconds: 2));
      expect(log, isEmpty);
      expect(filled(t), 0);
    });
  });
}
