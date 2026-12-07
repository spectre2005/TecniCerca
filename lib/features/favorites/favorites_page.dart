import 'package:flutter/material.dart';

import '../../core/ui/ui.dart';
import '../../models/ficha_tecnico.dart';
import '../../widgets/app_menu.dart';
import '../../state/app_state.dart';
import '../../widgets/tecnico_row.dart';
import '../services/tecnico_detail_page.dart';

class FavoritesPage extends StatefulWidget {
  const FavoritesPage({super.key, required this.state});
  final AppState state;
  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<FavoritesPage> {
  late Future<List<FichaTecnico>> _future = _load();
  Future<List<FichaTecnico>> _load() async =>
      widget.state.usuario == null || widget.state.tecnicos == null
      ? []
      : await widget.state.tecnicos!.favoritos(widget.state.usuario!);
  @override
  void initState() {
    super.initState();
    widget.state.tecnicos?.addListener(_reload);
    widget.state.addListener(_reload);
  }

  void _reload() {
    if (mounted) {
      setState(() {
        _future = _load();
      });
    }
  }

  @override
  void dispose() {
    widget.state.tecnicos?.removeListener(_reload);
    widget.state.removeListener(_reload);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Mis favoritos'),
      actions: [AppMenu(state: widget.state)],
    ),
    body: widget.state.esInvitado
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconSquircle(icon: Icons.star_outline_rounded, size: 72),
                  const SizedBox(height: 16),
                  const Text(
                    'Guarda a tus técnicos favoritos y encuéntralos aquí.',
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () async {
                      await widget.state.onLogin?.call();
                    },
                    child: const Text('Iniciar sesión'),
                  ),
                ],
              ),
            ),
          )
        : FutureBuilder<List<FichaTecnico>>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: TextButton(
                    onPressed: _reload,
                    child: const Text('Reintentar favoritos'),
                  ),
                );
              }
              final favoritos = snapshot.data ?? [];
              return ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (favoritos.isEmpty)
                    const EmptyState(
                      icon: Icons.star_outline_rounded,
                      title: 'Tu lista está vacía',
                      message: 'Aún no tienes favoritos. Pulsa la estrella junto a un técnico para guardarlo.',
                    ),
                  for (final f in favoritos)
                    TecnicoRow(
                      ficha: f,
                      state: widget.state,
                      onTap: () async {
                        await Navigator.push<bool>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => TecnicoDetailPage(
                              state: widget.state,
                              tecnico: f.tecnico,
                            ),
                          ),
                        );
                        _reload();
                      },
                    ),
                ],
              );
            },
          ),
  );
}
