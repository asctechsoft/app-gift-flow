import '../common_components/currency_picker.dart';
import '../../services/application/legal_links.dart';
import '../dialogs/rate_app_dialog.dart';
import '../../tour/tour_anchor.dart';
import '../../tour/tour_steps.dart';
import 'package:asc_common/asc_common.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../controller/settings_controller.dart';
import '../../services/application/google_auth_service.dart';
import '../../services/application/sync_service.dart';
import '../../services/application/theme_service.dart';
import '../../utils/analytics.dart';
import 'settings_sub_screens.dart';
import '../../utils/toast_utils.dart';
import '../../tour/tour_controller.dart';
import '../screen_shell/shell_screen.dart';
import '../../values/app_assets.dart';
import '../../values/app_colors.dart';
import '../../values/route_name.dart';
import '../common_components/components.dart';
import '../common_components/dialogs.dart';
import '../common_components/ui_kit.dart';

/// S12 - Cài đặt: tài khoản, ứng dụng (ghi âm, sao lưu, ngôn ngữ, giao diện), khác.
class SettingsTab extends StatelessWidget {
  const SettingsTab({super.key});

  void _language() =>
      Get.toNamed(RouteName.language, arguments: {'fromSettings': true});

  Future<void> _logout(SettingsController s) async {
    final ok = await confirmDialog(
      title: 'logout_title'.tr,
      message: 'logout_msg'.tr,
      confirmLabel: 'logout'.tr,
      danger: true,
    );
    if (!ok) return;
    await Get.find<GoogleAuthService>().signOut();
    Toast.show('logout_done'.tr);
  }

