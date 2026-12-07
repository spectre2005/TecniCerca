import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/ui/ui.dart';

import 'package:video_player/video_player.dart';

class VideoControls extends StatefulWidget {
  const VideoControls({super.key, required this.controller});
  final VideoPlayerController controller;
  @override
  State<VideoControls> createState() => _VideoControlsState();
}

class _VideoControlsState extends State<VideoControls> {
  bool _visible = true;
  String? _salto;
  Timer? _hideTimer, _seekTimer;
  Future<void> _seekQueue = Future.value();
  @override
  void dispose() {
    _hideTimer?.cancel();
    _seekTimer?.cancel();
    super.dispose();
  }

  void _mostrar() {
    _hideTimer?.cancel();
    setState(() => _visible = !_visible);
    if (_visible && widget.controller.value.isPlaying) {
      _hideTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) setState(() => _visible = false);
      });
    }
  }

  Future<void> _toggle() async {
    _hideTimer?.cancel();
    try {
      final c = widget.controller;
      if (c.value.isPlaying) {
        await c.pause();
        if (mounted) setState(() => _visible = true);
      } else {
        if (c.value.position >= c.value.duration) await c.seekTo(Duration.zero);
        await c.play();
        if (mounted) setState(() => _visible = false);
      }
    } catch (_) {
      _error();
    }
  }

  void _seek(int seconds) {
    setState(() => _salto = seconds > 0 ? '+5 s' : '−5 s');
    _seekTimer?.cancel();
    _seekTimer = Timer(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _salto = null);
    });
    _seekQueue = _seekQueue
        .then((_) async {
          if (!mounted) return;
          final c = widget.controller;
          final target = (c.value.position.inMilliseconds + seconds * 1000)
              .clamp(0, c.value.duration.inMilliseconds);
          await c.seekTo(Duration(milliseconds: target));
        })
        .catchError((Object _) {
          if (mounted) _error();
        });
  }

  void _error() {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo controlar el video. Vuelve a intentarlo.'),
        ),
      );
    }
  }

  String _time(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<VideoPlayerValue>(
        valueListenable: widget.controller,
        builder: (context, value, _) {
          final mostrar = _visible || !value.isPlaying;
          return Column(
            children: [
              AspectRatio(
                aspectRatio: value.aspectRatio,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(child: VideoPlayer(widget.controller)),
                    Positioned.fill(
                      child: Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              key: const ValueKey('video-backward'),
                              behavior: HitTestBehavior.opaque,
                              onTap: _mostrar,
                              onDoubleTap: () => _seek(-5),
                            ),
                          ),
                          Expanded(
                            child: GestureDetector(
                              key: const ValueKey('video-forward'),
                              behavior: HitTestBehavior.opaque,
                              onTap: _mostrar,
                              onDoubleTap: () => _seek(5),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (value.isBuffering)
                      const IgnorePointer(child: CircularProgressIndicator()),
                    if (mostrar && !value.hasError)
                      DecoratedBox(
                        decoration: const BoxDecoration(
                          color: Color(0x99000000),
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          key: const ValueKey('video-toggle'),
                          tooltip: value.isPlaying ? 'Pausar' : 'Reproducir',
                          iconSize: 48,
                          color: Colors.white,
                          onPressed: _toggle,
                          icon: Icon(
                            value.isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                          ),
                        ),
                      ),
                    if (_salto != null)
                      Positioned(
                        top: 16,
                        right: 16,
                        child: IgnorePointer(
                          child: Text(
                            _salto!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              backgroundColor: Colors.black54,
                            ),
                          ),
                        ),
                      ),
                    if (value.hasError)
                      const ColoredBox(
                        color: Colors.black54,
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Text(
                            'No se pudo reproducir el video.',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              VideoProgressIndicator(
                widget.controller,
                allowScrubbing: true,
                padding: const EdgeInsets.symmetric(vertical: 12),
                colors: VideoProgressColors(playedColor: context.colors.accent),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '${_time(value.position)} / ${_time(value.duration)}',
                ),
              ),
            ],
          );
        },
      );
}
