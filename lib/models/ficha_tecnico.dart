import 'dart:typed_data';

import 'tecnico.dart';

class FichaTecnico {
  const FichaTecnico({
    required this.tecnico,
    required this.correo,
    this.telefono = '',
    this.whatsapp = '',
    this.descripcion = '',
    this.zona = '',
    this.foto,
    this.profesion = '',
    this.horarioJson = '[]',
    this.disponible = true,
  });
  final bool disponible;
  final Tecnico tecnico;
  final String correo, telefono, whatsapp, descripcion, zona;
  final String profesion, horarioJson;
  final Uint8List? foto;
}

class FotoTrabajo {
  const FotoTrabajo({
    required this.id,
    required this.imagen,
    required this.descripcion,
  });
  final int id;
  final Uint8List imagen;
  final String descripcion;
}

class ComentarioTecnico {
  const ComentarioTecnico({
    required this.clienteId,
    required this.nombre,
    required this.texto,
    required this.fecha,
  });
  final int clienteId;
  final String nombre, texto;
  final DateTime fecha;
}

/// Valoración de un trabajo finalizado; solo la deja el cliente que lo pidió.
class Valoracion {
  const Valoracion({
    required this.trabajoId,
    required this.nombre,
    required this.estrellas,
    required this.comentario,
    required this.fecha,
    this.servicio = '',
  });
  final String trabajoId, nombre, comentario, servicio;
  final int estrellas;
  final DateTime fecha;
}

/// Promedio y cantidad de valoraciones de un técnico.
class ResumenValoraciones {
  const ResumenValoraciones(this.promedio, this.total);
  static const vacio = ResumenValoraciones(0, 0);
  final double promedio;
  final int total;
}
