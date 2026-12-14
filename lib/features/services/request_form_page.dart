import 'package:flutter/material.dart';

import 'package:flutter/services.dart';

import 'package:latlong2/latlong.dart';

import '../../core/format.dart';
import '../../core/geo.dart';
import '../../core/ui/ui.dart';
import '../../models/servicio.dart';
import '../../models/tecnico.dart';
import '../../state/app_state.dart';
import '../../widgets/mapa/punto_editor.dart';

class RequestFormPage extends StatefulWidget {
  const RequestFormPage({
    super.key,
    required this.state,
    required this.servicio,
    required this.tecnico,
    this.problema,
  });
  final AppState state;
  final Servicio servicio;
  final Tecnico tecnico;
  final String? problema;
  @override
  State<RequestFormPage> createState() => _RequestFormPageState();
}

class _RequestFormPageState extends State<RequestFormPage> {
  final _form = GlobalKey<FormState>();
  late final _address = TextEditingController(
    text: widget.state.direccionPrincipal,
  );
  final _details = TextEditingController();
  final _oferta = TextEditingController();
  double? get _valorOferta =>
      double.tryParse(_oferta.text.trim().replaceAll(',', '.'));
  late String? _problem = widget.problema;
  bool _saving = false;

  /// Punto GPS que recibirá el técnico. Parte del guardado en el perfil.
  late LatLng? _punto = Geo.punto(
    widget.state.usuario?.latitud,
    widget.state.usuario?.longitud,
  );
  bool _revisarPin = false;

  /// Día preferido (null = lo antes posible) y franja horaria.
  DateTime? _dia;
  String _franja = 'Por la mañana';
  static const _franjas = ['Por la mañana', 'Por la tarde', 'Por la noche'];
  bool _showProblemError = false;

  @override
  void dispose() {
    _address.dispose();
    _details.dispose();
    _oferta.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() => _showProblemError = _problem == null);
    if (!_form.currentState!.validate() || _problem == null) return;
    setState(() => _saving = true);
    final details = _details.text.trim();
    final problem = _problem == 'Otro problema'
        ? details
        : '$_problem${details.isEmpty ? '' : ': $details'}';
    try {
      await widget.state.crearSolicitud(
        servicio: widget.servicio,
        tecnico: widget.tecnico,
        problema: problem,
        direccion: _address.text.trim(),
        fechaPreferida: _dia,
        franja: _dia == null ? 'Lo antes posible' : _franja,
        latitud: _punto?.latitude,
        longitud: _punto?.longitude,
        usarGpsGuardado: false,
        ofertaCliente: _oferta.text.trim().isEmpty ? null : _valorOferta,
      );
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      avisar(
        context,
        widget.state.errorPersistencia ??
            'Solicitud registrada. Puedes verla en Mis solicitudes.',
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      avisar(
        context,
        e is StateError && e.message.contains('no recibe')
            ? 'Este técnico pausó las solicitudes nuevas. Elige a otro especialista.'
            : 'No se pudo registrar. Revisa los datos e inténtalo otra vez.',
      );
    }
  }

  List<DateTime?> get _dias {
    final hoy = DateTime.now();
    return [
      null,
      for (var i = 0; i < 7; i++) DateTime(hoy.year, hoy.month, hoy.day + i),
    ];
  }

