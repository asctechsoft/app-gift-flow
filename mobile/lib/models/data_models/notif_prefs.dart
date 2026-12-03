/// Âm thông báo người dùng chọn. [id] cũng là hậu tố của kênh thông báo Android
/// và tên file trong `android/app/src/main/res/raw/snd_<id>.wav`.
class NotifSound {
  const NotifSound(this.id, this.titleKey, this.descKey);
  final String id;
  final String titleKey;
  final String descKey;

  /// Âm mặc định của hệ thống.
  static const String system = 'default';

  /// Không phát âm (chỉ hiện thông báo).
  static const String none = 'none';

  static const List<NotifSound> all = [
    NotifSound(system, 'snd_default', 'snd_default_sub'),
    NotifSound('happy', 'snd_happy', 'snd_happy_sub'),
    NotifSound('soft', 'snd_soft', 'snd_soft_sub'),
    NotifSound('modern', 'snd_modern', 'snd_modern_sub'),
    NotifSound('classic', 'snd_classic', 'snd_classic_sub'),
    NotifSound(none, 'snd_none', 'snd_none_sub'),
  ];

  static NotifSound byId(String id) =>
      all.firstWhere((s) => s.id == id, orElse: () => all.first);
}

/// Khoảng thời gian im lặng: không phát thông báo (có thể qua nửa đêm, lặp theo thứ).
/// `days` là các thứ trong tuần (1 = Thứ 2 ... 7 = Chủ nhật) mà khoảng im lặng BẮT ĐẦU.
class QuietHours {
  const QuietHours({
    this.enabled = false,
    this.startMin = 22 * 60,
    this.endMin = 7 * 60,
    this.days = const {1, 2, 3, 4, 5, 6, 7},
  });

  final bool enabled;
  final int startMin;
  final int endMin;
  final Set<int> days;

  bool get crossesMidnight => startMin > endMin;

  /// [t] có nằm trong khoảng im lặng không.
  bool contains(DateTime t) {
    if (!enabled || startMin == endMin) return false;
    final m = t.hour * 60 + t.minute;
    if (!crossesMidnight) {
      return days.contains(t.weekday) && m >= startMin && m < endMin;
    }
    if (m >= startMin) return days.contains(t.weekday);
    if (m < endMin) {
      final prev = DateTime(t.year, t.month, t.day - 1);
      return days.contains(prev.weekday);
    }
    return false;
  }

  /// Nếu [t] rơi vào khoảng im lặng thì lùi tới lúc kết thúc, ngược lại giữ nguyên.
  DateTime adjust(DateTime t) {
    if (!contains(t)) return t;
    final m = t.hour * 60 + t.minute;
    final endDay = crossesMidnight && m >= startMin
        ? DateTime(t.year, t.month, t.day + 1)
        : DateTime(t.year, t.month, t.day);
    return DateTime(endDay.year, endDay.month, endDay.day, endMin ~/ 60, endMin % 60);
  }

  static String fmt(int min) =>
      '${(min ~/ 60).toString().padLeft(2, '0')}:${(min % 60).toString().padLeft(2, '0')}';

  QuietHours copyWith({bool? enabled, int? startMin, int? endMin, Set<int>? days}) =>
      QuietHours(
        enabled: enabled ?? this.enabled,
        startMin: startMin ?? this.startMin,
        endMin: endMin ?? this.endMin,
        days: days ?? this.days,
      );
}

/// Bộ tuỳ chọn thông báo (đọc từ cài đặt, truyền thuần vào bộ lập lịch để test được).
class NotifPrefs {
  const NotifPrefs({
    this.enabled = true,
    this.remindEvent = true,
    this.remindTask = true,
    this.remindEnvelope = true,
    this.periodicReport = false,
    this.vibrate = true,
    this.sound = NotifSound.system,
    this.quiet = const QuietHours(),
  });

  final bool enabled;
  final bool remindEvent;
  final bool remindTask;
  final bool remindEnvelope;
  final bool periodicReport;
  final bool vibrate;
  final String sound;
  final QuietHours quiet;
}
