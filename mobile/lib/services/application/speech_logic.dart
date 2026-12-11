/// Logic thuần Dart cho nhận dạng giọng nói trên máy (test được, không phụ thuộc plugin).
library;

String _normId(String id) => id.toLowerCase().replaceAll('-', '_');

/// Mã ngôn ngữ tương đương trong danh sách của hệ thống (Android cũ dùng `in` cho id;
/// một số máy trả `cmn` cho tiếng Quan thoại).
Set<String> _langAliases(String lang) {
  switch (lang) {
    case 'id':
      return {'id', 'in'};
    case 'zh':
      return {'zh', 'cmn'};
    default:
      return {lang};
  }
}

const Map<String, String> _defaultRegion = {
  'vi': 'vn',
  'en': 'us',
  'ko': 'kr',
  'ja': 'jp',
  'zh': 'cn',
  'cmn': 'cn',
  'id': 'id',
  'in': 'id',
};

/// Chọn locale nhận dạng giọng nói theo ngôn ngữ app (F-17): ưu tiên đúng `ngôn ngữ_quốc gia`
/// (vd `zh_TW`), rồi vùng mặc định của ngôn ngữ (`ko_KR`), rồi bất kỳ locale cùng ngôn ngữ.
/// Trả `null` nếu máy không hỗ trợ ngôn ngữ đó.
String? pickSpeechLocale(Iterable<String> ids, String languageCode,
    [String? country]) {
  final langs = _langAliases(languageCode.toLowerCase());
  final c = (country ?? '').toLowerCase();
  String? sameLang;
  String? defaultRegion;
  for (final id in ids) {
    final parts = _normId(id).split('_');
    if (!langs.contains(parts.first)) continue;
    final region = parts.length > 1 ? parts.last : '';
    if (c.isNotEmpty && region == c) return id;
    sameLang ??= id;
    if (defaultRegion == null && region == _defaultRegion[parts.first])
      defaultRegion = id;
  }
  return defaultRegion ?? sameLang;
}

/// Như [pickSpeechLocale] nhưng không có thì thử tiếng Anh (en_US); null nếu cả hai đều không có.
String? pickSpeechLocaleWithFallback(Iterable<String> ids, String languageCode,
        [String? country]) =>
    pickSpeechLocale(ids, languageCode, country) ??
    pickSpeechLocale(ids, 'en', 'US');

/// Chọn locale tiếng Việt: ưu tiên `vi_VN`, sau đó bất kỳ `vi*`; `null` nếu máy không hỗ trợ.
String? pickVietnameseLocale(Iterable<String> ids) =>
    pickSpeechLocale(ids, 'vi', 'VN');

/// Bộ đệm một LƯỢT nói (= một phong bì).
///
/// Bộ nhận dạng của hệ thống tự kết thúc sau ~2 giây im lặng; để người dùng được
/// ngập ngừng, bộ đệm GOM các phiên nhận dạng liên tiếp của cùng một lượt và chỉ
/// gửi đi khi đủ thời gian im lặng ([send]) hoặc người dùng chạm mic.
///
/// - partial: chỉ hiện chữ ([onLive]), KHÔNG gửi.
/// - final: được chốt vào câu của lượt; callback final lặp lại bị bỏ.
/// - [commitPartial]: máy không gửi final khi hết phiên -> chốt partial còn sót.
/// - [send]: gửi cả câu đúng một lần; chống gửi trùng khi retry/callback muộn.
class TurnBuffer {
  TurnBuffer({
    required this.onLive,
    required this.onUtterance,
    DateTime Function()? clock,
    this.dedupeWindow = const Duration(seconds: 5),
    this.minLetters = 3,
  }) : _clock = clock ?? DateTime.now;

  final void Function(String text) onLive;
  final void Function(String text) onUtterance;
  final Duration dedupeWindow;
  final int minLetters;
  final DateTime Function() _clock;

  String _committed = '';
  String _partial = '';
  String _lastFinal = '';
  String _lastSent = '';
  DateTime _lastSentAt = DateTime.fromMillisecondsSinceEpoch(0);
  int _results = 0;
  late DateTime _lastChangeAt = _clock();

  /// Lần cuối câu nói THAY ĐỔI (có thêm/đổi chữ). Tiếng ồn nền và kết quả lặp lại
  /// không làm mới mốc này -> đo "im lặng" chính xác để tự gửi.
  DateTime get lastChangeAt => _lastChangeAt;

