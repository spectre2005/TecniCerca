import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/ui/ui.dart';
import '../models/solicitud.dart';

class ServiceLocationCard extends StatelessWidget {
  const ServiceLocationCard({super.key, required this.request});

  final Solicitud request;

  Future<void> _abrir(BuildContext context) async {
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': '${request.latitud},${request.longitud}',
    });
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // Conserva las coordenadas en pantalla si no hay una app disponible.
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No se pudo abrir el mapa. Puedes copiar las coordenadas.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final gps = request.latitud != null && request.longitud != null;
    final coordenadas = gps
        ? '${request.latitud!.toStringAsFixed(6)}, ${request.longitud!.toStringAsFixed(6)}'
        : '';
    final c = context.colors;
    return Container(
      key: const ValueKey('service-location'),
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconSquircle(icon: Icons.location_on_rounded, size: 34),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Ubicación del servicio',
                  style: context.text.titleSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(request.direccion, style: context.text.bodyLarge),
          const SizedBox(height: 6),
          Text(
            style: context.text.bodySmall,
            gps
                ? 'Punto GPS compartido por el cliente al crear esta solicitud.'
                : 'El cliente no adjuntó un punto GPS a esta solicitud. Coordina la ubicación con él.',
          ),
          if (gps) ...[
            const SizedBox(height: 8),
            SelectableText(
              coordenadas,
              style: context.text.labelMedium!.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: () => _abrir(context),
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('Ver punto en el mapa'),
                ),
                TextButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: coordenadas));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Coordenadas copiadas')),
                      );
                    }
                  },
                  icon: const Icon(Icons.copy_outlined, size: 18),
                  label: const Text('Copiar coordenadas'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
