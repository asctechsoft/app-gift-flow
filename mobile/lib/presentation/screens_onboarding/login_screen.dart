import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controller/event_controller.dart';
import '../../controller/settings_controller.dart';
import '../../services/application/api_client.dart';
import '../../services/application/google_auth_service.dart';
import '../../utils/analytics.dart';
import '../../utils/toast_utils.dart';
import '../../values/app_assets.dart';
import '../../values/route_name.dart';
import '../common_components/video_bg.dart';
import '../screens_settings/google_sync_dialog.dart';

/// Màn đăng nhập sau onboarding + IAP. Đăng nhập Google là tuỳ chọn: "Bỏ qua" vào thẳng
/// app (guest vẫn dùng đầy đủ).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  // Video nền sáng => chữ đậm cố định, không theo theme tối.
  // Màu nền khớp viền dưới của video (kem hồng).
  static const _bg = Color(0xFFFBF1EE);
  static const _ink = Color(0xFF3B0A57);
  static const _inkSoft = Color(0xFF5B5675);

  final GoogleAuthService _auth = Get.find<GoogleAuthService>();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    Analytics.loginView(_source);
    // Đã đăng nhập sẵn (vd. khôi phục) thì không cần hỏi lại.
    if (Get.find<SettingsController>().accountEmail.value.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _goHome());
    }
  }

  /// Mở từ Cài đặt (arguments {'back': true}): xong/đóng thì quay lại màn trước, không reset về trang chủ.
  bool get _fromApp =>
      Get.arguments is Map && (Get.arguments as Map)['back'] == true;

  String get _source => _fromApp ? 'settings' : 'onboarding';

  void _goHome() {
    if (_fromApp) {
      Get.back();
      return;
    }
    if (Get.find<EventController>().events.isEmpty) {
      Get.offAllNamed(RouteName.eventEdit, arguments: {'first': true});
    } else {
      Get.offAllNamed(RouteName.shell);
    }
  }

  Future<void> _signIn() async {
    if (_busy) return;
    Analytics.loginTap(_source);
    setState(() => _busy = true);
    var restoring = false;
    void closeRestoring() {
      if (restoring && (Get.isDialogOpen ?? false)) Get.back();
      restoring = false;
    }

    var ok = false;
    try {
      final r = await _auth.signIn(
        onChoose: showGoogleSyncChoice,
        onRestoring: () {
          restoring = true;
          showRestoringDialog();
        },
      );
      closeRestoring();
      Toast.show(
        r.restored > 0
            ? 'sync_restored'.trParams({'args1': '${r.restored}'})
            : 'login_done'.tr,
      );
      ok = true;
      Analytics.loginResult('success', source: _source);
    } on GoogleAuthException catch (e) {
      closeRestoring();
      if (e.code == 'not_configured') {
        Analytics.loginResult('not_configured', source: _source);
        Toast.show('login_not_configured'.tr);
      } else if (e.code != 'cancelled') {
        Analytics.loginResult('failed', source: _source);
        Toast.show('login_failed'.tr);
      } else {
        Analytics.loginResult('cancelled', source: _source);
      }
    } on NetworkException {
      closeRestoring();
      Analytics.loginResult('network', source: _source);
      Toast.show('err_network'.tr);
    } on ApiException catch (e) {
      closeRestoring();
      Analytics.loginResult('failed', source: _source);
      Toast.show(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (ok && mounted) _goHome();
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goHome();
      },
      child: Scaffold(
        backgroundColor: _bg,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Video 9:16 phủ kín màn (cover): ruy băng nằm sát đáy, thỏ + phong bì ở nửa trên.
            const VideoBg(asset: AppAssets.loginVideo, active: true),
            Positioned(
              top: pad.top + 6,
              right: 12,
              child: Material(
                color: Colors.black.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: _busy
                      ? null
                      : () {
                          Analytics.loginSkip();
                          _goHome();
                        },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Text(
                      'skip'.tr,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 28,
              right: 28,
              // Khoảng kem trống ngay dưới thỏ/phong bì (khoảng 54% chiều cao video).
              top: MediaQuery.sizeOf(context).height * 0.55,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'login_welcome_title'.tr,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      height: 1.25,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'login_welcome_desc'.tr,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.45,
                      color: _inkSoft,
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 32,
              right: 32,
              // Nút nằm trên dải ruy băng ở đáy video (ruy băng chiếm ~7% dưới cùng).
              bottom: pad.bottom + MediaQuery.sizeOf(context).height * 0.1,
              child: _GoogleButton(
                label: 'login_continue_google'.tr,
                busy: _busy,
                onTap: _signIn,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoogleButton extends StatelessWidget {
  const _GoogleButton({
    required this.label,
    required this.busy,
    required this.onTap,
  });
  final String label;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 2,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(28),
      child: InkWell(
        borderRadius: BorderRadius.circular(28),
        onTap: busy ? null : onTap,
        child: Container(
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: const Color(0xFFD9D2E6)),
          ),
          child: busy
              ? const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.4),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(AppAssets.googleG, width: 24, height: 24),
                    const SizedBox(width: 14),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1F1A33),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
