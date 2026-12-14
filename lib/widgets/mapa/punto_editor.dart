import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/geo.dart';
import '../../core/services/geocodificador.dart';
import '../../core/services/location_service.dart';
import '../../core/ui/ui.dart';
import '../../features/map/selector_ubicacion_page.dart';
import 'mapa_base.dart';

/// Vista fija de un punto, para tarjetas y formularios.
class MapaPreview extends StatelessWidget {
  const MapaPreview({
    super.key,
    required this.punto,
    this.altura = 150,
    this.extra,
    this.onTap,
  });
  final LatLng punto;
  final double altura;

  /// Segundo punto opcional (p. ej. el técnico) para encuadrar ambos.
  final LatLng? extra;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final puntos = [punto, ?extra];
    return ClipRRect(
      borderRadius: BorderRadius.circular(Radii.control),
      child: SizedBox(
        height: altura,
        child: Stack(
          children: [
            MapaBase(
              // La clave fuerza a reencuadrar si cambia el punto.
              key: ValueKey(puntos.join('|')),
              centro: punto,
              zoom: 16,
              interactivo: false,
              ajustar: extra == null
                  ? null
                  : CameraFit.coordinates(
                      coordinates: puntos,
                      padding: const EdgeInsets.all(36),
                      maxZoom: 16,
                    ),
              capas: [
                MarkerLayer(
                  markers: [
                    if (extra != null) marcadorEnVivo(extra!),
                    marcadorDestino(punto),
                  ],
                ),
              ],
            ),
            if (onTap != null)
              Positioned.fill(
                child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(onTap: onTap),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Muestra y edita el punto GPS de una dirección: ubicación actual,
/// selección en el mapa o quitarlo.
class PuntoEditor extends StatefulWidget {
  const PuntoEditor({
    super.key,
    required this.punto,
    required this.onChanged,
    this.enabled = true,
    this.location,
    this.onDireccion,
    this.geocodificador,
  });
  final LatLng? punto;
  final ValueChanged<LatLng?> onChanged;
  final bool enabled;
  final LocationService? location;

  /// Recibe «calle número, distrito, ciudad» del punto elegido, para
  /// completar el campo de dirección.
  final ValueChanged<String>? onDireccion;
  final Geocodificador? geocodificador;
  @override
  State<PuntoEditor> createState() => _PuntoEditorState();
}

class _PuntoEditorState extends State<PuntoEditor> {
  bool _buscando = false;
  bool _buscandoCalle = false;
  String? _error;
  double? _precision;

  Future<void> _completarDireccion(LatLng punto) async {
    final callback = widget.onDireccion;
    if (callback == null) return;
    setState(() => _buscandoCalle = true);
    final texto = await (widget.geocodificador ?? Geocodificador()).direccion(
      punto,
    );
    if (!mounted) return;
    setState(() => _buscandoCalle = false);
    if (texto != null) {
      callback(texto);
    } else {
      setState(
        () => _error = 'Guardamos el punto, pero no encontramos el nombre de la calle. Escríbela arriba.',
      );
    }
  }

  Future<void> _gps() async {
    setState(() {
      _buscando = true;
      _error = null;
    });
    try {
      final p = await (widget.location ?? LocationService()).capturar();
      if (!mounted) return;
      _precision = p.accuracy;
      final punto = LatLng(p.latitude, p.longitude);
      widget.onChanged(punto);
      await _completarDireccion(punto);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _buscando = false);
    }
  }

  Future<void> _mapa() async {
    final punto = await elegirUbicacion(context, inicial: widget.punto);
    if (punto != null && mounted) {
      setState(() {
        _precision = null;
        _error = null;
      });
      widget.onChanged(punto);
      await _completarDireccion(punto);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final p = widget.punto;
    final activo = widget.enabled && !_buscando && !_buscandoCalle;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (p != null) ...[
          MapaPreview(punto: p, onTap: activo ? _mapa : null),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.gps_fixed_rounded, size: 16, color: c.accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Punto adjunto · ${Geo.coordenadas(p)}'
                  '${_precision == null ? '' : ' (±${_precision!.round()} m)'}',
                  key: const ValueKey('punto-adjunto'),
                  style: context.text.bodySmall,
                ),
              ),
            ],
          ),
          if (_precision != null && _precision! > 50)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'La señal es imprecisa. Revisa el pin en el mapa.',
                style: context.text.bodySmall!.copyWith(color: c.warning),
              ),
            ),
        ] else
          Text(
            'Sin punto en el mapa. El especialista solo verá la dirección escrita.',
            key: const ValueKey('sin-punto'),
            style: context.text.bodySmall,
          ),
        if (_buscandoCalle)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 8),
                Text(
                  'Buscando la calle y el distrito…',
                  style: context.text.bodySmall,
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            OutlinedButton.icon(
              onPressed: activo ? _gps : null,
              icon: _buscando
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location, size: 18),
              label: const Text('Usar mi ubicación actual'),
            ),
            OutlinedButton.icon(
              key: const ValueKey('elegir-en-mapa'),
              onPressed: activo ? _mapa : null,
              icon: const Icon(Icons.map_outlined, size: 18),
              label: Text(
                p == null ? 'Elegir en el mapa' : 'Ajustar en el mapa',
              ),
            ),
            if (p != null)
              TextButton(
                onPressed: activo
                    ? () {
                        _precision = null;
                        widget.onChanged(null);
                      }
                    : null,
                child: const Text('Quitar ubicación'),
              ),
          ],
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(_error!, style: TextStyle(color: c.danger)),
          ),
      ],
    );
  }
}
