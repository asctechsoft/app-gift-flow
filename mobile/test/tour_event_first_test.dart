import 'package:flutter_test/flutter_test.dart';
import 'package:gift_flow/tour/tour_steps.dart';

void main() {
  group('Tour màn tạo sự kiện đầu tiên', () {
    test('có đúng một bước, trỏ vào nút Tạo sự kiện', () {
      final steps = tourSteps.where((s) => s.tab == eventFirstTourGroup).toList();
      expect(steps.length, 1);
      expect(steps.first.anchorId, TourAnchors.eventFirstCreate);
      expect(steps.first.titleKey, 'tour_event_first_t');
      expect(steps.first.textKey, 'tour_event_first');
    });
    test('nhóm mới nằm trong tourGroupCount (Xem lại hướng dẫn xóa được cờ) và không phải tab dưới', () {
      expect(eventFirstTourGroup, lessThan(tourGroupCount));
      expect(eventFirstTourGroup, greaterThanOrEqualTo(planTourGroup)); // đổi tab không hủy tour này
    });
  });
}
