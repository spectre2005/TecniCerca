import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/geo.dart';
import '../core/ui/ui.dart';
import '../models/solicitud.dart';
import 'mapa/punto_editor.dart';

class ServiceLocationCard extends StatelessWidget {
  const ServiceLocationCard({
    super.key,
    required this.request,
    this.esTecnico = false,
    this.origen,
    this.onSeguimiento,
  });

  final Solicitud request;

  /// El técnico solo ve el punto exacto mientras el trabajo está activo.
  final bool esTecnico;

  /// Ubicación base del técnico, para estimar la distancia.
  final LatLng? origen;

  /// Abre el mapa en vivo (solo trabajos aceptados).
  final VoidCallback? onSeguimiento;

  Future<void> _lanzar(BuildContext context, Uri uri) async {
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

  Uri _buscar(LatLng p) => Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': '${p.latitude},${p.longitude}',
  });

  Uri _ruta(LatLng p) => Uri.https('www.google.com', '/maps/dir/', {
    'api': '1',
    'destination': '${p.latitude},${p.longitude}',
  });

  @override
  Widget build(BuildContext context) {
    final punto = Geo.punto(request.latitud, request.longitud);
    final oculto = esTecnico && punto != null && !request.activa;
    final gps = punto != null && !oculto;
    final aceptada = request.estado == 'Aceptada';
    final coordenadas = gps ? Geo.coordenadas(punto) : '';
    final metros = gps && origen != null ? Geo.metros(origen!, punto) : null;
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
              if (metros != null)
                Text(
                  '${Geo.distancia(metros)} · ~${Geo.tiempo(Geo.estimado(metros))}',
                  key: const ValueKey('distancia-servicio'),
                  style: context.text.labelMedium!.copyWith(color: c.accent),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(request.direccion, style: context.text.bodyLarge),
          const SizedBox(height: 6),
          Text(
            style: context.text.bodySmall,
            oculto
                ? 'El punto GPS solo se muestra mientras el trabajo está activo.'
                : gps
                ? (esTecnico
                      ? 'Punto GPS compartido por el cliente al crear esta solicitud.'
                      : 'Punto GPS que verá tu especialista.')
                : esTecnico
                ? 'El cliente no adjuntó un punto GPS a esta solicitud. Coordina la ubicación con él.'
                : 'No adjuntaste un punto GPS. Tu especialista solo verá la dirección escrita.',
          ),
          if (gps) ...[
            const SizedBox(height: 12),
            MapaPreview(
              punto: punto,
              onTap: () => _lanzar(context, _buscar(punto)),
            ),
            const SizedBox(height: 8),
            SelectableText(
              coordenadas,
              style: context.text.labelMedium!.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 12),
            if (aceptada && onSeguimiento != null) ...[
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const ValueKey('abrir-seguimiento'),
                  onPressed: onSeguimiento,
                  icon: const Icon(Icons.navigation_rounded),
                  label: Text(
                    esTecnico
                        ? 'Ir al cliente · mapa en vivo'
                        : 'Ver a mi técnico en vivo',
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (esTecnico && aceptada)
                  OutlinedButton.icon(
                    onPressed: () => _lanzar(context, _ruta(punto)),
                    icon: const Icon(Icons.directions_outlined),
                    label: const Text('Cómo llegar'),
                  ),
                FilledButton.tonalIcon(
                  onPressed: () => _lanzar(context, _buscar(punto)),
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