  /// Xóa tài khoản trên server và dữ liệu trên máy (sau khi xác nhận).
  Future<void> _deleteAccount() async {
    final ok = await confirmDialog(
      title: 'delete_account_title'.tr,
      message: 'delete_account_msg'.tr,
      confirmLabel: 'delete_account'.tr,
      danger: true,
    );
    if (!ok) return;
    try {
      await Get.find<GoogleAuthService>().deleteAccount();
      Toast.show('delete_account_done'.tr);
    } catch (_) {
      Toast.show('delete_account_failed'.tr);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Get.find<SettingsController>();
    final sync = Get.find<SyncService>();
    return SafeArea(
      bottom: false,
      child: ListView(
        cacheExtent: 4000, // dựng sẵn mọi mục để tour tìm được điểm neo
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 130),
        children: [
          TourAnchor(
            id: TourAnchors.settingsPremium,
            child: const _ProBanner(),
          ),
          const SizedBox(height: 6),
          _group('settings_account'.tr, Icons.person_outline_rounded),
          Obx(() {
            final name = s.displayName.value.trim();
            final email = s.accountEmail.value;
            final shown = name.isNotEmpty
                ? name
                : (s.isSignedIn ? email.split('@').first : 'guest_account'.tr);
            return TourAnchor(
              id: TourAnchors.settingsAccount,
              child: SoftCard(
              onTap: () {
                // Chưa đăng nhập: vào thẳng màn đăng nhập Google (bỏ màn Thông tin cá nhân).
                if (!s.isSignedIn) {
                  runGoogleSignIn(source: 'settings_card');
                  return;
                }
                Analytics.settingsRowTap('profile');
                Get.toNamed(RouteName.profile);
              },
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  // Chưa đăng nhập: nền trắng + biểu tượng Google (không viền màu);
                  // đăng nhập rồi mới hiện chữ cái tên trên nền gradient.
                  Container(
                    width: 54,
                    height: 54,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: s.isSignedIn ? null : Colors.white,
                      gradient:
                          s.isSignedIn ? AppColors.primaryGradient : null,
                      shape: BoxShape.circle,
                    ),
                    child: s.isSignedIn
                        ? Text(
                            InitialsAvatar.initials(shown),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 20,
                            ),
                          )
                        : Image.asset(AppAssets.googleG,
                            width: 30, height: 30),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          shown,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 16),
                        ),
                        Text(
                          s.isSignedIn ? email : 'login_google'.tr,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: AppColors.textSecondary, fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded,
                      color: AppColors.textSecondary),
                ],
              ),
              ),
            );
          }),
          const SizedBox(height: 14),
          _group('settings_app'.tr, Icons.settings_outlined),
          SoftCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                _Row(
                  icon: Icons.notifications_none_rounded,
                  title: 'notif_settings_title'.tr,
                  subtitle: 'notif_settings_row_sub'.tr,
                  onTap: () {
                    Analytics.settingsRowTap('notifications');
                    Get.toNamed(RouteName.notifSettings);
                  },
                ),
                const _Sep(),
                _Row(
                  icon: Icons.mic_none_rounded,
                  title: 'set_recording'.tr,
                  subtitle: 'set_recording_sub'.tr,
                  onTap: () {
                    Analytics.settingsRowTap('recording');
                    Get.toNamed(RouteName.recordingOptions);
                  },
                ),
                const _Sep(),
                _Row(
                  tourId: TourAnchors.settingsWidgets,
                  icon: Icons.widgets_outlined,
                  title: 'widgets_title'.tr,
                  subtitle: 'widgets_sub'.tr,
                  onTap: () {
                    Analytics.settingsRowTap('widgets');
                    Get.toNamed(RouteName.widgets);
                  },
                ),
                const _Sep(),
                Obx(() {
                  final on = sync.online.value && !sync.serverUnreachable.value;
                  return _Row(
                    icon: Icons.cloud_upload_outlined,
                    title: 'set_backup'.tr,
                    subtitle: 'set_backup_sub'.tr,
                    trailing: StatusPill(
                      label: on ? 'status_on'.tr : 'status_off'.tr,
                      color: on ? AppColors.success : AppColors.warning,
                      bg: on ? AppColors.successBg : AppColors.warningBg,
                    ),
                    // Chưa đăng nhập: mở màn đăng nhập Google (như ở onboarding) để khuyến khích user đăng nhập.
                    onTap: () {
                      Analytics.settingsRowTap('backup');
                      s.isSignedIn
                          ? Get.toNamed(RouteName.backup)
                          : Get.toNamed(RouteName.login,
                              arguments: {'back': true});
                    },
                  );
                }),
                const _Sep(),
                Obx(
                  () => _Row(
                    tourId: TourAnchors.settingsLanguage,
                    icon: Icons.language_rounded,
                    title: 'language'.tr,
                    subtitle: LanguageNames.nativeName(s.locale.value),
                    onTap: () {
                      Analytics.settingsRowTap('language');
                      _language();
                    },
                  ),
                ),
                const _Sep(),
                _Row(
                  icon: Icons.tour_rounded,
                  title: 'tour_replay'.tr,
                  subtitle: 'tour_replay_sub'.tr,
                  onTap: () async {
                    Analytics.settingsRowTap('tour_replay');
                    await TourController.to.resetAll();
                    Get.find<ShellController>().go(0);
                    await Future<void>.delayed(
                        const Duration(milliseconds: 500));
                    TourController.to.startTab(0, force: true);
                  },
                ),
                const _Sep(),
                _ThemeRow(s),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _group('settings_other'.tr, Icons.info_outline_rounded),
          SoftCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                FutureBuilder<PackageInfo>(
                  future: PackageInfo.fromPlatform(),
                  builder: (_, snap) => _Row(
                    icon: Icons.menu_book_outlined,
                    title: 'set_about'.tr,
                    subtitle: snap.hasData
                        ? '${'version'.tr} ${snap.data!.version}'
                        : '',
                    onTap: () {
                      Analytics.settingsRowTap('about');
                      Get.toNamed(RouteName.about);
                    },
                  ),
                ),
                const _Sep(),
                Obx(() => _Row(
                      icon: Icons.payments_outlined,
                      title: 'set_currency'.tr,
                      subtitle: s.defaultCurrencyPref.value.isEmpty
                          ? '${currencyLabel(s.defaultCurrency)} · ${'set_currency_auto'.tr}'
                          : currencyLabel(s.defaultCurrency),
                      onTap: () async {
                        Analytics.settingsRowTap('currency');
                        final c = await showCurrencyPicker(selected: s.defaultCurrency, title: 'set_currency'.tr);
                        if (c != null) await s.setDefaultCurrency(c);
                      },
                    )),
                const _Sep(),
                _Row(
                  icon: Icons.star_border_rounded,
                  title: 'set_rate'.tr,
                  subtitle: 'set_rate_sub'.tr,
                  trailing: Icon(
                    Icons.open_in_new_rounded,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
                  onTap: () {
                    Analytics.settingsRowTap('rate');
                    showRateAppDialog();
                  },
                ),
                const _Sep(),
                _Row(
                  icon: Icons.shield_outlined,
                  title: 'privacy_title'.tr,
                  onTap: () {
                    Analytics.settingsRowTap('privacy');
                    Analytics.legalOpen('privacy');
                    openPrivacyPolicy();
                  },
                ),
                const _Sep(),
                _Row(
                  icon: Icons.mail_outline_rounded,
                  title: 'set_feedback'.tr,
                  subtitle: 'set_feedback_sub'.tr,
                  onTap: () {
                    Analytics.settingsRowTap('feedback');
                    Get.toNamed(RouteName.feedback);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Obx(() {
            if (s.isSignedIn) {
              return AppTouchable(borderRadius: BorderRadius.circular(18), 
                onTap: () => _logout(s),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  decoration: BoxDecoration(
                    color: AppColors.dangerBg,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.logout_rounded, color: AppColors.danger),
                      const SizedBox(width: 8),
                      Text(
                        'logout'.tr,
                        style: TextStyle(
                          color: AppColors.danger,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }
            // Chưa đăng nhập: đăng nhập qua thẻ Tài khoản phía trên (không nút riêng ở đáy).
            return const SizedBox.shrink();
          }),
          const SizedBox(height: 10),
          AppTouchable(
            borderRadius: BorderRadius.circular(18),
            onTap: _deleteAccount,
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 15),
              decoration: BoxDecoration(
                color: AppColors.dangerBg,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.delete_forever_rounded, color: AppColors.danger),
                  const SizedBox(width: 8),
                  Text(
                    'delete_account'.tr,
                    style: TextStyle(
                      color: AppColors.danger,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _group(String t, IconData i) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Row(
          children: [
            Icon(i, size: 19, color: AppColors.primary),
            const SizedBox(width: 8),
            Text(t,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          ],
        ),
      );
}

class _Sep extends StatelessWidget {
  const _Sep();
  @override
  Widget build(BuildContext context) => Divider(
      height: 1, indent: 62, color: AppColors.border.withValues(alpha: 0.7));
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.trailing,
    this.tourId,
  });
  final String? tourId;
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final row = _build();
    return tourId == null ? row : TourAnchor(id: tourId!, child: row);
  }

  Widget _build() => AppTouchable(pressedScale: 1, 
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.chip,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: AppColors.primary, size: 21),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 15)),
                    if (subtitle != null && subtitle!.isNotEmpty)
                      Text(
                        subtitle!,
                        style: TextStyle(
                            color: AppColors.textSecondary, fontSize: 12.5),
                      ),
                  ],
                ),
              ),
              if (trailing != null) ...[trailing!, const SizedBox(width: 6)],
              Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
            ],
          ),
        ),
      );
}

