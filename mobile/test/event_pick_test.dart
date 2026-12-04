import 'package:flutter_test/flutter_test.dart';
import 'package:gift_flow/models/data_models/gift_event.dart';
import 'package:gift_flow/utils/event_pick.dart';

String _iso(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

GiftEvent _ev(String id, DateTime now, int dayOffset, {String status = 'active'}) => GiftEvent(
  id: id,
  name: id,
  eventDate: _iso(now.add(Duration(days: dayOffset))),
  status: status,
);

void main() {
  final now = DateTime(2026, 12, 4, 10);

  // BR-43 / F-01 AC1-4: chọn sự kiện hiện hành mặc định.
  group('pickDefaultEvent', () {
    test('không có sự kiện -> null (màn Danh sách hiện trạng thái trống)', () {
      expect(pickDefaultEvent(const [], now), isNull);
    });

    test('một sự kiện -> chọn chính nó', () {
      expect(pickDefaultEvent([_ev('a', now, 30)], now)!.id, 'a');
    });

    test('ưu tiên sự kiện đang diễn ra hơn sắp tới và đã qua', () {
      final list = [_ev('upcoming', now, 3), _ev('ended', now, -60), _ev('ongoing', now, -1)];
      expect(pickDefaultEvent(list, now)!.id, 'ongoing');
    });

    test('nhiều sự kiện đang diễn ra -> ngày diễn ra mới nhất', () {
      final list = [_ev('old', now, -5), _ev('today', now, 0), _ev('mid', now, -2)];
      expect(pickDefaultEvent(list, now)!.id, 'today');
    });

    test('không có đang diễn ra -> sự kiện sắp tới gần nhất', () {
      final list = [_ev('far', now, 90), _ev('near', now, 7), _ev('ended', now, -60)];
      expect(pickDefaultEvent(list, now)!.id, 'near');
    });

    test('chỉ còn sự kiện đã kết thúc -> cái gần nhất', () {
      final list = [_ev('older', now, -200), _ev('newer', now, -30)];
      expect(pickDefaultEvent(list, now)!.id, 'newer');
    });

    test('sự kiện đã đóng không được coi là đang diễn ra', () {
      final list = [_ev('closed', now, -1, status: 'closed'), _ev('upcoming', now, 10)];
      expect(pickDefaultEvent(list, now)!.id, 'upcoming');
    });

    test('còn nhận phong bì tới 7 ngày sau lễ (vẫn đang diễn ra)', () {
      final list = [_ev('d7', now, -7), _ev('upcoming', now, 2)];
      expect(pickDefaultEvent(list, now)!.id, 'd7');
      final list2 = [_ev('d8', now, -8), _ev('upcoming', now, 2)];
      expect(pickDefaultEvent(list2, now)!.id, 'upcoming');
    });
  });
}
