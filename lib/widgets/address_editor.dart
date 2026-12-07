import 'package:flutter/material.dart';

import '../core/ui/ui.dart';

import '../state/app_state.dart';

/// La misma dirección se usa al explorar y al solicitar cualquier servicio.
Future<void> editarDireccion(BuildContext context, AppState state) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _AddressEditor(state: state),
  );
}

class _AddressEditor extends StatefulWidget {
  const _AddressEditor({required this.state});

  final AppState state;

  @override
  State<_AddressEditor> createState() => _AddressEditorState();
}

class _AddressEditorState extends State<_AddressEditor> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.state.direccionPrincipal);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.state.guardarDireccion(_controller.text.trim());
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'No se pudo guardar la dirección. Inténtalo nuevamente.';
        });
      }
      return;
    }
    // Al deslizar para cerrar, la ruta permanece montada durante la animación.
    // No debemos cerrar la pantalla anterior si termina el guardado entonces.
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    if (widget.state.errorPersistencia != null) {
      setState(() {
        _saving = false;
        _error = widget.state.errorPersistencia;
      });
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        MediaQuery.viewInsetsOf(context).bottom + 28,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Tu dirección de servicio', style: context.text.headlineSmall),
            const SizedBox(height: 8),
            Text(
              'Guárdala una vez y la usaremos en tus próximas solicitudes.',
              style: context.text.bodyMedium!.copyWith(
                color: context.colors.muted,
              ),
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _controller,
              enabled: !_saving,
              autofocus: true,
              minLines: 2,
              maxLines: 3,
              maxLength: 220,
              textCapitalization: TextCapitalization.sentences,
              autofillHints: const [AutofillHints.fullStreetAddress],
              decoration: const InputDecoration(
                labelText: 'Dirección y distrito',
                hintText: 'Ej. Av. Arequipa 123, departamento 201, Lima',
                alignLabelWithHint: true,
                prefixIcon: Icon(Icons.location_on_outlined),
                errorMaxLines: 3,
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Escribe la dirección donde necesitas el servicio.';
                }
                return null;
              },
            ),
            const SizedBox(height: 8),
            Text(
              'Las solicitudes ya registradas conservarán su dirección original.',
              style: context.text.bodySmall,
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: context.colors.danger)),
            ],
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check_rounded),
                label: Text(_saving ? 'Guardando…' : 'Guardar dirección'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
