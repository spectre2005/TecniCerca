import 'package:flutter/material.dart';

import '../../core/ui/ui.dart';
import '../../models/ficha_tecnico.dart';
import '../../models/usuario.dart';
import '../../state/app_state.dart';
import '../../widgets/app_menu.dart';
import '../../widgets/tecnico_avatar.dart';
import '../services/tecnico_detail_page.dart';
import 'account_security_page.dart';
import 'edit_profile_page.dart';
import 'public_profile_editor.dart';
import 'specialties_page.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({
    super.key,
    required this.state,
    required this.onRequests,
    required this.onLearning,
  });
  final AppState state;
  final VoidCallback onRequests, onLearning;
  Future<void> _editar(BuildContext context, {bool direccion = false}) async {
    if (state.esInvitado && await state.onLogin!() != true) return;
    if (!context.mounted || state.usuario == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => EditProfilePage(state: state, direccion: direccion),
      ),
    );
  }

  Future<void> _verPublico(BuildContext context, Usuario user) async {
    try {
      final f = await state.tecnicos!.ficha(user.id);
      if (context.mounted) {
        await Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => TecnicoDetailPage(state: state, tecnico: f.tecnico),
          ),
        );
      }
    } catch (_) {
      if (context.mounted) avisar(context, 'No se pudo abrir el perfil');
    }
  }

  void _ir(BuildContext context, Widget page) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: state,
    builder: (context, _) {
      final user = state.usuario;
      if (user == null) return _Invitado(state: state);
      final tecnico = user.rol == Rol.tecnico;
      return Scaffold(
        appBar: AppBar(
          title: const Text('Mi perfil'),
          actions: [AppMenu(state: state)],
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                _Cabecera(state: state, user: user),
                const SizedBox(height: 24),
                GroupedSection(
                  title: 'Cuenta',
                  children: [
                    GroupedTile(
                      icon: Icons.person_outline_rounded,
                      title: 'Mis datos',
                      subtitle: 'Nombre, apellido y correo electrónico',
                      onTap: () => _editar(context),
                    ),
                    GroupedTile(
                      icon: Icons.location_on_outlined,
                      title: 'Mi dirección',
                      subtitle: state.direccionPrincipal.isEmpty
                          ? 'Dirección de atención y ubicación GPS'
                          : state.direccionPrincipal,
                      onTap: () => _editar(context, direccion: true),
                    ),
                    GroupedTile(
                      icon: Icons.lock_outline_rounded,
                      title: 'Seguridad',
                      subtitle: 'Contraseña y eliminación de la cuenta',
                      onTap: () =>
                          _ir(context, AccountSecurityPage(state: state)),
                    ),
                  ],
                ),
                if (tecnico) ...[
                  const SizedBox(height: 20),
                  GroupedSection(
                    title: 'Mi negocio',
                    children: [
                      GroupedTile(
                        icon: Icons.visibility_outlined,
                        title: 'Ver mi perfil público',
                        subtitle: 'Así te ven los clientes',
                        onTap: () => _verPublico(context, user),
                      ),
                      GroupedTile(
                        icon: Icons.badge_outlined,
                        title: 'Mi perfil público',
                        subtitle:
                            'Foto, contacto, descripción y fotos de trabajos',
                        onTap: () =>
                            _ir(context, PublicProfileEditor(state: state)),
                      ),
                      GroupedTile(
                        icon: Icons.tune_rounded,
                        title: 'Mis especialidades',
                        subtitle: 'Modifica las categorías que atiendes',
                        onTap: () =>
                            _ir(context, SpecialtiesPage(state: state)),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 20),
                GroupedSection(
                  title: 'Actividad',
                  children: [
                    GroupedTile(
                      icon: Icons.receipt_long_outlined,
                      title: tecnico ? 'Mis trabajos' : 'Mis solicitudes',
                      subtitle: 'Consulta tus solicitudes e historial',
                      onTap: onRequests,
                    ),
                    if (!tecnico)
                      GroupedTile(
                        icon: Icons.play_circle_outline_rounded,
                        title: 'Aprende y cuida',
                        subtitle: 'Videos y guías para tus servicios',
                        onTap: onLearning,
                      ),
                  ],
                ),
                const SizedBox(height: 28),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.colors.danger,
                  ),
                  onPressed: state.onLogout,
                  icon: const Icon(Icons.logout_rounded),
                  label: const Text('Cerrar sesión'),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _Cabecera extends StatelessWidget {
  const _Cabecera({required this.state, required this.user});
  final AppState state;
  final Usuario user;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tecnico = user.rol == Rol.tecnico;
    final nombre = '${user.nombre} ${user.apellido}';
    return SurfaceCard(
      padding: const EdgeInsets.all(18),
      elevated: true,
      child: Row(
        children: [
          if (tecnico && state.tecnicos != null)
            ListenableBuilder(
              listenable: state.tecnicos!,
              builder: (context, _) => FutureBuilder<FichaTecnico>(
                future: state.tecnicos!.ficha(user.id),
                builder: (context, snapshot) => TecnicoAvatar(
                  nombre: nombre,
                  foto: snapshot.data?.foto,
                  radius: 32,
                ),
              ),
            )
          else
            TecnicoAvatar(nombre: nombre, radius: 32),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nombre, style: context.text.titleLarge),
                const SizedBox(height: 2),
                Text(
                  user.correo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall,
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: c.accentSoft,
                    borderRadius: BorderRadius.circular(Radii.chip),
                  ),
                  child: Text(
                    tecnico ? 'Técnico' : 'Cliente',
                    style: context.text.labelSmall!.copyWith(
                      color: c.accentInk,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Invitado extends StatelessWidget {
  const _Invitado({required this.state});
  final AppState state;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: c.accentSoft,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Icon(
                    Icons.person_outline_rounded,
                    size: 44,
                    color: c.accentInk,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Tu espacio en TecniCerca',
                  textAlign: TextAlign.center,
                  style: context.text.headlineMedium,
                ),
                const SizedBox(height: 10),
                Text(
                  'Encuentra al especialista que necesitas y cuida lo que más importa.',
                  textAlign: TextAlign.center,
                  style: context.text.bodyLarge!.copyWith(color: c.muted),
                ),
                const SizedBox(height: 8),
                Text(
                  'Inicia sesión para guardar favoritos, contratar servicios y consultar tus solicitudes.',
                  textAlign: TextAlign.center,
                  style: context.text.bodyMedium,
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: state.onLogin == null
                        ? null
                        : () async {
                            await state.onLogin!.call();
                          },
                    icon: const Icon(Icons.login_rounded),
                    label: const Text('Iniciar sesión'),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  '¿Aún no tienes cuenta? Puedes registrarte al ingresar.',
                  textAlign: TextAlign.center,
                  style: context.text.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
