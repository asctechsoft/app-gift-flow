import 'package:dsp_base/dsp_base.dart' show DspAdsConfig, DspTestAdIds;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Tải TRƯỚC native ad của màn chọn ngôn ngữ (gọi từ splash khi người dùng mới): lúc màn ngôn ngữ mở ra thì
/// quảng cáo đã sẵn, không phải đợi 2-3s. SDK chưa khởi động xong (ads còn ẩn) thì chờ cờ ẩn tắt rồi mới tải.
/// Ad chỉ gắn được vào MỘT `AdWidget`: [LangNativeAd] nhận (take) ad rồi tự huỷ khi thoát màn.
class LangNativeAdPreloader {
  LangNativeAdPreloader._();

  static NativeAd? _ad;
  static bool _loading = false;
  static bool _waitingForSdk = false;
  static String _adUnitId = '';
  static String _factoryId = '';

  /// Báo cho widget biết ad đã tải xong.
  static final ValueNotifier<bool> loaded = ValueNotifier<bool>(false);

  static void start({required String adUnitId, required String factoryId}) {
    _adUnitId = adUnitId;
    _factoryId = factoryId;
    if (_ad != null || _loading) return;
    if (DspAdsConfig.isHideAd) {
      if (_waitingForSdk) return;
      _waitingForSdk = true;
      late final Worker w;
      w = ever<bool>(DspAdsConfig.isHideAdRx, (hidden) {
        if (hidden) return;
        w.dispose();
        _waitingForSdk = false;
        _request();
      });
      return;
    }
    _request();
  }

  static void _request() {
    if (_ad != null || _loading || DspAdsConfig.isHideAd) return;
    _loading = true;
    final unitId = DspAdsConfig.resolveAdUnitId(
      adUnitId: _adUnitId,
      androidTestId: DspTestAdIds.androidNative,
      iosTestId: DspTestAdIds.iosNative,
    );
    _ad = NativeAd(
      adUnitId: unitId,
      factoryId: _factoryId,
      request: const AdRequest(),
      nativeAdOptions: NativeAdOptions(adChoicesPlacement: AdChoicesPlacement.topRightCorner),
      listener: NativeAdListener(
        onAdLoaded: (_) {
          _loading = false;
          loaded.value = true;
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          _ad = null;
          _loading = false;
          loaded.value = false;
          debugPrint('LangNativeAd: load failed ${error.code} ${error.message}');
        },
      ),
    )..load();
  }

  /// Lấy ad đã tải trước (hoặc đang tải) cho widget; null nếu chưa có.
  static NativeAd? take() {
    final ad = _ad;
    _ad = null;
    _loading = false;
    return ad;
  }

  static bool get isLoaded => loaded.value;

  static void reset() => loaded.value = false;
}

/// Native ad đáy màn chọn ngôn ngữ, làm giống onboarding của ez_ai: quảng cáo tự vẽ
/// (NativeAdFactory `lang_native_ad`, cao 220dp: media trái, chữ phải, nút CTA dài) đặt
/// SÁT ĐÁY màn hình, full-width, có đường kẻ mảnh phía trên.
/// Chưa tải xong / không có / ads bị ẩn -> không chiếm chỗ (không để ô trống).
class LangNativeAd extends StatefulWidget {
  const LangNativeAd({super.key, required this.adUnitId, required this.factoryId, this.onVisibleChanged});

  final String adUnitId;
  final String factoryId;

  /// Gọi khi quảng cáo bắt đầu/ngừng chiếm chỗ (để màn cha bỏ đệm đáy, tránh khoảng trống thừa).
  final ValueChanged<bool>? onVisibleChanged;

  static const double height = 220;

  @override
  State<LangNativeAd> createState() => _LangNativeAdState();
}

class _LangNativeAdState extends State<LangNativeAd> {
  NativeAd? _ad;
  bool _loaded = false;
  late final Worker _hideWorker;
  VoidCallback? _preWait;

  @override
  void initState() {
    super.initState();
    _hideWorker = ever<bool>(DspAdsConfig.isHideAdRx, (_) => _onHideChanged());
    _load();
  }

  void _onHideChanged() {
    if (!mounted) return;
    if (DspAdsConfig.isHideAd) {
      _release();
    } else if (_ad == null) {
      _load();
    }
    setState(() {});
  }

  void _load() {
    if (DspAdsConfig.isHideAd) return;
    // Ưu tiên ad đã tải trước ở splash (không phải chờ); chưa có thì tự tải như cũ.
    final pre = LangNativeAdPreloader.take();
    if (pre != null) {
      _ad = pre;
      if (LangNativeAdPreloader.isLoaded) {
        _loaded = true;
        LangNativeAdPreloader.reset();
        WidgetsBinding.instance.addPostFrameCallback((_) => widget.onVisibleChanged?.call(true));
      } else {
        _preWait = () {
          if (LangNativeAdPreloader.isLoaded && mounted) {
            LangNativeAdPreloader.reset();
            setState(() => _loaded = true);
            widget.onVisibleChanged?.call(true);
            LangNativeAdPreloader.loaded.removeListener(_preWait!);
          }
        };
        LangNativeAdPreloader.loaded.addListener(_preWait!);
      }
      return;
    }
    final unitId = DspAdsConfig.resolveAdUnitId(
      adUnitId: widget.adUnitId,
      androidTestId: DspTestAdIds.androidNative,
      iosTestId: DspTestAdIds.iosNative,
    );
    _ad = NativeAd(
      adUnitId: unitId,
      factoryId: widget.factoryId,
      request: const AdRequest(),
      nativeAdOptions: NativeAdOptions(adChoicesPlacement: AdChoicesPlacement.topRightCorner),
      listener: NativeAdListener(
        onAdLoaded: (_) {
          if (mounted) {
            setState(() => _loaded = true);
            widget.onVisibleChanged?.call(true);
          }
        },
        onAdFailedToLoad: (ad, error) {
          ad.dispose();
          _ad = null;
          debugPrint('LangNativeAd: load failed ${error.code} ${error.message}');
        },
      ),
    )..load();
  }

  void _release() {
    if (_preWait != null) {
      LangNativeAdPreloader.loaded.removeListener(_preWait!);
      _preWait = null;
    }
    _ad?.dispose();
    _ad = null;
    _loaded = false;
  }

  @override
  void dispose() {
    _hideWorker.dispose();
    if (_loaded) {
      // Màn cha có thể đang build lại: báo sau frame để không gọi setState giữa lúc build.
      final cb = widget.onVisibleChanged;
      if (cb != null) WidgetsBinding.instance.addPostFrameCallback((_) => cb(false));
    }
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (DspAdsConfig.isHideAd || !_loaded || ad == null) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Divider(height: 1, thickness: 1),
        SizedBox(height: LangNativeAd.height, width: double.infinity, child: AdWidget(ad: ad)),
      ],
    );
  }
}
