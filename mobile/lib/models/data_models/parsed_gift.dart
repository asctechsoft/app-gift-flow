/// Kết quả backend `POST /v1/ai/parse-gift` (chỉ phân tích, chưa lưu).
class ParsedGift {
  ParsedGift({
    required this.requestId,
    required this.transcript,
    this.guestName,
    this.relationship,
    this.amount,
    this.needsReview = true,
    this.possibleDuplicate = false,
    this.warnings = const [],
    this.fx,
  });

  final String requestId;
  final String transcript;
  final String? guestName;
  final String? relationship;

  /// VND nguyên; null nếu không rõ.
  final int? amount;
  final bool needsReview;
  final bool possibleDuplicate;
  final List<String> warnings;

  /// Có khi backend đã quy đổi tiền người nói sang tiền sự kiện (F-17b).
  final FxNote? fx;

  factory ParsedGift.fromJson(Map<String, dynamic> j) {
    final d = (j['data'] as Map?)?.cast<String, dynamic>() ?? const {};
    String? clean(Object? v) {
      final s = (v as String?)?.trim();
      return (s == null || s.isEmpty) ? null : s;
    }

    return ParsedGift(
      requestId: j['request_id'] as String? ?? '',
      transcript: j['transcript'] as String? ?? '',
      guestName: clean(d['guest_name']),
      relationship: clean(d['relationship']),
      amount: (d['amount'] as num?)?.toInt(),
      // Thiếu trường => coi là cần kiểm tra (không bao giờ tự tin khi dữ liệu lạ).
      needsReview: j['needs_review'] as bool? ?? true,
      possibleDuplicate: j['possible_duplicate'] as bool? ?? false,
      warnings:
          ((j['warnings'] as List?) ?? const []).whereType<String>().toList(),
      fx: FxNote.fromJson((d['fx'] as Map?)?.cast<String, dynamic>()),
    );
  }
}

/// Quy đổi tiền người nói -> tiền sự kiện (F-17b). Lưu kèm bản ghi dưới dạng cảnh báo `fx:...`
/// (không đổi schema) để màn duyệt hiện số gốc + tỷ giá và để đối soát về sau.
class FxNote {
  const FxNote(this.from, this.original, this.rate, this.asOf);
  final String from;
  final int original;
  final double rate;
  final String asOf;

  static FxNote? fromJson(Map<String, dynamic>? m) {
    if (m == null) return null;
    final from = m['from'] as String?;
    final orig = (m['original_amount'] as num?)?.toInt();
    final rate = (m['rate'] as num?)?.toDouble();
    if (from == null || orig == null || rate == null || rate <= 0) return null;
    return FxNote(from, orig, rate, m['as_of'] as String? ?? '');
  }

  String get warning => 'fx:$from:$original:$rate:$asOf';

  static FxNote? fromWarnings(List<String> warnings) {
    for (final w in warnings) {
      if (!w.startsWith('fx:')) continue;
      final p = w.split(':');
      if (p.length < 5) continue;
      final o = int.tryParse(p[2]);
      final r = double.tryParse(p[3]);
      if (o == null || r == null) continue;
      return FxNote(p[1], o, r, p.sublist(4).join(':'));
    }
    return null;
  }
}

enum SaveDecision {
  /// Rõ ràng + auto-save bật: lưu thành bản ghi đã xác nhận.
  autoSave,

  /// Thiếu/mơ hồ/nghi trùng/auto-save tắt: giữ ở "chờ xác nhận", KHÔNG cộng vào tổng.
  review,
}

/// Business rules phía client (BR04/05/06): không bao giờ tự xác nhận khi không chắc.
SaveDecision decideSave(
  ParsedGift p, {
  required bool autoSaveEnabled,
  int maxAmountVnd = 1000000000,
}) {
  if (!autoSaveEnabled) return SaveDecision.review;
  if (p.needsReview || p.possibleDuplicate) return SaveDecision.review;
  if ((p.guestName ?? '').isEmpty) return SaveDecision.review;
  final a = p.amount;
  if (a == null || a <= 0 || a > maxAmountVnd) return SaveDecision.review;
  return SaveDecision.autoSave;
}
