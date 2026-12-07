import 'package:flutter/material.dart';

import '../../core/ui/ui.dart';
import '../../data/usuarios_repository.dart';
import '../../state/app_state.dart';

/// Cambio de contraseña y eliminación de la cuenta.
class AccountSecurityPage extends StatefulWidget {
  const AccountSecurityPage({super.key, required this.state});
  final AppState state;
  @override
  State<AccountSecurityPage> createState() => _AccountSecurityPageState();
}

class _AccountSecurityPageState extends State<AccountSecurityPage> {
  final _form = GlobalKey<FormState>();
  final _actual = TextEditingController();
  final _nueva = TextEditingController();
  final _confirmar = TextEditingController();
  bool _busy = false, _ver = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_actual, _nueva, _confirmar]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _cambiar() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.state.cambiarPassword(_actual.text, _nueva.text);
      if (!mounted) return;
      for (final c in [_actual, _nueva, _confirmar]) {
        c.clear();
      }
      avisar(context, 'Contraseña actualizada.');
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is CuentaException
              ? e.mensaje
              : 'No se pudo cambiar la contraseña. Inténtalo nuevamente.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _eliminar() async {
    final password = await showDialog<String>(
      context: context,
      builder: (_) => const _EliminarDialog(),
    );
    if (password == null || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final messenger = ScaffoldMessenger.of(context);
      final navigator = Navigator.of(context);
      await widget.state.eliminarCuenta(password);
      navigator.popUntil((r) => r.isFirst);
      messenger.showSnackBar(
        const SnackBar(content: Text('Tu cuenta fue eliminada.')),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e is CuentaException
              ? e.mensaje
              : 'No se pudo eliminar la cuenta. Inténtalo nuevamente.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    InputDecoration deco(String label) => InputDecoration(
      labelText: label,
      suffixIcon: IconButton(
        tooltip: _ver ? 'Ocultar contraseñas' : 'Mostrar contraseñas',
        onPressed: () => setState(() => _ver = !_ver),
        icon: Icon(
          _ver ? Icons.visibility_off_outlined : Icons.visibility_outlined,
        ),
      ),
    );
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('Seguridad de la cuenta')),
        body: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                children: [
                  Text('Cambiar contraseña', style: context.text.titleLarge),
                  const SizedBox(height: 4),
                  Text(
                    'Usa al menos 8 caracteres. Evita repetir contraseñas de otras apps.',
                    style: context.text.bodySmall,
                  ),
                  const SizedBox(height: 18),
                  TextFormField(
                    controller: _actual,
                    enabled: !_busy,
                    obscureText: !_ver,
                    autofillHints: const [AutofillHints.password],
                    decoration: deco('Contraseña actual'),
                    validator: (v) => (v ?? '').isEmpty
                        ? 'Ingresa tu contraseña actual'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _nueva,
                    enabled: !_busy,
                    obscureText: !_ver,
                    autofillHints: const [AutofillHints.newPassword],
                    decoration: deco('Nueva contraseña'),
                    validator: (v) => (v ?? '').length < 8
                        ? 'Usa al menos 8 caracteres'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _confirmar,
                    enabled: !_busy,
                    obscureText: !_ver,
                    decoration: deco('Confirmar nueva contraseña'),
                    validator: (v) => v != _nueva.text
                        ? 'Las contraseñas no coinciden'
                        : null,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: TextStyle(color: c.danger)),
                  ],
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: _busy ? null : _cambiar,
                    child: Text(
                      _busy ? 'Procesando…' : 'Actualizar contraseña',
                    ),
                  ),
                  const SizedBox(height: 40),
                  Text('Eliminar cuenta', style: context.text.titleLarge),
                  const SizedBox(height: 4),
                  Text(
                    'Se borran tus datos personales, favoritos, comentarios y '
                    'fotos. Tus solicitudes activas se cancelan y la otra parte '
                    'recibe un aviso. Esta acción no se puede deshacer.',
                    style: context.text.bodySmall,
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: c.danger,
                      side: BorderSide(color: c.danger.withValues(alpha: .4)),
                    ),
                    onPressed: _busy ? null : _eliminar,
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: const Text('Eliminar mi cuenta'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EliminarDialog extends StatefulWidget {
  const _EliminarDialog();
  @override
  State<_EliminarDialog> createState() => _EliminarDialogState();
}

class _EliminarDialogState extends State<_EliminarDialog> {
  final _password = TextEditingController();
  final _form = GlobalKey<FormState>();
  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AlertDialog(
      title: const Text('¿Eliminar tu cuenta?'),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Escribe tu contraseña para confirmar.'),
            const SizedBox(height: 16),
            TextFormField(
              key: const ValueKey('delete-password'),
              controller: _password,
              obscureText: true,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Contraseña'),
              validator: (v) =>
                  (v ?? '').isEmpty ? 'Ingresa tu contraseña' : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Conservar cuenta'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: c.danger,
            foregroundColor: c.surface,
            minimumSize: const Size(0, 44),
          ),
          onPressed: () {
            if (_form.currentState!.validate()) {
              Navigator.pop(context, _password.text);
            }
          },
          child: const Text('Eliminar'),
        ),
      ],
    );
  }
}
