import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import 'api_client.dart';

/// Một tên ứng viên đọc được trên phong bì.
class EnvelopeName {
  const EnvelopeName(this.name, this.confidence);
  final String name;
  final double confidence;
}

/// Kết quả AI đọc phong bì: TÊN người tặng + số tiền gợi ý (nếu thấy). Người dùng luôn kiểm tra/sửa trước khi lưu.
class EnvelopeAiResult {
  const EnvelopeAiResult({
    this.names = const [],
    this.bestName,
    this.relationshipGuess,
    this.hasAmountText = false,
    this.amount,
    this.fromAi = true,
  });

  final List<EnvelopeName> names;
  final String? bestName;
  final String? relationshipGuess;

  /// Trên phong bì có ghi số tiền (app không đọc số tiền, chỉ nhắc người dùng nhập).
  final bool hasAmountText;

  /// Số tiền AI đọc được (chữ viết hoặc cộng tờ tiền thấy rõ); chỉ là gợi ý, người dùng sửa được.
  final int? amount;

  /// false = kết quả dự phòng đọc chữ trên máy (khi không gọi được AI).
  final bool fromAi;

  bool get found => (bestName ?? '').trim().isNotEmpty;

  factory EnvelopeAiResult.fromJson(Map<String, dynamic> j) {
    String? clean(Object? v) {
      final s = (v as String?)?.trim();
      return (s == null || s.isEmpty) ? null : s;
    }

    final names = <EnvelopeName>[];
    for (final e in (j['names'] as List?) ?? const []) {
      if (e is Map) {
        final n = clean(e['name']);
        if (n != null) {
          names.add(
              EnvelopeName(n, ((e['confidence'] as num?) ?? 0).toDouble()));
        }
      }
    }
    final best =
        clean(j['best_name']) ?? (names.isEmpty ? null : names.first.name);
    return EnvelopeAiResult(
      names: names,
      bestName: best,
      relationshipGuess: clean(j['relationship_guess']),
      hasAmountText: j['has_amount_text'] == true,
      amount: (j['amount'] is num && (j['amount'] as num) > 0)
          ? (j['amount'] as num).round()
          : null,
    );
  }
}

class _PrepareArgs {
  _PrepareArgs(
      this.bytes, this.quarterTurns, this.flip, this.maxEdge, this.quality);
  final Uint8List bytes;
  final int quarterTurns;
  final bool flip;
  final int maxEdge;
  final int quality;
}

Uint8List _prepareSync(_PrepareArgs a) {
  var image = img.decodeImage(a.bytes);
  if (image == null) return a.bytes;
  image = img.bakeOrientation(image);
  final turns = a.quarterTurns % 4;
  if (turns != 0) image = img.copyRotate(image, angle: 90 * turns);
  if (a.flip) image = img.flipHorizontal(image);
  final longest = image.width > image.height ? image.width : image.height;
  if (longest > a.maxEdge) {
    image = image.width >= image.height
        ? img.copyResize(image, width: a.maxEdge)
        : img.copyResize(image, height: a.maxEdge);
  }
  return Uint8List.fromList(img.encodeJpg(image, quality: a.quality));
}

/// Chuẩn bị ảnh phong bì (xoay/lật, thu nhỏ, JPEG) rồi gọi backend AI đọc tên.
class EnvelopeAiService {
  EnvelopeAiService(this._api);
  final ApiClient _api;

  /// Ảnh gửi đi tối đa ~1024px cạnh dài (đủ đọc chữ tay, ít token ảnh hơn), JPEG chất lượng 82 (thường < 400 KB).
  static Future<Uint8List> prepare(
    Uint8List bytes, {
    int quarterTurns = 0,
    bool flip = false,
    int maxEdge = 1024,
    int quality = 82,
  }) =>
      compute(_prepareSync,
          _PrepareArgs(bytes, quarterTurns, flip, maxEdge, quality));

  Future<EnvelopeAiResult> read(Uint8List jpeg) async {
    final j = await _api.readEnvelope(imageBase64: base64Encode(jpeg));
    return EnvelopeAiResult.fromJson(j);
  }
}
