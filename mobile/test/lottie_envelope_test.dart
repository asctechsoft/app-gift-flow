import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';

void main() {
  test('file Lottie phong bì đọc được, 512x512, 96 khung hình', () async {
    final bytes = await File('assets/lottie/gift_voice_envelope.json').readAsBytes();
    final comp = await LottieComposition.fromBytes(bytes);
    expect(comp.bounds.width, 512);
    expect(comp.bounds.height, 512);
    expect(comp.endFrame, closeTo(96, 0.1));
    expect(comp.duration.inMilliseconds, closeTo(3200, 50));
  });
}
