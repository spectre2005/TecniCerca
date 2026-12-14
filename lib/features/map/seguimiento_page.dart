import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../core/geo.dart';
import '../../core/services/location_service.dart';
import '../../core/ui/ui.dart';
import '../../data/marketplace_repository.dart';
import '../../models/solicitud.dart';
import '../../models/usuario.dart';
import '../../state/app_state.dart';
import '../../widgets/mapa/mapa_base.dart';

/// Mapa en vivo de un trabajo aceptado.
///
/// - El técnico ve su posición en tiempo real y el destino, y puede
///   compartirla con el cliente mientras va en camino.
/// - El cliente ve la última posición compartida, que se actualiza sola.
class SeguimientoPage extends StatefulWidget {
  const SeguimientoPage({
    super.key,
    required this.state,
    required this.request,
    this.location,
    this.intervalo = const Duration(seconds: 4),
  });
  final AppState state;
  final Solicitud request;
  final LocationService? location;

  /// Cada cuánto el cliente consulta la posición compartida.
  final Duration intervalo;

  @override
  State<SeguimientoPage> createState() => _SeguimientoPageState();
}

class _SeguimientoPageState extends State<SeguimientoPage> {
  final _mapa = MapController();
  StreamSubscription<Position>? _gps;
  Timer? _sondeo;
  LatLng? _yo;
  double? _precision;
  PosicionEnVivo? _tecnico;
  bool _compartiendo = false;
  bool _seguir = true;
  bool _listo = false;
  String? _error;

  bool get _esTecnico => widget.state.usuario?.rol == Rol.tecnico;
  LatLng? get _destino =>
      Geo.punto(widget.request.latitud, widget.request.longitud);

  /// Posición que se mueve en el mapa: la propia (técnico) o la compartida.
  LatLng? get _movil => _esTecnico
      ? _yo
      : _tecnico == null
      ? null
      : LatLng(_tecnico!.latitud, _tecnico!.longitud);

  @override
  void initState() {
    super.initState();
    if (_esTecnico) {
      _iniciarGps();
    } else {
      _consultar();
      _sondeo = Timer.periodic(widget.intervalo, (_) => _consultar());
    }
  }

  @override
  void dispose() {
    _gps?.cancel();
    _sondeo?.cancel();
    _mapa.dispose();
    // Sin la pantalla abierta no hay GPS: no dejamos una posición congelada.
    if (_compartiendo) widget.state.dejarDeCompartir(widget.request.id);
    super.dispose();
  }

