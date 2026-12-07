import 'package:flutter/material.dart';

import '../core/ui/ui.dart';
import '../models/ficha_tecnico.dart';
import '../state/app_state.dart';
import 'favorite_button.dart';
import 'tecnico_avatar.dart';

/// Fila de especialista usada en Favoritos y Explorar perfiles.
class TecnicoRow extends StatelessWidget {
  const TecnicoRow({
    super.key,
    required this.ficha,
    required this.state,
    required this.onTap,
  });
  final FichaTecnico ficha;
  final AppState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = ficha.tecnico;
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SurfaceCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
        child: Row(
          children: [
            TecnicoAvatar(nombre: t.nombre, foto: ficha.foto, radius: 24),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.nombre, style: context.text.titleSmall),
                  const SizedBox(height: 2),
                  Text(
                    t.especialidad,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall,
                  ),
                  if (t.opiniones > 0 || !ficha.disponible) ...[
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (t.opiniones > 0)
                          RatingStars(
                            promedio: t.calificacion,
                            total: t.opiniones,
                            size: 14,
                          ),
                        if (!ficha.disponible)
                          Text(
                            'En pausa',
                            style: context.text.labelSmall!.copyWith(
                              color: c.warning,
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            FavoriteButton(state: state, tecnicoId: t.id),
          ],
        ),
      ),
    );
  }
}
