import 'package:flutter/material.dart';

import '../core/ui/ui.dart';
import '../models/servicio.dart';

/// Mosaico de categoría: icono teñido con el color del servicio y su nombre.
class ServiceCategoryCard extends StatelessWidget {
  const ServiceCategoryCard({
    super.key,
    required this.service,
    required this.onTap,
  });

  final Servicio service;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: service.nombre,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Radii.card),
          border: Border.all(color: c.line),
        ),
        child: Pressable(
          key: ValueKey('service-${service.id}'),
          onTap: onTap,
          color: c.surface,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconSquircle(icon: service.icono, color: service.color),
                const SizedBox(height: 10),
                Text(
                  service.nombre,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.labelMedium!.copyWith(
                    fontWeight: FontWeight.w600,
                    height: 1.2,
                    color: c.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
