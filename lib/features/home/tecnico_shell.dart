import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/format.dart';
import '../../core/ui/ui.dart';
import '../../models/ficha_tecnico.dart';
import '../../models/solicitud.dart';
import '../../state/app_state.dart';
import '../../widgets/app_menu.dart';
import '../notifications/notifications_page.dart';
import '../profile/profile_page.dart';
import '../profile/public_profile_editor.dart';
import '../profile/specialties_page.dart';
import '../requests/requests_page.dart';

class TecnicoShell extends StatefulWidget {
  const TecnicoShell({super.key, required this.state});
  final AppState state;
  @override
  State<TecnicoShell> createState() => _TecnicoShellState();
}

class _TecnicoShellState extends State<TecnicoShell> {
  int _index = 0;
  void _avisos() => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => NotificationsPage(
        state: widget.state,
        onOpenRequest: (id) => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => RequestsPage(
              state: widget.state,
              solicitudId: id,
              onExplore: () => Navigator.pop(context),
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.state,
    builder: (context, _) {
      final state = widget.state;
      return Scaffold(
        body: [
          _Panel(
            state: state,
            onAvisos: _avisos,
            onSolicitudes: () => setState(() => _index = 1),
          ),
          RequestsPage(
            state: state,
            onExplore: () => setState(() => _index = 0),
          ),
          ProfilePage(
            state: state,
            onRequests: () => setState(() => _index = 1),
            onLearning: () {},
          ),
        ][_index],
        bottomNavigationBar: BottomBarFrame(
          child: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: 'Inicio',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: state.solicitudes.any(
                    (s) => s.estado == 'Pendiente',
                  ),
                  smallSize: 8,
                  child: const Icon(Icons.inbox_outlined),
                ),
                selectedIcon: const Icon(Icons.inbox_rounded),
                label: 'Solicitudes',
              ),
              const NavigationDestination(
                icon: Icon(Icons.person_outline_rounded),
                selectedIcon: Icon(Icons.person_rounded),
                label: 'Perfil',
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _Panel extends StatefulWidget {
  const _Panel({
    required this.state,
    required this.onAvisos,
    required this.onSolicitudes,
  });
  final AppState state;
  final VoidCallback onAvisos, onSolicitudes;
  @override
  State<_Panel> createState() => _PanelState();
}

class _PanelState extends State<_Panel> {
  Future<FichaTecnico>? _ficha;
  Future<ResumenValoraciones>? _resumen;
  bool? _disponible;
  bool _cambiando = false;

  @override
  void initState() {
    super.initState();
    _cargar();
    widget.state.tecnicos?.addListener(_recargar);
  }

  @override
  void dispose() {
    widget.state.tecnicos?.removeListener(_recargar);
    super.dispose();
  }

  void _recargar() {
    if (mounted) setState(_cargar);
  }

  void _cargar() {
    final repo = widget.state.tecnicos;
    final user = widget.state.usuario;
    if (repo == null || user == null) return;
    _ficha = repo.ficha(user.id);
    _resumen = repo.resumenValoraciones(user.id);
  }

  Future<void> _cambiarDisponibilidad(bool valor) async {
    final repo = widget.state.tecnicos;
    final user = widget.state.usuario;
    if (repo == null || user == null || _cambiando) return;
    setState(() {
      _cambiando = true;
      _disponible = valor;
    });
    try {
      await repo.cambiarDisponibilidad(user, valor);
      HapticFeedback.lightImpact();
      if (mounted) {
        avisar(
          context,
          valor ? 'Vuelves a recibir solicitudes nuevas.' : 'Pausaste las solicitudes nuevas. Tus trabajos actuales siguen activos.',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _disponible = !valor);
        avisar(context, 'No se pudo cambiar tu disponibilidad.');
      }
    } finally {
      if (mounted) setState(() => _cambiando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final c = context.colors;
    final pendientes = state.solicitudes
        .where((s) => s.estado == 'Pendiente')
        .toList();
    final aceptadas = state.solicitudes
        .where((s) => s.estado == 'Aceptada')
        .toList();
    final finalizadas = state.solicitudes
        .where((s) => s.estado == 'Finalizada')
        .length;
    final destacada = pendientes.isNotEmpty
        ? pendientes.first
        : aceptadas.isNotEmpty
        ? aceptadas.first
        : null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mi espacio de trabajo'),
        actions: [
          IconButton(
            tooltip: 'Notificaciones',
            onPressed: widget.onAvisos,
            icon: Badge(
              isLabelVisible: state.noLeidas > 0,
              label: Text('${state.noLeidas}'),
              child: const Icon(Icons.notifications_none_rounded),
            ),
          ),
          AppMenu(state: state),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await state.refrescar();
          _recargar();
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            Text(
              Formato.saludo(),
              style: context.text.titleSmall!.copyWith(
                color: c.muted,
                fontWeight: FontWeight.w500,
              ),
            ),
            Text(
              'Hola, ${state.usuario!.nombre}',
              style: context.text.displaySmall,
            ),
            const SizedBox(height: 6),
            Text(
              pendientes.isEmpty
                  ? 'Tu próximo trabajo comienza aquí. Revisa tus solicitudes y organiza tu día.'
                  : Formato.plural(
                      pendientes.length,
                      'cliente espera tu respuesta.',
                      'clientes esperan tu respuesta.',
                    ),
              style: context.text.bodyMedium!.copyWith(color: c.muted),
            ),
            if (_ficha != null) ...[
              const SizedBox(height: 20),
              _disponibilidad(),
            ],
            if (destacada != null) ...[
              const SizedBox(height: 20),
              FadeSlideIn(child: _ticket(destacada)),
            ],
            const SizedBox(height: 20),
            Row(
              children: [
                for (final stat in [
                  (pendientes.length, 'Por responder', Icons.schedule_rounded),
                  (aceptadas.length, 'En curso', Icons.build_outlined),
                  (finalizadas, 'Finalizados', Icons.task_alt_rounded),
                ]) ...[
                  if (stat.$2 != 'Por responder') const SizedBox(width: 10),
                  Expanded(
                    child: _Estadistica(
                      valor: stat.$1,
                      etiqueta: stat.$2,
                      icono: stat.$3,
                    ),
                  ),
                ],
              ],
            ),
            if (_resumen != null) ...[
              const SizedBox(height: 12),
              FutureBuilder<ResumenValoraciones>(
                future: _resumen,
                builder: (context, snap) {
                  final r = snap.data ?? ResumenValoraciones.vacio;
                  return SurfaceCard(
                    child: Row(
                      children: [
                        IconSquircle(
                          icon: Icons.star_rounded,
                          color: c.brass,
                          size: 40,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Tu valoración',
                                style: context.text.titleSmall,
                              ),
                              Text(
                                r.total == 0
                                    ? 'Aparecerá cuando tus clientes valoren trabajos finalizados.'
                                    : 'Basada en ${Formato.plural(r.total, 'opinión verificada', 'opiniones verificadas')}.',
                                style: context.text.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        if (r.total > 0)
                          RatingStars(promedio: r.promedio, size: 18),
                      ],
                    ),
                  );
                },
              ),
            ],
            const SizedBox(height: 24),
            GroupedSection(
              title: 'Atajos',
              children: [
                GroupedTile(
                  icon: Icons.inbox_outlined,
                  title: 'Solicitudes de clientes',
                  subtitle: pendientes.isEmpty
                      ? 'No tienes solicitudes nuevas'
                      : '${pendientes.length} solicitudes esperan tu respuesta',
                  onTap: widget.onSolicitudes,
                ),
                GroupedTile(
                  icon: Icons.badge_outlined,
                  title: 'Mi perfil público',
                  subtitle: 'Foto, contacto, horario y fotos de trabajos',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => PublicProfileEditor(state: state),
                    ),
                  ),
                ),
                GroupedTile(
                  icon: Icons.tune_rounded,
                  title: 'Mis especialidades',
                  subtitle: 'Actualiza los servicios que ofreces',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => SpecialtiesPage(state: state),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _disponibilidad() => FutureBuilder<FichaTecnico>(
    future: _ficha,
    builder: (context, snap) {
      final c = context.colors;
      final disponible = _disponible ?? snap.data?.disponible ?? true;
      return SurfaceCard(
        padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
        child: Row(
          children: [
            AnimatedContainer(
              duration: Motion.state,
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: disponible ? c.accent : c.muted,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    disponible
                        ? 'Recibiendo solicitudes'
                        : 'Solicitudes en pausa',
                    style: context.text.titleSmall,
                  ),
                  Text(
                    disponible
                        ? 'Apareces en las búsquedas de clientes.'
                        : 'No apareces en las categorías hasta que vuelvas.',
                    style: context.text.bodySmall,
                  ),
                ],
              ),
            ),
            Switch(
              key: const ValueKey('availability-switch'),
              value: disponible,
              onChanged: snap.hasData && !_cambiando
                  ? _cambiarDisponibilidad
                  : null,
            ),
          ],
        ),
      );
    },
  );

  Widget _ticket(Solicitud s) => ServiceTicket(
    etiqueta: s.estado == 'Pendiente' ? 'Nueva solicitud' : 'Próximo trabajo',
    titulo: s.servicio.nombre,
    detalle: [
      s.clienteNombre.isEmpty ? 'Cliente' : s.clienteNombre,
      if (s.visitaPreferida.isNotEmpty) s.visitaPreferida,
    ].join(', '),
    estado: s.estado,
    onTap: widget.onSolicitudes,
  );
}

class _Estadistica extends StatelessWidget {
  const _Estadistica({
    required this.valor,
    required this.etiqueta,
    required this.icono,
  });
  final int valor;
  final String etiqueta;
  final IconData icono;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, size: 20, color: c.accent),
          const SizedBox(height: 10),
          AnimatedSwitcher(
            duration: Motion.state,
            child: Text(
              '$valor',
              key: ValueKey(valor),
              style: context.text.headlineLarge!.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          Text(
            etiqueta,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.bodySmall,
          ),
        ],
      ),
    );
  }
}
