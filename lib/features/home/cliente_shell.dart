import 'package:flutter/material.dart';

import '../../core/ui/ui.dart';
import '../../state/app_state.dart';
import '../learning/learning_page.dart';
import '../notifications/notifications_page.dart';
import '../profile/profile_page.dart';
import '../requests/requests_page.dart';
import 'home_page.dart';
import '../../widgets/app_menu.dart';

class ClienteShell extends StatefulWidget {
  const ClienteShell({super.key, required this.state});
  final AppState state;
  @override
  State<ClienteShell> createState() => _ClienteShellState();
}

class _ClienteShellState extends State<ClienteShell> {
  int _index = 0;

  void _learning() => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        appBar: AppBar(
          title: const Text('Aprender'),
          actions: [AppMenu(state: widget.state)],
        ),
        body: const SafeArea(child: LearningPage()),
      ),
    ),
  );

  void _notifications() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => NotificationsPage(
          state: widget.state,
          onOpenRequest: (id) => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => RequestsPage(
                state: widget.state,
                solicitudId: id,
                onExplore: () => Navigator.of(context).pop(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomePage(
        state: widget.state,
        onNotifications: _notifications,
        onLearning: _learning,
        onRequests: () => setState(() => _index = 1),
      ),
      RequestsPage(
        state: widget.state,
        onExplore: () => setState(() => _index = 0),
      ),
      ProfilePage(
        state: widget.state,
        onRequests: () => setState(() => _index = 1),
        onLearning: _learning,
      ),
    ];
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) => Scaffold(
        body: Column(
          children: [
            if (widget.state.errorPersistencia != null)
              _AvisoGuardado(
                mensaje: widget.state.errorPersistencia!,
                onRetry: widget.state.reintentarGuardado,
              ),
            Expanded(child: pages[_index]),
          ],
        ),
        bottomNavigationBar: BottomBarFrame(
          child: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (value) => setState(() => _index = value),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.explore_outlined),
                selectedIcon: Icon(Icons.explore_rounded),
                label: 'Explorar',
              ),
              NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long_rounded),
                label: 'Solicitudes',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline_rounded),
                selectedIcon: Icon(Icons.person_rounded),
                label: 'Perfil',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AvisoGuardado extends StatelessWidget {
  const _AvisoGuardado({required this.mensaje, required this.onRetry});
  final String mensaje;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SafeArea(
      bottom: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
        decoration: BoxDecoration(
          color: c.dangerSoft,
          borderRadius: BorderRadius.circular(Radii.control),
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline_rounded, color: c.danger, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                mensaje,
                style: context.text.bodySmall!.copyWith(color: c.danger),
              ),
            ),
            TextButton(
              onPressed: onRetry,
              child: const Text('Reintentar guardado'),
            ),
          ],
        ),
      ),
    );
  }
}
