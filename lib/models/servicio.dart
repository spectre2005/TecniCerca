import 'package:flutter/material.dart';

/// Un servicio del catálogo local y sus motivos de consulta más habituales.
class Servicio {
  const Servicio({
    required this.id,
    required this.nombre,
    required this.descripcion,
    required this.icono,
    required this.color,
    required this.categoria,
    required this.problemas,
  });

  final String id;
  final String nombre;
  final String descripcion;
  final IconData icono;
  final Color color;
  final String categoria;
  final List<String> problemas;
}