  static String _norm(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');

  static String _join(String a, String b) =>
      a.isEmpty ? b : (b.isEmpty ? a : '$a $b');

  /// Toàn bộ chữ của lượt hiện tại (đã chốt + đang nói).
  String get text => _join(_committed, _partial);
  bool get hasText => text.isNotEmpty;

  /// Số lần callback kết quả đã nhận (để hiển thị/chẩn đoán).
  int get resultCount => _results;

  void onResult(String words, {required bool isFinal}) {
    _results++;
    final before = text;
    final w = words.trim();
    if (isFinal) {
      _partial = '';
      if (w.isNotEmpty && w != _lastFinal) {
        _committed = _join(_committed, w);
        _lastFinal = w;
      }
    } else {
      _partial = w;
    }
    // So sánh bỏ dấu câu/hoa thường/khoảng trắng: máy hay thêm "." hoặc đổi hoa thường
    // giữa các kết quả mà người nói chưa nói thêm gì.
    if (_norm(text) != _norm(before)) _lastChangeAt = _clock();
    onLive(text);
  }

  /// Hết một phiên nhận dạng mà không có final: giữ lại partial cuối cùng.
  void commitPartial() {
    if (_partial.isNotEmpty) {
      _committed = _join(_committed, _partial);
      _lastFinal = _partial;
      _partial = '';
    }
    onLive(text);
  }

  /// Gửi cả câu của lượt. Trả về true nếu thực sự gửi.
  bool send() {
    final t = text;
    _committed = '';
    _partial = '';
    _lastFinal = '';
    onLive('');
    return _emit(t);
  }

  /// Bắt đầu lượt mới: bỏ mọi chữ còn sót, giữ chống-trùng giữa các lượt.
  void reset() {
    _committed = '';
    _partial = '';
    _lastFinal = '';
    _lastChangeAt = _clock();
    onLive('');
  }

  bool _emit(String t) {
    if (t.replaceAll(RegExp(r'\s'), '').length < minLetters) return false;
    final recent = _clock().difference(_lastSentAt) < dedupeWindow;
    if (recent &&
        _lastSent.isNotEmpty &&
        (t == _lastSent ||
            t.startsWith(_lastSent) ||
            _lastSent.startsWith(t))) {
      return false;
    }
    _lastSent = t;
    _lastSentAt = _clock();
    onUtterance(t);
    return true;
  }
}

/// Mức âm thanh để báo người dùng nói quá nhỏ.
/// [maxLevel] là mức lớn nhất (dB của bộ nhận dạng, khoảng -2 im .. 10 to) trong lượt.
enum VoiceHint {
  /// Đang ổn / chưa cần nhắc.
  none,

  /// Không nghe thấy gì (mic gần như im): nói to hơn / lại gần micro.
  tooQuiet,

  /// Có tiếng nhưng không nhận ra chữ: nói rõ hơn.
  notRecognized,
}

VoiceHint voiceHint({
  required Duration elapsed,
  required bool hasText,
  required double maxLevel,
  Duration grace = const Duration(seconds: 4),
  double quietLevel = 1.0,
}) {
  if (hasText || elapsed < grace) return VoiceHint.none;
  return maxLevel < quietLevel ? VoiceHint.tooQuiet : VoiceHint.notRecognized;
}

/// Chính sách nghe liên tiếp, KHÔNG cho phép vòng lặp mở mic vô hạn:
/// chỉ tự nghe tiếp sau một lượt có câu hợp lệ. Lượt rỗng (im lặng/không nhận
/// ra gì) thì dừng ở trạng thái sẵn sàng, chờ người dùng chạm mic.
class TurnPolicy {
  /// Trần an toàn số lượt tự khởi động liên tiếp trong một phiên.
  static const int maxAutoTurns = 100;

  int _autoTurns = 0;

  bool shouldAutoRestart({required bool turnHadUtterance}) {
    if (!turnHadUtterance) return false;
    if (_autoTurns >= maxAutoTurns) return false;
    _autoTurns++;
    return true;
  }

  /// Người dùng chủ động chạm mic: bắt đầu lại bộ đếm.
  void userStartedTurn() => _autoTurns = 0;
}
