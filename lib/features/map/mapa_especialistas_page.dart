import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../core/format.dart';
import '../../core/geo.dart';
import '../../core/services/location_service.dart';
import '../../core/ui/ui.dart';
import '../../data/catalogo.dart';
import '../../models/ficha_tecnico.dart';
import '../../models/servicio.dart';
import '../../state/app_state.dart';
import '../../widgets/mapa/mapa_base.dart';
import '../../widgets/tecnico_avatar.dart';
import '../services/tecnico_detail_page.dart';

/// Mapa en vivo: tu posición en tiempo real y los especialistas cercanos.
class MapaEspecialistasPage extends StatefulWidget {
  const MapaEspecialistasPage({
    super.key,
    required this.state,
    this.servicio,
    this.location,
  });
  final AppState state;

  /// Filtro inicial por categoría (al abrirlo desde un servicio).
  final Servicio? servicio;
  final LocationService? location;
  @override
  State<MapaEspecialistasPage> createState() => _MapaEspecialistasPageState();
}

class _MapaEspecialistasPageState extends State<MapaEspecialistasPage> {
  final _mapa = MapController();
  StreamSubscription<Position>? _gps;
  List<FichaTecnico> _todos = const [];
  late String? _filtro = widget.servicio?.id;
  FichaTecnico? _elegido;
  LatLng? _yo;
  double? _precision;
  bool _cargando = true;
  bool _listo = false;
  bool _encuadrado = false;
  String? _aviso;

  /// Dirección guardada: referencia si no hay GPS en vivo.
  LatLng? get _casa =>
      Geo.punto(widget.state.usuario?.latitud, widget.state.usuario?.longitud);
  LatLng? get _referencia => _yo ?? _casa;

  @override
  void initState() {
    super.initState();
    _cargar();
    _iniciarGps();
  }

  @override
  void dispose() {
    _gps?.cancel();
    _mapa.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    try {
      final lista = await widget.state.tecnicos?.enMapa() ?? const [];
      if (!mounted) return;
      setState(() {
        _todos = lista;
        _cargando = false;
      });
      _encuadrarInicial();
    } catch (_) {
      if (mounted) {
        setState(() {
          _cargando = false;
          _aviso = 'No se pudieron cargar los especialistas.';
        });
      }
    }
  }

  Future<void> _iniciarGps() async {
    final location = widget.location ?? LocationService();
    try {
      await location.asegurarPermiso();
      final ultima = await location.ultimaConocida();
      if (ultima != null) _posicion(ultima);
      _gps = location
          .seguir(metros: 15)
          .listen(
            _posicion,
            onError: (Object _) {
              if (mounted) {
                setState(
                  () => _aviso = 'Sin señal GPS: usamos tu dirección guardada.',
                );
              }
            },
          );
    } catch (_) {
      if (mounted) {
        setState(
          () => _aviso = _casa == null
              ? 'Activa la ubicación o guarda tu dirección para ver distancias.'
              : 'Sin permiso de ubicación: usamos tu dirección guardada.',
        );
      }
    }
  }

  void _posicion(Position p) {
    if (!mounted) return;
    setState(() {
      _yo = LatLng(p.latitude, p.longitude);
      _precision = p.accuracy;
      _aviso = null;
    });
    _encuadrarInicial();
  }

  List<FichaTecnico> get _visibles => [
    for (final f in _todos)
      if (Geo.punto(f.tecnico.latitud, f.tecnico.longitud) != null &&
          (_filtro == null || f.tecnico.servicioIds.contains(_filtro)))
        f,
  ]..sort((a, b) => (_metros(a) ?? 0).compareTo(_metros(b) ?? 0));

  LatLng _punto(FichaTecnico f) =>
      LatLng(f.tecnico.latitud!, f.tecnico.longitud!);

  double? _metros(FichaTecnico f) {
    final ref = _referencia;
    return ref == null ? null : Geo.metros(ref, _punto(f));
  }

  /// Encuadra una sola vez: tu posición y los 5 especialistas más cercanos.
  void _encuadrarInicial() {
    if (_encuadrado || !_listo || _cargando) return;
    final cercanos = _visibles.take(5).map(_punto);
    final puntos = [?_referencia, ...cercanos];
    if (puntos.isEmpty) return;
    _encuadrado = true;
    if (puntos.length == 1) {
      _mapa.move(puntos.single, 14);
    } else {
      _mapa.fitCamera(
        CameraFit.coordinates(
          coordinates: puntos,
          padding: const EdgeInsets.fromLTRB(48, 120, 48, 220),
          maxZoom: 15,
        ),
      );
    }
  }

  void _centrarEnMi() {
    final ref = _referencia;
    if (ref == null) {
      avisar(context, 'Aún no tenemos tu ubicación.');
      return;
    }
    _mapa.move(ref, 15);
  }

