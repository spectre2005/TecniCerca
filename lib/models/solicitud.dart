import 'servicio.dart';
import 'tecnico.dart';

/// Conserva la dirección usada al solicitar, aunque luego cambie la principal.
class Solicitud {
  const Solicitud({
    required this.id,
    required this.servicio,
    required this.tecnico,
    required this.problema,
    required this.direccion,
    required this.fecha,
    this.estado = 'Pendiente',
    this.clienteNombre = '',
    this.motivoCancelacion = '',
    this.latitud,
    this.longitud,
    this.fechaPreferida,
    this.franja = '',
    this.presupuesto,
    this.ofertaCliente,
    this.precioAcordado = false,
    this.notaTecnico = '',
    this.valoracion,
    this.fechasEstado = const {},
  });

  final String id;
  final Servicio servicio;
  final Tecnico tecnico;
  final String problema;
  final String direccion;
  final DateTime fecha;
  final String estado;
  final String clienteNombre;
  final String motivoCancelacion;
  final double? latitud, longitud;

  /// Día en que el cliente prefiere la visita y franja horaria elegida.
  final DateTime? fechaPreferida;
  final String franja;

  /// Monto estimado y mensaje que el técnico envía al aceptar.
  final double? presupuesto;

  /// Lo que el cliente ofreció pagar al pedir el servicio (opcional).
  final double? ofertaCliente;

  /// True cuando ambos aceptaron [presupuesto]: el técnico al proponerlo y
  /// el cliente al confirmarlo (o porque coincide con su oferta).
  final bool precioAcordado;

  /// El técnico propuso un precio distinto y falta la respuesta del cliente.
  bool get precioPendiente =>
      estado == 'Aceptada' && presupuesto != null && !precioAcordado;
  final String notaTecnico;

  /// Estrellas que el cliente dio al trabajo finalizado, si ya lo valoró.
  final int? valoracion;

  /// Momento en que se alcanzó cada estado (Aceptada, Finalizada…).
  final Map<String, DateTime> fechasEstado;

  bool get activa => estado == 'Pendiente' || estado == 'Aceptada';

  String get visitaPreferida => fechaPreferida == null
      ? franja
      : [
          '${fechaPreferida!.day.toString().padLeft(2, '0')}/'
              '${fechaPreferida!.month.toString().padLeft(2, '0')}/'
              '${fechaPreferida!.year}',
          if (franja.isNotEmpty) franja.toLowerCase(),
        ].join(', ');

  Solicitud copyWith({String? estado, String? motivoCancelacion}) => Solicitud(
    id: id,
    servicio: servicio,
    tecnico: tecnico,
    problema: problema,
    direccion: direccion,
    fecha: fecha,
    estado: estado ?? this.estado,
    clienteNombre: clienteNombre,
    motivoCancelacion: motivoCancelacion ?? this.motivoCancelacion,
    latitud: latitud,
    longitud: longitud,
    fechaPreferida: fechaPreferida,
    franja: franja,
    presupuesto: presupuesto,
    ofertaCliente: ofertaCliente,
    precioAcordado: precioAcordado,
    notaTecnico: notaTecnico,
    valoracion: valoracion,
    fechasEstado: fechasEstado,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'servicioId': servicio.id,
    'tecnicoId': tecnico.id,
    'tecnico': tecnico.toJson(),
    'clienteNombre': clienteNombre,
    'problema': problema,
    'direccion': direccion,
    'fecha': fecha.toIso8601String(),
    'estado': estado,
    'motivoCancelacion': motivoCancelacion,
    'latitud': latitud,
    'longitud': longitud,
    if (fechaPreferida != null)
      'fechaPreferida': fechaPreferida!.toIso8601String(),
    if (franja.isNotEmpty) 'franja': franja,
    'presupuesto': ?presupuesto,
    'ofertaCliente': ?ofertaCliente,
    if (precioAcordado) 'precioAcordado': true,
    if (notaTecnico.isNotEmpty) 'notaTecnico': notaTecnico,
    if (fechasEstado.isNotEmpty)
      'fechasEstado': {
        for (final e in fechasEstado.entries) e.key: e.value.toIso8601String(),
      },
  };
}
