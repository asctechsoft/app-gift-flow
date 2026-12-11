import 'package:asc_common/asc_common.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../configs/pref_const.dart';
import '../../controller/settings_controller.dart';
import '../../models/data_models/notif_prefs.dart';
import '../../services/application/notification_service.dart';
import '../../utils/analytics.dart';
import '../../utils/toast_utils.dart';
import '../../values/app_assets.dart';
import '../../values/app_colors.dart';
import '../../values/route_name.dart';
import '../common_components/app_time_picker.dart';
import '../common_components/components.dart';

/// Tiêu đề màn con: nút quay lại + tên + mô tả + hình minh hoạ bên phải.
class _NotifHeader extends StatelessWidget {
  const _NotifHeader(
      {required this.title,
      required this.subtitle,
      required this.asset,
      this.assetWidth = 92});
  final String title;
  final String subtitle;
  final String asset;
  final double assetWidth;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 16, 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconButton(
              tooltip: 'back'.tr,
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: Get.back,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 21, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                          height: 1.35),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Image.asset(asset, width: assetWidth),
          ],
        ),
      );
}

class _IconChip extends StatelessWidget {
  const _IconChip(this.icon);
  final IconData icon;
  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
            color: AppColors.chip, borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, color: AppColors.primary, size: 22),
      );
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.value,
    required this.onChanged,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            _IconChip(icon),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14.5)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle!,
                        style: TextStyle(
                            color: AppColors.textSecondary, fontSize: 12)),
                  ],
                ],
              ),
            ),
            Switch(value: value, onChanged: onChanged),
          ],
        ),
      );
}

class _Divider extends StatelessWidget {
  const _Divider();
  @override
  Widget build(BuildContext context) =>
      Divider(height: 1, indent: 66, endIndent: 14, color: AppColors.border);
}

Widget _sectionTitle(String t) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 18, 0, 8),
      child: Text(t,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
    );

