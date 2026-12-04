import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../values/app_assets.dart';

/// Video nền đầu màn Premium: phủ kín khung (cover), lặp, tắt tiếng.
/// Trong lúc video chưa sẵn sàng (hoặc máy không phát được) hiện ảnh tĩnh, nên màn
/// luôn đẹp và không bao giờ bị lỗi chỉ vì video.
class IapVideoHeader extends StatefulWidget {
  const IapVideoHeader({super.key, this.asset = AppAssets.iapVideo});

  final String asset;

  @override
  State<IapVideoHeader> createState() => _IapVideoHeaderState();
}

class _IapVideoHeaderState extends State<IapVideoHeader> {
  VideoPlayerController? _controller;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final c = VideoPlayerController.asset(
      widget.asset,
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    try {
      await c.initialize();
      await c.setLooping(true);
      await c.setVolume(0);
      if (!mounted) {
        await c.dispose();
        return;
      }
      await c.play();
      setState(() {
        _controller = c;
        _ready = true;
      });
    } catch (_) {
      await c.dispose(); // giữ ảnh tĩnh
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(AppAssets.iapPoster, fit: BoxFit.cover, alignment: Alignment.center),
        if (c != null)
          AnimatedOpacity(
            opacity: _ready ? 1 : 0,
            duration: const Duration(milliseconds: 250),
            child: ClipRect(
              child: FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: c.value.size.width,
                  height: c.value.size.height,
                  child: VideoPlayer(c),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
