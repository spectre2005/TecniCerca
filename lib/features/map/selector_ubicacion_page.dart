import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/geo.dart';
import '../../core/services/location_service.dart';
import '../../core/ui/ui.dart';
import '../../widgets/mapa/mapa_base.dart';

/// Permite marcar el punto exacto de atención moviendo el mapa bajo un pin.
/// Así no hace falta estar en la dirección para adjuntar su ubicación.
Future<LatLng?> elegirUbicacion(
  BuildContext context, {
  LatLng? inicial,
  String titulo = 'Marca el lugar de atención',
}) => Navigator.of(context).push<LatLng>(
  MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => SelectorUbicacionPage(inicial: inicial, titulo: titulo),
  ),
);

class SelectorUbicacionPage extends StatefulWidget {
  const SelectorUbicacionPage({
    super.key,
    this.inicial,
    this.titulo = 'Marca el lugar de atención',
    this.location,
  });
  final LatLng? inicial;
  final String titulo;
  final LocationService? location;
  @override
  State<SelectorUbicacionPage> createState() => _SelectorUbicacionPageState();
}

class _SelectorUbicacionPageState extends State<SelectorUbicacionPage> {
  final _mapa = MapController();
  late LatLng _centro = widget.inicial ?? Geo.lima;
  bool _buscando = false;

  @override
  void dispose() {
    _mapa.dispose();
    super.dispose();
  }

  Future<void> _miUbicacion() async {
    setState(() => _buscando = true);
    try {
      final p = await (widget.location ?? LocationService()).capturar();
      if (!mounted) return;
      final punto = LatLng(p.latitude, p.longitude);
      _mapa.move(punto, 17);
      setState(() => _centro = punto);
    } catch (e) {
      if (mounted) {
        avisar(context, e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _buscando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(title: Text(widget.titulo)),
      body: Stack(
        children: [
          MapaBase(
            controller: _mapa,
            centro: _centro,
            zoom: widget.inicial == null ? 12 : 17,
            onTap: (p) {
              _mapa.move(p, _mapa.camera.zoom);
              setState(() => _centro = p);
            },
            onPositionChanged: (camera, _) =>
                setState(() => _centro = camera.center),
          ),
          // El pin queda fijo en el centro; se mueve el mapa debajo.
          const IgnorePointer(
            child: Center(
              child: Padding(
                padding: EdgeInsets.only(bottom: 44),
                child: PinDestino(),
              ),
            ),
          ),
          Positioned(
            right: 16,
            top: 16,
            child: BotonMapa(
              icon: _buscando
                  ? Icons.hourglass_top_rounded
                  : Icons.my_location_rounded,
              tooltip: 'Usar mi ubicación actual',
              onPressed: _buscando ? null : _miUbicacion,
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomBarFrame(
        child: Container(
          color: c.surface,
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            14 + MediaQuery.paddingOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Mueve el mapa o tócalo para colocar el pin sobre la puerta.',
                style: context.text.bodySmall,
              ),
              const SizedBox(height: 4),
              Text(
                Geo.coordenadas(_centro),
                key: const ValueKey('selector-coordenadas'),
                style: context.text.labelMedium!.copyWith(
                  color: c.muted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                key: const ValueKey('confirmar-ubicacion'),
                onPressed: () => Navigator.of(context).pop(_centro),
                icon: const Icon(Icons.check_rounded),
                label: const Text('Usar este punto'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
