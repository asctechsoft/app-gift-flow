import '../common_components/currency_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../controller/event_controller.dart';
import '../../models/data_models/gift_event.dart';
import '../../services/application/notif_permission.dart';
import '../../tour/tour_anchor.dart';
import '../../tour/tour_controller.dart';
import '../../tour/tour_steps.dart';
import '../../utils/analytics.dart';
import '../../utils/date_fmt.dart';
import '../../utils/toast_utils.dart';
import '../../values/app_colors.dart';
import '../../values/route_name.dart';
import '../../controller/settings_controller.dart';
import '../common_components/app_date_picker.dart';
import '../common_components/components.dart';
import '../common_components/ui_kit.dart';

/// X01 - Tạo / sửa sự kiện. Với lần đầu (`first`) điều hướng sang Home sau khi tạo.
class EventEditScreen extends StatefulWidget {
  const EventEditScreen({super.key});

  @override
  State<EventEditScreen> createState() => _EventEditScreenState();
}

class _EventEditScreenState extends State<EventEditScreen> {
  final EventController _c = Get.find<EventController>();
  final TextEditingController _name = TextEditingController();
  final TextEditingController _loc = TextEditingController();
  final TextEditingController _expected = TextEditingController();
  final SettingsController _settings = Get.find<SettingsController>();
  late final Map<String, dynamic> _args =
      (Get.arguments as Map?)?.cast<String, dynamic>() ?? {};
  GiftEvent? _editing;
  String _type = 'wedding';
  DateTime _date = DateTime.now();
  String? _nameErr;
  bool _saving = false;
  late String _currency = _settings.defaultCurrency;

  /// Đã có phong bì / kế hoạch / ngân sách -> khoá đổi tiền tệ (BR-48).
  bool _currencyLocked = false;

  bool get _first => _args['first'] == true;

  @override
  void initState() {
    super.initState();
    // Lần đầu vào màn nhập thông tin sự kiện: xin quyền thông báo (một lần duy nhất).
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await askNotifPermissionOnce();
      // Lần đầu: tour chỉ vào nút Tạo sự kiện (chạy sau hộp thoại quyền để không bị che).
      if (_first && mounted && Get.isRegistered<TourController>()) {
        await Future<void>.delayed(const Duration(milliseconds: 400));
        if (mounted) TourController.to.startTab(eventFirstTourGroup);
      }
    });
    final id = _args['id'] as String?;
    if (id != null) {
      _editing = _c.events.firstWhereOrNull((e) => e.id == id);
      final e = _editing;
      if (e != null) {
        _name.text = e.name;
        _loc.text = e.location ?? '';
        _type = e.type;
        final n = _settings.expectedFor(e.id);
        if (n > 0) _expected.text = '$n';
        _date = DateTime.tryParse(e.eventDate) ?? DateTime.now();
        _currency = e.currency;
        _c.hasMoneyData(e.id).then((v) {
          if (mounted) setState(() => _currencyLocked = v);
        });
      }
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _loc.dispose();
    _expected.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    Analytics.buttonTap('event_edit', 'pick_date');
    final d = await showAppDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _pickCurrency() async {
    if (_currencyLocked) {
      Toast.show('currency_locked'.tr);
      return;
    }
    Analytics.buttonTap('event_edit', 'pick_currency');
    final c = await showCurrencyPicker(selected: _currency);
    if (c != null) setState(() => _currency = c);
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _nameErr = 'err_event_name'.tr);
      return;
    }
    setState(() {
      _nameErr = null;
      _saving = true;
    });
    try {
      final saved = await _c.save(
        id: _editing?.id,
        name: name,
        type: _type,
        eventDate: DateFmt.iso(_date),
        location: _loc.text,
        currency: _currencyLocked ? null : _currency,
      );
      await _settings.setExpected(
        saved.id,
        int.tryParse(_expected.text.trim()) ?? 0,
      );
      Toast.show('saved'.tr);
      if (_first) {
        Get.offAllNamed(RouteName.shell);
      } else {
        Get.back();
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Bỏ qua tạo sự kiện đầu tiên. Mở từ Splash/Đăng nhập (không có màn trước) -> vào Home;
  /// mở từ nút "Tạo sự kiện" ở Home trống -> quay lại. Home hiện trạng thái trống + nút tạo.
  void _skip() {
    if (Navigator.of(context).canPop()) {
      Get.back();
    } else {
      Get.offAllNamed(RouteName.shell);
    }
  }

  @override
  Widget build(BuildContext context) => GradientScaffold(
        appBar: _first
            ? AppBar(
                title: Text('event_first_title'.tr),
                actions: [
                  // Không bắt buộc nhập: bỏ qua để vào app, tạo sự kiện sau.
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () {
                            Analytics.buttonTap('event_edit', 'skip');
                            _skip();
                          },
                    child: Text(
                      'skip'.tr,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
              )
            : AppHeader(
                title: _editing == null ? 'event_create'.tr : 'event_edit'.tr,
              ),
        // Nút nổi ở đáy, căn giữa và trải hết bề ngang (không phải cuộn xuống mới thấy).
        bottom: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: TourAnchor(
              id: TourAnchors.eventFirstCreate,
              child: SizedBox(
                width: double.infinity,
                child: PrimaryButton(
                  label: _editing == null ? 'event_create'.tr : 'save'.tr,
                  loading: _saving,
                  onPressed: _save,
                ),
              ),
            ),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FieldLabel('event_name'.tr),
                IconField(
                  controller: _name,
                  icon: Icons.celebration_outlined,
                  hint: 'event_name_hint'.tr,
                  errorText: _nameErr,
                ),
                FieldLabel('event_type'.tr),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final t in EventTypeInfo.all)
                      ChoiceChip(
                        avatar: Text(t.emoji),
                        label: Text(t.labelKey.tr),
                        selected: _type == t.type,
                        onSelected: (_) => setState(() => _type = t.type),
                        showCheckmark: false,
                        selectedColor: AppColors.primary,
                        backgroundColor: AppColors.chip,
                        side: BorderSide.none,
                        labelStyle: TextStyle(
                          color: _type == t.type
                              ? Colors.white
                              : AppColors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
                FieldLabel('event_date'.tr),
                SoftCard(
                  onTap: _pickDate,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_today_outlined,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 12),
                      Text(DateFmt.display(DateFmt.iso(_date))),
                    ],
                  ),
                ),
                FieldLabel('event_location'.tr),
                IconField(
                  controller: _loc,
                  icon: Icons.place_outlined,
                  hint: 'event_location_hint'.tr,
                ),
                FieldLabel('event_currency'.tr),
                SoftCard(
                  onTap: _pickCurrency,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  child: Row(
                    children: [
                      Icon(Icons.payments_outlined,
                          color: AppColors.textSecondary),
                      const SizedBox(width: 12),
                      Expanded(child: Text(currencyLabel(_currency))),
                      Icon(
                        _currencyLocked
                            ? Icons.lock_outline_rounded
                            : Icons.expand_more_rounded,
                        color: AppColors.textSecondary,
                      ),
                    ],
                  ),
                ),
                if (_currencyLocked)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'currency_locked'.tr,
                      style: TextStyle(
                          fontSize: 12.5, color: AppColors.textSecondary),
                    ),
                  ),
                FieldLabel('event_expected'.tr),
                IconField(
                  controller: _expected,
                  icon: Icons.mail_outline_rounded,
                  hint: 'event_expected_hint'.tr,
                  keyboardType: TextInputType.number,
                ),
              ],
            ),
          ),
        ),
      );
}
