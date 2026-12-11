import 'package:flutter_test/flutter_test.dart';
import 'package:gift_flow/models/data_models/parsed_gift.dart';

Map<String, dynamic> resp({
  String? name = 'Anh Long',
  String? rel,
  Object? amount = 2000000,
  bool review = false,
  bool dup = false,
  List<String> warnings = const [],
}) => {
  'request_id': 'r1',
  'transcript': 'Anh Long mừng hai triệu',
  'data': {
    'guest_name': name,
    'relationship': rel,
    'amount': amount,
    'currency': 'VND',
  },
  'needs_review': review,
  'possible_duplicate': dup,
  'warnings': warnings,
};

void main() {
  fxTests();
  group('ParsedGift.fromJson', () {
    test('đọc đúng dữ liệu hợp lệ', () {
      final p = ParsedGift.fromJson(resp(rel: 'bạn bố'));
      expect(p.guestName, 'Anh Long');
      expect(p.relationship, 'bạn bố');
      expect(p.amount, 2000000);
      expect(p.needsReview, isFalse);
    });
    test('chuỗi rỗng -> null, số double -> int', () {
      final p = ParsedGift.fromJson(resp(name: '  ', amount: 500000.0));
      expect(p.guestName, isNull);
      expect(p.amount, 500000);
    });
    test('thiếu needs_review -> coi là cần kiểm tra', () {
      final j = resp()..remove('needs_review');
      expect(ParsedGift.fromJson(j).needsReview, isTrue);
    });
    test('JSON rỗng/lạ không crash và không tự tin', () {
      final p = ParsedGift.fromJson({});
      expect(p.amount, isNull);
      expect(p.needsReview, isTrue);
      expect(decideSave(p, autoSaveEnabled: true), SaveDecision.review);
    });
  });

  group('decideSave (business rules)', () {
    SaveDecision d(Map<String, dynamic> j, {bool auto = true}) =>
        decideSave(ParsedGift.fromJson(j), autoSaveEnabled: auto);

    test('"Anh Long mừng hai triệu" rõ ràng -> tự lưu', () {
      expect(d(resp()), SaveDecision.autoSave);
    });
    test('tắt auto-save -> luôn chờ xác nhận', () {
      expect(d(resp(), auto: false), SaveDecision.review);
    });
    test('"Anh Long mừng..." (không có số tiền) -> chờ xác nhận', () {
      expect(
        d(resp(amount: null, review: true, warnings: ['amount_missing'])),
        SaveDecision.review,
      );
    });
    test('thiếu tên -> chờ xác nhận', () {
      expect(d(resp(name: null)), SaveDecision.review);
    });
    test('nghi trùng -> chờ xác nhận, không tự lưu', () {
      expect(
        d(resp(dup: true, warnings: ['possible_duplicate'])),
        SaveDecision.review,
      );
    });
    test('AI đánh dấu needs_review (vd. tên không chắc) -> chờ xác nhận', () {
      expect(
        d(resp(review: true, warnings: ['name_uncertain'])),
        SaveDecision.review,
      );
    });
    test('số tiền 0, âm hoặc vượt trần -> chờ xác nhận', () {
      expect(d(resp(amount: 0)), SaveDecision.review);
      expect(d(resp(amount: -5)), SaveDecision.review);
      expect(d(resp(amount: 2000000000)), SaveDecision.review);
    });
  });
}

void fxTests() {
  group('F-17b quy đổi tiền (FxNote)', () {
    final j = resp(amount: 2600000, review: true, warnings: ['currency_converted']);
    (j['data'] as Map)['fx'] = {
      'from': 'USD',
      'to': 'VND',
      'original_amount': 100,
      'rate': 26000,
      'as_of': '2026-12-09',
      'source': 'live',
    };
    test('đọc fx từ data.fx', () {
      final p = ParsedGift.fromJson(j);
      expect(p.fx, isNotNull);
      expect(p.fx!.from, 'USD');
      expect(p.fx!.original, 100);
      expect(p.fx!.rate, 26000);
      expect(p.amount, 2600000);
    });
    test('quy đổi luôn phải duyệt tay, không auto-save', () {
      final p = ParsedGift.fromJson(j);
      expect(decideSave(p, autoSaveEnabled: true), SaveDecision.review);
    });
    test('mã hoá/giải mã cảnh báo fx: không mất số gốc + tỷ giá', () {
      final w = ParsedGift.fromJson(j).fx!.warning;
      final back = FxNote.fromWarnings(['x', w]);
      expect(back!.from, 'USD');
      expect(back.original, 100);
      expect(back.rate, 26000);
      expect(back.asOf, '2026-12-09');
    });
    test('thiếu/hỏng fx -> null, không văng lỗi', () {
      expect(ParsedGift.fromJson(resp()).fx, isNull);
      expect(FxNote.fromWarnings(['fx:USD']), isNull);
      expect(FxNote.fromWarnings(['fx:USD:abc:1:x']), isNull);
      expect(FxNote.fromJson({'from': 'USD', 'rate': 0}), isNull);
    });
  });
}
