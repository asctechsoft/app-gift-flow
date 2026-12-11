import 'package:asc_common/asc_common.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../configs/ads_config.dart';
import '../../controller/language_controller.dart';
import '../../values/app_colors.dart';
import '../common_components/components.dart';
import '../common_components/lang_native_ad.dart';

/// Màn chọn ngôn ngữ: lần đầu sau splash, và "Ngôn ngữ" trong Cài đặt.
class LanguageScreen extends GetView<LanguageController> {
  const LanguageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final fromSettings = controller.fromSettings;
    return GradientScaffold(
      appBar: fromSettings ? AppHeader(title: 'language'.tr) : null,
      body: Column(
        children: [
          Expanded(
            child: SafeArea(
              bottom: fromSettings,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!fromSettings) ...[
                      const SizedBox(height: 28),
                      Text('language_title'.tr,
                          style: const TextStyle(
                              fontSize: 26, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                    ] else
                      const SizedBox(height: 8),
                    Text('language_subtitle'.tr,
                        style: TextStyle(
                            color: AppColors.textSecondary, fontSize: 14.5)),
                    const SizedBox(height: 16),
                    Expanded(
                      child: Obx(() {
                        final current = controller.selected.value;
                        return ListView.separated(
                          itemCount: controller.languages.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, i) {
                            final l = controller.languages[i];
                            final on = l == current;
                            return AppTouchable(borderRadius: BorderRadius.circular(16), 
                              onTap: () => controller.select(l),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 14),
                                decoration: BoxDecoration(
                                  color: AppColors.surface,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                      color: on
                                          ? AppColors.primary
                                          : AppColors.border,
                                      width: on ? 1.6 : 1),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(LanguageNames.nativeName(l),
                                              style: const TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w700)),
                                          Text(LanguageNames.englishName(l),
                                              style: TextStyle(
                                                  color:
                                                      AppColors.textSecondary,
                                                  fontSize: 13)),
                                        ],
                                      ),
                                    ),
                                    Icon(
                                        on
                                            ? Icons.check_circle_rounded
                                            : Icons.circle_outlined,
                                        color: on
                                            ? AppColors.primary
                                            : AppColors.textSecondary),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      }),
                    ),
                    if (!fromSettings) ...[
                      const SizedBox(height: 12),
                      // Nút dài, thẳng hàng hai mép với các thẻ ngôn ngữ (cùng lề 20).
                      SizedBox(
                        width: double.infinity,
                        child: PrimaryButton(
                            label: 'continue'.tr,
                            icon: Icons.arrow_forward_rounded,
                            onPressed: controller.confirm),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          // Native ad sát đáy màn (full-width, như onboarding ez_ai); chỉ lần đầu.
          if (!fromSettings)
            const LangNativeAd(
              adUnitId: AdsConfig.languageNativeAdUnitId,
              factoryId: AdsConfig.langNativeAdFactoryId,
            ),
        ],
      ),
    );
  }
}
