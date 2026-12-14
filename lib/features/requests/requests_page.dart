import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/format.dart';
import '../../core/geo.dart';
import '../../core/services/tecnico_contact.dart';
import '../../core/ui/ui.dart';
import '../../data/tecnicos_repository.dart';
import '../../models/ficha_tecnico.dart';
import '../../models/solicitud.dart';
import '../../models/usuario.dart';
import '../../state/app_state.dart';
import '../../widgets/app_menu.dart';
import '../map/seguimiento_page.dart';
import '../../widgets/service_location_card.dart';
import '../../widgets/tecnico_avatar.dart';

class RequestsPage extends StatefulWidget {
  const RequestsPage({
    super.key,
    required this.state,
    required this.onExplore,
    this.solicitudId,
  });

  final AppState state;
  final VoidCallback onExplore;
  final String? solicitudId;

  @override
  State<RequestsPage> createState() => _RequestsPageState();
}

class _RequestsPageState extends State<RequestsPage> {
  @override
  void initState() {
    super.initState();
    _openRequestedDetail();
  }

  @override
  void didUpdateWidget(covariant RequestsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.solicitudId != widget.solicitudId) _openRequestedDetail();
  }

  bool get _esTecnico => widget.state.usuario?.rol == Rol.tecnico;

  Solicitud? _findRequest(String? id) {
    if (id == null) return null;
    for (final request in widget.state.solicitudes) {
      if (request.id == id) return request;
    }
    return null;
  }

  void _openRequestedDetail() {
    if (widget.solicitudId == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final request = _findRequest(widget.solicitudId);
      if (request == null) {
        avisar(context, 'Esta solicitud ya no está disponible.');
        return;
      }
      _showDetail(request);
    });
  }

  void _showDetail(Solicitud request) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _RequestDetail(state: widget.state, request: request),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selected = _findRequest(widget.solicitudId);
    return DefaultTabController(
      length: 2,
      initialIndex: selected != null && !_isActive(selected) ? 1 : 0,
      child: AnimatedBuilder(
        animation: widget.state,
        builder: (context, _) {
          final c = context.colors;
          final largeText = MediaQuery.textScalerOf(context).scale(14) > 18;
          final active = widget.state.solicitudes.where(_isActive).toList();
          final history = widget.state.solicitudes
              .where((request) => !_isActive(request))
              .toList();
          return Scaffold(
            appBar: AppBar(
              actions: [AppMenu(state: widget.state)],
              title: Text(
                _esTecnico ? 'Solicitudes de clientes' : 'Mis solicitudes',
              ),
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(56),
                child: Container(
                  height: 42,
                  margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: c.surfaceHigh,
                    borderRadius: BorderRadius.circular(Radii.control),
                  ),
                  child: TabBar(
                    isScrollable: largeText,
                    tabAlignment: largeText
                        ? TabAlignment.start
                        : TabAlignment.fill,
                    tabs: [
                      Tab(text: 'Activas (${active.length})'),
                      Tab(text: 'Historial (${history.length})'),
                    ],
                  ),
                ),
              ),
            ),
            body: TabBarView(
              children: [
                _requestList(active, isHistory: false),
                _requestList(history, isHistory: true),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _refrescar() async {
    try {
      await widget.state.refrescar();
    } catch (_) {
      if (mounted) {
        avisar(context, 'No se pudo actualizar. Inténtalo otra vez.');
      }
    }
  }

  Widget _requestList(List<Solicitud> requests, {required bool isHistory}) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: RefreshIndicator(
          onRefresh: _refrescar,
          child: requests.isEmpty
              ? ListView(
                  padding: const EdgeInsets.only(top: 24),
                  children: [
                    EmptyState(
                      icon: isHistory
                          ? Icons.history_rounded
                          : Icons.home_repair_service_outlined,
                      title: isHistory
                          ? 'Tu historial, aquí'
                          : 'Tu próxima solución empieza aquí',
                      message: isHistory
                          ? 'Las solicitudes finalizadas, rechazadas o canceladas aparecerán aquí.'
                          : _esTecnico
                          ? 'Las solicitudes de tus clientes aparecerán aquí.'
                          : 'Elige un servicio y encuentra al especialista adecuado.',
                      action: !isHistory && !_esTecnico
                          ? FilledButton.icon(
                              onPressed: widget.onExplore,
                              icon: const Icon(Icons.search_rounded),
                              label: const Text('Explorar servicios'),
                            )
                          : null,
                    ),
                  ],
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  itemCount: requests.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final request = requests[index];
                    return FadeSlideIn(
                      delay: Motion.stagger * index.clamp(0, 8),
                      child: _RequestCard(
                        request: request,
                        esTecnico: _esTecnico,
                        onTap: () => _showDetail(request),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }
}

bool _isActive(Solicitud request) =>
    request.estado != 'Cancelada' &&
    request.estado != 'Finalizada' &&
    request.estado != 'Completada' &&
    request.estado != 'Rechazada';

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.request,
    required this.esTecnico,
    required this.onTap,
  });

  final Solicitud request;
  final bool esTecnico;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SurfaceCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconSquircle(
                icon: request.servicio.icono,
                color: request.servicio.color,
                size: 42,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      request.servicio.nombre,
                      style: context.text.titleMedium,
                    ),
                    Text(
                      Formato.relativa(request.fecha),
                      style: context.text.bodySmall,
                    ),
                  ],
                ),
              ),
              StatusBadge(request.estado, compact: true),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            request.problema,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.text.bodyMedium!.copyWith(
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 12),
          Divider(color: c.line, height: 1),
          const SizedBox(height: 12),
          InfoRow(
            icon: Icons.person_outline_rounded,
            text: esTecnico
                ? (request.clienteNombre.isEmpty
                      ? 'Cliente'
                      : request.clienteNombre)
                : request.tecnico.nombre,
          ),
          const SizedBox(height: 6),
          InfoRow(icon: Icons.location_on_outlined, text: request.direccion),
          if (request.visitaPreferida.isNotEmpty) ...[
            const SizedBox(height: 6),
            InfoRow(
              icon: Icons.event_outlined,
              text: 'Visita preferida: ${request.visitaPreferida}',
            ),
          ],
          if (request.latitud != null &&
              request.longitud != null &&
              (!esTecnico || request.activa)) ...[
            const SizedBox(height: 6),
            const InfoRow(
              icon: Icons.gps_fixed_rounded,
              text: 'Ubicación GPS adjunta. Ver en el detalle',
            ),
          ],
          if (request.precioPendiente) ...[
            const SizedBox(height: 6),
            InfoRow(
              icon: Icons.payments_outlined,
              text: esTecnico
                  ? 'Propusiste ${Formato.monto(request.presupuesto!)}: esperando al cliente'
                  : 'El técnico propone ${Formato.monto(request.presupuesto!)}: toca para responder',
            ),
          ],
          if (request.estado == 'Finalizada' &&
              !esTecnico &&
              request.valoracion == null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.star_outline_rounded, size: 18, color: c.brass),
                const SizedBox(width: 6),
                Text(
                  'Valora este trabajo',
                  style: context.text.labelMedium!.copyWith(
                    color: c.brass,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _RequestDetail extends StatefulWidget {
  const _RequestDetail({required this.state, required this.request});

  final AppState state;
  final Solicitud request;

  @override
  State<_RequestDetail> createState() => _RequestDetailState();
}

class _RequestDetailState extends State<_RequestDetail> {
  bool _saving = false;
  int _estrellas = 0;
  final _opinion = TextEditingController();
  Future<FichaTecnico?>? _contacto;

  bool get _esTecnico => widget.state.usuario?.rol == Rol.tecnico;

  @override
  void initState() {
    super.initState();
    final repo = widget.state.tecnicos;
    if (!_esTecnico && repo != null) {
      _contacto = () async {
        try {
          return await repo.ficha(
            TecnicosRepository.idDe(widget.request.tecnico.id),
          );
        } catch (_) {
          return null;
        }
      }();
    }
  }

  @override
  void dispose() {
    _opinion.dispose();
    super.dispose();
  }

  Future<void> _cambiar(
    Solicitud request,
    String estado, {
    double? presupuesto,
    String nota = '',
  }) async {
    setState(() => _saving = true);
    try {
      await widget.state.cambiarEstado(
        request.id,
        estado,
        presupuesto: presupuesto,
        nota: nota,
      );
      HapticFeedback.mediumImpact();
      if (mounted) {
        avisar(context, switch (estado) {
          'Aceptada' => 'Aceptaste el trabajo. El cliente ya fue avisado.',
          'Rechazada' => 'Rechazaste la solicitud.',
          'Finalizada' => 'Trabajo finalizado. ¡Buen trabajo!',
          _ => 'Solicitud actualizada.',
        });
      }
    } catch (_) {
      if (mounted) {
        avisar(
          context,
          'No se pudo actualizar el trabajo. Revisa su estado e inténtalo nuevamente.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _aceptar(Solicitud request) async {
    final datos = await showModalBottomSheet<({double? monto, String nota})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _AceptarSheet(oferta: request.ofertaCliente),
    );
    if (datos == null || !mounted) return;
    await _cambiar(
      request,
      'Aceptada',
      presupuesto: datos.monto,
      nota: datos.nota,
    );
  }

  Future<void> _confirmar(
    Solicitud request,
    String estado,
    String titulo,
    String mensaje,
    String accion,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(titulo),
        content: Text(mensaje),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(accion),
          ),
        ],
      ),
    );
    if (ok == true && mounted) await _cambiar(request, estado);
  }

  Future<void> _valorar(Solicitud request) async {
    if (_estrellas == 0) {
      avisar(context, 'Elige de 1 a 5 estrellas.');
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.state.valorar(
        request.id,
        _estrellas,
        comentario: _opinion.text,
      );
      HapticFeedback.mediumImpact();
      if (mounted) avisar(context, 'Gracias. Tu valoración ya es visible.');
    } catch (_) {
      if (mounted) avisar(context, 'No se pudo guardar tu valoración.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _cancel(Solicitud request) async {
    final motivo = await showDialog<String>(
      context: context,
      builder: (_) => _CancelDialog(aceptada: request.estado == 'Aceptada'),
    );
    if (motivo == null ||
        !mounted ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.state.cancelarSolicitud(request.id, motivo: motivo);
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        avisar(context, 'No se pudo cancelar la solicitud.');
      }
      return;
    }
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    setState(() => _saving = false);
    avisar(
      context,
      widget.state.errorPersistencia ??
          'Solicitud cancelada. Puedes verla en tu historial.',
    );
  }

  Future<void> _abrir(Uri uri) async {
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw StateError('No disponible');
      }
    } catch (_) {
      if (mounted) {
        avisar(
          context,
          'No se pudo abrir la aplicación. Revisa que tengas una app compatible instalada.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.state,
      builder: (context, _) {
        var request = widget.request;
        for (final current in widget.state.solicitudes) {
          if (current.id == request.id) {
            request = current;
            break;
          }
        }
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            28 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          request.servicio.nombre,
                          style: context.text.headlineMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Enviada el ${Formato.fechaHora(request.fecha)}',
                          style: context.text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  StatusBadge(request.estado),
                ],
              ),
              const SizedBox(height: 20),
              SurfaceCard(
                padding: const EdgeInsets.all(18),
                child: EstadoTimeline(
                  estado: request.estado,
                  creada: request.fecha,
                  descripciones: {
                    'Aceptada': request.fechasEstado['Aceptada'] == null
                        ? 'El técnico confirmó el trabajo.'
                        : 'Confirmada el ${Formato.corta(request.fechasEstado['Aceptada']!)}',
                    'Finalizada': request.fechasEstado['Finalizada'] == null
                        ? 'Trabajo terminado.'
                        : 'Terminado el ${Formato.corta(request.fechasEstado['Finalizada']!)}',
                  },
                ),
              ),
              const SizedBox(height: 16),
              _Etiqueta(_esTecnico ? 'Cliente' : 'Tu especialista'),
              if (_esTecnico)
                SurfaceCard(
                  child: Row(
                    children: [
                      TecnicoAvatar(
                        nombre: request.clienteNombre.isEmpty
                            ? 'Cliente'
                            : request.clienteNombre,
                        radius: 24,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          request.clienteNombre,
                          style: context.text.titleMedium,
                        ),
                      ),
                    ],
                  ),
                )
              else
                _especialista(request),
              if (request.presupuesto != null ||
                  request.ofertaCliente != null ||
                  request.notaTecnico.isNotEmpty) ...[
                const SizedBox(height: 16),
                _Etiqueta('Precio y mensaje'),
                _precio(request),
              ],
              const SizedBox(height: 16),
              _Etiqueta(_esTecnico ? 'Lo que necesita' : 'Lo que necesitas'),
              Text(request.problema, style: context.text.bodyLarge),
              if (request.visitaPreferida.isNotEmpty) ...[
                const SizedBox(height: 10),
                InfoRow(
                  icon: Icons.event_outlined,
                  text: 'Visita preferida: ${request.visitaPreferida}',
                ),
              ],
              const SizedBox(height: 16),
              ServiceLocationCard(
                request: request,
                esTecnico: _esTecnico,
                origen: _esTecnico
                    ? Geo.punto(
                        widget.state.usuario?.latitud,
                        widget.state.usuario?.longitud,
                      )
                    : null,
                onSeguimiento:
                    widget.state.marketplace == null || request.precioPendiente
                    ? null
                    : () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => SeguimientoPage(
                            state: widget.state,
                            request: request,
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 12),
              InfoRow(
                icon: Icons.event_outlined,
                text: 'Creada el ${Formato.fechaHora(request.fecha)}',
              ),
              if (request.motivoCancelacion.isNotEmpty) ...[
                const SizedBox(height: 16),
                _Etiqueta('Motivo de cancelación'),
                Text(request.motivoCancelacion, style: context.text.bodyLarge),
              ],
              if (request.estado == 'Finalizada' && !_esTecnico) ...[
                const SizedBox(height: 20),
                _valoracion(request),
              ],
              const SizedBox(height: 24),
              _acciones(request),
            ],
          ),
        );
      },
    );
  }

  Widget _especialista(Solicitud request) => FutureBuilder<FichaTecnico?>(
    future: _contacto,
    builder: (context, snap) {
      final f = snap.data;
      final puedeContactar =
          f != null && request.activa && request.estado == 'Aceptada';
      return SurfaceCard(
        child: Column(
          children: [
            Row(
              children: [
                TecnicoAvatar(
                  nombre: request.tecnico.nombre,
                  foto: f?.foto ?? request.tecnico.foto,
                  radius: 24,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        request.tecnico.nombre,
                        style: context.text.titleMedium,
                      ),
                      Text(
                        request.tecnico.especialidad,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (puedeContactar && f.telefono.isNotEmpty)
                  IconButton.filledTonal(
                    tooltip: 'Llamar al técnico',
                    onPressed: () => _abrir(TecnicoContact.telefono(f)),
                    icon: const Icon(Icons.phone_outlined),
                  ),
                if (puedeContactar &&
                    (f.whatsapp.isNotEmpty || f.telefono.isNotEmpty))
                  IconButton.filledTonal(
                    tooltip: 'Escribir por WhatsApp',
                    onPressed: () => _abrir(
                      TecnicoContact.whatsapp(f, request.servicio.nombre),
                    ),
                    icon: const Icon(Icons.chat_outlined),
                  ),
              ],
            ),
            if (request.estado == 'Pendiente') ...[
              const SizedBox(height: 10),
              const InfoRow(
                icon: Icons.info_outline_rounded,
                text: 'Verás sus datos de contacto cuando acepte la solicitud.',
              ),
            ],
          ],
        ),
      );
    },
  );

  Widget _valoracion(Solicitud request) {
    final c = context.colors;
    if (request.valoracion != null) {
      return SurfaceCard(
        child: Row(
          children: [
            Expanded(
              child: Text('Tu valoración', style: context.text.titleSmall),
            ),
            for (var i = 1; i <= 5; i++)
              Icon(
                i <= request.valoracion!
                    ? Icons.star_rounded
                    : Icons.star_outline_rounded,
                color: c.brass,
                size: 22,
              ),
          ],
        ),
      );
    }
    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('¿Cómo te fue?', style: context.text.titleMedium),
          Text(
            'Tu opinión verificada ayuda a otros clientes a elegir.',
            style: context.text.bodySmall,
          ),
          const SizedBox(height: 6),
          Center(
            child: RatingInput(
              value: _estrellas,
              onChanged: _saving ? null : (v) => setState(() => _estrellas = v),
            ),
          ),
          AnimatedSize(
            duration: Motion.state,
            curve: Motion.curve,
            child: _estrellas == 0
                ? const SizedBox(width: double.infinity)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 8),
                      TextField(
                        key: const ValueKey('rating-comment'),
                        controller: _opinion,
                        enabled: !_saving,
                        maxLength: 500,
                        minLines: 2,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          labelText: 'Cuéntanos más (opcional)',
                        ),
                      ),
                      FilledButton(
                        onPressed: _saving ? null : () => _valorar(request),
                        child: const Text('Enviar valoración'),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  Widget _filaMonto(String titulo, double valor, Color color, {Key? key}) =>
      Row(
        children: [
          Expanded(
            child: Text(
              titulo,
              style: context.text.bodyMedium!.copyWith(color: color),
            ),
          ),
          Text(
            Formato.monto(valor),
            key: key,
            style: context.text.titleLarge!.copyWith(
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      );

  Widget _precio(Solicitud request) {
    final c = context.colors;
    final tinta = c.accentInk;
    final oferta = request.ofertaCliente;
    final precio = request.presupuesto;
    final cerrado = !request.activa;
    String? estado;
    if (precio != null && request.precioAcordado) {
      estado = 'Precio acordado por ambos.';
    } else if (request.precioPendiente) {
      estado = _esTecnico
          ? 'Esperando que el cliente acepte tu precio. No vayas aún.'
          : 'El técnico propone otro precio. Acéptalo para que coordine la visita, o cancela sin costo.';
    } else if (request.estado == 'Pendiente' && oferta != null) {
      estado = _esTecnico
          ? 'Si aceptas sin cambiar el monto, el precio queda acordado.'
          : 'El técnico puede aceptar tu oferta o proponer otro monto.';
    } else if (precio == null && !cerrado) {
      estado = 'Sin precio definido: lo acuerdan en la visita.';
    }
    return SurfaceCard(
      color: c.accentSoft,
      borderColor: Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (oferta != null)
            _filaMonto(
              _esTecnico ? 'Oferta del cliente' : 'Tu oferta',
              oferta,
              tinta,
              key: const ValueKey('monto-oferta'),
            ),
          if (oferta != null && precio != null) const SizedBox(height: 6),
          if (precio != null)
            _filaMonto(
              _esTecnico ? 'Tu precio' : 'Precio del técnico',
              precio,
              tinta,
              key: const ValueKey('monto-precio'),
            ),
          if (estado != null) ...[
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  request.precioAcordado
                      ? Icons.verified_rounded
                      : Icons.info_outline_rounded,
                  size: 18,
                  color: request.precioPendiente ? c.warning : tinta,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    estado,
                    key: const ValueKey('estado-precio'),
                    style: context.text.bodySmall!.copyWith(color: tinta),
                  ),
                ),
              ],
            ),
          ],
          if (request.precioPendiente && !_esTecnico) ...[
            const SizedBox(height: 12),
            FilledButton(
              key: const ValueKey('aceptar-precio'),
              onPressed: _saving ? null : () => _aceptarPrecio(request),
              child: Text('Aceptar ${Formato.monto(precio!)}'),
            ),
            const SizedBox(height: 4),
            TextButton(
              key: const ValueKey('rechazar-precio'),
              style: TextButton.styleFrom(foregroundColor: c.danger),
              onPressed: _saving ? null : () => _rechazarPrecio(request),
              child: const Text('No acepto ese precio'),
            ),
          ],
          if (request.notaTecnico.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              request.notaTecnico,
              style: context.text.bodyMedium!.copyWith(color: tinta),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _aceptarPrecio(Solicitud request) async {
    setState(() => _saving = true);
    try {
      await widget.state.aceptarPrecio(request.id);
      if (mounted) {
        avisar(
          context,
          'Precio aceptado. El técnico ya puede ir a tu dirección.',
        );
      }
    } catch (_) {
      if (mounted) avisar(context, 'No se pudo aceptar el precio.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _rechazarPrecio(Solicitud request) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Rechazar el precio?'),
        content: Text(
          'Se cancelará la solicitud y avisaremos al técnico. '
          'Luego puedes contratar a otro especialista.\n\n'
          'Si prefieres negociar, escríbele por WhatsApp antes de rechazar.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Rechazar y cancelar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await widget.state.cancelarSolicitud(
        request.id,
        motivo:
            'El cliente no aceptó el precio propuesto de ${Formato.monto(request.presupuesto!)}.',
      );
      if (mounted) {
        avisar(context, 'Solicitud cancelada. El técnico fue avisado.');
      }
    } catch (_) {
      if (mounted) avisar(context, 'No se pudo cancelar la solicitud.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _acciones(Solicitud request) {
    final children = <Widget>[];
    if (_esTecnico && request.estado == 'Pendiente') {
      children.addAll([
        FilledButton(
          onPressed: _saving ? null : () => _aceptar(request),
          child: const Text('Aceptar'),
        ),
        OutlinedButton(
          onPressed: _saving
              ? null
              : () => _confirmar(
                  request,
                  'Rechazada',
                  '¿Rechazar esta solicitud?',
                  'El cliente recibirá un aviso y podrá elegir a otro especialista.',
                  'Rechazar',
                ),
          child: const Text('Rechazar'),
        ),
      ]);
    }
    if (_esTecnico && request.estado == 'Aceptada') {
      children.add(
        FilledButton(
          onPressed: _saving
              ? null
              : () => _confirmar(
                  request,
                  'Finalizada',
                  '¿Marcar como finalizado?',
                  'El cliente podrá valorar tu trabajo.',
                  'Finalizar',
                ),
          child: const Text('Finalizar trabajo'),
        ),
      );
    }
    if (_isActive(request) && !_esTecnico) {
      children.add(
        TextButton(
          style: TextButton.styleFrom(foregroundColor: context.colors.danger),
          onPressed: _saving ? null : () => _cancel(request),
          child: Text(_saving ? 'Cancelando…' : 'Cancelar solicitud'),
        ),
      );
    }
    children.add(
      TextButton(
        style: TextButton.styleFrom(foregroundColor: context.colors.muted),
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: const Text('Cerrar detalle'),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          children[i],
        ],
      ],
    );
  }
}

class _Etiqueta extends StatelessWidget {
  const _Etiqueta(this.texto);
  final String texto;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8, left: 2),
    child: Text(
      texto,
      style: context.text.labelMedium!.copyWith(color: context.colors.muted),
    ),
  );
}

/// Hoja para aceptar: monto estimado y mensaje opcionales.
class _AceptarSheet extends StatefulWidget {
  const _AceptarSheet({this.oferta});

  /// Lo que ofreció el cliente; se usa como precio inicial.
  final double? oferta;
  @override
  State<_AceptarSheet> createState() => _AceptarSheetState();
}

class _AceptarSheetState extends State<_AceptarSheet> {
  late final _monto = TextEditingController(
    text: widget.oferta == null
        ? ''
        : widget.oferta == widget.oferta!.roundToDouble()
        ? widget.oferta!.toStringAsFixed(0)
        : widget.oferta!.toStringAsFixed(2),
  );
  final _nota = TextEditingController();
  final _form = GlobalKey<FormState>();
  @override
  void dispose() {
    _monto.dispose();
    _nota.dispose();
    super.dispose();
  }

  double? get _valor =>
      double.tryParse(_monto.text.trim().replaceAll(',', '.'));

  bool get _contraoferta =>
      _monto.text.trim().isNotEmpty &&
      _valor != null &&
      _valor != widget.oferta;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      0,
      20,
      20 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Aceptar trabajo', style: context.text.headlineSmall),
          const SizedBox(height: 4),
          Text(
            widget.oferta == null
                ? 'Puedes proponer un precio y un mensaje. Si propones un precio, el cliente debe aceptarlo antes de la visita.'
                : 'El cliente ofrece ${Formato.monto(widget.oferta!)}. Déjalo igual para aceptar su oferta, o cámbialo para proponer otro precio (el cliente decidirá si lo acepta).',
            key: const ValueKey('accept-offer-info'),
            style: context.text.bodySmall,
          ),
          const SizedBox(height: 18),
          TextFormField(
            key: const ValueKey('accept-amount'),
            controller: _monto,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            ],
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: widget.oferta == null
                  ? 'Tu precio (opcional)'
                  : 'Tu precio',
              prefixText: 'S/ ',
              helperText: _contraoferta
                  ? 'Contraoferta: el cliente tendrá que aceptarla.'
                  : widget.oferta != null
                  ? 'Aceptas la oferta del cliente: precio acordado.'
                  : 'Incluye mano de obra; aclara materiales en el mensaje.',
            ),
            validator: (v) {
              if ((v ?? '').trim().isEmpty) return null;
              final n = _valor;
              return n == null || n < 0 || n > 1000000
                  ? 'Ingresa un monto válido'
                  : null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const ValueKey('accept-note'),
            controller: _nota,
            maxLength: 300,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Mensaje para el cliente (opcional)',
              hintText: 'Ej. Llego mañana entre 9 y 11 a. m.',
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            key: const ValueKey('confirm-accept'),
            onPressed: () {
              if (!_form.currentState!.validate()) return;
              Navigator.pop(context, (
                monto: _monto.text.trim().isEmpty ? null : _valor,
                nota: _nota.text.trim(),
              ));
            },
            child: Text(
              _contraoferta
                  ? 'Aceptar y proponer ${Formato.monto(_valor!)}'
                  : 'Confirmar y avisar al cliente',
            ),
          ),
        ],
      ),
    ),
  );
}

