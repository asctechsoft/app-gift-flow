import 'dart:typed_data';
import 'dart:ui' show Rect, Size;

import 'package:camera/camera.dart' show CameraLensDirection;
import 'package:flutter_test/flutter_test.dart';
import 'package:gift_flow/utils/scan_crop.dart';
import 'package:image/image.dart' as img;

Uint8List _jpg(int w, int h) {
  final im = img.Image(width: w, height: h);
  img.fill(im, color: img.ColorRgb8(200, 30, 30));
  return Uint8List.fromList(img.encodeJpg(im));
}

void main() {
  // F-04 AC5: ảnh chụp chỉ lấy phần nằm trong khung quét.
  group('cropRectForFrame', () {
    test('xem trước cùng tỉ lệ màn hình -> toạ độ chia thẳng theo màn hình', () {
      final r = cropRectForFrame(
        screen: const Size(400, 800),
        previewPortrait: const Size(720, 1440),
        frame: const Rect.fromLTWH(20, 300, 360, 189),
      );
      expect(r.left, closeTo(0.05, 1e-6));
      expect(r.width, closeTo(0.9, 1e-6));
      expect(r.top, closeTo(300 / 800, 1e-6));
      expect(r.height, closeTo(189 / 800, 1e-6));
    });

    test('xem trước 9:16 trên màn 400x800 (cover, cắt hai bên)', () {
      final r = cropRectForFrame(
        screen: const Size(400, 800),
        previewPortrait: const Size(720, 1280),
        frame: const Rect.fromLTWH(20, 300, 360, 189),
      );
      // scale = 800/1280 = 0.625 -> hiển thị 450x800, lệch trái 25
      expect(r.left, closeTo((20 - -25) / 450, 1e-6));
      expect(r.width, closeTo(360 / 450, 1e-6));
      expect(r.top, closeTo(300 / 800, 1e-6));
      expect(r.height, closeTo(189 / 800, 1e-6));
    });

    test('khung vượt ra ngoài ảnh -> kẹp trong 0..1', () {
      final r = cropRectForFrame(
        screen: const Size(400, 800),
        previewPortrait: const Size(720, 1280),
        frame: const Rect.fromLTWH(-50, -10, 600, 900),
      );
      expect(r.left, 0);
      expect(r.top, 0);
      expect(r.right, 1);
      expect(r.bottom, 1);
    });

    test('khung quét ngang có tỉ lệ kScanFrameRatio', () {
      expect(kScanFrameRatio, greaterThan(1.5));
    });
  });

  group('cropJpegSync', () {
    test('cắt đúng kích thước theo vùng chuẩn hoá', () {
      final out = cropJpegSync(_jpg(400, 800), const Rect.fromLTWH(0.1, 0.25, 0.8, 0.2));
      final d = img.decodeJpg(out)!;
      expect(d.width, 320);
      expect(d.height, 160);
    });

    test('vùng cắt luôn nằm trong ảnh', () {
      final out = cropJpegSync(_jpg(100, 100), const Rect.fromLTRB(0.5, 0.5, 2, 2));
      final d = img.decodeJpg(out)!;
      expect(d.width, 50);
      expect(d.height, 50);
    });

    test('dữ liệu không phải ảnh -> trả nguyên bản', () {
      final junk = Uint8List.fromList([1, 2, 3, 4]);
      expect(cropJpegSync(junk, const Rect.fromLTWH(0, 0, 1, 1)), junk);
    });

    test('cropJpeg (isolate) cho kết quả như bản đồng bộ', () async {
      final src = _jpg(200, 100);
      const n = Rect.fromLTWH(0, 0, 0.5, 1);
      final a = await cropJpeg(src, n);
      final d = img.decodeJpg(a)!;
      expect(d.width, 100);
      expect(d.height, 100);
    });
  });

  // F-04 AC8: đổi camera không rơi vào ống kính phụ (gây màn hình đen).
  group('nextCameraIndex', () {
    const back = CameraLensDirection.back;
    const front = CameraLensDirection.front;

    test('sau -> trước và ngược lại, bỏ qua camera phụ cùng hướng', () {
      final d = [back, back, front, back];
      expect(nextCameraIndex(d, 0), 2);
      expect(nextCameraIndex(d, 2), 0);
      expect(nextCameraIndex(d, 1), 2);
    });

    test('chỉ một camera -> giữ nguyên', () {
      expect(nextCameraIndex([back], 0), 0);
      expect(nextCameraIndex(const [], 0), 0);
    });

    test('mọi camera cùng hướng -> quay vòng', () {
      expect(nextCameraIndex([back, back, back], 2), 0);
      expect(nextCameraIndex([back, back], 0), 1);
    });

    test('chỉ số không hợp lệ -> giữ nguyên', () {
      expect(nextCameraIndex([back, front], 5), 5);
    });
  });
}
