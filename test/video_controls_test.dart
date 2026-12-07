import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player/video_player.dart';
import 'package:servicios_tecnicos/features/learning/video_controls.dart';

class _Controller extends VideoPlayerController {
  _Controller() : super.asset('test.mp4') {
    value = const VideoPlayerValue(
      duration: Duration(seconds: 32),
      size: Size(160, 90),
      isInitialized: true,
    );
  }
  @override
  Future<void> play() async {
    value = value.copyWith(isPlaying: true);
  }

  @override
  Future<void> pause() async {
    value = value.copyWith(isPlaying: false);
  }

  @override
  Future<void> seekTo(Duration p) async {
    value = value.copyWith(position: p);
  }
}

void main() {
  testWidgets('video: doble toque +/-5 s con límites y controles centrales', (
    tester,
  ) async {
    final controller = _Controller();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              child: VideoControls(controller: controller),
            ),
          ),
        ),
      ),
    );
    Future<void> doubleTap(String key) async {
      final target = find.byKey(ValueKey(key));
      // Lejos del botón central.
      final rect = tester.getRect(target);
      final point = Offset(rect.center.dx, rect.top + 15);
      await tester.tapAt(point);
      await tester.pump(const Duration(milliseconds: 70));
      await tester.tapAt(point);
      await tester.pump(const Duration(milliseconds: 100));
    }

    await controller.seekTo(const Duration(seconds: 10));
    await doubleTap('video-forward');
    expect(controller.value.position, const Duration(seconds: 15));
    await doubleTap('video-backward');
    expect(controller.value.position, const Duration(seconds: 10));
    await controller.seekTo(const Duration(seconds: 2));
    await doubleTap('video-backward');
    expect(controller.value.position, Duration.zero);
    await controller.seekTo(const Duration(seconds: 30));
    await doubleTap('video-forward');
    expect(controller.value.position, const Duration(seconds: 32));
    await tester.tap(find.byKey(const ValueKey('video-toggle')));
    await tester.pump();
    expect(controller.value.isPlaying, isTrue);
    expect(find.byKey(const ValueKey('video-toggle')), findsNothing);
    await tester.tapAt(
      tester.getRect(find.byKey(const ValueKey('video-forward'))).topRight +
          const Offset(-15, 15),
    );
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byTooltip('Pausar'), findsOneWidget);
    await tester.tap(find.byTooltip('Pausar'));
    await tester.pump();
    expect(controller.value.isPlaying, isFalse);
    await tester.tap(find.byTooltip('Reproducir'));
    await tester.pump();
    expect(find.byKey(const ValueKey('video-toggle')), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await controller.dispose();
  });
}
