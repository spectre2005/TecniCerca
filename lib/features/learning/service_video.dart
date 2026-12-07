import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/ui/ui.dart';

import 'package:video_player/video_player.dart';

import 'video_external.dart';
import 'video_controls.dart';

class ServiceVideo extends StatefulWidget {
  const ServiceVideo({super.key, required this.active});
  final bool active;

  @override
  State<ServiceVideo> createState() => _ServiceVideoState();
}

class _ServiceVideoState extends State<ServiceVideo>
    with WidgetsBindingObserver {
  VideoPlayerController? _controller;
  String? _error;
  bool _loading = false;
  bool _externalLoading = false;

  bool get _supportsInline =>
      kIsWeb ||
      const [
        TargetPlatform.android,
        TargetPlatform.iOS,
        TargetPlatform.macOS,
      ].contains(defaultTargetPlatform);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.active && _supportsInline) _initialize();
  }

  @override
  void didUpdateWidget(covariant ServiceVideo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.active) {
      _pause();
    } else if (_controller == null && !_loading && _supportsInline) {
      _initialize();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!TickerMode.valuesOf(context).enabled) _pause();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _pause();
  }

  void _pause() {
    final controller = _controller;
    if (controller != null &&
        controller.value.isInitialized &&
        controller.value.isPlaying) {
      unawaited(controller.pause().catchError((Object _) {}));
    }
  }

  Future<void> _initialize() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    final previous = _controller;
    _controller = null;
    if (previous != null) {
      await previous.dispose().catchError((Object _) {});
    }
    if (!mounted) return;
    final controller = VideoPlayerController.asset(
      'assets/videos/mantenimiento_equipo.mp4',
    );
    _controller = controller;
    try {
      await controller.initialize().timeout(const Duration(seconds: 20));
      if (!mounted || _controller != controller) return;
      setState(() => _loading = false);
    } catch (_) {
      if (mounted && _controller == controller) {
        setState(() {
          _loading = false;
          _error = 'No pudimos preparar el video. Inténtalo nuevamente.';
        });
      }
    }
  }

  Future<void> _openExternal() async {
    setState(() => _externalLoading = true);
    try {
      if (!await openServiceVideo()) throw StateError('No player available');
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo abrir el reproductor del equipo. Prueba la aplicación en el navegador.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _externalLoading = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final controller = _controller;
    _controller = null;
    if (controller != null) {
      unawaited(controller.dispose().catchError((Object _) {}));
    }
    super.dispose();
  }

  Widget _placeholder({required Widget child}) => AspectRatio(
    aspectRatio: 16 / 9,
    child: Container(
      color: context.colors.ticket,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(20),
      child: child,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(Radii.card),
          child: !_supportsInline
              ? AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Image.asset(
                    'assets/videos/preview.png',
                    fit: BoxFit.cover,
                    semanticLabel:
                        'Video: prepara tu computadora para la visita técnica',
                  ),
                )
              : _loading || controller == null
              ? _placeholder(
                  child: CircularProgressIndicator(
                    color: context.colors.ticketAccent,
                  ),
                )
              : _error != null
              ? _placeholder(
                  child: Icon(
                    Icons.videocam_off_outlined,
                    size: 54,
                    color: context.colors.ticketInk,
                  ),
                )
              : VideoControls(controller: controller),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _initialize,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ),
        ],
        if (!_supportsInline) ...[
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _externalLoading ? null : _openExternal,
            icon: const Icon(Icons.play_arrow),
            label: Text(
              _externalLoading
                  ? 'Preparando video…'
                  : 'Abrir video en mi equipo',
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Se reproduce con el reproductor de tu computadora.',
            style: context.text.bodySmall,
          ),
        ],
        const SizedBox(height: 24),
        Text(
          'Tu computadora, lista para la visita',
          style: context.text.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          '32 segundos, sin audio',
          style: context.text.labelMedium!.copyWith(
            color: context.colors.accent,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Aprende a describir una falla, guardar tus archivos y preparar el espacio para que el técnico pueda ayudarte.',
          style: context.text.bodyMedium!.copyWith(color: context.colors.muted),
        ),
        const SizedBox(height: 16),
        const Text(
          'Doble toque a la derecha: adelanta 5 segundos. A la izquierda: retrocede 5 segundos. Un toque muestra los controles.',
        ),
      ],
    );
  }
}