/// Giao diện: Sáng / Tối / Hệ thống (đổi ngay, lưu lại).
class _ThemeRow extends StatelessWidget {
  const _ThemeRow(this.s);
  final SettingsController s;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.chip,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.phone_iphone_rounded,
                  color: AppColors.primary, size: 21),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                'set_theme'.tr,
                style:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
            ),
            Obx(
              () => Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: AppColors.chip,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    _seg(Icons.wb_sunny_outlined, ThemeModeKey.light),
                    _seg(Icons.dark_mode_outlined, ThemeModeKey.dark),
                    _seg(Icons.desktop_windows_outlined, ThemeModeKey.system),
                  ],
                ),
              ),
            ),
          ],
        ),
      );

  Widget _seg(IconData i, String mode) {
    final sel = s.themeMode.value == mode;
    return AppTouchable(borderRadius: BorderRadius.circular(11), 
      onTap: () async {
        await s.setThemeMode(mode);
        ThemeService.change(mode);
      },
      child: Container(
        width: 34,
        height: 32,
        decoration: BoxDecoration(
          color: sel ? AppColors.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
          boxShadow: sel
              ? [
                  BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.15),
                      blurRadius: 6)
                ]
              : null,
        ),
        child: Icon(i,
            size: 18, color: sel ? AppColors.primary : AppColors.textSecondary),
      ),
    );
  }
}

/// Banner Gift Voice Pro đầu màn Cài đặt: bấm mở màn IAP.
class _ProBanner extends StatelessWidget {
  const _ProBanner();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'iap_title'.tr,
      child: AppTouchable(borderRadius: BorderRadius.circular(24), 
        onTap: () {
          Analytics.buttonTap('settings', 'premium_banner');
          Get.toNamed(RouteName.premium, arguments: {'source': 'settings_banner'});
        },
        child: Container(
          height: 118,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF8B4DF0), Color(0xFF5A2CC4), Color(0xFF3F1C94)],
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF5A2CC4).withValues(alpha: 0.35),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                right: -6,
                bottom: -2,
                height: 124,
                child:
                    Image.asset(AppAssets.proBannerRabbit, fit: BoxFit.contain),
              ),
              Positioned(
                left: 22,
                top: 0,
                bottom: 0,
                right: 170,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'iap_title'.tr,
                        maxLines: 1,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            'iap_see_plans'.tr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFFE6D8FF),
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: Color(0xFFE6D8FF),
                          size: 20,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
