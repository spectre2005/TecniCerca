import 'package:flutter/material.dart';

import '../../core/geo.dart';
import '../../data/usuarios_repository.dart';
import '../../state/app_state.dart';
import '../../widgets/mapa/punto_editor.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({
    super.key,
    required this.state,
    this.direccion = false,
  });
  final AppState state;
  final bool direccion;
  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _form = GlobalKey<FormState>();
  late final _nombre = TextEditingController(
    text: widget.state.usuario!.nombre,
  );
  late final _apellido = TextEditingController(
    text: widget.state.usuario!.apellido,
  );
  late final _correo = TextEditingController(
    text: widget.state.usuario!.correo,
  );
  late final _direccion = TextEditingController(
    text: widget.state.usuario!.direccion,
  );
  late double? _lat = widget.state.usuario!.latitud,
      _lon = widget.state.usuario!.longitud;
  bool _busy = false;
  bool _cambioDireccion = false;
  String? _error;
  @override
  void dispose() {
    for (final c in [_nombre, _apellido, _correo, _direccion]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Rellena la dirección con la calle y el distrito del punto elegido.
  void _completar(String texto) {
    final anterior = _direccion.text;
    setState(() {
      _direccion.text = texto;
      _cambioDireccion = false;
    });
    if (anterior.trim().isNotEmpty && anterior.trim() != texto) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Dirección completada. Agrega el dpto o piso si falta.',
          ),
          action: SnackBarAction(
            label: 'Deshacer',
            onPressed: () => setState(() => _direccion.text = anterior),
          ),
        ),
      );
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.state.actualizarPerfil(
        nombre: _nombre.text,
        apellido: _apellido.text,
        correo: _correo.text,
        direccion: _direccion.text,
        latitud: _lat,
        longitud: _lon,
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(
          () => _error = e is CuentaException
              ? e.mensaje
              : 'No se pudo guardar el perfil. Inténtalo nuevamente.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(
        title: Text(widget.direccion ? 'Mi dirección' : 'Mis datos'),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            for (final entry in [
              if (!widget.direccion) ...[
                (_nombre, 'Nombre'),
                (_apellido, 'Apellido'),
                (_correo, 'Correo electrónico'),
              ],
              if (widget.direccion) (_direccion, 'Dirección y distrito'),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: TextFormField(
                  controller: entry.$1,
                  enabled: !_busy,
                  keyboardType: entry.$1 == _correo
                      ? TextInputType.emailAddress
                      : TextInputType.text,
                  decoration: InputDecoration(labelText: entry.$2),
                  onChanged: entry.$1 == _direccion
                      // Agregar «dpto 201» no debe borrar el pin; solo se
                      // pide revisarlo en el mini mapa.
                      ? (_) {
                          if (_lat != null && !_cambioDireccion) {
                            setState(() => _cambioDireccion = true);
                          }
                        }
                      : null,
                  validator: entry.$1 == _correo
                      ? UsuariosRepository.validarCorreo
                      : (v) => v == null || v.trim().isEmpty
                            ? 'Campo obligatorio'
                            : null,
                ),
              ),
            if (widget.direccion) ...[
              Text(
                'Marca el punto exacto de la puerta: con tu ubicación actual si estás allí, o moviendo el mapa. Al solicitar un servicio, el especialista lo verá en el mapa cuando acepte el trabajo.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              PuntoEditor(
                punto: Geo.punto(_lat, _lon),
                enabled: !_busy,
                onChanged: (p) => setState(() {
                  _lat = p?.latitude;
                  _lon = p?.longitude;
                  _cambioDireccion = false;
                }),
                onDireccion: _completar,
              ),
              if (_cambioDireccion)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Editaste la dirección: revisa que el pin del mapa siga en tu puerta.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              const SizedBox(height: 16),
            ],
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(_busy ? 'Procesando…' : 'Guardar cambios'),
            ),
          ],
        ),
      ),
    ),
  );
}
