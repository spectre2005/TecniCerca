import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/format.dart';
import '../../core/services/tecnico_contact.dart';
import '../../core/ui/ui.dart';
import '../../data/catalogo.dart';
import '../../data/tecnicos_repository.dart';
import '../../models/ficha_tecnico.dart';
import '../../models/servicio.dart';
import '../../models/tecnico.dart';
import '../../models/usuario.dart';
import '../../state/app_state.dart';
import '../../widgets/favorite_button.dart';
import '../../widgets/tecnico_avatar.dart';
import 'request_form_page.dart';

class TecnicoDetailPage extends StatefulWidget {
  const TecnicoDetailPage({
    super.key,
    required this.state,
    required this.tecnico,
    this.servicio,
  });
  final AppState state;
  final Tecnico tecnico;
  final Servicio? servicio;
  @override
  State<TecnicoDetailPage> createState() => _TecnicoDetailPageState();
}

class _DetailData {
  const _DetailData(
    this.ficha,
    this.fotos,
    this.comentarios, [
    this.valoraciones = const [],
  ]);
  final FichaTecnico ficha;
  final List<FotoTrabajo> fotos;
  final List<ComentarioTecnico> comentarios;
  final List<Valoracion> valoraciones;
}

class _TecnicoDetailPageState extends State<TecnicoDetailPage> {
  final _comentario = TextEditingController();
  late Future<_DetailData> _future = _cargar();
  late String? _servicioId = widget.servicio?.id;
  bool _busy = false;
  String? _error;
  int get _id => TecnicosRepository.idDe(widget.tecnico.id);
  @override
  void dispose() {
    _comentario.dispose();
    super.dispose();
  }

  Future<_DetailData> _cargar() async {
    final repo = widget.state.tecnicos;
    if (repo == null) {
      return _DetailData(
        FichaTecnico(tecnico: widget.tecnico, correo: ''),
        [],
        [],
      );
    }
    final f = await repo.ficha(_id);
    final fotos = await repo.fotos(_id);
    final comentarios = await repo.comentarios(_id);
    var valoraciones = const <Valoracion>[];
    if (f.tecnico.opiniones > 0) {
      try {
        valoraciones = await repo.valoraciones(_id, limite: 10);
      } catch (_) {
        // El perfil sigue visible aunque fallen las opiniones.
      }
    }
    return _DetailData(f, fotos, comentarios, valoraciones);
  }

