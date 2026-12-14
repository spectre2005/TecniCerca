import 'package:flutter/material.dart';

import 'dart:typed_data';

/// Perfil de demostración asociado explícitamente a uno o varios servicios.
class Tecnico {
  const Tecnico({
    required this.id,
    required this.nombre,
    required this.especialidad,
    required this.experiencia,
    required this.horario,
    required this.calificacion,
    required this.icono,
    required this.color,
    required this.servicioIds,
    this.foto,
    this.opiniones = 0,
    this.disponible = true,
    this.zona = '',
    this.latitud,
    this.longitud,
    this.tarifa,
  });

  /// Precio de visita o diagnóstico («desde S/ X»), si el técnico lo publica.
  final double? tarifa;

  /// Punto aproximado (~1 km) de la zona de atención, nunca el domicilio exacto.
  final double? latitud, longitud;

  /// Zona de atención pública (no es la dirección privada).
  final String zona;

  final Uint8List? foto;

  /// Cantidad de valoraciones verificadas que respaldan [calificacion].
  final int opiniones;

  /// Falso cuando el técnico pausó la recepción de nuevas solicitudes.
  final bool disponible;
  final String id;
  final String nombre;
  final String especialidad;
  final String experiencia;
  final String horario;
  final double calificacion;
  final IconData icono;
  final Color color;
  final List<String> servicioIds;

  Map<String, dynamic> toJson() => {
    'id': id,
    'nombre': nombre,
    'especialidad': especialidad,
    'servicioIds': servicioIds,
  };
  factory Tecnico.fromJson(Map<String, dynamic> json) => Tecnico(
    id: json['id'] as String,
    nombre: json['nombre'] as String,
    especialidad: json['especialidad'] as String,
    servicioIds: List<String>.from(json['servicioIds'] as List),
    experiencia: '',
    horario: '',
    calificacion: 0,
    icono: Icons.handyman,
    color: const Color(0xFF238F78),
  );

  String get iniciales => nombre
      .trim()
      .split(RegExp(r'\s+'))
      .where((parte) => parte.isNotEmpty)
      .take(2)
      .map((parte) => parte.substring(0, 1).toUpperCase())
      .join();
}
