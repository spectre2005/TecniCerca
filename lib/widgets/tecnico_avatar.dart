import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/ui/ui.dart';

class TecnicoAvatar extends StatelessWidget {
  const TecnicoAvatar({
    super.key,
    required this.nombre,
    this.foto,
    this.radius = 28,
  });
  final String nombre;
  final Uint8List? foto;
  final double radius;

  String get _iniciales {
    final partes = nombre
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty && p != '(Demo)')
        .take(2)
        .map((p) => p.substring(0, 1).toUpperCase())
        .join();
    return partes.isEmpty ? '?' : partes;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: 'Foto de $nombre',
      image: true,
      excludeSemantics: true,
      child: Container(
        width: radius * 2,
        height: radius * 2,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: c.accentSoft,
          border: Border.all(color: c.line),
        ),
        clipBehavior: Clip.antiAlias,
        alignment: Alignment.center,
        child: foto == null
            ? Text(
                _iniciales,
                style: TextStyle(
                  fontSize: radius * .62,
                  fontWeight: FontWeight.w700,
                  color: c.accentInk,
                ),
              )
            : Image.memory(
                foto!,
                width: radius * 2,
                height: radius * 2,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, e, s) =>
                    Icon(Icons.person_outline_rounded, color: c.accentInk),
              ),
      ),
    );
  }
}