/// Màn "Cài đặt thông báo" (mở từ chuông ở Trang chủ và từ Cài đặt).
class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState extends State<NotificationSettingsScreen>
    with WidgetsBindingObserver {
  /// Quyền thông báo của hệ thống. Chưa được cấp thì công tắc chính hiển thị TẮT.
  final RxBool _granted = true.obs;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Case 2: vào màn này mà chưa có quyền -> hỏi lại.
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync(ask: true));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Quay lại từ Cài đặt hệ thống: cập nhật trạng thái công tắc (không hỏi lại).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _sync(ask: false);
  }

  Future<void> _sync({required bool ask}) async {
    if (_checking) return;
    _checking = true;
    try {
      final n = NotificationService.to;
      var ok = await n.hasPermission();
      if (!ok && ask) {
        ok = await n.requestPermission();
        await Get.find<SettingsController>().markNotifPermissionAsked();
        if (!ok) Toast.show('notif_perm_denied'.tr);
      }
      _granted.value = ok;
    } finally {
      _checking = false;
    }
  }

  Future<void> _master(SettingsController s, bool v) async {
    if (v) {
      final ok = await NotificationService.to.requestPermission();
      await s.markNotifPermissionAsked();
      _granted.value = ok;
      if (!ok) {
        Toast.show('notif_perm_denied'.tr);
        return;
      }
    }
    await s.setNotifFlag(PrefConst.notifEnabled, v);
  }

  @override
  Widget build(BuildContext context) {
    final s = Get.find<SettingsController>();
    return GradientScaffold(
      body: SafeArea(
        child: Column(
          children: [
            _NotifHeader(
              title: 'notif_settings_title'.tr,
              subtitle: 'notif_settings_sub'.tr,
              asset: AppAssets.bellTilt,
              assetWidth: 78,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 30),
                children: [
                  Obx(
                    () => SoftCard(
                      padding: EdgeInsets.zero,
                      child: _SwitchRow(
                        icon: Icons.notifications_none_rounded,
                        title: 'notif_master'.tr,
                        subtitle: 'notif_master_sub'.tr,
                        value: s.notifEnabled.value && _granted.value,
                        onChanged: (v) => _master(s, v),
                      ),
                    ),
                  ),
                  _sectionTitle('notif_sec_remind'.tr),
                  Obx(() {
                    final on = s.notifEnabled.value && _granted.value;
                    return SoftCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          _SwitchRow(
                            icon: Icons.event_note_outlined,
                            title: 'notif_remind_event'.tr,
                            subtitle: 'notif_remind_event_sub'.tr,
                            value: s.remindEvent.value,
                            onChanged: on
                                ? (v) =>
                                    s.setNotifFlag(PrefConst.remindEvent, v)
                                : null,
                          ),
                          const _Divider(),
                          _SwitchRow(
                            icon: Icons.checklist_rounded,
                            title: 'notif_remind_task'.tr,
                            subtitle: 'notif_remind_task_sub'.tr,
                            value: s.remindTask.value,
                            onChanged: on
                                ? (v) => s.setNotifFlag(PrefConst.remindTask, v)
                                : null,
                          ),
                          const _Divider(),
                          _SwitchRow(
                            icon: Icons.mark_email_unread_outlined,
                            title: 'notif_remind_envelope'.tr,
                            subtitle: 'notif_remind_envelope_sub'.tr,
                            value: s.remindEnvelope.value,
                            onChanged: on
                                ? (v) =>
                                    s.setNotifFlag(PrefConst.remindEnvelope, v)
                                : null,
                          ),
                          const _Divider(),
                          _SwitchRow(
                            icon: Icons.bar_chart_rounded,
                            title: 'notif_report'.tr,
                            subtitle: 'notif_report_sub'.tr,
                            value: s.periodicReport.value,
                            onChanged: on
                                ? (v) =>
                                    s.setNotifFlag(PrefConst.periodicReport, v)
                                : null,
                          ),
                        ],
                      ),
                    );
                  }),
                  _sectionTitle('notif_sec_sound'.tr),
                  SoftCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        AppTouchable(
                          pressedScale: 1,
                          borderRadius: BorderRadius.circular(18),
                          onTap: () {
                            Analytics.settingsRowTap('notif_sound');
                            Get.toNamed(RouteName.notifSound);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 12),
                            child: Row(
                              children: [
                                const _IconChip(Icons.music_note_rounded),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'notif_sound'.tr,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14.5),
                                  ),
                                ),
                                Obx(
                                  () => Text(
                                    NotifSound.byId(s.notifSound.value)
                                        .titleKey
                                        .tr,
                                    style: TextStyle(
                                        color: AppColors.textSecondary,
                                        fontSize: 13),
                                  ),
                                ),
                                Icon(Icons.chevron_right_rounded,
                                    color: AppColors.textSecondary),
                              ],
                            ),
                          ),
                        ),
                        const _Divider(),
                        Obx(
                          () => _SwitchRow(
                            icon: Icons.vibration_rounded,
                            title: 'notif_vibrate'.tr,
                            value: s.vibrate.value,
                            onChanged: (v) =>
                                s.setNotifFlag(PrefConst.notifVibrate, v),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _sectionTitle('notif_sec_quiet'.tr),
                  Obx(() {
                    final q = s.quiet.value;
                    return SoftCard(
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          _SwitchRow(
                            icon: Icons.nightlight_round_outlined,
                            title: 'notif_quiet_switch'.tr,
                            subtitle: 'notif_quiet_switch_sub'.tr,
                            value: q.enabled,
                            onChanged: (v) =>
                                s.setQuiet(q.copyWith(enabled: v)),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                            child: AppTouchable(
                              pressedScale: 1,
                              borderRadius: BorderRadius.circular(14),
                              onTap: () {
                                Analytics.settingsRowTap('notif_quiet');
                                Get.toNamed(RouteName.notifQuiet);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 11),
                                decoration: BoxDecoration(
                                  color: AppColors.chip,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Icons.schedule_rounded,
                                        size: 18, color: AppColors.primary),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        '${'quiet_from'.trParams({
                                              'args1':
                                                  QuietHours.fmt(q.startMin)
                                            })}  →  ${'quiet_to'.trParams({
                                              'args1': QuietHours.fmt(q.endMin)
                                            })}',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13.5),
                                      ),
                                    ),
                                    Icon(Icons.chevron_right_rounded,
                                        color: AppColors.textSecondary),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Màn "Chọn nhạc chuông": chọn một âm, nghe thử, lưu.
class NotificationSoundScreen extends StatefulWidget {
  const NotificationSoundScreen({super.key});

  @override
  State<NotificationSoundScreen> createState() =>
      _NotificationSoundScreenState();
}

class _NotificationSoundScreenState extends State<NotificationSoundScreen> {
  final SettingsController _s = Get.find<SettingsController>();
  late String _picked = _s.notifSound.value;
  String? _playing;

  @override
  void dispose() {
    NotificationService.to.stopPreview();
    super.dispose();
  }

  Future<void> _togglePlay(String id) async {
    Analytics.buttonTap('notif_sound', 'preview');
    if (_playing == id) {
      await NotificationService.to.stopPreview();
      setState(() => _playing = null);
      return;
    }
    setState(() {
      _picked = id;
      _playing = id;
    });
    await NotificationService.to.previewSound(id);
    // Âm ngắn (dưới ~2 giây): tự bỏ trạng thái đang phát.
    Future.delayed(const Duration(milliseconds: 2200), () {
      if (mounted && _playing == id) setState(() => _playing = null);
    });
  }

  Future<void> _save() async {
    await _s.setNotifSound(_picked);
    Toast.show('saved'.tr);
    Get.back<void>();
  }

  @override
  Widget build(BuildContext context) => GradientScaffold(
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 12, 0),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'back'.tr,
                      icon: const Icon(Icons.arrow_back_rounded),
                      onPressed: Get.back,
                    ),
                    Text(
                      'snd_title'.tr,
                      style: const TextStyle(
                          fontSize: 21, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                  children: [
                    Center(child: Image.asset(AppAssets.bellRing, height: 96)),
                    const SizedBox(height: 8),
                    Text(
                      'snd_sub'.tr,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: AppColors.textSecondary, fontSize: 13.5),
                    ),
                    const SizedBox(height: 14),
                    for (final n in NotifSound.all) ...[
                      _row(n),
                      const SizedBox(height: 10)
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: PrimaryButton(
                    label: 'snd_save'.tr,
                    icon: Icons.check_rounded,
                    onPressed: _save),
              ),
            ],
          ),
        ),
      );

  Widget _row(NotifSound n) {
    final sel = _picked == n.id;
    final playing = _playing == n.id;
    final silent = n.id == NotifSound.none;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color: sel ? AppColors.primary : AppColors.border,
            width: sel ? 1.6 : 1),
      ),
      child: AppTouchable(
        pressedScale: 1,
        borderRadius: BorderRadius.circular(18),
        onTap: () =>
            silent ? setState(() => _picked = n.id) : _togglePlay(n.id),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          child: Row(
            children: [
              Icon(
                sel
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: sel ? AppColors.primary : AppColors.textSecondary,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(n.titleKey.tr,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 15)),
                    const SizedBox(height: 2),
                    Text(n.descKey.tr,
                        style: TextStyle(
                            color: AppColors.textSecondary, fontSize: 12.5)),
                  ],
                ),
              ),
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                    color: AppColors.chip, shape: BoxShape.circle),
                child: Icon(
                  silent
                      ? Icons.notifications_off_outlined
                      : (playing
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded),
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Màn "Thiết lập thời gian im lặng".
class QuietHoursScreen extends StatefulWidget {
  const QuietHoursScreen({super.key});

  @override
  State<QuietHoursScreen> createState() => _QuietHoursScreenState();
}

class _QuietHoursScreenState extends State<QuietHoursScreen> {
  final SettingsController _s = Get.find<SettingsController>();
  late QuietHours _q = _s.quiet.value;

  static const _dayKeys = [
    'd_mon',
    'd_tue',
    'd_wed',
    'd_thu',
    'd_fri',
    'd_sat',
    'd_sun'
  ];

  Future<void> _pick(bool start) async {
    Analytics.buttonTap('notif_quiet', start ? 'start_time' : 'end_time');
    final cur = start ? _q.startMin : _q.endMin;
    final t = await showAppTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: cur ~/ 60, minute: cur % 60),
    );
    if (t == null) return;
    final m = t.hour * 60 + t.minute;
    setState(
        () => _q = start ? _q.copyWith(startMin: m) : _q.copyWith(endMin: m));
  }

  void _toggleDay(int day) {
    Analytics.buttonTap('notif_quiet', 'day');
    final d = {..._q.days};
    if (!d.remove(day)) d.add(day);
    if (d.isEmpty) return; // luôn còn ít nhất một ngày
    setState(() => _q = _q.copyWith(days: d));
  }

  Future<void> _save() async {
    await _s.setQuiet(_q);
    Toast.show('saved'.tr);
    Get.back<void>();
  }

  @override
  Widget build(BuildContext context) => GradientScaffold(
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 12, 0),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'back'.tr,
                      icon: const Icon(Icons.arrow_back_rounded),
                      onPressed: Get.back,
                    ),
                    Expanded(
                      child: Text(
                        'quiet_title'.tr,
                        style: const TextStyle(
                            fontSize: 21, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                  children: [
                    const Center(
                        child: Text('🌙', style: TextStyle(fontSize: 64))),
                    const SizedBox(height: 6),
                    Text(
                      'quiet_sub'.tr,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13.5,
                          height: 1.4),
                    ),
                    const SizedBox(height: 14),
                    SoftCard(
                      padding: EdgeInsets.zero,
                      child: _SwitchRow(
                        icon: Icons.nightlight_round_outlined,
                        title: 'quiet_enable'.tr,
                        value: _q.enabled,
                        onChanged: (v) =>
                            setState(() => _q = _q.copyWith(enabled: v)),
                      ),
                    ),
                    _sectionTitle('quiet_range'.tr),
                    Row(
                      children: [
                        Expanded(
                            child: _timeCard('quiet_start'.tr, _q.startMin,
                                () => _pick(true))),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Icon(Icons.arrow_forward_rounded,
                              color: AppColors.textSecondary),
                        ),
                        Expanded(
                            child: _timeCard(
                                'quiet_end'.tr, _q.endMin, () => _pick(false))),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _q.crossesMidnight ? 'quiet_cross'.tr : '',
                      style: TextStyle(
                          color: AppColors.textSecondary, fontSize: 12),
                    ),
                    _sectionTitle('quiet_repeat'.tr),
                    SoftCard(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          for (var i = 0; i < 7; i++)
                            _dayChip(i + 1, _dayKeys[i].tr),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: PrimaryButton(
                    label: 'quiet_save'.tr,
                    icon: Icons.check_rounded,
                    onPressed: _save),
              ),
            ],
          ),
        ),
      );

  Widget _timeCard(String label, int min, VoidCallback onTap) => Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: AppTouchable(
          pressedScale: 1,
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: TextStyle(
                        color: AppColors.textSecondary, fontSize: 12.5)),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(Icons.schedule_rounded,
                        size: 18, color: AppColors.primary),
                    const SizedBox(width: 6),
                    Text(
                      QuietHours.fmt(min),
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );

  Widget _dayChip(int day, String label) {
    final on = _q.days.contains(day);
    return AppTouchable(
      borderRadius: BorderRadius.circular(60),
      onTap: () => _toggleDay(day),
      child: Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? AppColors.primary : AppColors.chip,
          shape: BoxShape.circle,
        ),
        child: Text(
          label,
          style: TextStyle(
            color: on ? Colors.white : AppColors.textSecondary,
            fontWeight: FontWeight.w800,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}
