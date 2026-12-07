import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class ServiceGuide extends StatelessWidget {
  const ServiceGuide({super.key});
  static const enlaces = [
    (
      'Ayuda para tu computadora con Windows',
      'Microsoft · Soluciones de problemas, actualizaciones y herramientas de Windows.',
      'https://support.microsoft.com/es-es/windows/',
    ),
    (
      'Limpieza de equipos Apple',
      'Apple · Instrucciones del fabricante para limpiar equipos y periféricos.',
      'https://support.apple.com/es-es/103258',
    ),
    (
      'Ayuda para electrodomésticos Samsung',
      'Samsung Perú · Busca tu modelo y consulta su soporte y manuales.',
      'https://www.samsung.com/pe/support/',
    ),
    (
      'Manuales y soporte de LG',
      'LG Perú · Encuentra instrucciones y ayuda para tu electrodoméstico.',
      'https://www.lg.com/pe/soporte',
    ),
  ];
  Future<void> _abrir(BuildContext context, String url) async {
    try {
      if (!await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      )) {
        throw StateError('Sin navegador');
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo abrir el enlace. Revisa tu navegador e inténtalo nuevamente.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      Text(
        'Guías de los fabricantes',
        style: Theme.of(context).textTheme.headlineSmall,
      ),
      const SizedBox(height: 10),
      const Text(
        'Elige una guía según tu equipo. Cada enlace se abre en tu navegador para consultar las instrucciones completas. Necesitas conexión a internet.',
      ),
      const SizedBox(height: 20),
      for (final e in enlaces)
        Card(
          margin: const EdgeInsets.only(bottom: 14),
          child: ListTile(
            contentPadding: const EdgeInsets.all(18),
            leading: const Icon(Icons.menu_book_outlined),
            title: Text(e.$1),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(e.$2),
            ),
            trailing: const Icon(Icons.open_in_new),
            onTap: () => _abrir(context, e.$3),
          ),
        ),
    ],
  );
}
