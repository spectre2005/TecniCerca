import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/session_store.dart';
import '../../data/local/database.dart';
import '../../data/demo_data.dart';
import '../../data/marketplace_repository.dart';
import '../../data/tecnicos_repository.dart';
import '../../data/usuarios_repository.dart';
import '../../models/usuario.dart';
import '../../state/app_state.dart';
import '../home/cliente_shell.dart';
import '../home/tecnico_shell.dart';
import 'auth_page.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({
    super.key,
    this.repository,
    this.marketplace,
    this.sessionStore,
    this.tecnicos,
  });
  final UsuariosRepository? repository;
  final MarketplaceRepository? marketplace;
  final SessionStore? sessionStore;
  final TecnicosRepository? tecnicos;
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> with WidgetsBindingObserver {
  late final _local = widget.repository?.local ?? LocalDatabase();
  late final _repository = widget.repository ?? UsuariosRepository(_local);
  late final _marketplace = widget.marketplace ?? MarketplaceRepository(_local);
  late final _tecnicos = widget.tecnicos ?? TecnicosRepository(_local);
  late final _session = widget.sessionStore ?? const SessionStore();
  AppState? _state;
  String? _error;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _marketplace.addListener(_actualizar);
    unawaited(_restore());
  }

  Future<void> _restore() async {
    try {
      if (widget.repository == null &&
          const bool.fromEnvironment('DEMO_DATA', defaultValue: true)) {
        await DemoData(_local).cargar();
      }
      final id = await _session.leer();
      Usuario? user;
      if (id != null) {
        final rows = await (await _local.database).query(
          'usuarios',
          columns: ['id'],
          where: 'id=?',
          whereArgs: [id],
        );
        if (rows.isNotEmpty) {
          user = await _repository.obtener(id);
        } else {
          await _session.cerrar();
        }
      }
      await _activate(user);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No se pudo recuperar la sesión. Intenta nuevamente.',
        );
      }
    }
  }

  Future<void> _activate(Usuario? user) async {
    final state = AppState(
      usuario: user,
      repository: _repository,
      marketplace: _marketplace,
      tecnicos: _tecnicos,
      onLogin: _pedirLogin,
      onLogout: () => unawaited(_logout()),
    );
    await state.cargar();
    if (!mounted) {
      state.dispose();
      return;
    }
    final old = _state;
    setState(() {
      _state = state;
      _error = null;
    });
    old?.dispose();
  }

  Future<void> _login(Usuario user) async {
    await _session.guardar(user.id);
    if (_state?.esInvitado == true) {
      await _state!.iniciarSesion(user);
      if (mounted) setState(() {});
    } else {
      await _activate(user);
    }
  }

  Future<bool> _pedirLogin() async {
    final user = await Navigator.of(context).push<Usuario>(
      MaterialPageRoute(
        builder: (_) => AuthPage(
          repository: _repository,
          onLogin: (u) async {
            await _login(u);
            if (mounted) Navigator.of(context).pop(u);
          },
        ),
      ),
    );
    if (user == null || !mounted) return false;
    if (user.rol == Rol.tecnico && mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      return false;
    }
    return true;
  }

  Future<void> _logout() async {
    try {
      await _session.cerrar();
      if (mounted) await _activate(null);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No se pudo cerrar la sesión. Inténtalo nuevamente.'),
          ),
        );
      }
    }
  }

  void _actualizar() {
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    try {
      await _state?.refrescar();
    } catch (_) {
      /* La acción original muestra el error y puede reintentarse. */
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _actualizar();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _marketplace.removeListener(_actualizar);
    _state?.dispose();
    if (widget.marketplace == null) _marketplace.dispose();
    if (widget.tecnicos == null) _tecnicos.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!),
              FilledButton(
                onPressed: _restore,
                child: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }
    final state = _state;
    if (state == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) => state.usuario?.rol == Rol.tecnico
          ? TecnicoShell(key: ValueKey(state), state: state)
          : ClienteShell(key: ValueKey(state), state: state),
    );
  }
}
