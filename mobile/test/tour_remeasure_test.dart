import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:gift_flow/tour/tour_anchor.dart';
import 'package:gift_flow/tour/tour_controller.dart';
import 'package:gift_flow/tour/tour_overlay.dart';
import 'package:gift_flow/tour/tour_steps.dart';

void main() {
  testWidgets('layout đổi sau khi tour bắt đầu (banner ads load) -> bong bóng bám theo nút', (t) async {
    Get.testMode = true;
    final c = Get.put(TourController());
    final showAd = false.obs;
    await t.pumpWidget(GetMaterialApp(
      home: TourOverlay(
        child: Scaffold(
          body: Column(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: TourAnchor(
                    id: TourAnchors.eventFirstCreate,
                    child: const SizedBox(width: 300, height: 52, child: ColoredBox(color: Colors.purple)),
                  ),
                ),
              ),
              Obx(() => showAd.value ? const SizedBox(height: 60) : const SizedBox.shrink()),
            ],
          ),
        ),
      ),
    ));
    expect(await c.startTab(eventFirstTourGroup, force: true), isTrue);
    await t.pump(const Duration(milliseconds: 700));
    final before = t.getTopLeft(find.text('tour_event_first_t')).dy;
    expect(find.text('1/1'), findsNothing); // một bước: không hiện bộ đếm

    showAd.value = true; // banner xuất hiện đẩy nút lên 60px
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 200)); // nhiều khung hình liên tiếp như thật
    }
    await t.pump(const Duration(milliseconds: 700));
    final after = t.getTopLeft(find.text('tour_event_first_t')).dy;
    expect(before - after, closeTo(60, 2));
    c.active.value = false;
    await t.pump();
    Get.reset();
  });
}
