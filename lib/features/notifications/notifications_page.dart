import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/ui/ui.dart';
import '../../models/notificacion.dart';
import '../../state/app_state.dart';

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({
    super.key,
    required this.state,
    required this.onOpenRequest,
  });

  final AppState state;
  final ValueChanged<String> onOpenRequest;

  void _showSaveError(BuildContext context) {
    final error = state.errorPersistencia;
    if (error != null &&
        context.mounted &&
        ModalRoute.of(context)?.isCurrent == true) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: const Text('Notificaciones'),
          actions: [
            IconButton(
              tooltip: 'Marcar todas como leídas',
              onPressed: state.noLeidas == 0
                  ? null
                  : () async {
                      await state.marcarTodasLeidas();
                      if (context.mounted) _showSaveError(context);
                    },
              icon: const Icon(Icons.done_all_rounded),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: state.notificaciones.isEmpty
                ? ListView(
                    padding: const EdgeInsets.only(top: 40),
                    children: const [
                      EmptyState(
                        icon: Icons.notifications_none_rounded,
                        title: 'Todo al día',
                        message:
                            'Cuando registres o canceles una solicitud, '
                            'su aviso aparecerá aquí.',
                      ),
                    ],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                    itemCount: state.notificaciones.length + 1,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return Padding(
                          padding: const EdgeInsets.only(left: 4, bottom: 2),
                          child: Text(
                            state.noLeidas == 0
                                ? 'Ya leíste todos tus avisos'
                                : state.noLeidas == 1
                                ? '1 aviso por leer'
                                : '${state.noLeidas} avisos por leer',
                            style: context.text.bodySmall,
                          ),
                        );
                      }
                      final notification = state.notificaciones[index - 1];
                      return _Aviso(
                        notification: notification,
                        onTap: () async {
                          await state.marcarLeida(notification.id);
                          if (!context.mounted ||
                              ModalRoute.of(context)?.isCurrent != true) {
                            return;
                          }
                          _showSaveError(context);
                          final requestId = notification.solicitudId;
                          if (requestId != null) onOpenRequest(requestId);
                        },
                      );
                    },
                  ),
          ),
        ),
      ),
    );
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso({required this.notification, required this.onTap});
  final Notificacion notification;
  final VoidCallback onTap;

  IconData get _icono {
    final t = notification.titulo.toLowerCase();
    if (t.contains('cancel') || t.contains('rechaz')) {
      return Icons.event_busy_outlined;
    }
    if (t.contains('aceptad')) return Icons.check_circle_outline_rounded;
    if (t.contains('finaliz')) return Icons.task_alt_rounded;
    if (t.contains('valoración')) return Icons.star_outline_rounded;
    if (t.contains('nueva')) return Icons.mark_email_unread_outlined;
    return Icons.notifications_none_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final leida = notification.leida;
    return SurfaceCard(
      onTap: onTap,
      color: leida
          ? c.surface
          : Color.alphaBlend(c.accentSoft.withValues(alpha: .55), c.surface),
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconSquircle(icon: _icono, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        notification.titulo,
                        style: context.text.titleSmall!.copyWith(
                          fontWeight: leida ? FontWeight.w500 : FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      Formato.relativa(notification.fecha),
                      style: context.text.labelSmall!.copyWith(color: c.muted),
                    ),
                    if (!leida) ...[
                      const SizedBox(width: 8),
                      Semantics(
                        label: 'Sin leer',
                        child: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Icon(Icons.circle, size: 8, color: c.accent),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                Text(notification.mensaje, style: context.text.bodySmall),
                if (notification.solicitudId != null) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text(
                        'Ver solicitud',
                        style: context.text.labelMedium!.copyWith(
                          color: c.accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: c.accent,
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