  Future<void> _contratar(FichaTecnico f) async {
    if (_busy) return;
    if (_servicioId == null || !f.tecnico.servicioIds.contains(_servicioId)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecciona el servicio que necesitas')),
      );
      return;
    }
    if (widget.state.esInvitado && await widget.state.onLogin!() != true) {
      return;
    }
    if (!mounted || widget.state.usuario?.rol == Rol.tecnico) return;
    if (!f.disponible) {
      avisar(context, 'Este técnico pausó las solicitudes nuevas.');
      return;
    }
    final servicio = serviciosDisponibles.firstWhere(
      (s) => s.id == _servicioId,
    );
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => RequestFormPage(
          state: widget.state,
          servicio: servicio,
          tecnico: f.tecnico,
        ),
      ),
    );
    if (created == true && mounted) Navigator.pop(context, true);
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

  Future<void> _comentar() async {
    final user = widget.state.usuario;
    if (user?.rol != Rol.cliente || widget.state.tecnicos == null) return;
    if (_comentario.text.trim().isEmpty) {
      setState(() => _error = 'Escribe tu comentario antes de publicarlo');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.state.tecnicos!.comentar(user!, _id, _comentario.text);
      _comentario.clear();
      if (mounted) {
        setState(() {
          _future = _cargar();
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'No se pudo guardar el comentario. Inténtalo nuevamente.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _eliminar() async {
    setState(() => _busy = true);
    try {
      await widget.state.tecnicos!.eliminarComentario(
        widget.state.usuario!,
        _id,
      );
      if (mounted) {
        setState(() {
          _future = _cargar();
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'No se pudo eliminar el comentario.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _verFoto(FotoTrabajo foto) => showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: InteractiveViewer(
              child: Image.memory(
                foto.imagen,
                errorBuilder: (_, e, s) =>
                    const Icon(Icons.broken_image_outlined),
              ),
            ),
          ),
          if (foto.descripcion.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Text(foto.descripcion),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Perfil del técnico'),
      actions: [
        FavoriteButton(state: widget.state, tecnicoId: widget.tecnico.id),
        const SizedBox(width: 4),
      ],
    ),
    body: FutureBuilder<_DetailData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: FilledButton(
              onPressed: () => setState(() {
                _future = _cargar();
              }),
              child: const Text('Reintentar carga del perfil'),
            ),
          );
        }
        final c = context.colors;
        final data = snapshot.data!;
        final f = data.ficha;
        final t = f.tecnico;
        final servicios = serviciosDisponibles
            .where((s) => t.servicioIds.contains(s.id))
            .toList();
        final servicio = serviciosDisponibles
            .where((s) => s.id == _servicioId)
            .firstOrNull;
        final propio = data.comentarios
            .where((c) => c.clienteId == widget.state.usuario?.id)
            .firstOrNull;
        final esTecnico = widget.state.usuario?.rol == Rol.tecnico;
        return Column(
          children: [
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                    children: [
                      Center(
                        child: TecnicoAvatar(
                          nombre: t.nombre,
                          foto: f.foto ?? t.foto,
                          radius: 56,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        t.nombre,
                        textAlign: TextAlign.center,
                        style: context.text.headlineMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        t.especialidad,
                        textAlign: TextAlign.center,
                        style: context.text.bodyMedium!.copyWith(
                          color: c.accent,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 10,
                        runSpacing: 6,
                        children: [
                          if (t.opiniones > 0)
                            RatingStars(
                              promedio: t.calificacion,
                              total: t.opiniones,
                            )
                          else
                            Text(
                              'Sin valoraciones aún',
                              style: context.text.labelMedium!.copyWith(
                                color: c.muted,
                              ),
                            ),
                          if (!f.disponible) const StatusBadge('En pausa'),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          for (final contacto in [
                            (
                              Icons.phone_outlined,
                              'Llamar',
                              'Llamar por teléfono',
                              f.telefono.isEmpty
                                  ? null
                                  : () => _abrir(TecnicoContact.telefono(f)),
                            ),
                            (
                              Icons.chat_outlined,
                              'WhatsApp',
                              'Contactar por WhatsApp',
                              f.telefono.isEmpty && f.whatsapp.isEmpty
                                  ? null
                                  : () => _abrir(
                                      TecnicoContact.whatsapp(
                                        f,
                                        servicio?.nombre ?? t.especialidad,
                                      ),
                                    ),
                            ),
                            (
                              Icons.email_outlined,
                              'Correo',
                              'Enviar correo',
                              f.correo.isEmpty
                                  ? null
                                  : () => _abrir(
                                      TecnicoContact.correo(
                                        f,
                                        servicio?.nombre ?? t.especialidad,
                                      ),
                                    ),
                            ),
                          ]) ...[
                            if (contacto.$2 != 'Llamar')
                              const SizedBox(width: 10),
                            Expanded(
                              child: _AccionContacto(
                                icon: contacto.$1,
                                label: contacto.$2,
                                tooltip: contacto.$3,
                                onTap: contacto.$4,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 20),
                      GroupedSection(
                        children: [
                          _Dato(
                            icon: Icons.location_on_outlined,
                            title: 'Zona de atención',
                            value: f.zona.isEmpty
                                ? 'Zona de atención no indicada'
                                : f.zona,
                          ),
                          _Dato(
                            icon: Icons.payments_outlined,
                            title: 'Precio',
                            value: t.tarifa == null
                                ? 'A convenir: propón un monto al contratar.'
                                : 'Visita o diagnóstico desde ${Formato.monto(t.tarifa!)}. El precio final se acuerda antes del trabajo.',
                          ),
                          if (t.experiencia.isNotEmpty)
                            _Dato(
                              icon: Icons.workspace_premium_outlined,
                              title: 'Experiencia y detalles',
                              value: t.experiencia,
                            ),
                          if (t.horario.isNotEmpty)
                            _Dato(
                              icon: Icons.schedule_rounded,
                              title: 'Horario',
                              value: t.horario,
                            ),
                        ],
                      ),
                      if (f.descripcion.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        Text(
                          'Sobre el técnico',
                          style: context.text.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          f.descripcion,
                          style: context.text.bodyLarge!.copyWith(height: 1.6),
                        ),
                      ],
                      if (!esTecnico &&
                          (widget.servicio == null ||
                              !t.servicioIds.contains(
                                widget.servicio!.id,
                              ))) ...[
                        const SizedBox(height: 20),
                        DropdownButtonFormField<String>(
                          initialValue:
                              servicios.any((s) => s.id == _servicioId)
                              ? _servicioId
                              : null,
                          borderRadius: BorderRadius.circular(Radii.control),
                          decoration: const InputDecoration(
                            labelText: 'Servicio que necesitas',
                          ),
                          items: servicios
                              .map(
                                (s) => DropdownMenuItem(
                                  value: s.id,
                                  child: Text(s.nombre),
                                ),
                              )
                              .toList(),
                          onChanged: (id) => setState(() => _servicioId = id),
                        ),
                      ],
                      const SizedBox(height: 28),
                      Text(
                        'Fotos de sus trabajos',
                        style: context.text.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      if (data.fotos.isEmpty)
                        Text(
                          'El técnico aún no ha añadido fotos de sus trabajos.',
                          style: context.text.bodySmall,
                        )
                      else
                        SizedBox(
                          height: 168,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: data.fotos.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 10),
                            itemBuilder: (context, i) {
                              final foto = data.fotos[i];
                              return Semantics(
                                button: true,
                                label: foto.descripcion.isEmpty
                                    ? 'Foto de trabajo ${i + 1}'
                                    : foto.descripcion,
                                child: Pressable(
                                  onTap: () => _verFoto(foto),
                                  child: Image.memory(
                                    foto.imagen,
                                    width: 220,
                                    height: 168,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, e, s) => const SizedBox(
                                      width: 220,
                                      child: Icon(Icons.broken_image_outlined),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      if (data.valoraciones.isNotEmpty) ...[
                        const SizedBox(height: 28),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Opiniones verificadas',
                                style: context.text.titleLarge,
                              ),
                            ),
                            RatingStars(
                              promedio: t.calificacion,
                              total: t.opiniones,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Solo pueden valorar los clientes con un trabajo finalizado.',
                          style: context.text.bodySmall,
                        ),
                        const SizedBox(height: 12),
                        for (final v in data.valoraciones)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _Opinion(valoracion: v),
                          ),
                      ],
                      const SizedBox(height: 28),
                      Text(
                        'Comentarios de clientes',
                        style: context.text.titleLarge,
                      ),
                      const SizedBox(height: 12),
                      if (data.comentarios.isEmpty)
                        Text(
                          'Todavía no hay comentarios. Comparte tu experiencia.',
                          style: context.text.bodySmall,
                        ),
                      for (final c in data.comentarios)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: SurfaceCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    TecnicoAvatar(nombre: c.nombre, radius: 16),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        c.nombre,
                                        style: context.text.titleSmall,
                                      ),
                                    ),
                                    Text(
                                      '${c.fecha.day}/${c.fecha.month}/${c.fecha.year}',
                                      style: context.text.bodySmall,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(c.texto, style: context.text.bodyMedium),
                                if (c.clienteId == widget.state.usuario?.id)
                                  Wrap(
                                    children: [
                                      TextButton(
                                        onPressed: _busy
                                            ? null
                                            : () => setState(
                                                () =>
                                                    _comentario.text = c.texto,
                                              ),
                                        child: const Text(
                                          'Editar mi comentario',
                                        ),
                                      ),
                                      TextButton(
                                        style: TextButton.styleFrom(
                                          foregroundColor:
                                              context.colors.danger,
                                        ),
                                        onPressed: _busy ? null : _eliminar,
                                        child: const Text(
                                          'Eliminar mi comentario',
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ),
                      if (widget.state.usuario?.rol == Rol.cliente) ...[
                        const SizedBox(height: 12),
                        TextField(
                          controller: _comentario,
                          enabled: !_busy,
                          maxLength: 1000,
                          minLines: 3,
                          maxLines: 6,
                          decoration: InputDecoration(
                            labelText: propio == null
                                ? 'Escribe tu comentario'
                                : 'Actualiza tu comentario',
                            alignLabelWithHint: true,
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton(
                            onPressed: _busy ? null : _comentar,
                            child: Text(
                              _busy
                                  ? 'Guardando…'
                                  : propio == null
                                  ? 'Publicar comentario'
                                  : 'Actualizar mi comentario',
                            ),
                          ),
                        ),
                      ] else if (widget.state.esInvitado)
                        TextButton(
                          onPressed: () async {
                            if (await widget.state.onLogin!() == true &&
                                mounted) {
                              setState(() {
                                _future = _cargar();
                              });
                            }
                          },
                          child: const Text('Inicia sesión para comentar'),
                        ),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            _error!,
                            style: TextStyle(color: context.colors.danger),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (!esTecnico)
              BottomBarFrame(
                child: Container(
                  color: c.surface,
                  padding: EdgeInsets.fromLTRB(
                    20,
                    12,
                    20,
                    12 + MediaQuery.paddingOf(context).bottom,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  servicio?.nombre ?? 'Elige un servicio',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.text.titleSmall,
                                ),
                                Text(
                                  f.disponible
                                      ? 'Respuesta del técnico en la app'
                                      : 'Solicitudes en pausa',
                                  style: context.text.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          FilledButton.icon(
                            key: const ValueKey('hire-tecnico'),
                            onPressed: _busy || !f.disponible
                                ? null
                                : () => _contratar(f),
                            icon: const Icon(Icons.handshake_outlined),
                            label: const Text('Contratar'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

class _AccionContacto extends StatelessWidget {
  const _AccionContacto({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.onTap,
  });
  final IconData icon;
  final String label, tooltip;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final activo = onTap != null;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: activo,
        label: tooltip,
        excludeSemantics: true,
        child: SurfaceCard(
          onTap: onTap,
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            children: [
              Icon(icon, color: activo ? c.accent : c.line),
              const SizedBox(height: 4),
              Text(
                label,
                style: context.text.labelMedium!.copyWith(
                  color: activo ? c.ink : c.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato({required this.icon, required this.title, required this.value});
  final IconData icon;
  final String title, value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconSquircle(icon: icon, size: 34),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: context.text.bodySmall),
              const SizedBox(height: 2),
              Text(value, style: context.text.bodyLarge),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Opinion extends StatelessWidget {
  const _Opinion({required this.valoracion});
  final Valoracion valoracion;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final v = valoracion;
    return SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              for (var i = 1; i <= 5; i++)
                Icon(
                  i <= v.estrellas
                      ? Icons.star_rounded
                      : Icons.star_outline_rounded,
                  size: 16,
                  color: c.brass,
                ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  v.nombre,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleSmall,
                ),
              ),
              Text(Formato.relativa(v.fecha), style: context.text.bodySmall),
            ],
          ),
          if (v.comentario.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(v.comentario, style: context.text.bodyMedium),
          ],
          if (v.servicio.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.verified_outlined, size: 14, color: c.accent),
                const SizedBox(width: 4),
                Text(
                  'Trabajo de ${v.servicio.toLowerCase()} finalizado',
                  style: context.text.labelSmall!.copyWith(color: c.muted),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