class _CancelDialog extends StatefulWidget {
  const _CancelDialog({required this.aceptada});
  final bool aceptada;
  @override
  State<_CancelDialog> createState() => _CancelDialogState();
}

class _CancelDialogState extends State<_CancelDialog> {
  final _motivo = TextEditingController();
  final _form = GlobalKey<FormState>();
  @override
  void dispose() {
    _motivo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('¿Cancelar esta solicitud?'),
    content: SingleChildScrollView(
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.aceptada
                  ? 'El técnico ya aceptó el encargo. Indica el motivo; el técnico podrá verlo.'
                  : 'La solicitud se moverá a tu historial.',
            ),
            if (widget.aceptada) ...[
              const SizedBox(height: 16),
              TextFormField(
                key: const ValueKey('cancel-reason'),
                controller: _motivo,
                minLines: 2,
                maxLines: 4,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'Motivo de cancelación',
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Escribe el motivo de cancelación'
                    : null,
              ),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Mantener solicitud'),
      ),
      FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: context.colors.danger,
          foregroundColor: context.colors.surface,
          minimumSize: const Size(0, 44),
        ),
        onPressed: () {
          if (_form.currentState!.validate()) {
            Navigator.pop(context, _motivo.text.trim());
          }
        },
        child: const Text('Sí, cancelar'),
      ),
    ],
  );
}
