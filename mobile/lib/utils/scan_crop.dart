import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Rect, Size;

import 'package:camera/camera.dart' show CameraLensDirection;
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Tỉ lệ rộng/cao của khung quét (màn camera) và của ảnh sau khi cắt.
/// 1.15 (gần vuông) để khung đủ cao chứa cả tờ giấy ghi người gửi lẫn tiền đặt cạnh.
const double kScanFrameRatio = 1.15;

/// Vùng (toạ độ 0..1 trên ảnh chụp) nằm trong khung quét.
///
/// Xem trước camera được vẽ `BoxFit.cover` kín vùng [screen]; [previewPortrait] là kích thước
/// xem trước theo chiều dọc (rộng < cao); [frame] là khung quét theo toạ độ của [screen].
Rect cropRectForFrame({
  required Size screen,
  required Size previewPortrait,
  required Rect frame,
}) {
  final scale = math.max(
    screen.width / previewPortrait.width,
    screen.height / previewPortrait.height,
  );
  final shownW = previewPortrait.width * scale;
  final shownH = previewPortrait.height * scale;
  final offX = (screen.width - shownW) / 2;
  final offY = (screen.height - shownH) / 2;
  double nx(double v) => ((v - offX) / shownW).clamp(0.0, 1.0);
  double ny(double v) => ((v - offY) / shownH).clamp(0.0, 1.0);
  return Rect.fromLTRB(
      nx(frame.left), ny(frame.top), nx(frame.right), ny(frame.bottom));
}

/// Cắt ảnh JPEG theo [norm] (0..1, sau khi áp dụng hướng EXIF). Lỗi giải mã -> trả ảnh gốc.
Uint8List cropJpegSync(Uint8List bytes, Rect norm, {int quality = 90}) {
  try {
    var image = img.decodeImage(bytes);
    if (image == null) return bytes;
    image = img.bakeOrientation(image);
    final x = (norm.left * image.width).round().clamp(0, image.width - 1);
    final y = (norm.top * image.height).round().clamp(0, image.height - 1);
    final w = (norm.width * image.width).round().clamp(1, image.width - x);
    final h = (norm.height * image.height).round().clamp(1, image.height - y);
    final out = img.copyCrop(image, x: x, y: y, width: w, height: h);
    return Uint8List.fromList(img.encodeJpg(out, quality: quality));
  } catch (_) {
    return bytes;
  }
}

class _CropArgs {
  _CropArgs(this.bytes, this.norm, this.quality);
  final Uint8List bytes;
  final Rect norm;
  final int quality;
}

Uint8List _cropEntry(_CropArgs a) =>
    cropJpegSync(a.bytes, a.norm, quality: a.quality);

/// Cắt ảnh chụp theo khung quét trong isolate riêng (ảnh camera lớn).
Future<Uint8List> cropJpeg(Uint8List bytes, Rect norm, {int quality = 90}) =>
    compute(_cropEntry, _CropArgs(bytes, norm, quality));

/// Chọn camera kế tiếp khi bấm "Đổi camera": ưu tiên camera đầu tiên ở HƯỚNG KHÁC
/// (sau <-> trước) để không rơi vào camera góc rộng/tele phụ gây màn hình đen.
/// Chỉ có một hướng -> quay vòng; chỉ có một camera -> giữ nguyên.
int nextCameraIndex(List<CameraLensDirection> directions, int current) {
  if (directions.length < 2 || current < 0 || current >= directions.length)
    return current;
  final other = directions.indexWhere((d) => d != directions[current]);
  if (other >= 0) return other;
  return (current + 1) % directions.length;
}
