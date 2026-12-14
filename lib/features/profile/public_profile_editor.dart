import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/services/tecnico_photos.dart';
import '../../models/ficha_tecnico.dart';
import '../../models/horario_atencion.dart';
import '../../widgets/horario_editor.dart';
import '../../state/app_state.dart';
import '../../widgets/tecnico_avatar.dart';

class PublicProfileEditor extends StatefulWidget {
  const PublicProfileEditor({super.key, required this.state});
  final AppState state;
  @override
  State<PublicProfileEditor> createState() => _PublicProfileEditorState();
}

class _PublicProfileEditorState extends State<PublicProfileEditor> {
  final _photos = TecnicoPhotos();
  final _form = GlobalKey<FormState>();
  final _telefono = TextEditingController(),
      _whatsapp = TextEditingController(),
      _descripcion = TextEditingController(),
      _zona = TextEditingController(),
      _experiencia = TextEditingController(),
      _horario = TextEditingController(),
      _tarifa = TextEditingController(),
      _pie = TextEditingController();
  HorarioAtencion _agenda = const HorarioAtencion();
  bool _agendaEditada = false;
  Uint8List? _foto;
  List<FotoTrabajo> _trabajos = [];
  bool _loading = true, _busy = false, _loaded = false;
  String? _error;
  String get _recoveryKey =>
      'tecnicerca.foto.pendiente.${widget.state.usuario!.id}';
  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    for (final c in [
      _telefono,
      _whatsapp,
      _descripcion,
      _zona,
      _experiencia,
      _horario,
      _tarifa,
      _pie,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _cargar() async {
    try {
      final repo = widget.state.tecnicos!;
      final f = await repo.ficha(widget.state.usuario!.id);
      final fotos = await repo.fotos(widget.state.usuario!.id);
      if (!mounted) return;
      _telefono.text = f.telefono;
      _whatsapp.text = f.whatsapp;
      _descripcion.text = f.descripcion;
      _zona.text = f.zona;
      _experiencia.text = f.tecnico.experiencia;
      _horario.text = f.tecnico.horario;
      final t = f.tecnico.tarifa;
      _tarifa.text = t == null
          ? ''
          : t == t.roundToDouble()
          ? t.toStringAsFixed(0)
          : t.toStringAsFixed(2);
      _agenda = HorarioAtencion.parse(f.horarioJson);
      _foto = f.foto;
      _trabajos = fotos;
      _loaded = true;
      final prefs = await SharedPreferences.getInstance();
      final target = prefs.getString(_recoveryKey);
      if (target != null) {
        final recuperadas = await _photos.recuperar();
        if (recuperadas.isNotEmpty) {
          final bytes = await _photos.leer(recuperadas.first);
          if (target == 'perfil') {
            _foto = bytes;
          } else {
            await repo.agregarFoto(widget.state.usuario!, bytes, '');
            _trabajos = await repo.fotos(widget.state.usuario!.id);
          }
        }
        await prefs.remove(_recoveryKey);
      }
    } catch (_) {
      if (mounted) _error = 'No se pudo cargar el perfil. Vuelve a intentarlo.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<ImageSource?> _source() => showModalBottomSheet<ImageSource>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Elegir de la galería'),
            onTap: () => Navigator.pop(context, ImageSource.gallery),
          ),
          ListTile(
            leading: const Icon(Icons.camera_alt_outlined),
            title: const Text('Tomar una foto'),
            onTap: () => Navigator.pop(context, ImageSource.camera),
          ),
        ],
      ),
    ),
  );
  Future<void> _pick(bool perfil) async {
    final source = await _source();
    if (source == null || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_recoveryKey, perfil ? 'perfil' : 'trabajo');
      final bytes = await _photos.seleccionar(source, perfil: perfil);
      if (bytes != null) {
        if (perfil) {
          if (mounted) setState(() => _foto = bytes);
        } else {
          await widget.state.tecnicos!.agregarFoto(
            widget.state.usuario!,
            bytes,
            _pie.text,
          );
          _pie.clear();
          final fotos = await widget.state.tecnicos!.fotos(
            widget.state.usuario!.id,
          );
          if (mounted) setState(() => _trabajos = fotos);
        }
      }
      await prefs.remove(_recoveryKey);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'No se pudo añadir la foto. Revisa los permisos de cámara o galería y usa una imagen de menos de 1.5 MB.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  double? get _valorTarifa =>
      double.tryParse(_tarifa.text.trim().replaceAll(',', '.'));

  Future<void> _guardar() async {
    if (!_form.currentState!.validate() || _agenda.error != null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.state.tecnicos!.guardarFicha(
        widget.state.usuario!,
        telefono: _telefono.text.trim(),
        whatsapp: _whatsapp.text.trim(),
        descripcion: _descripcion.text,
        zona: _zona.text,
        experiencia: _experiencia.text,
        horario: _agendaEditada ? _agenda.resumen : _horario.text,
        horarioJson: _agendaEditada ? _agenda.toJson() : null,
        foto: _foto,
        tarifa: _valorTarifa,
      );
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'No se pudo guardar. Revisa los datos e inténtalo nuevamente.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _eliminarFoto(int id) async {
    setState(() => _busy = true);
    try {
      await widget.state.tecnicos!.eliminarFoto(widget.state.usuario!, id);
      final fotos = await widget.state.tecnicos!.fotos(
        widget.state.usuario!.id,
      );
      if (mounted) setState(() => _trabajos = fotos);
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo eliminar la foto.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('Mi perfil público')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : !_loaded
          ? Center(
              child: FilledButton(
                onPressed: () => setState(() {
                  _loading = true;
                  _cargar();
                }),
                child: const Text('Reintentar carga del perfil'),
              ),
            )
          : Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (_error != null)
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  Center(
                    child: TecnicoAvatar(
                      nombre: widget.state.usuario!.nombre,
                      foto: _foto,
                      radius: 55,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _busy ? null : () => _pick(true),
                    icon: const Icon(Icons.add_a_photo_outlined),
                    label: const Text('Cambiar foto de perfil'),
                  ),
                  if (_foto != null)
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() => _foto = null),
                      child: const Text('Quitar foto de perfil'),
                    ),
                  const Text(
                    'Estos datos se mostrarán a los clientes. Tu dirección privada no se publica.',
                  ),
                  const SizedBox(height: 20),
                  for (final item in [
                    (_zona, 'Distrito o zona de atención', 150),
                    (_telefono, 'Teléfono con código de país', 16),
                    (
                      _whatsapp,
                      'WhatsApp (opcional; usa el teléfono si está vacío)',
                      16,
                    ),
                    (_descripcion, 'Descripción de tus servicios', 2000),
                    (_experiencia, 'Experiencia y detalles', 200),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: TextFormField(
                        controller: item.$1,
                        enabled: !_busy,
                        maxLength: item.$3,
                        minLines: item.$1 == _descripcion ? 3 : 1,
                        maxLines: item.$1 == _descripcion ? 6 : 2,
                        keyboardType:
                            item.$1 == _telefono || item.$1 == _whatsapp
                            ? TextInputType.phone
                            : TextInputType.text,
                        decoration: InputDecoration(
                          labelText: item.$2,
                          hintText: item.$1 == _telefono || item.$1 == _whatsapp
                              ? '+51987654321'
                              : null,
                        ),
                        validator: (v) =>
                            (item.$1 == _telefono || item.$1 == _whatsapp) &&
                                (v ?? '').trim().isNotEmpty &&
                                !RegExp(r'^\+[1-9][0-9]{6,14}$')
                                    .hasMatch(v!.trim())
                            ? 'Usa + y el código de país, sin espacios'
                            : null,
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: TextFormField(
                      key: const ValueKey('tarifa-visita'),
                      controller: _tarifa,
                      enabled: !_busy,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Tarifa de visita o diagnóstico (opcional)',
                        prefixText: 'S/ ',
                        helperText: 'Se muestra como «Visita desde S/ X». El precio final lo acuerdas con el cliente.',
                        helperMaxLines: 2,
                      ),
                      validator: (v) {
                        if ((v ?? '').trim().isEmpty) return null;
                        final n = _valorTarifa;
                        return n == null || n <= 0 || n > 100000
                            ? 'Ingresa un monto válido'
                            : null;
                      },
                    ),
                  ),
                  HorarioEditor(
                    value: _agenda,
                    enabled: !_busy,
                    onChanged: (h) => setState(() {
                      _agenda = h;
                      _agendaEditada = true;
                    }),
                  ),
                  if (!_agendaEditada &&
                      _agenda.turnos.isEmpty &&
                      _horario.text.isNotEmpty)
                    Text(
                      'Horario anterior: ${_horario.text}. Selecciona turnos para actualizarlo.',
                    ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _busy ? null : _guardar,
                    child: Text(
                      _busy ? 'Procesando…' : 'Guardar perfil público',
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    'Fotos de mis trabajos',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Las fotos de trabajos se guardan al añadirlas. Puedes subir hasta 12 fotos.',
                  ),
                  TextField(
                    controller: _pie,
                    enabled: !_busy,
                    maxLength: 200,
                    decoration: const InputDecoration(
                      labelText: 'Descripción de la próxima foto (opcional)',
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: _busy || _trabajos.length >= 12
                        ? null
                        : () => _pick(false),
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    label: const Text('Añadir foto de trabajo'),
                  ),
                  for (final f in _trabajos)
                    Card(
                      child: Column(
                        children: [
                          Image.memory(
                            f.imagen,
                            height: 190,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (_, e, s) => const SizedBox(
                              height: 100,
                              child: Icon(Icons.broken_image_outlined),
                            ),
                          ),
                          ListTile(
                            title: Text(
                              f.descripcion.isEmpty
                                  ? 'Foto de trabajo'
                                  : f.descripcion,
                            ),
                            trailing: IconButton(
                              tooltip: 'Eliminar foto',
                              onPressed: _busy
                                  ? null
                                  : () => _eliminarFoto(f.id),
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
    ),
  );
}
