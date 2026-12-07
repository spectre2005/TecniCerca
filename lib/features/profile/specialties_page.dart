import 'package:flutter/material.dart';

import '../../data/catalogo.dart';
import '../../state/app_state.dart';
import '../../models/usuario.dart';

class SpecialtiesPage extends StatefulWidget {
  const SpecialtiesPage({super.key, required this.state});
  final AppState state;
  @override
  State<SpecialtiesPage> createState() => _SpecialtiesPageState();
}

class _SpecialtiesPageState extends State<SpecialtiesPage> {
  late final _ids = widget.state.usuario!.especialidades.toSet();
  late final _profesion = TextEditingController(
    text: widget.state.usuario!.profesion,
  );
  bool get _ofrecer => widget.state.usuario!.rol == Rol.cliente;
  @override
  void dispose() {
    _profesion.dispose();
    super.dispose();
  }

  bool _saving = false;
  String? _error;
  Future<void> _guardar() async {
    if (_ids.isEmpty && _profesion.text.trim().isEmpty) {
      setState(
        () => _error = 'Selecciona una categoría o escribe tu profesión',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final ofrecer = _ofrecer;
      await widget.state.actualizarEspecialidades(
        _ids.toList(),
        profesion: _profesion.text,
        ofrecer: ofrecer,
      );
      if (mounted) {
        if (ofrecer) {
          Navigator.popUntil(context, (route) => route.isFirst);
        } else {
          Navigator.pop(context);
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'No se pudieron guardar las especialidades.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(_ofrecer ? 'Ofrecer mis servicios' : 'Mis especialidades'),
    ),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Elige los servicios que puedes atender. Los trabajos ya recibidos se conservarán.',
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _profesion,
          enabled: !_saving,
          maxLength: 100,
          decoration: const InputDecoration(
            labelText: 'Profesión u oficio',
            hintText: 'Ej. Tapicero, diseñador, instalador...',
          ),
          onChanged: (_) => setState(() {}),
        ),
        const Text(
          'Si no encuentras tu categoría, escribe tu profesión. Aparecerás en Otros profesionales y en la búsqueda por profesión.',
        ),
        for (final s in serviciosDisponibles)
          CheckboxListTile(
            value: _ids.contains(s.id),
            title: Text(s.nombre),
            secondary: Icon(s.icono),
            onChanged: _saving
                ? null
                : (v) => setState(() {
                    if (v == true) {
                      _ids.add(s.id);
                    } else {
                      _ids.remove(s.id);
                    }
                  }),
          ),
        if (_error != null) Text(_error!),
        FilledButton(
          onPressed: _saving ? null : _guardar,
          child: Text(_saving ? 'Guardando…' : 'Guardar especialidades'),
        ),
      ],
    ),
  );
}
