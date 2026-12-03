import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

/// Trung tâm vòng đời app: MỘT `WidgetsBindingObserver` duy nhất (như muvik).
/// Màn hình / controller cần phản ứng thì đăng ký qua [addResumedListener] /
/// [addBackgroundListener] và hủy ở `dispose`, không tự gắn observer riêng.
class AppLifecycleService extends GetxService with WidgetsBindingObserver {
  static AppLifecycleService get to => Get.find<AppLifecycleService>();

  final Rx<AppLifecycleState> current = AppLifecycleState.resumed.obs;
  final List<VoidCallback> _onResumed = [];
  final List<VoidCallback> _onBackground = [];
  final List<VoidCallback> _onMetrics = [];
  final List<VoidCallback> _onBrightness = [];

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }

  void addResumedListener(VoidCallback l) => _onResumed.add(l);
  void removeResumedListener(VoidCallback l) => _onResumed.remove(l);
  void addBackgroundListener(VoidCallback l) => _onBackground.add(l);
  void removeBackgroundListener(VoidCallback l) => _onBackground.remove(l);
  void addMetricsListener(VoidCallback l) => _onMetrics.add(l);
  void addBrightnessListener(VoidCallback l) => _onBrightness.add(l);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    current.value = state;
    switch (state) {
      case AppLifecycleState.resumed:
        _notify(_onResumed);
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        _notify(_onBackground);
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        break;
    }
  }

  @override
  void didChangeMetrics() => _notify(_onMetrics);

  @override
  void didChangePlatformBrightness() => _notify(_onBrightness);

  void _notify(List<VoidCallback> ls) {
    for (final l in List<VoidCallback>.of(ls)) {
      l();
    }
  }
}
