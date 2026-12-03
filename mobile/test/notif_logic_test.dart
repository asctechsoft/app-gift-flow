import 'package:flutter/widgets.dart' show Locale;
import 'package:get/get.dart';
import 'package:gift_flow/utils/date_fmt.dart';
import 'package:gift_flow/utils/money.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_flow/models/data_models/notif_prefs.dart';
import 'package:gift_flow/repository/gift_filter.dart';
import 'package:gift_flow/services/application/envelope_ai_service.dart';

void main() {
  group('QuietHours', () {
    test('tắt -> không im lặng', () {
      expect(const QuietHours().contains(DateTime(2026, 5, 4, 23)), isFalse);
    });

    test('qua nửa đêm 22:00-07:00', () {
      const q = QuietHours(enabled: true);
      expect(q.contains(DateTime(2026, 5, 4, 23, 30)), isTrue);
      expect(q.contains(DateTime(2026, 5, 5, 6, 59)), isTrue);
      expect(q.contains(DateTime(2026, 5, 5, 7, 0)), isFalse);
      expect(q.contains(DateTime(2026, 5, 5, 12)), isFalse);
    });

    test('chỉ áp dụng cho ngày đã chọn', () {
      // 2026-05-04 là thứ Hai; chỉ chọn thứ Ba -> tối thứ Hai không im lặng.
      const q = QuietHours(enabled: true, days: {2});
      expect(q.contains(DateTime(2026, 5, 4, 23)), isFalse);
      expect(q.contains(DateTime(2026, 5, 5, 23)), isTrue);
    });
  });

  group('EnvelopeAiResult', () {
    test('đọc JSON backend, không có số tiền', () {
      final r = EnvelopeAiResult.fromJson({
        'names': [
          {'name': 'Nguyễn Văn A', 'confidence': 0.9},
        ],
        'best_name': 'Nguyễn Văn A',
        'relationship_guess': 'Bạn bè',
        'has_amount_text': true,
      });
      expect(r.found, isTrue);
      expect(r.bestName, 'Nguyễn Văn A');
      expect(r.hasAmountText, isTrue);
      expect(r.fromAi, isTrue);
    });

    test('rỗng -> không tìm thấy', () {
      expect(EnvelopeAiResult.fromJson({'names': [], 'best_name': ''}).found, isFalse);
    });
  });

  test('GiftSort có Tên Z→A', () {
    expect(GiftSort.values, contains(GiftSort.nameDesc));
  });

  group('Money / DateFmt theo ngôn ngữ', () {
    setUp(() {
      Get.clearTranslations();
      Get.addTranslations({
        'vi_VN': {'currency_suffix': 'đ'},
        'en_US': {'currency_suffix': 'VND'},
      });
    });
    tearDown(() => Get.locale = null);

    test('tiếng Việt: 2.000.000 đ', () {
      Get.locale = const Locale('vi', 'VN');
      expect(Money.format(2000000), '2.000.000 đ');
      expect(DateFmt.display('2026-12-04'), '04/12/2026');
    });

    test('tiếng Anh: 2,000,000 VND và ngày kiểu Mỹ', () async {
      await initializeDateFormatting('en_US');
      Get.locale = const Locale('en', 'US');
      expect(Money.format(2000000), '2,000,000 VND');
      expect(DateFmt.display('2026-12-04'), '12/4/2026');
    });

    test('parse nhận mọi định dạng', () {
      expect(Money.parse('2.000.000 đ'), 2000000);
      expect(Money.parse('2,000,000 VND'), 2000000);
      expect(Money.parse(''), isNull);
    });
  });
}
