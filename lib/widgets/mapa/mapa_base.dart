import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/ui/ui.dart';
import '../tecnico_avatar.dart';

/// Mapa de OpenStreetMap con el estilo de la app. No requiere API key.
class MapaBase extends StatelessWidget {
  const MapaBase({
    super.key,
    required this.centro,
    this.zoom = 14,
    this.controller,
    this.capas = const [],
    this.interactivo = true,
    this.ajustar,
    this.onTap,
    this.onPositionChanged,
    this.onMapReady,
  });

  /// Las pruebas de widgets no tienen red ni deben animarse sin fin: allí
  /// se omiten las teselas y el pulso de la posición en vivo.
  static bool get enPrueba =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');
  static bool teselas = !enPrueba;

  /// Proveedor de teselas alternativo (solo lo usa la herramienta de
  /// capturas de la documentación); null usa el de red por defecto.
  static TileProvider? proveedor;

  final LatLng centro;
  final double zoom;
  final MapController? controller;
  final List<Widget> capas;
  final bool interactivo;
  final CameraFit? ajustar;
  final void Function(LatLng punto)? onTap;
  final PositionCallback? onPositionChanged;
  final VoidCallback? onMapReady;

  @override
  Widget build(BuildContext context) {
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    return FlutterMap(
      mapController: controller,
      options: MapOptions(
        initialCenter: centro,
        initialZoom: zoom,
        initialCameraFit: ajustar,
        minZoom: 4,
        maxZoom: 19,
        backgroundColor: context.colors.surfaceHigh,
        interactionOptions: InteractionOptions(
          flags: interactivo
              ? InteractiveFlag.all & ~InteractiveFlag.rotate
              : InteractiveFlag.none,
        ),
        onTap: onTap == null ? null : (_, p) => onTap!(p),
        onPositionChanged: onPositionChanged,
        onMapReady: onMapReady,
      ),
      children: [
        if (teselas)
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.tecnicerca.app',
            tileProvider: proveedor,
            maxNativeZoom: 19,
            // Atenúa el mapa en modo oscuro sin necesitar otro proveedor.
            tileBuilder: oscuro ? _oscurecer : null,
          ),
        ...capas,
        if (teselas && interactivo)
          Align(
            alignment: Alignment.bottomRight,
            child: GestureDetector(
              onTap: () => launchUrl(
                Uri.parse('https://www.openstreetmap.org/copyright'),
                mode: LaunchMode.externalApplication,
              ),
              child: Container(
                margin: const EdgeInsets.all(4),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                color: Colors.white70,
                child: const Text(
                  '© OpenStreetMap',
                  style: TextStyle(fontSize: 10, color: Colors.black87),
                ),
              ),
            ),
          ),
      ],
    );
  }

  static Widget _oscurecer(BuildContext context, Widget tile, TileImage _) =>
      ColorFiltered(
        colorFilter: const ColorFilter.matrix([
          -0.75, 0, 0, 0, 220, //
          0, -0.75, 0, 0, 225, //
          0, 0, -0.75, 0, 230, //
          0, 0, 0, 1, 0,
        ]),
        child: tile,
      );
}

/// Pin del lugar de atención.
class PinDestino extends StatelessWidget {
  const PinDestino({super.key, this.color});
  final Color? color;
  @override
  Widget build(BuildContext context) => Icon(
    Icons.location_on_rounded,
    size: 44,
    color: color ?? context.colors.danger,
    shadows: const [Shadow(blurRadius: 6, color: Colors.black38)],
  );
}

Marker marcadorDestino(LatLng punto, {Color? color, Key? key}) => Marker(
  key: key,
  point: punto,
  width: 44,
  height: 44,
  alignment: Alignment.topCenter,
  child: PinDestino(color: color),
);

/// Punto azul con halo animado para la posición en vivo.
class PuntoEnVivo extends StatefulWidget {
  const PuntoEnVivo({super.key, this.color = const Color(0xFF2F80ED)});
  final Color color;
  @override
  State<PuntoEnVivo> createState() => _PuntoEnVivoState();
}

class _PuntoEnVivoState extends State<PuntoEnVivo>
    with SingleTickerProviderStateMixin {
  late final _pulso = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void initState() {
    super.initState();
    // Sin animación infinita cuando el sistema pide reducir movimiento.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!(MediaQuery.maybeDisableAnimationsOf(context) ?? false) &&
          !MapaBase.enPrueba) {
        _pulso.repeat();
      }
    });
  }

  @override
  void dispose() {
    _pulso.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _pulso,
    builder: (context, _) => Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 18 + 26 * _pulso.value,
          height: 18 + 26 * _pulso.value,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.color.withValues(alpha: .35 * (1 - _pulso.value)),
          ),
        ),
        Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.color,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: const [BoxShadow(blurRadius: 4, color: Colors.black26)],
          ),
        ),
      ],
    ),
  );
}

Marker marcadorEnVivo(LatLng punto, {Color? color}) => Marker(
  point: punto,
  width: 48,
  height: 48,
  child: PuntoEnVivo(color: color ?? const Color(0xFF2F80ED)),
);

/// Círculo de precisión del GPS, en metros reales.
CircleLayer capaPrecision(LatLng punto, double metros, {Color? color}) =>
    CircleLayer(
      circles: [
        CircleMarker(
          point: punto,
          radius: metros.clamp(5, 300),
          useRadiusInMeter: true,
          color: (color ?? const Color(0xFF2F80ED)).withValues(alpha: .12),
          borderColor: (color ?? const Color(0xFF2F80ED)).withValues(
            alpha: .35,
          ),
          borderStrokeWidth: 1,
        ),
      ],
    );

/// Foto del técnico dentro de un pin circular.
class MarcadorTecnico extends StatelessWidget {
  const MarcadorTecnico({
    super.key,
    required this.nombre,
    this.foto,
    this.seleccionado = false,
    this.color,
  });
  final String nombre;
  final Uint8List? foto;
  final bool seleccionado;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final borde = seleccionado
        ? context.colors.accent
        : (color ?? Colors.white);
    return AnimatedScale(
      scale: seleccionado ? 1.18 : 1,
      duration: Motion.state,
      child: Container(
        padding: const EdgeInsets.all(2.5),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: borde,
          boxShadow: const [BoxShadow(blurRadius: 6, color: Colors.black38)],
        ),
        child: TecnicoAvatar(nombre: nombre, foto: foto, radius: 19),
      ),
    );
  }
}

/// Botón redondo flotante sobre el mapa.
class BotonMapa extends StatelessWidget {
  const BotonMapa({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.activo = false,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool activo;
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: activo ? c.accent : c.surface,
      shape: const CircleBorder(),
      elevation: 3,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, color: activo ? c.onAccent : c.ink),
      ),
    );
  }
}
