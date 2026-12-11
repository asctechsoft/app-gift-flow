import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// Video nền lặp, tắt tiếng; chỉ phát khi trang đang hiển thị.
///
/// Mặc định phủ kín khung (cover, có thể phóng to/cắt hai bên trên màn dài). Khi truyền
/// [fadeColor], video giữ nguyên tỉ lệ, vừa bề ngang và dán lên đỉnh; phần còn lại phía
/// dưới là màu [fadeColor], viền dưới video được làm mờ dần vào màu đó (không bị zoom).
class VideoBg extends StatefulWidget {
  const VideoBg({
    super.key,
    required this.asset,
    required this.active,
    this.fadeColor,
    this.topOffset = 0,
  });
  final String asset;
  final bool active;
  final Color? fadeColor;

  /// Chỉ dùng với [fadeColor]: dịch video xuống dưới đỉnh màn hình (tránh sát status bar).
  final double topOffset;

  @override
  State<VideoBg> createState() => VideoBgState();
}

class VideoBgState extends State<VideoBg> {
  VideoPlayerController? _c;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final c = VideoPlayerController.asset(
      widget.asset,
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    _c = c;
    try {
      await c.initialize();
      await c.setLooping(true);
      await c.setVolume(0);
      if (!mounted) return;
      setState(() => _ready = true);
      if (widget.active) c.play();
    } catch (_) {
      // Không phát được video: giữ nền gradient, không chặn onboarding.
    }
  }

  @override
  void didUpdateWidget(VideoBg oldWidget) {
    super.didUpdateWidget(oldWidget);
    final c = _c;
    if (c == null || !_ready) return;
    if (widget.active && !oldWidget.active) {
      c.seekTo(Duration.zero);
      c.play();
    } else if (!widget.active && oldWidget.active) {
      c.pause();
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (!_ready || c == null) return const SizedBox.shrink();
    final fade = widget.fadeColor;
    if (fade != null) {
      return ColoredBox(
        color: fade,
        child: LayoutBuilder(
          builder: (_, box) {
            final w = box.maxWidth;
            final h = w * c.value.size.height / c.value.size.width;
            return Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: EdgeInsets.only(top: widget.topOffset),
                child: SizedBox(
                  width: w,
                  height: h,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      VideoPlayer(c),
                      if (widget.topOffset > 0)
                        Positioned(
                          left: 0,
                          right: 0,
                          top: -1,
                          height: 36,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [fade, fade.withValues(alpha: 0)],
                              ),
                            ),
                          ),
                        ),
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: -1,
                        height: 72,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [fade.withValues(alpha: 0), fade],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      );
    }
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: c.value.size.width,
          height: c.value.size.height,
          child: VideoPlayer(c),
        ),
      ),
    );
  }
}
