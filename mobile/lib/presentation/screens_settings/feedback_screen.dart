import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

import '../../configs/app_config.dart';
import '../../services/application/feedback_service.dart';
import '../../utils/toast_utils.dart';
import '../../values/app_assets.dart';
import '../../values/app_colors.dart';
import '../common_components/components.dart';

enum _FbType { bug, idea, other }

/// Góp ý: chọn loại, nhập nội dung, đính kèm ảnh (tuỳ chọn) rồi gửi tới email hỗ trợ.
class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key});

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  static const int _maxPhotos = 3;

  final TextEditingController _text = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  final List<String> _photos = [];
  _FbType _type = _FbType.bug;
  bool _sending = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  String _typeLabel(_FbType t) => switch (t) {
        _FbType.bug => 'feedback_bug'.tr,
        _FbType.idea => 'feedback_idea'.tr,
        _FbType.other => 'feedback_other'.tr,
      };

  String get _hint => switch (_type) {
        _FbType.bug => 'feedback_hint_bug'.tr,
        _FbType.idea => 'feedback_hint_idea'.tr,
        _FbType.other => 'feedback_hint_other'.tr,
      };

  Future<void> _pickPhoto() async {
    if (_photos.length >= _maxPhotos) {
      Toast.show('feedback_max'.trParams({'args1': '$_maxPhotos'}));
      return;
    }
    try {
      final x = await _picker.pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
      if (x != null && mounted) setState(() => _photos.add(x.path));
    } catch (_) {}
  }

  Future<void> _send() async {
    if (_sending) return;
    final msg = _text.text.trim();
    if (msg.isEmpty) {
      Toast.show('feedback_empty'.tr);
      return;
    }
    setState(() => _sending = true);
    final ok = await FeedbackService.sendFeedback(
      type: _typeLabel(_type),
      message: msg,
      imagePaths: List.of(_photos),
    );
    if (!mounted) return;
    setState(() => _sending = false);
    if (!ok) {
      Toast.show('feedback_no_mail'.trParams({'args1': AppConfig.supportEmail}));
    }
  }

  @override
  Widget build(BuildContext context) {
    return GradientScaffold(
      appBar: AppHeader(title: 'feedback_title'.tr),
      bottom: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: SizedBox(
            width: double.infinity,
            child: PrimaryButton(label: 'feedback_send'.tr, loading: _sending, onPressed: _send),
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            Center(child: Image.asset(AppAssets.feedback, width: 150, height: 150)),
            Center(
              child: Text(
                'feedback_heading'.tr,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: Text(
                'feedback_sub'.tr,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
            const SizedBox(height: 22),
            Text('feedback_type'.tr, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            Row(
              children: [
                _typeChip(_FbType.bug, Icons.bug_report_outlined),
                const SizedBox(width: 8),
                _typeChip(_FbType.idea, Icons.lightbulb_outline_rounded),
                const SizedBox(width: 8),
                _typeChip(_FbType.other, Icons.more_horiz_rounded),
              ],
            ),
            const SizedBox(height: 20),
            Text('feedback_content'.tr, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            TextField(
              controller: _text,
              minLines: 5,
              maxLines: 8,
              maxLength: 2000,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: _hint,
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: AppColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: AppColors.border),
                ),
              ),
            ),
            const SizedBox(height: 8),
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: _pickPhoto,
              child: Container(
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Icon(Icons.attach_file_rounded, color: AppColors.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _photos.isEmpty
                            ? 'feedback_attach'.tr
                            : 'feedback_attach_n'.trParams({'args1': '${_photos.length}', 'args2': '$_maxPhotos'}),
                        style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.text),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_photos.isNotEmpty) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 90,
                child: ListView.separated(
                  clipBehavior: Clip.none,
                  scrollDirection: Axis.horizontal,
                  itemCount: _photos.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (_, i) => Padding(
                    padding: const EdgeInsets.only(top: 6, right: 6),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(File(_photos[i]),
                              width: 80, height: 80, fit: BoxFit.cover, cacheWidth: 240),
                        ),
                        Positioned(
                          top: -6,
                          right: -6,
                          child: GestureDetector(
                            onTap: () => setState(() => _photos.removeAt(i)),
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration: const BoxDecoration(color: Colors.black87, shape: BoxShape.circle),
                              child: const Icon(Icons.close_rounded, size: 14, color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _typeChip(_FbType t, IconData icon) {
    final sel = _type == t;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() => _type = t),
        child: Container(
          height: 46,
          decoration: BoxDecoration(
            color: sel ? AppColors.chip : AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: sel ? AppColors.primary : AppColors.border, width: sel ? 1.5 : 1),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: sel ? AppColors.primary : AppColors.textSecondary),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  _typeLabel(t),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w700, color: sel ? AppColors.primary : AppColors.text),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
