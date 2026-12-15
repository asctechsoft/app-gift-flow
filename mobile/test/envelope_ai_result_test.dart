import 'package:flutter_test/flutter_test.dart';
import 'package:gift_flow/services/application/envelope_ai_service.dart';

void main() {
  test('EnvelopeAiResult.fromJson đọc amount gợi ý', () {
    final r = EnvelopeAiResult.fromJson({
      'names': [
        {'name': 'Con Bác Hằng', 'confidence': 0.8},
      ],
      'best_name': 'Con Bác Hằng',
      'has_amount_text': true,
      'amount': 200000,
    });
    expect(r.bestName, 'Con Bác Hằng');
    expect(r.amount, 200000);
    expect(r.hasAmountText, isTrue);
  });

  test('amount null / 0 / sai kiểu -> null', () {
    for (final v in [null, 0, -5, 'abc']) {
      expect(EnvelopeAiResult.fromJson({'names': [], 'amount': v}).amount, isNull);
    }
  });
}
