/// Aviso local originado por una operación real dentro de esta demostración.
class Notificacion {
  const Notificacion({
    required this.id,
    required this.titulo,
    required this.mensaje,
    required this.fecha,
    this.solicitudId,
    this.leida = false,
  });

  final String id;
  final String titulo;
  final String mensaje;
  final DateTime fecha;
  final String? solicitudId;
  final bool leida;

  Notificacion copyWith({bool? leida}) => Notificacion(
    id: id,
    titulo: titulo,
    mensaje: mensaje,
    fecha: fecha,
    solicitudId: solicitudId,
    leida: leida ?? this.leida,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'titulo': titulo,
    'mensaje': mensaje,
    'fecha': fecha.toIso8601String(),
    'solicitudId': solicitudId,
    'leida': leida,
  };

  factory Notificacion.fromJson(Map<String, dynamic> json) => Notificacion(
    id: json['id'] as String,
    titulo: json['titulo'] as String,
    mensaje: json['mensaje'] as String,
    fecha: DateTime.parse(json['fecha'] as String),
    solicitudId: json['solicitudId'] as String?,
    leida: json['leida'] as bool? ?? false,
  );
}
