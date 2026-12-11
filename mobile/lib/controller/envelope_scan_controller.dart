import '../services/application/plan_service.dart';
import 'dart:io';
import 'dart:typed_data';

import 'package:asc_common/asc_common.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';

import '../services/application/api_client.dart';
import '../services/application/envelope_ai_service.dart';
import '../services/application/envelope_scanner.dart';
import '../utils/analytics.dart';

/// Các bước AI đọc phong bì (hiển thị ở thẻ tiến trình khi quét).
enum ScanPhase { idle, detect, read, extract, confirm }

/// Luồng quét phong bì: ảnh (camera / thư viện) -> AI đọc TÊN -> màn xác nhận -> lưu vào danh sách.
/// Số tiền không đọc từ ảnh: người dùng tự nhập ở màn xác nhận.
class EnvelopeScanController extends GetxController {
  EnvelopeScanController(this._ai);
  final EnvelopeAiService _ai;
  static final AscLogger _log = AscLogger();

  /// Ảnh gốc người dùng chụp/chọn.
  final Rxn<Uint8List> original = Rxn<Uint8List>();

  /// true = ảnh đã được cắt theo khung quét (chụp bằng camera) -> màn xác nhận vẽ đầy khung.
  final RxBool framed = false.obs;
  final RxInt quarterTurns = 0.obs;
  final RxBool flipped = false.obs;
  final Rx<ScanPhase> phase = ScanPhase.idle.obs;
  final RxBool busy = false.obs;
  final Rx<EnvelopeAiResult?> result = Rx<EnvelopeAiResult?>(null);

  /// Mã lỗi hiển thị cho người dùng (key chuỗi), null = không lỗi.
  final RxnString errorKey = RxnString();

  /// Tăng mỗi khi có kết quả mới để màn xác nhận điền lại ô nhập.
  final RxInt resultVersion = 0.obs;

  int _gen = 0;

  /// Tỉ lệ tiến trình 0..1 theo bước hiện tại.
  double get progress => switch (phase.value) {
        ScanPhase.idle => 0,
        ScanPhase.detect => 0.2,
        ScanPhase.read => 0.5,
        ScanPhase.extract => 0.8,
        ScanPhase.confirm => 1,
      };

  void reset() {
    _gen++;
    original.value = null;
    framed.value = false;
    quarterTurns.value = 0;
    flipped.value = false;
    phase.value = ScanPhase.idle;
    busy.value = false;
    result.value = null;
    errorKey.value = null;
  }

  /// Nhận ảnh mới và chạy AI. Trả về true nếu có ảnh hợp lệ.
  /// [runAi] = false (chụp thủ công): chỉ giữ ảnh, người dùng tự nhập hoặc bấm "Đọc tên bằng AI".
  Future<bool> useImage(Uint8List bytes, {bool runAi = true, bool framed = false}) async {
    reset();
    original.value = bytes;
    this.framed.value = framed;
    if (runAi) {
      await process();
    } else {
      result.value = const EnvelopeAiResult(fromAi: false);
      resultVersion.value++;
      phase.value = ScanPhase.confirm;
    }
    return original.value != null;
  }

  Future<void> rotate() async {
    quarterTurns.value = (quarterTurns.value + 1) % 4;
    await process();
  }

  Future<void> flip() async {
    flipped.value = !flipped.value;
    await process();
  }

  Future<void> resetTransforms() async {
    if (quarterTurns.value == 0 && !flipped.value) return;
    quarterTurns.value = 0;
    flipped.value = false;
    await process();
  }

  /// Chạy lại AI trên ảnh hiện tại (đã áp dụng xoay/lật).
  Future<void> process() async {
    final src = original.value;
    if (src == null) return;
    final gen = ++_gen;
    busy.value = true;
    errorKey.value = null;
    phase.value = ScanPhase.detect;
    try {
      final jpeg = await EnvelopeAiService.prepare(
        src,
        quarterTurns: quarterTurns.value,
        flip: flipped.value,
      );
      if (gen != _gen) return;
      phase.value = ScanPhase.read;
      EnvelopeAiResult r;
      var scanOutcome = 'success';
      try {
        if (!PlanService.hasAi) {
          errorKey.value = 'scan_err_plan';
          throw _NoAiPlan();
        }
        final fut = _ai.read(jpeg);
        // Chuyển bước hiển thị khi chờ phản hồi (đọc -> trích xuất).
        Future.delayed(const Duration(milliseconds: 1500), () {
          if (gen == _gen && phase.value == ScanPhase.read) phase.value = ScanPhase.extract;
        });
        r = await fut;
      } on _NoAiPlan {
        scanOutcome = 'ai_failed';
        r = await _fallback(jpeg); // Free hết dùng thử: đọc trên máy, không gọi AI
      } on ApiException catch (e) {
        _log.warning('read envelope api ${e.status} ${e.code}');
        if (e.status == 429) {
          scanOutcome = 'quota';
          Analytics.quotaReached('ai_photo');
        } else {
          scanOutcome = 'ai_failed';
        }
        errorKey.value = (e.code == 'plan_required' || e.code == 'trial_expired')
            ? 'scan_err_plan'
            : e.status == 429 ? 'scan_err_quota' : 'scan_err_ai';
        r = await _fallback(jpeg);
      } on NetworkException {
        errorKey.value = 'scan_err_offline';
        scanOutcome = 'ai_failed';
        r = await _fallback(jpeg);
      }
      if (gen != _gen) return;
      phase.value = ScanPhase.extract;
      result.value = r;
      resultVersion.value++;
      phase.value = ScanPhase.confirm;
      if (scanOutcome == 'success' && r.names.isEmpty && r.bestName == null) scanOutcome = 'no_text';
      Analytics.scanResult(scanOutcome);
    } catch (e, st) {
      _log.error('process envelope failed', e, st);
      if (gen == _gen) {
        Analytics.scanResult('error');
        errorKey.value = 'scan_failed';
        result.value = const EnvelopeAiResult(fromAi: false);
        resultVersion.value++;
        phase.value = ScanPhase.confirm;
      }
    } finally {
      if (gen == _gen) busy.value = false;
    }
  }

  /// Khi không gọi được AI: đọc chữ trên máy (ML Kit) để gợi ý tên - vẫn không tự lưu.
  Future<EnvelopeAiResult> _fallback(Uint8List jpeg) async {
    try {
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/envelope_scan.jpg');
      await f.writeAsBytes(jpeg, flush: true);
      final ScanResult r;
      try {
        r = await EnvelopeScanner().recognizePath(f.path);
      } finally {
        // Ảnh phong bì chứa tên người: không để lại trong thư mục tạm.
        try {
          await f.delete();
        } catch (_) {}
      }
      final names = r.lines.take(3).map((l) => EnvelopeName(l, 0.3)).toList();
      return EnvelopeAiResult(
        names: names,
        bestName: names.isEmpty ? null : names.first.name,
        hasAmountText: r.amountVnd != null,
        fromAi: false,
      );
    } catch (_) {
      return const EnvelopeAiResult(fromAi: false);
    }
  }

  @override
  void onClose() {
    _gen++;
    super.onClose();
  }
}

class _NoAiPlan implements Exception {}