  Future<void> _verPerfil(FichaTecnico f) async {
    final servicio = serviciosDisponibles
        .where((s) => s.id == (_filtro ?? f.tecnico.servicioIds.firstOrNull))
        .firstOrNull;
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => TecnicoDetailPage(
          state: widget.state,
          tecnico: f.tecnico,
          servicio: servicio,
        ),
      ),
    );
    if (created == true && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final visibles = _visibles;
    final categorias = serviciosDisponibles
        .where((s) => _todos.any((f) => f.tecnico.servicioIds.contains(s.id)))
        .toList();
    final elegido = visibles.contains(_elegido) ? _elegido : null;
    return Scaffold(
      appBar: AppBar(title: const Text('Especialistas cerca de ti')),
      body: Stack(
        children: [
          MapaBase(
            controller: _mapa,
            centro: _referencia ?? Geo.lima,
            zoom: 12,
            onMapReady: () {
              _listo = true;
              _encuadrarInicial();
            },
            onTap: (_) => setState(() => _elegido = null),
            capas: [
              if (_yo != null && _precision != null)
                capaPrecision(_yo!, _precision!),
              if (_casa != null && _yo == null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _casa!,
                      width: 36,
                      height: 36,
                      child: Icon(
                        Icons.home_rounded,
                        color: context.colors.accent,
                        size: 30,
                      ),
                    ),
                  ],
                ),
              MarkerLayer(
                markers: [
                  for (final f in visibles)
                    Marker(
                      key: ValueKey('pin-${f.tecnico.id}'),
                      point: _punto(f),
                      width: 50,
                      height: 50,
                      child: GestureDetector(
                        onTap: () => setState(() => _elegido = f),
                        child: MarcadorTecnico(
                          nombre: f.tecnico.nombre,
                          foto: f.foto,
                          seleccionado: f == elegido,
                        ),
                      ),
                    ),
                  if (_yo != null) marcadorEnVivo(_yo!),
                ],
              ),
            ],
          ),
          Positioned(top: 8, left: 0, right: 0, child: _filtros(categorias)),
          Positioned(
            right: 16,
            top: 64,
            child: BotonMapa(
              icon: Icons.my_location_rounded,
              tooltip: 'Centrar en mi ubicación',
              onPressed: _centrarEnMi,
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 16 + MediaQuery.paddingOf(context).bottom,
            child: AnimatedSwitcher(
              duration: Motion.state,
              child: elegido != null ? _tarjeta(elegido) : _resumen(visibles),
            ),
          ),
          if (_cargando) const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }

  Widget _filtros(List<Servicio> categorias) => SizedBox(
    height: 44,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        for (final s in <Servicio?>[null, ...categorias])
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(s?.nombre ?? 'Todos'),
              selected: _filtro == s?.id,
              onSelected: (_) => setState(() {
                _filtro = s?.id;
                _elegido = null;
              }),
            ),
          ),
      ],
    ),
  );

  Widget _resumen(List<FichaTecnico> visibles) {
    final c = context.colors;
    final cercano = visibles.firstOrNull;
    final metros = cercano == null ? null : _metros(cercano);
    return Material(
      key: const ValueKey('resumen-mapa'),
      color: c.surface,
      elevation: 6,
      borderRadius: BorderRadius.circular(Radii.card),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (_yo != null) ...[
                  const Icon(Icons.circle, size: 10, color: Color(0xFF2F80ED)),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    visibles.isEmpty
                        ? 'No hay especialistas con zona en el mapa'
                        : '${visibles.length} ${visibles.length == 1 ? 'especialista' : 'especialistas'} en el mapa',
                    style: context.text.titleSmall,
                  ),
                ),
              ],
            ),
            if (cercano != null && metros != null) ...[
              const SizedBox(height: 4),
              Text(
                'El más cercano: ${cercano.tecnico.nombre}, a ${Geo.distancia(metros)}.',
                style: context.text.bodySmall,
              ),
            ],
            const SizedBox(height: 4),
            Text(
              _aviso ?? 'Toca un especialista para ver su perfil. Su ubicación es aproximada (zona de atención).',
              style: context.text.bodySmall!.copyWith(
                color: _aviso == null ? c.muted : c.warning,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tarjeta(FichaTecnico f) {
    final c = context.colors;
    final metros = _metros(f);
    final t = f.tecnico;
    return Material(
      key: ValueKey('tarjeta-${t.id}'),
      color: c.surface,
      elevation: 6,
      borderRadius: BorderRadius.circular(Radii.card),
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.card),
        onTap: () => _verPerfil(f),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  TecnicoAvatar(nombre: t.nombre, foto: f.foto, radius: 26),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t.nombre, style: context.text.titleMedium),
                        Text(
                          t.especialidad,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.bodySmall,
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 10,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (t.opiniones > 0)
                              RatingStars(
                                promedio: t.calificacion,
                                total: t.opiniones,
                              ),
                            if (t.tarifa != null)
                              Text(
                                'desde ${Formato.monto(t.tarifa!)}',
                                style: context.text.labelMedium,
                              ),
                            if (metros != null)
                              Text(
                                'a ${Geo.distancia(metros)} · ~${Geo.tiempo(Geo.estimado(metros))}',
                                style: context.text.labelMedium!.copyWith(
                                  color: c.accent,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (f.zona.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(f.zona, style: context.text.bodySmall),
              ],
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => _verPerfil(f),
                child: const Text('Ver perfil y contratar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
