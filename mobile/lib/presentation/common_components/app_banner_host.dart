import 'package:dsp_base/dsp_base.dart' show DspAdsConfig;
import '../../services/application/app_banner.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Giống `DspBannerHost` (banner dùng chung dán sát đáy, nằm ngoài Navigator) nhưng **ẩn banner khi bàn phím mở**.
///
/// Lý do: `DspBannerHost` đặt nội dung trong `Expanded` (đã bị banner làm thấp đi) mà `viewInsets.bottom`
/// của bàn phím vẫn giữ nguyên -> Scaffold trừ bàn phím thêm lần nữa, để lại khoảng đen đúng bằng chiều cao
/// banner giữa nội dung và bàn phím. Banner vốn bị bàn phím che nên tạm ẩn (không huỷ, vẫn giữ trong cây
/// widget bằng [Offstage]) rồi hiện lại khi bàn phím đóng.
class AppBannerHost extends StatelessWidget {
  const AppBannerHost({super.key, required this.child, this.backgroundColor});

  final Widget child;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      DspAdsConfig.isHideAdRx.value; // theo dõi cờ ẩn ads
      return ListenableBuilder(
        listenable: Listenable.merge([AppBanner.isLoaded, AppBanner.isRouteAllowed]),
        builder: (context, _) {
          final mq = MediaQuery.of(context);
          final showing = AppBanner.isShowing;
          final keyboardOpen = mq.viewInsets.bottom > 0;
          final bannerVisible = showing && !keyboardOpen;
          return Column(
            children: [
              Expanded(
                // Banner đã ăn phần đệm đáy (thanh điều hướng/gesture) nên nội dung không đệm nữa.
                child: MediaQuery(
                  data: bannerVisible
                      ? mq.copyWith(
                          padding: mq.padding.copyWith(bottom: 0),
                          viewPadding: mq.viewPadding.copyWith(bottom: 0),
                        )
                      : mq,
                  child: child,
                ),
              ),
              if (showing)
                Offstage(
                  offstage: keyboardOpen,
                  child: ColoredBox(
                    color: backgroundColor ?? Theme.of(context).colorScheme.surface,
                    child: SizedBox(
                      width: double.infinity,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Center(child: AppBanner.render()),
                          SizedBox(height: mq.viewPadding.bottom),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      );
    });
  }
}