  String _etiquetaDia(DateTime? d) {
    if (d == null) return 'Lo antes posible';
    final texto = Formato.dia(d);
    if (texto == 'Hoy' || texto == 'Mañana') return texto;
    const dias = ['lun', 'mar', 'mié', 'jue', 'vie', 'sáb', 'dom'];
    return '${dias[d.weekday - 1]} ${d.day}';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        appBar: AppBar(title: const Text('Confirma tu solicitud')),
        body: Form(
          key: _form,
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Ya casi está.',
                            style: context.text.headlineLarge,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Revisa el problema, cuándo te viene bien y la dirección de atención.',
                            style: context.text.bodyMedium!.copyWith(
                              color: c.muted,
                            ),
                          ),
                          const SizedBox(height: 20),
                          SurfaceCard(
                            child: Row(
                              children: [
                                IconSquircle(
                                  icon: widget.servicio.icono,
                                  color: widget.servicio.color,
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        widget.servicio.nombre,
                                        style: context.text.titleMedium,
                                      ),
                                      Text(
                                        'Atiende ${widget.tecnico.nombre}',
                                        style: context.text.bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 28),
                          Text(
                            '¿Qué problema tienes?',
                            style: context.text.titleLarge,
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: widget.servicio.problemas
                                .map(
                                  (problem) => ChoiceChip(
                                    label: Text(problem),
                                    selected: _problem == problem,
                                    onSelected: _saving
                                        ? null
                                        : (_) => setState(() {
                                            _problem = problem;
                                            _showProblemError = false;
                                          }),
                                  ),
                                )
                                .toList(),
                          ),
                          if (_showProblemError)
                            Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Text(
                                'Selecciona un problema para continuar.',
                                style: TextStyle(color: c.danger),
                              ),
                            ),
                          const SizedBox(height: 18),
                          TextFormField(
                            key: const ValueKey('request-details'),
                            controller: _details,
                            enabled: !_saving,
                            minLines: 3,
                            maxLines: 5,
                            maxLength: 500,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: InputDecoration(
                              labelText: _problem == 'Otro problema'
                                  ? 'Describe el problema'
                                  : 'Detalles adicionales (opcional)',
                              alignLabelWithHint: true,
                            ),
                            validator: (value) =>
                                _problem == 'Otro problema' &&
                                    (value == null || value.trim().isEmpty)
                                ? 'Cuéntanos qué necesitas reparar.'
                                : null,
                          ),
                          const SizedBox(height: 20),
                          Text(
                            '¿Cuándo te viene bien?',
                            style: context.text.titleLarge,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'El técnico confirmará la hora al aceptar.',
                            style: context.text.bodySmall,
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 44,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: _dias.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (context, i) {
                                final d = _dias[i];
                                return ChoiceChip(
                                  key: ValueKey('visit-day-$i'),
                                  label: Text(_etiquetaDia(d)),
                                  selected: _dia == d,
                                  onSelected: _saving
                                      ? null
                                      : (_) => setState(() => _dia = d),
                                );
                              },
                            ),
                          ),
                          AnimatedSize(
                            duration: Motion.state,
                            curve: Motion.curve,
                            alignment: Alignment.topCenter,
                            child: _dia == null
                                ? const SizedBox(width: double.infinity)
                                : Padding(
                                    padding: const EdgeInsets.only(top: 12),
                                    child: SegmentedButton<String>(
                                      showSelectedIcon: false,
                                      segments: [
                                        for (final f in _franjas)
                                          ButtonSegment(
                                            value: f,
                                            label: Text(
                                              f.replaceFirst('Por la ', ''),
                                            ),
                                          ),
                                      ],
                                      selected: {_franja},
                                      onSelectionChanged: _saving
                                          ? null
                                          : (v) => setState(
                                              () => _franja = v.first,
                                            ),
                                    ),
                                  ),
                          ),
                          const SizedBox(height: 24),
                          Text(
                            '¿Cuánto ofreces pagar?',
                            style: context.text.titleLarge,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.tecnico.tarifa == null
                                ? 'Opcional. Si el técnico pide otro monto, tú decides si lo aceptas antes de la visita.'
                                : '${widget.tecnico.nombre} cobra visita desde ${Formato.monto(widget.tecnico.tarifa!)}. Si pide otro monto, tú decides si lo aceptas.',
                            style: context.text.bodySmall,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            key: const ValueKey('request-offer'),
                            controller: _oferta,
                            enabled: !_saving,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9.,]'),
                              ),
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Tu oferta (opcional)',
                              prefixText: 'S/ ',
                              prefixIcon: Icon(Icons.payments_outlined),
                            ),
                            validator: (v) {
                              if ((v ?? '').trim().isEmpty) return null;
                              final n = _valorOferta;
                              return n == null || n <= 0 || n > 1000000
                                  ? 'Ingresa un monto válido'
                                  : null;
                            },
                          ),
                          const SizedBox(height: 24),
                          Text(
                            '¿Dónde será la visita?',
                            style: context.text.titleLarge,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            key: const ValueKey('request-address'),
                            controller: _address,
                            enabled: !_saving,
                            maxLength: 220,
                            autofillHints: const [
                              AutofillHints.fullStreetAddress,
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Dirección de atención',
                              hintText:
                                  'Ej. Av. Larco 345, dpto 201, Miraflores',
                              helperText: 'Con «Usar mi ubicación actual» se completa sola.',
                              prefixIcon: Icon(Icons.location_on_outlined),
                            ),
                            onChanged: (_) {
                              // Completar el dpto no borra el pin: solo se
                              // pide revisarlo en el mini mapa.
                              if (_punto != null && !_revisarPin) {
                                setState(() => _revisarPin = true);
                              }
                            },
                            validator: (value) =>
                                value == null || value.trim().isEmpty
                                ? 'Ingresa la dirección o usa tu ubicación actual.'
                                : null,
                          ),
                          if (_revisarPin && _punto != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                'Editaste la dirección: revisa que el pin siga en la puerta correcta.',
                                style: context.text.bodySmall,
                              ),
                            ),
                          PuntoEditor(
                            punto: _punto,
                            enabled: !_saving,
                            onChanged: (p) => setState(() {
                              _punto = p;
                              _revisarPin = false;
                            }),
                            onDireccion: (texto) => setState(() {
                              _address.text = texto;
                              _revisarPin = false;
                            }),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'La dirección y el punto se guardan para tus próximas solicitudes. El técnico verá el punto exacto cuando acepte el trabajo.',
                            style: context.text.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              BottomBarFrame(
                child: Container(
                  width: double.infinity,
                  color: c.surface,
                  padding: EdgeInsets.fromLTRB(
                    20,
                    12,
                    20,
                    12 + MediaQuery.paddingOf(context).bottom,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FilledButton.icon(
                            key: const ValueKey('submit-request'),
                            onPressed: _saving ? null : _submit,
                            icon: _saving
                                ? SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: c.muted,
                                    ),
                                  )
                                : const Icon(
                                    Icons.check_circle_outline_rounded,
                                  ),
                            label: Text(
                              _saving ? 'Guardando…' : 'Enviar solicitud',
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Tu solicitud llegará a la cuenta del técnico en este dispositivo.',
                            textAlign: TextAlign.center,
                            style: context.text.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
