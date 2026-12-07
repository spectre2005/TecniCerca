import 'package:flutter/material.dart';

import '../../core/services/location_service.dart';
import '../../data/usuarios_repository.dart';
import '../../state/app_state.dart';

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
  String? _error;
  @override
  void dispose() {
    for (final c in [_nombre, _apellido, _correo, _direccion]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _gps() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final p = await LocationService().capturar();
      if (!mounted) return;
      setState(() {
        _lat = p.latitude;
        _lon = p.longitude;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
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
                      ? (_) => setState(() {
                          _lat = null;
                          _lon = null;
                        })
                      : null,
                  validator: entry.$1 == _correo
                      ? UsuariosRepository.validarCorreo
                      : (v) => v == null || v.trim().isEmpty
                            ? 'Campo obligatorio'
                            : null,
                ),
              ),
            if (widget.direccion) ...[
              const Text(
                'Captura el GPS cuando estés en la dirección de atención. Al solicitar un servicio, el especialista recibirá este punto para verlo en el mapa. Si cambias la dirección, vuelve a capturarlo.',
              ),
              if (_lat != null)
                Text(
                  'Ubicación: ${_lat!.toStringAsFixed(6)}, ${_lon!.toStringAsFixed(6)}',
                ),
              OutlinedButton.icon(
                onPressed: _busy ? null : _gps,
                icon: const Icon(Icons.my_location),
                label: const Text('Usar mi ubicación actual'),
              ),
              if (_lat != null)
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          _lat = null;
                          _lon = null;
                        }),
                  child: const Text('Quitar ubicación'),
                ),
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
