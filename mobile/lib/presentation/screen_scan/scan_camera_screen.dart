import 'package:asc_common/asc_common.dart';
import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../controller/envelope_scan_controller.dart';
import '../../utils/scan_crop.dart';
import '../../utils/analytics.dart';
import '../../utils/toast_utils.dart';
import '../../values/app_colors.dart';
import '../../values/route_name.dart';

/// Thẻ tiến trình AI đọc phong bì (dùng chung camera + chọn ảnh).
class ScanProgressCard extends StatelessWidget {
  const ScanProgressCard(
      {super.key, required this.phase, required this.progress});
  final ScanPhase phase;
  final double progress;

  static const _steps = [
    ('scan_step_detect', ScanPhase.detect),
    ('scan_step_read', ScanPhase.read),
    ('scan_step_extract', ScanPhase.extract),
    ('scan_step_confirm', ScanPhase.confirm),
  ];

  @override
  Widget build(BuildContext context) {
    final cur = _steps.indexWhere((s) => s.$2 == phase);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: const Color(0xCC2A1F45),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome_rounded,
                  color: Color(0xFFB994FF), size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'scan_ai_reading'.tr,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 16),
                ),
              ),
              Text(
                '${(progress * 100).round()}%',
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: Colors.white24,
              valueColor: const AlwaysStoppedAnimation(Color(0xFFB994FF)),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 0; i < _steps.length; i++)
                Expanded(
                  child: Column(
                    children: [
                      Icon(
                        i < cur || phase == ScanPhase.confirm
                            ? Icons.check_circle_rounded
                            : (i == cur
                                ? Icons.radio_button_checked_rounded
                                : Icons.circle_outlined),
                        color:
                            i <= cur ? const Color(0xFFB994FF) : Colors.white38,
                        size: 20,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _steps[i].$1.tr,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: i <= cur ? Colors.white : Colors.white54,
                          fontSize: 11.5,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Màn "Quét phong bì": xem trước camera, khung đặt phong bì, chụp -> AI đọc tên.
class ScanCameraScreen extends StatefulWidget {
  const ScanCameraScreen({super.key});

  @override
  State<ScanCameraScreen> createState() => _ScanCameraScreenState();
}

class _ScanCameraScreenState extends State<ScanCameraScreen>
    with WidgetsBindingObserver {
  final EnvelopeScanController _scan = Get.find<EnvelopeScanController>();
  CameraController? _cam;
  List<CameraDescription> _cams = const [];
  int _idx = 0;
  FlashMode _flash = FlashMode.off;
  bool _denied = false;
  bool _starting = true;
  bool _shooting = false;
  bool _opening = false;
  final GlobalKey _bodyKey = GlobalKey();
  final GlobalKey _frameKey = GlobalKey();

  bool get _canFlash =>
      _cams.isNotEmpty &&
      _cams[_idx].lensDirection != CameraLensDirection.front;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Analytics.scanStart('camera');
    _scan.reset();
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cam?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      final c = _cam;
      if (c == null) return;
      // Giải phóng camera và hiện loading; mở lại khi app quay về (resumed).
      setState(() {
        _cam = null;
        _starting = true;
      });
      c.dispose();
    } else if (state == AppLifecycleState.resumed) {
      if (_cam == null && _cams.isNotEmpty && !_denied && !_opening) _open();
    }
  }

  Future<void> _start() async {
    final st = await Permission.camera.request();
    if (!st.isGranted) {
      if (mounted)
        setState(() {
          _denied = true;
          _starting = false;
        });
      return;
    }
    try {
      _cams = await availableCameras();
      _idx =
          _cams.indexWhere((c) => c.lensDirection == CameraLensDirection.back);
      if (_idx < 0) _idx = 0;
      await _open();
    } catch (_) {
      if (mounted) setState(() => _starting = false);
      Toast.show('scan_cam_failed'.tr);
    }
  }

  Future<void> _open() async {
    if (_cams.isEmpty || _opening) return;
    _opening = true;
    try {
      await _openCamera();
    } finally {
      _opening = false;
    }
  }

  Future<void> _openCamera() async {
    // Gỡ controller cũ khỏi cây widget TRƯỚC khi dispose: dựng CameraPreview bằng controller
    // đã dispose làm màn hình đen khi đổi camera.
    final old = _cam;
    if (mounted) {
      setState(() {
        _cam = null;
        _starting = true;
      });
    }
    await old?.dispose();
    if (!mounted) return;
    final c = CameraController(_cams[_idx], ResolutionPreset.high,
        enableAudio: false);
    try {
      await c.initialize();
    } catch (_) {
      await c.dispose();
      if (mounted) setState(() => _starting = false);
      Toast.show('scan_cam_failed'.tr);
      return;
    }
    if (!mounted) {
      await c.dispose();
      return;
    }
    // Camera trước thường không có flash: tắt trạng thái đèn thay vì giữ nút "bật" giả.
    if (_cams[_idx].lensDirection == CameraLensDirection.front)
      _flash = FlashMode.off;
    try {
      await c.setFlashMode(_flash);
    } catch (_) {
      _flash = FlashMode.off;
    }
    setState(() {
      _cam = c;
      _starting = false;
    });
  }

  Future<void> _toggleFlash() async {
    Analytics.buttonTap('scan', 'flash');
    final c = _cam;
    if (c == null || !c.value.isInitialized) return;
    if (!_canFlash) {
      Toast.show('scan_flash_unavailable'.tr);
      return;
    }
    final next = _flash == FlashMode.off ? FlashMode.torch : FlashMode.off;
    try {
      await c.setFlashMode(next);
      if (mounted) setState(() => _flash = next);
    } catch (_) {
      Toast.show('scan_flash_unavailable'.tr);
    }
  }

  Future<void> _switchCamera() async {
    if (_cams.length < 2 || _opening || _shooting) return;
    Analytics.buttonTap('scan', 'flip_camera');
    final next =
        nextCameraIndex(_cams.map((c) => c.lensDirection).toList(), _idx);
    if (next == _idx) return;
    _idx = next;
    await _open();
  }

  /// Vùng khung quét (0..1 trên ảnh chụp) để cắt ảnh; null nếu chưa đo được bố cục.
  Rect? _frameCrop(CameraController c) {
    final body = _bodyKey.currentContext?.findRenderObject();
    final frame = _frameKey.currentContext?.findRenderObject();
    final p = c.value.previewSize;
    if (body is! RenderBox ||
        frame is! RenderBox ||
        !body.hasSize ||
        !frame.hasSize ||
        p == null) {
      return null;
    }
    final origin = frame.localToGlobal(Offset.zero, ancestor: body);
    return cropRectForFrame(
      screen: body.size,
      // previewSize của plugin là ngang (rộng > cao); màn hình dọc nên đảo lại.
      previewPortrait: Size(p.height, p.width),
      frame: origin & frame.size,
    );
  }

  Future<void> _shoot() async {
    final c = _cam;
    if (c == null || !c.value.isInitialized || _shooting || _scan.busy.value)
      return;
    Analytics.buttonTap('scan', 'shoot');
    setState(() => _shooting = true);
    try {
      final f = await c.takePicture();
      var bytes = await f.readAsBytes();
      // Chỉ giữ phần ảnh nằm trong khung quét (F-04 AC5).
      final crop = _frameCrop(c);
      var framed = false;
      if (crop != null && crop.width > 0.05 && crop.height > 0.05) {
        bytes = await cropJpeg(bytes, crop);
        framed = true;
      }
      await _scan.useImage(bytes, runAi: true, framed: framed);
      if (!mounted) return;
      await Get.toNamed<void>(RouteName.scanConfirm);
      _scan.reset();
    } catch (_) {
      Toast.show('scan_failed'.tr);
    } finally {
      if (mounted) setState(() => _shooting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cam = _cam;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        key: _bodyKey,
        fit: StackFit.expand,
        children: [
          if (cam != null && cam.value.isInitialized)
            FittedBox(
              fit: BoxFit.cover,
              child: SizedBox(
                width: cam.value.previewSize?.height ?? 1,
                height: cam.value.previewSize?.width ?? 1,
                child: CameraPreview(cam),
              ),
            )
          else
            Container(color: const Color(0xFF1B1430)),
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xAA000000),
                  Color(0x00000000),
                  Color(0x00000000),
                  Color(0xCC000000)
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0, 0.25, 0.55, 1],
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                _topBar(),
                const SizedBox(height: 10),
                _hint(),
                Expanded(child: Center(child: _frame())),
                Obx(() => _scan.busy.value
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                        child: ScanProgressCard(
                            phase: _scan.phase.value, progress: _scan.progress),
                      )
                    : const SizedBox.shrink()),
                _modeToggle(),
                const SizedBox(height: 14),
                _controls(),
                const SizedBox(height: 18),
              ],
            ),
          ),
          if (_denied) _deniedView(),
          if (_starting && !_denied)
            const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }

  Widget _circle(IconData i, VoidCallback? onTap, {bool active = false}) =>
      AppTouchable(
        borderRadius: BorderRadius.circular(60),
        onTap: onTap,
        child: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: active ? AppColors.primary : const Color(0x66FFFFFF),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white24),
          ),
          child: Icon(i, color: Colors.white),
        ),
      );

  Widget _topBar() => Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 12, 0),
        child: Row(
          children: [
            IconButton(
              tooltip: 'back'.tr,
              icon: const Icon(Icons.arrow_back_ios_new_rounded,
                  color: Colors.white),
              onPressed: () {
                Analytics.buttonTap('scan', 'back');
                Get.back();
              },
            ),
            Expanded(
              child: Text(
                'scan_title'.tr,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800),
              ),
            ),
            _circle(
                _flash == FlashMode.torch
                    ? Icons.flash_on_rounded
                    : Icons.flash_off_rounded,
                _toggleFlash,
                active: _flash == FlashMode.torch),
          ],
        ),
      );

  Widget _hint() => Container(
        margin: const EdgeInsets.symmetric(horizontal: 20),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0x66FFFFFF),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white24),
        ),
        child: Row(
          children: [
            const Icon(Icons.crop_free_rounded, color: Colors.white, size: 30),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('scan_hint_title'.tr,
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15)),
                  Text('scan_hint_sub'.tr,
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 12.5)),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _frame() => LayoutBuilder(
        builder: (ctx, box) {
          // Khung cao nhất có thể theo tỉ lệ kScanFrameRatio: vừa chiều rộng, nếu thấp màn thì thu theo chiều cao.
          var w = box.maxWidth - 40;
          var h = w / kScanFrameRatio;
          if (h > box.maxHeight - 8) {
            h = box.maxHeight - 8;
            w = h * kScanFrameRatio;
          }
          return SizedBox(
            key: _frameKey,
            width: w,
            height: h,
            child: CustomPaint(painter: _CornerPainter()),
          );
        },
      );

  /// Một nút duy nhất: chụp rồi AI nhận diện luôn (không tách "tự động"/"thủ công").
  Widget _modeToggle() => AppTouchable(
        borderRadius: BorderRadius.circular(26),
        onTap: _shoot,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 22),
          padding: const EdgeInsets.symmetric(vertical: 13),
          decoration: BoxDecoration(
            color: const Color(0xFF7B3FE4),
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: Colors.white24),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.auto_awesome_rounded,
                  color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Text(
                'scan_shoot_ai'.tr,
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 15),
              ),
            ],
          ),
        ),
      );

  Widget _controls() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 26),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _labeled(Icons.photo_library_outlined, 'scan_pick'.tr, () {
              Analytics.buttonTap('scan', 'pick_gallery');
              Get.offNamed(RouteName.scanGallery);
            }),
            AppTouchable(
              borderRadius: BorderRadius.circular(60),
              onTap: _shoot,
              child: Container(
                width: 78,
                height: 78,
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFB994FF), width: 4),
                ),
                child: Container(
                  decoration: const BoxDecoration(
                      color: Colors.white, shape: BoxShape.circle),
                  child: _shooting
                      ? const Padding(
                          padding: EdgeInsets.all(20),
                          child: CircularProgressIndicator(strokeWidth: 3),
                        )
                      : const Icon(Icons.photo_camera_rounded,
                          color: Color(0xFF7B3FE4), size: 32),
                ),
              ),
            ),
            _labeled(
                Icons.cameraswitch_outlined, 'scan_flip_cam'.tr, _switchCamera),
          ],
        ),
      );

  Widget _labeled(IconData i, String label, VoidCallback onTap) => AppTouchable(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          width: 78,
          child: Column(
            children: [
              _circle(i, null),
              const SizedBox(height: 6),
              Text(label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      );

  Widget _deniedView() => Container(
        color: const Color(0xFF1B1430),
        padding: const EdgeInsets.all(30),
        child: SafeArea(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.no_photography_outlined,
                  color: Colors.white70, size: 64),
              const SizedBox(height: 14),
              Text('scan_cam_denied'.tr,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700)),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () {
                  Analytics.buttonTap('scan', 'open_settings');
                  openAppSettings();
                },
                child: Text('open_settings'.tr),
              ),
              TextButton(
                onPressed: () {
                  Analytics.buttonTap('scan', 'pick_gallery');
                  Get.offNamed(RouteName.scanGallery);
                },
                child: Text('scan_pick'.tr,
                    style: const TextStyle(color: Colors.white)),
              ),
              TextButton(
                onPressed: () {
                  Analytics.buttonTap('scan', 'back');
                  Get.back();
                },
                child: Text('back'.tr,
                    style: const TextStyle(color: Colors.white70)),
              ),
            ],
          ),
        ),
      );
}

/// Bốn góc khung quét màu tím.
class _CornerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0xFFB994FF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    const r = 22.0;
    const l = 34.0;
    final w = size.width;
    final h = size.height;
    void corner(double x, double y, double dx, double dy) {
      final path = Path()
        ..moveTo(x, y + dy * l)
        ..lineTo(x, y + dy * r)
        ..quadraticBezierTo(x, y, x + dx * r, y)
        ..lineTo(x + dx * l, y);
      canvas.drawPath(path, p);
    }

    corner(0, 0, 1, 1);
    corner(w, 0, -1, 1);
    corner(0, h, 1, -1);
    corner(w, h, -1, -1);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
