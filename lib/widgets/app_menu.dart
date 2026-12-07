import 'package:flutter/material.dart';

import '../core/theme_controller.dart';
import '../core/ui/ui.dart';
import '../models/usuario.dart';
import '../state/app_state.dart';
import '../features/favorites/favorites_page.dart';
import '../features/learning/learning_page.dart';
import '../features/profile/specialties_page.dart';
import '../features/professionals/professionals_page.dart';
import '../features/services/tecnico_detail_page.dart';

class AppMenu extends StatelessWidget {
  const AppMenu({super.key, required this.state});
  final AppState state;
  Future<void> _abrir(BuildContext context, String value) async {
    if (value == 'modo_cliente' || value == 'modo_profesional') {
      try {
        Navigator.popUntil(context, (route) => route.isFirst);
        await state.cambiarModo(
          value == 'modo_cliente' ? Rol.cliente : Rol.tecnico,
        );
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'No se pudo cambiar de modo. Inténtalo nuevamente.',
              ),
            ),
          );
        }
      }
      return;
    }
    if (value == 'logout') {
      Navigator.popUntil(context, (r) => r.isFirst);
      state.onLogout?.call();
      return;
    }
    if (value == 'login') {
      await state.onLogin?.call();
      return;
    }
    if (value == 'ofrecer' &&
        state.esInvitado &&
        await state.onLogin!() != true) {
      return;
    }
    if (!context.mounted) return;
    Widget? page;
    if (value == 'favoritos') page = FavoritesPage(state: state);
    if (value == 'aprender') {
      page = Scaffold(
        appBar: AppBar(
          title: const Text('Aprender'),
          actions: [AppMenu(state: state)],
        ),
        body: const SafeArea(child: LearningPage()),
      );
    }
    if (value == 'explorar') page = ProfessionalsPage(state: state);
    if (value == 'ofrecer' && state.usuario != null) {
      page = SpecialtiesPage(state: state);
    }
    if (value == 'perfil' && state.usuario != null && state.tecnicos != null) {
      try {
        final f = await state.tecnicos!.ficha(state.usuario!.id);
        page = TecnicoDetailPage(state: state, tecnico: f.tecnico);
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No se pudo abrir tu perfil')),
          );
        }
      }
    }
    if (context.mounted && page != null) {
      await Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => page!),
      );
    }
  }

  Future<void> _mostrar(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final choice = await showGeneralDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar menú',
      barrierColor: Colors.black.withValues(alpha: .45),
      transitionDuration: Motion.page,
      pageBuilder: (dialogContext, animation, secondary) {
        final c = context.colors;
        final user = state.usuario;
        return Align(
          alignment: Alignment.centerRight,
          child: Material(
            key: const ValueKey('app-sidebar'),
            color: c.background,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.horizontal(
                left: Radius.circular(Radii.sheet),
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              width: MediaQuery.sizeOf(context).width * .75,
              height: MediaQuery.sizeOf(context).height,
              child: SafeArea(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: IconButton(
                        tooltip: 'Cerrar menú',
                        onPressed: () => Navigator.pop(dialogContext),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 20),
                      child: Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: c.accent,
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: Icon(
                              Icons.handyman_rounded,
                              color: c.onAccent,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'TecniCerca',
                                  style: context.text.titleLarge,
                                ),
                                Text(
                                  user == null
                                      ? 'Explorando como invitado'
                                      : '${user.nombre} ${user.apellido}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.text.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    GroupedSection(
                      children: [
                        _opcion(
                          dialogContext,
                          'favoritos',
                          Icons.star_border_rounded,
                          'Favoritos',
                        ),
                        _opcion(
                          dialogContext,
                          'aprender',
                          Icons.play_circle_outline_rounded,
                          'Aprender',
                        ),
                        if (user?.rol == Rol.tecnico) ...[
                          _opcion(
                            dialogContext,
                            'explorar',
                            Icons.people_outline_rounded,
                            'Explorar perfiles',
                          ),
                          _opcion(
                            dialogContext,
                            'perfil',
                            Icons.visibility_outlined,
                            'Ver mi perfil público',
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 16),
                    GroupedSection(
                      children: [
                        if (user?.rol == Rol.tecnico)
                          _opcion(
                            dialogContext,
                            'modo_cliente',
                            Icons.person_outline_rounded,
                            'Volver como usuario',
                          )
                        else if (user?.tienePerfilProfesional == true)
                          _opcion(
                            dialogContext,
                            'modo_profesional',
                            Icons.work_outline_rounded,
                            'Volver como profesional',
                          )
                        else
                          _opcion(
                            dialogContext,
                            'ofrecer',
                            Icons.work_outline_rounded,
                            'Quiero ofrecer mis servicios',
                          ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                      child: Text(
                        'Apariencia',
                        style: context.text.labelMedium!.copyWith(
                          color: c.muted,
                        ),
                      ),
                    ),
                    ValueListenableBuilder<ThemeMode>(
                      valueListenable: ThemeController.instance,
                      builder: (context, mode, _) => SegmentedButton<ThemeMode>(
                        key: const ValueKey('theme-selector'),
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(
                            value: ThemeMode.system,
                            label: Text('Sistema'),
                          ),
                          ButtonSegment(
                            value: ThemeMode.light,
                            label: Text('Claro'),
                          ),
                          ButtonSegment(
                            value: ThemeMode.dark,
                            label: Text('Oscuro'),
                          ),
                        ],
                        selected: {mode},
                        onSelectionChanged: (v) =>
                            ThemeController.instance.cambiar(v.first),
                      ),
                    ),
                    const SizedBox(height: 24),
                    GroupedSection(
                      children: [
                        user == null
                            ? _opcion(
                                dialogContext,
                                'login',
                                Icons.login_rounded,
                                'Iniciar sesión',
                              )
                            : _opcion(
                                dialogContext,
                                'logout',
                                Icons.logout_rounded,
                                'Cerrar sesión',
                                destructive: true,
                              ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (context, animation, secondary, child) =>
          SlideTransition(
            position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero)
                .animate(
                  CurvedAnimation(
                    parent: animation,
                    curve: Motion.emphasized,
                    reverseCurve: Curves.easeInCubic,
                  ),
                ),
            child: child,
          ),
    );
    if (choice != null && context.mounted) await _abrir(context, choice);
  }

  Widget _opcion(
    BuildContext context,
    String value,
    IconData icon,
    String title, {
    bool destructive = false,
  }) => GroupedTile(
    icon: icon,
    title: title,
    destructive: destructive,
    onTap: () => Navigator.pop(context, value),
  );
  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Menú',
    icon: const Icon(Icons.menu_rounded),
    onPressed: () => _mostrar(context),
  );
}
