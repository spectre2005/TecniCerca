import 'package:flutter/material.dart';

import 'core/app_theme.dart';
import 'core/theme_controller.dart';
import 'features/auth/auth_gate.dart';
import 'features/home/cliente_shell.dart';
import 'features/home/tecnico_shell.dart';
import 'models/usuario.dart';
import 'state/app_state.dart';

class ServiciosTecnicosApp extends StatefulWidget {
  const ServiciosTecnicosApp({super.key, this.state});
  final AppState? state;
  @override
  State<ServiciosTecnicosApp> createState() => _ServiciosTecnicosAppState();
}

class _ServiciosTecnicosAppState extends State<ServiciosTecnicosApp> {
  late final AppState _state = widget.state ?? AppState();
  @override
  void initState() {
    super.initState();
    if (widget.state != null) _state.cargar();
  }

  @override
  void dispose() {
    if (widget.state == null) _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
    valueListenable: ThemeController.instance,
    builder: (context, mode, _) => MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'TecniCerca',
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: mode,
      home: widget.state == null
          ? const AuthGate()
          : ListenableBuilder(
              listenable: _state,
              builder: (context, _) => _state.cargando
                  ? const Scaffold(
                      body: Center(child: CircularProgressIndicator()),
                    )
                  : _state.usuario?.rol == Rol.tecnico
                  ? TecnicoShell(state: _state)
                  : ClienteShell(state: _state),
            ),
    ),
  );
}
