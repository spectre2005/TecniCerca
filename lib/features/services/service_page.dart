import 'package:flutter/material.dart';

import 'package:latlong2/latlong.dart';

import '../../core/format.dart';
import '../../core/geo.dart';
import '../../core/ui/ui.dart';
import '../../models/servicio.dart';
import '../../models/tecnico.dart';
import '../../state/app_state.dart';
import '../map/mapa_especialistas_page.dart';
import 'tecnico_detail_page.dart';
import '../../widgets/tecnico_avatar.dart';
import '../../widgets/favorite_button.dart';

class ServicePage extends StatefulWidget {
  const ServicePage({super.key, required this.state, required this.servicio});
  final AppState state;
  final Servicio servicio;
  @override
  State<ServicePage> createState() => _ServicePageState();
}

class _ServicePageState extends State<ServicePage> {
  late Future<List<Tecnico>> _especialistas = _cargar();
  @override
  void initState() {
    super.initState();
    widget.state.tecnicos?.addListener(_reload);
  }

  void _reload() {
    if (mounted) {
      setState(() {
        _especialistas = _cargar();
      });
    }
  }

  @override
  void dispose() {
    widget.state.tecnicos?.removeListener(_reload);
    super.dispose();
  }

  Future<List<Tecnico>> _cargar() async =>
      await widget.state.marketplace?.especialistas(widget.servicio.id) ?? [];
  Future<void> _request(Tecnico tecnico) async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => TecnicoDetailPage(
          state: widget.state,
          servicio: widget.servicio,
          tecnico: tecnico,
        ),
      ),
    );
    if (created == true && mounted) Navigator.of(context).pop(true);
  }

  /// Dirección guardada del cliente: referencia para distancias.
  LatLng? get _casa =>
      Geo.punto(widget.state.usuario?.latitud, widget.state.usuario?.longitud);
  bool _cercanos = false;

  double? _metros(Tecnico t) {
    final casa = _casa;
    final punto = Geo.punto(t.latitud, t.longitud);
    return casa == null || punto == null ? null : Geo.metros(casa, punto);
  }

  Future<void> _mapa() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MapaEspecialistasPage(
          state: widget.state,
          servicio: widget.servicio,
        ),
      ),
    );
    if (created == true && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.servicio.nombre),
      actions: [
        IconButton(
          tooltip: 'Ver en el mapa',
          onPressed: _mapa,
          icon: const Icon(Icons.map_outlined),
        ),
      ],
    ),
    body: FutureBuilder<List<Tecnico>>(
      future: _especialistas,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: FilledButton(
              onPressed: () => setState(() {
                _especialistas = _cargar();
              }),
              child: const Text('Reintentar carga'),
            ),
          );
        }
        final tecnicos = [...?snapshot.data];
        if (_cercanos) {
          // Sin zona conocida, al final.
          tecnicos.sort(
            (a, b) => (_metros(a) ?? double.infinity).compareTo(
              _metros(b) ?? double.infinity,
            ),
          );
        }
        final c = context.colors;
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
              children: [
                Row(
                  children: [
                    IconSquircle(
                      icon: widget.servicio.icono,
                      color: widget.servicio.color,
                      size: 52,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        'Elige a tu especialista',
                        style: context.text.headlineMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  widget.servicio.descripcion,
                  style: context.text.bodyMedium!.copyWith(color: c.muted),
                ),
                const SizedBox(height: 8),
                Text(
                  tecnicos.isEmpty
                      ? ''
                      : '${tecnicos.length} ${tecnicos.length == 1 ? 'especialista disponible' : 'especialistas disponibles'}',
                  style: context.text.labelMedium!.copyWith(color: c.muted),
                ),
                if (tecnicos.length > 1) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Mejor valorados'),
                        selected: !_cercanos,
                        onSelected: (_) => setState(() => _cercanos = false),
                      ),
                      ChoiceChip(
                        key: const ValueKey('orden-cercanos'),
                        label: const Text('Más cercanos'),
                        selected: _cercanos,
                        onSelected: (_) {
                          if (_casa == null) {
                            avisar(
                              context,
                              'Marca tu ubicación en Perfil › Mi dirección para ordenar por distancia.',
                            );
                            return;
                          }
                          setState(() => _cercanos = true);
                        },
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                if (tecnicos.isEmpty)
                  const EmptyState(
                    icon: Icons.person_search_outlined,
                    title: 'Aún no hay especialistas',
                    message: 'Todavía no hay técnicos registrados en esta categoría. Al crear una cuenta de técnico y elegir esta especialidad, aparecerá aquí.',
                  ),
                for (final (i, t) in tecnicos.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: FadeSlideIn(
                      delay: Motion.stagger * i.clamp(0, 8),
                      child: _TarjetaTecnico(
                        tecnico: t,
                        metros: _metros(t),
                        state: widget.state,
                        onTap: () => _request(t),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _TarjetaTecnico extends StatelessWidget {
  const _TarjetaTecnico({
    required this.tecnico,
    required this.state,
    required this.onTap,
    this.metros,
  });
  final Tecnico tecnico;

  /// Distancia aproximada desde la dirección del cliente.
  final double? metros;
  final AppState state;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final t = tecnico;
    final c = context.colors;
    return SurfaceCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 16, 8, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              TecnicoAvatar(nombre: t.nombre, foto: t.foto, radius: 28),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.nombre, style: context.text.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      t.especialidad,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodySmall,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (t.opiniones > 0)
                          RatingStars(
                            promedio: t.calificacion,
                            total: t.opiniones,
                          )
                        else
                          Text(
                            'Sin valoraciones aún',
                            style: context.text.labelSmall!.copyWith(
                              color: c.muted,
                            ),
                          ),
                        if (t.tarifa != null)
                          Text(
                            'Visita desde ${Formato.monto(t.tarifa!)}',
                            key: ValueKey('tarifa-${t.id}'),
                            style: context.text.labelSmall!.copyWith(
                              color: c.ink,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        if (metros != null)
                          Text(
                            'a ${Geo.distancia(metros!)}',
                            style: context.text.labelSmall!.copyWith(
                              color: c.accent,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        if (t.zona.isNotEmpty)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                size: 14,
                                color: c.muted,
                              ),
                              const SizedBox(width: 2),
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 160,
                                ),
                                child: Text(
                                  t.zona,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.text.labelSmall!.copyWith(
                                    color: c.muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              FavoriteButton(state: state, tecnicoId: t.id),
            ],
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                key: ValueKey('choose-${t.id}'),
                onPressed: onTap,
                child: const Text('Ver perfil'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
