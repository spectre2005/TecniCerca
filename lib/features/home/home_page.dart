import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/ui/ui.dart';
import '../../data/catalogo.dart';
import '../../models/ficha_tecnico.dart';
import '../../models/servicio.dart';
import '../../models/solicitud.dart';
import '../../state/app_state.dart';
import '../../widgets/app_menu.dart';
import '../../widgets/service_category_card.dart';
import '../../widgets/tecnico_avatar.dart';
import '../map/mapa_especialistas_page.dart';
import '../services/service_page.dart';
import '../services/tecnico_detail_page.dart';
import 'service_categories_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.state,
    required this.onNotifications,
    required this.onLearning,
    required this.onRequests,
  });
  final AppState state;
  final VoidCallback onNotifications;
  final VoidCallback onLearning;
  final VoidCallback onRequests;
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String _query = '';
  Future<List<FichaTecnico>>? _profesionales;
  final _search = TextEditingController();
  late Future<int> _conteo = _contar();
  Future<int> _contar() =>
      widget.state.tecnicos?.contarEspecialistas() ?? Future.value(0);
  @override
  void initState() {
    super.initState();
    widget.state.tecnicos?.addListener(_actualizarConteo);
  }

  void _actualizarConteo() {
    if (mounted) {
      setState(() {
        _conteo = _contar();
      });
    }
  }

  @override
  void dispose() {
    widget.state.tecnicos?.removeListener(_actualizarConteo);
    _search.dispose();
    super.dispose();
  }

  Future<void> _openService(Servicio service) async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ServicePage(state: widget.state, servicio: service),
      ),
    );
    if (created == true && mounted) widget.onRequests();
  }

  Future<void> _abrirMapa() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => MapaEspecialistasPage(state: widget.state),
      ),
    );
    if (created == true && mounted) widget.onRequests();
  }

  Future<void> _verTodas() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ServiceCategoriesPage(state: widget.state),
      ),
    );
    if (created == true && mounted) widget.onRequests();
  }

  void _limpiar() {
    _search.clear();
    setState(() => _query = '');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final services = buscarServicios(_query).take(9).toList();
    final activas = widget.state.solicitudes.where((s) => s.activa).toList();
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: _marca(c),
        actions: [
          IconButton(
            key: const ValueKey('abrir-mapa'),
            tooltip: 'Mapa en vivo',
            onPressed: _abrirMapa,
            icon: const Icon(Icons.map_outlined),
          ),
          IconButton(
            tooltip: 'Notificaciones',
            onPressed: widget.onNotifications,
            icon: Badge(
              key: const ValueKey('notification-badge'),
              isLabelVisible: widget.state.noLeidas > 0,
              label: Text('${widget.state.noLeidas}'),
              child: const Icon(Icons.notifications_none_rounded),
            ),
          ),
          AppMenu(state: widget.state),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1050),
            child: CustomScrollView(
              key: const PageStorageKey('home-scroll'),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                  sliver: SliverList.list(
                    children: [
                      _saludo(),
                      const SizedBox(height: 20),
                      _buscador(c),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.only(left: 4),
                        child: Text(
                          'Prueba con “no enciende”, “fuga” o “pintura”.',
                          style: context.text.bodySmall,
                        ),
                      ),
                      if (_query.trim().isNotEmpty && _profesionales != null)
                        _especialistas(),
                      if (activas.isNotEmpty && _query.trim().isEmpty) ...[
                        const SizedBox(height: 24),
                        _ficha(activas),
                      ],
                      const SizedBox(height: 30),
                      SectionHeader(
                        '¿Qué personal necesitas?',
                        action: TextButton(
                          onPressed: _verTodas,
                          child: const Text('Ver más'),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                  ),
                ),
                if (services.isEmpty)
                  SliverToBoxAdapter(
                    child: EmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'No encontramos ese servicio',
                      message: 'Prueba con otra palabra.',
                      action: TextButton(
                        onPressed: _limpiar,
                        child: const Text('Mostrar todos'),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                    sliver: SliverLayoutBuilder(
                      builder: (context, constraints) {
                        final columns = constraints.crossAxisExtent >= 800
                            ? 6
                            : constraints.crossAxisExtent >= 540
                            ? 4
                            : 3;
                        return SliverGrid.builder(
                          itemCount: services.length,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: columns,
                                mainAxisExtent:
                                    118 +
                                    (MediaQuery.textScalerOf(context)
                                                .scale(13) -
                                            13) *
                                        2.6,
                                mainAxisSpacing: 12,
                                crossAxisSpacing: 12,
                              ),
                          itemBuilder: (context, index) => FadeSlideIn(
                            delay: Motion.stagger * index,
                            child: ServiceCategoryCard(
                              service: services[index],
                              onTap: () => _openService(services[index]),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _marca(AppColors c) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: c.accent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(Icons.handyman_rounded, size: 18, color: c.onAccent),
      ),
      const SizedBox(width: 10),
      Flexible(
        child: Text(
          'TecniCerca',
          overflow: TextOverflow.ellipsis,
          style: context.text.titleMedium!.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
        ),
      ),
    ],
  );

  Widget _saludo() {
    final user = widget.state.usuario;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          Formato.saludo(),
          style: context.text.titleSmall!.copyWith(
            color: context.colors.muted,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          user == null ? 'Ayuda experta, cerca de ti' : 'Hola, ${user.nombre}',
          style: context.text.displaySmall,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FutureBuilder<int>(
              future: _conteo,
              builder: (context, snapshot) => _Pastilla(
                icon: Icons.verified_user_outlined,
                text: snapshot.hasData
                    ? Formato.plural(
                        snapshot.data!,
                        'especialista',
                        'especialistas',
                      )
                    : snapshot.hasError
                    ? 'Especialistas registrados'
                    : 'Consultando…',
              ),
            ),
            const _Pastilla(icon: Icons.home_outlined, text: 'A domicilio'),
          ],
        ),
      ],
    );
  }

  Widget _buscador(AppColors c) => TextField(
    key: const ValueKey('service-search'),
    controller: _search,
    textInputAction: TextInputAction.search,
    onChanged: (value) => setState(() {
      _query = value;
      _profesionales = widget.state.tecnicos?.buscar(value);
    }),
    decoration: InputDecoration(
      hintText: 'Busca un servicio, problema o profesión',
      fillColor: c.surfaceHigh,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.control),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.symmetric(vertical: 14),
      prefixIcon: const Icon(Icons.search_rounded),
      suffixIcon: _query.isEmpty
          ? null
          : IconButton(
              tooltip: 'Limpiar búsqueda',
              onPressed: _limpiar,
              icon: const Icon(Icons.cancel_rounded),
            ),
    ),
  );

  Widget _especialistas() => FutureBuilder<List<FichaTecnico>>(
    future: _profesionales,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Padding(
          padding: EdgeInsets.only(top: 20),
          child: LinearProgressIndicator(),
        );
      }
      if (snapshot.hasError) {
        return const Padding(
          padding: EdgeInsets.only(top: 20),
          child: Text(
            'No se pudieron buscar los especialistas. Vuelve a intentarlo.',
          ),
        );
      }
      final perfiles = snapshot.data ?? [];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 24),
          Text('Especialistas por profesión', style: context.text.titleLarge),
          const SizedBox(height: 10),
          if (perfiles.isEmpty)
            Text(
              'No hay especialistas que coincidan con esa profesión.',
              style: context.text.bodySmall,
            ),
          for (final f in perfiles)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SurfaceCard(
                padding: const EdgeInsets.all(12),
                onTap: () async {
                  final created = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => TecnicoDetailPage(
                        state: widget.state,
                        tecnico: f.tecnico,
                      ),
                    ),
                  );
                  if (created == true && mounted) widget.onRequests();
                },
                child: Row(
                  children: [
                    TecnicoAvatar(
                      nombre: f.tecnico.nombre,
                      foto: f.foto,
                      radius: 24,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            f.tecnico.nombre,
                            style: context.text.titleSmall,
                          ),
                          Text(
                            f.tecnico.especialidad,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.text.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    if (f.tecnico.opiniones > 0)
                      RatingStars(promedio: f.tecnico.calificacion),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: context.colors.muted,
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );

  Widget _ficha(List<Solicitud> activas) {
    final s = activas.first;
    return FadeSlideIn(
      child: Semantics(
        button: true,
        label: 'Ver solicitudes activas',
        child: ServiceTicket(
          etiqueta: activas.length == 1
              ? 'Solicitud activa'
              : '${activas.length} solicitudes activas',
          titulo: s.servicio.nombre,
          detalle: s.visitaPreferida.isEmpty
              ? 'Con ${s.tecnico.nombre}'
              : 'Con ${s.tecnico.nombre}, ${s.visitaPreferida}',
          estado: s.estado,
          onTap: widget.onRequests,
        ),
      ),
    );
  }
}

class _Pastilla extends StatelessWidget {
  const _Pastilla({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(Radii.chip),
        border: Border.all(color: c.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: c.accent),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelMedium!.copyWith(color: c.ink),
            ),
          ),
        ],
      ),
    );
  }
}
