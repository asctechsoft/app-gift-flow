import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../services/storage/pref_store.dart';
import 'tour_steps.dart';

/// Điều khiển tour lần đầu THEO TỪNG TAB: mỗi tab có cờ "đã xem" riêng và chỉ
/// chạy khi người dùng mở tab đó (không tự nhảy sang tab khác).
/// `TourOverlay` vẽ phần controller này công bố.
class TourController extends GetxController {
  static TourController get to => Get.find<TourController>();

  static String seenKey(int tab) => 'tour_seen_tab_$tab';

  final RxBool active = false.obs;
  final RxInt index = 0.obs;

  /// Tăng khi một anchor đăng ký để overlay đo lại.
  final RxInt anchorGeneration = 0.obs;

  final Map<String, GlobalKey> anchors = <String, GlobalKey>{};

  List<TourStep> _steps = const [];
  int _tab = -1;
  bool _moving = false;

  /// Tab của tour vừa chạy / đang chạy (-1 nếu chưa chạy tour nào).
  int get lastTab => _tab;

  TourStep get step => _steps[index.value];
  int get count => _steps.length;
  bool get isFirst => index.value == 0;
  bool get isLast => index.value == _steps.length - 1;

  bool seen(int tab) => PrefStore.getBool(seenKey(tab), false);

  void registerAnchor(String id, GlobalKey key) {
    anchors[id] = key;
    WidgetsBinding.instance.addPostFrameCallback((_) => anchorGeneration.value++);
  }

  void unregisterAnchor(String id, GlobalKey key) {
    if (anchors[id] == key) anchors.remove(id);
  }

  Future<bool> waitForAnchor(String id, {Duration timeout = const Duration(seconds: 4)}) async {
    final deadline = DateTime.now().add(timeout);
    while (!anchors.containsKey(id)) {
      if (DateTime.now().isAfter(deadline)) return false;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    return true;
  }

  /// Rect toàn cục của anchor, null khi chưa layout.
  Rect? anchorRect(String id) {
    final box = anchors[id]?.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  /// Cuộn để anchor nằm trong vùng nhìn thấy (anchor nằm trong danh sách cuộn).
  Future<void> _reveal(String id) async {
    final ctx = anchors[id]?.currentContext;
    if (ctx == null || !ctx.mounted) return;
    try {
      await Scrollable.ensureVisible(
        ctx,
        alignment: 0.35,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    } catch (_) {}
  }

  /// Chạy tour của [tab] nếu chưa xem (hoặc [force]). Trả về true nếu bắt đầu.
  Future<bool> startTab(int tab, {bool force = false}) async {
    if (active.value || _moving) return false;
    if (!force && seen(tab)) return false;
    final steps = tourSteps.where((s) => s.tab == tab).toList();
    if (steps.isEmpty) return false;
    _moving = true;
    try {
      for (var i = 0; i < steps.length; i++) {
        if (await waitForAnchor(steps[i].anchorId, timeout: const Duration(seconds: 3))) {
          _steps = steps;
          _tab = tab;
          await _reveal(steps[i].anchorId);
          index.value = i;
          active.value = true;
          return true;
        }
      }
      // Không có anchor nào hiện: coi như đã xem để không lặp mãi.
      await PrefStore.setBool(seenKey(tab), true);
      return false;
    } finally {
      _moving = false;
    }
  }

  Future<void> next() => _go(1);
  Future<void> previous() => _go(-1);

  /// Sang bước kế tiếp còn hiện được; hết bước thì kết thúc và đánh dấu đã xem.
  Future<void> _go(int dir) async {
    if (!active.value || _moving) return;
    _moving = true;
    try {
      var i = index.value + dir;
      while (i >= 0 && i < _steps.length) {
        final id = _steps[i].anchorId;
        if (await waitForAnchor(id, timeout: const Duration(seconds: 2))) {
          await _reveal(id);
          index.value = i;
          return;
        }
        i += dir;
      }
      if (dir > 0) await _end();
    } finally {
      _moving = false;
    }
  }

  Future<void> _end() async {
    active.value = false;
    if (_tab >= 0) await PrefStore.setBool(seenKey(_tab), true);
  }

  /// Kết thúc (xong hoặc bỏ qua) tour của tab hiện tại.
  Future<void> finish() => _end();

  /// Xem lại hướng dẫn: xóa cờ đã xem của mọi tab.
  Future<void> resetAll() async {
    for (var t = 0; t < 4; t++) {
      await PrefStore.remove(seenKey(t));
    }
  }
}
