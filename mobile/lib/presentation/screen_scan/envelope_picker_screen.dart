import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../../controller/envelope_scan_controller.dart';
import '../../utils/analytics.dart';
import '../../values/route_name.dart';
import '../common_components/components.dart';

/// "Chọn ảnh phong bì": mở Photo Picker của hệ thống (không cần quyền đọc ảnh),
/// người dùng chọn 1 ảnh -> AI đọc tên và số tiền -> màn xác nhận.
/// Hủy chọn thì quay lại màn trước.
class EnvelopePickerScreen extends StatefulWidget {
  const EnvelopePickerScreen({super.key});

  @override
  State<EnvelopePickerScreen> createState() => _EnvelopePickerScreenState();
}

class _EnvelopePickerScreenState extends State<EnvelopePickerScreen> {
  final EnvelopeScanController _scan = Get.find<EnvelopeScanController>();

  @override
  void initState() {
    super.initState();
    Analytics.scanStart('gallery');
    _scan.reset();
    WidgetsBinding.instance.addPostFrameCallback((_) => _pick());
  }

  Future<void> _pick() async {
    final XFile? file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 90,
    );
    if (!mounted) return;
    if (file == null) {
      Get.back();
      return;
    }
    Analytics.buttonTap('scan', 'use_photo');
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    await _scan.useImage(bytes);
    if (!mounted) return;
    await Get.toNamed<void>(RouteName.scanConfirm);
    _scan.reset();
    if (mounted) Get.back();
  }

  @override
  Widget build(BuildContext context) => GradientScaffold(
        body: const Center(child: CircularProgressIndicator()),
      );
}
