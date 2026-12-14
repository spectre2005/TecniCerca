import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

/// Utilidades de distancia y privacidad para las ubicaciones de la app.
abstract final class Geo {
  /// Centro de Lima: se usa cuando aún no hay ninguna ubicación conocida.
  static const lima = LatLng(-12.0464, -77.0428);

  static const _distancia = Distance();

  static bool valida(double? lat, double? lon) =>
      lat != null &&
      lon != null &&
      lat.isFinite &&
      lon.isFinite &&
      lat >= -90 &&
      lat <= 90 &&
      lon >= -180 &&
      lon <= 180 &&
      // (0,0) suele ser un GPS sin fijar, no una dirección real.
      !(lat == 0 && lon == 0);

  static LatLng? punto(double? lat, double? lon) =>
      valida(lat, lon) ? LatLng(lat!, lon!) : null;

  /// Distancia en línea recta, en metros.
  static double metros(LatLng a, LatLng b) =>
      _distancia.as(LengthUnit.Meter, a, b);

  /// Redondea a 2 decimales (~1 km) para mostrar la zona de un técnico sin
  /// revelar la dirección exacta de su domicilio o taller.
  static double aproximar(double valor) => (valor * 100).roundToDouble() / 100;

  static String distancia(double metros) {
    if (metros < 1000) return '${(metros / 10).round() * 10} m';
    final km = metros / 1000;
    return km < 10
        ? '${km.toStringAsFixed(1).replaceAll('.', ',')} km'
        : '${km.round()} km';
  }

  /// Tiempo estimado en ciudad: la ruta real es ~1,4 veces la línea recta y
  /// el tráfico de Lima ronda los 22 km/h de promedio.
  static Duration estimado(double metros) {
    final minutos = math.max(1, (metros * 1.4 / 1000 / 22 * 60).round());
    return Duration(minutes: minutos);
  }

  static String tiempo(Duration d) {
    if (d.inMinutes < 60) return '${d.inMinutes} min';
    final h = d.inHours;
    final m = d.inMinutes % 60;
    return m == 0 ? '$h h' : '$h h $m min';
  }

  static String coordenadas(LatLng p) =>
      '${p.latitude.toStringAsFixed(6)}, ${p.longitude.toStringAsFixed(6)}';
}
