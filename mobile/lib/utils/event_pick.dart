import '../models/data_models/gift_event.dart';

DateTime _dateOf(GiftEvent e) =>
    DateTime.tryParse(e.eventDate) ?? DateTime.fromMillisecondsSinceEpoch(0);

/// Chọn sự kiện hiện hành mặc định (BR-43):
/// 1) đang diễn ra (nhiều cái -> ngày diễn ra mới nhất), 2) sắp diễn ra gần nhất,
/// 3) đã kết thúc gần nhất. Không có sự kiện -> null.
GiftEvent? pickDefaultEvent(List<GiftEvent> events, DateTime now) {
  if (events.isEmpty) return null;
  final ongoing = <GiftEvent>[];
  final upcoming = <GiftEvent>[];
  final ended = <GiftEvent>[];
  for (final e in events) {
    switch (e.phaseOn(now)) {
      case EventPhase.ongoing:
        ongoing.add(e);
      case EventPhase.upcoming:
        upcoming.add(e);
      case EventPhase.ended:
        ended.add(e);
    }
  }
  int newestFirst(GiftEvent a, GiftEvent b) => _dateOf(b).compareTo(_dateOf(a));
  int soonestFirst(GiftEvent a, GiftEvent b) => _dateOf(a).compareTo(_dateOf(b));
  if (ongoing.isNotEmpty) return (ongoing..sort(newestFirst)).first;
  if (upcoming.isNotEmpty) return (upcoming..sort(soonestFirst)).first;
  return (ended..sort(newestFirst)).first;
}