  Future<void> _iniciarGps() async {
    final location = widget.location ?? LocationService();
    try {
      await location.asegurarPermiso();
      final ultima = await location.ultimaConocida();
      if (ultima != null) _nuevaPosicion(ultima);
      _gps = location.seguir().listen(
        _nuevaPosicion,
        onError: (Object e) {
          if (mounted) {
            setState(
              () => _error = 'Se perdió la señal GPS. Revisa que la ubicación esté activada.',
            );
          }
        },
      );
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  void _nuevaPosicion(Position p) {
    if (!mounted) return;
    final punto = LatLng(p.latitude, p.longitude);
    setState(() {
      _yo = punto;
      _precision = p.accuracy;
      _error = null;
    });
    _encuadrar();
    if (_compartiendo) {
      widget.state
          .compartirPosicion(
            widget.request.id,
            p.latitude,
            p.longitude,
            precision: p.accuracy,
          )
          .catchError((Object _) {
            // El trabajo pudo cerrarse mientras tanto.
            if (mounted) {
              setState(() {
                _compartiendo = false;
                _error = 'El trabajo ya no está activo. Dejamos de compartir.';
              });
            }
          });
    }
  }

  Future<void> _consultar() async {
    try {
      final p = await widget.state.posicionTecnico(widget.request.id);
      if (!mounted) return;
      setState(() => _tecnico = p);
      _encuadrar();
    } catch (_) {
      // Se reintenta en el siguiente ciclo.
    }
  }

  void _encuadrar() {
    if (!_seguir || !_listo) return;
    final puntos = [?_destino, ?_movil];
    if (puntos.isEmpty) return;
    if (puntos.length == 1) {
      _mapa.move(puntos.single, 16);
      return;
    }
    _mapa.fitCamera(
      CameraFit.coordinates(
        coordinates: puntos,
        padding: const EdgeInsets.fromLTRB(60, 100, 60, 260),
        maxZoom: 17,
      ),
    );
  }

  Future<void> _alternarCompartir(bool valor) async {
    setState(() => _compartiendo = valor);
    final yo = _yo;
    try {
      if (valor && yo != null) {
        await widget.state.compartirPosicion(
          widget.request.id,
          yo.latitude,
          yo.longitude,
          precision: _precision,
        );
      } else if (!valor) {
        await widget.state.dejarDeCompartir(widget.request.id);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _compartiendo = false);
        avisar(
          context,
          'No se pudo compartir tu ubicación. Revisa el trabajo.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final destino = _destino;
    final movil = _movil;
    final c = context.colors;
    return Scaffold(
      appBar: AppBar(
        title: Text(_esTecnico ? 'Ir al cliente' : 'Tu técnico en camino'),
      ),
      body: Stack(
        children: [
          MapaBase(
            controller: _mapa,
            centro: destino ?? movil ?? Geo.lima,
            zoom: 15,
            onMapReady: () {
              _listo = true;
              _encuadrar();
            },
            onPositionChanged: (_, gesto) {
              if (gesto && _seguir) setState(() => _seguir = false);
            },
            capas: [
              if (_esTecnico && _yo != null && _precision != null)
                capaPrecision(_yo!, _precision!),
              if (destino != null && movil != null)
                PolylineLayer(
                  polylines: [
                    Polyline(
                      points: [movil, destino],
                      strokeWidth: 4,
                      color: c.accent.withValues(alpha: .8),
                      pattern: StrokePattern.dashed(segments: const [10, 8]),
                    ),
                  ],
                ),
              MarkerLayer(
                markers: [
                  if (destino != null) marcadorDestino(destino),
                  if (movil != null)
                    _esTecnico
                        ? marcadorEnVivo(movil)
                        : Marker(
                            point: movil,
                            width: 48,
                            height: 48,
                            child: MarcadorTecnico(
                              nombre: widget.request.tecnico.nombre,
                              foto: widget.request.tecnico.foto,
                              color: _tecnico!.reciente ? c.accent : c.muted,
                            ),
                          ),
                ],
              ),
            ],
          ),
          Positioned(
            right: 16,
            top: 16,
            child: BotonMapa(
              icon: Icons.center_focus_strong_rounded,
              tooltip: 'Seguir automáticamente',
              activo: _seguir,
              onPressed: () {
                setState(() => _seguir = true);
                _encuadrar();
              },
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 16 + MediaQuery.paddingOf(context).bottom,
            child: _panel(context, destino, movil),
          ),
        ],
      ),
    );
  }

  Widget _panel(BuildContext context, LatLng? destino, LatLng? movil) {
    final c = context.colors;
    final metros = destino != null && movil != null
        ? Geo.metros(movil, destino)
        : null;
    final llego = metros != null && metros < 60;
    String estado;
    if (destino == null) {
      estado = 'El cliente no adjuntó un punto GPS. Usa la dirección escrita.';
    } else if (_error != null) {
      estado = _error!;
    } else if (movil == null) {
      estado = _esTecnico ? 'Buscando tu ubicación…' : 'Tu técnico aún no comparte su ubicación. Te avisaremos cuando salga.';
    } else if (llego) {
      estado = _esTecnico
          ? 'Estás en el punto del cliente.'
          : 'Tu técnico llegó a tu dirección.';
    } else {
      estado =
          'Faltan ${Geo.distancia(metros!)} · ~${Geo.tiempo(Geo.estimado(metros))} en auto';
    }
    final actualizado = !_esTecnico && _tecnico != null
        ? _hace(_tecnico!.fecha)
        : null;
    return Material(
      color: c.surface,
      elevation: 6,
      borderRadius: BorderRadius.circular(Radii.card),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _esTecnico
                  ? widget.request.clienteNombre
                  : widget.request.tecnico.nombre,
              style: context.text.titleMedium,
            ),
            Text(
              widget.request.direccion,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.bodySmall,
            ),
            const SizedBox(height: 10),
            Text(
              estado,
              key: const ValueKey('estado-seguimiento'),
              style: context.text.titleSmall!.copyWith(
                color: _error != null ? c.danger : c.accent,
              ),
            ),
            if (actualizado != null) ...[
              const SizedBox(height: 2),
              Text(
                _tecnico!.reciente
                    ? 'Actualizado $actualizado'
                    : 'Última señal $actualizado. Puede que haya perdido conexión.',
                style: context.text.bodySmall,
              ),
            ],
            if (_esTecnico) ...[
              const SizedBox(height: 8),
              SwitchListTile.adaptive(
                key: const ValueKey('compartir-ubicacion'),
                contentPadding: EdgeInsets.zero,
                value: _compartiendo,
                onChanged: _yo == null ? null : _alternarCompartir,
                title: const Text('Compartir mi ubicación con el cliente'),
                subtitle: const Text(
                  'Solo mientras esta pantalla esté abierta. Se detiene al salir o al terminar el trabajo.',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  static String _hace(DateTime fecha) {
    final s = DateTime.now().difference(fecha).inSeconds;
    if (s < 10) return 'ahora mismo';
    if (s < 60) return 'hace $s s';
    final m = s ~/ 60;
    return m < 60 ? 'hace $m min' : 'hace ${m ~/ 60} h';
  }
}
