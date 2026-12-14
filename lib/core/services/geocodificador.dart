import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:geocoding/geocoding.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// Convierte un punto GPS en una dirección legible: «Av. Larco 345,
/// Miraflores, Lima». Primero usa el geocodificador del sistema (Android o
/// iOS) y, si no responde, OpenStreetMap (Nominatim), el mismo proveedor del
/// mapa. Devuelve null si ninguno encuentra la calle.
class Geocodificador {
  Geocodificador({http.Client? cliente, this.usarSistema = true})
    : _http = cliente;

  final http.Client? _http;
  final bool usarSistema;

  Future<String?> direccion(LatLng p) async {
    if (usarSistema) {
      final sistema = await _sistema(p);
      if (sistema != null) return sistema;
    }
    return _osm(p);
  }

  Future<String?> _sistema(LatLng p) async {
    try {
      final lugares = await Geocoding(locale: const Locale('es', 'PE'))
          .placemarkFromCoordinates(p.latitude, p.longitude);
      for (final l in lugares) {
        final calle = _unir([
          l.thoroughfare,
          l.subThoroughfare,
        ], ' ').ifEmpty(l.street ?? '');
        final texto = formatear(
          calle: calle,
          distrito: _primero([
            l.locality,
            l.subLocality,
            l.subAdministrativeArea,
          ]),
          ciudad: _primero([l.administrativeArea, l.subAdministrativeArea]),
        );
        if (texto != null) return texto;
      }
    } catch (_) {
      // Sin servicio de Google Play, sin red o en pruebas: se usa OSM.
    }
    return null;
  }

  Future<String?> _osm(LatLng p) async {
    final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
      'format': 'jsonv2',
      'lat': '${p.latitude}',
      'lon': '${p.longitude}',
      'zoom': '18',
      'addressdetails': '1',
      'accept-language': 'es',
    });
    final cliente = _http ?? http.Client();
    try {
      final r = await cliente
          .get(
            uri,
            headers: {'User-Agent': 'TecniCerca/1.0 (com.tecnicerca.app)'},
          )
          .timeout(const Duration(seconds: 8));
      if (r.statusCode != 200) return null;
      final json = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      final a = (json['address'] as Map?)?.cast<String, dynamic>() ?? const {};
      String? s(String k) => a[k] as String?;
      return formatear(
        calle: _unir([
          _primero([s('road'), s('pedestrian'), s('footway')]),
          s('house_number'),
        ], ' '),
        distrito: _primero([
          s('city_district'),
          s('suburb'),
          s('town'),
          s('village'),
          s('neighbourhood'),
        ]),
        ciudad: _primero([s('city'), s('state'), s('region')]),
      );
    } catch (_) {
      return null;
    } finally {
      if (_http == null) cliente.close();
    }
  }

  /// «Calle número, Distrito, Ciudad», sin repetir el distrito si coincide
  /// con la ciudad. Sin calle ni distrito no hay una dirección útil.
  @visibleForTesting
  static String? formatear({
    required String calle,
    String? distrito,
    String? ciudad,
  }) {
    final partes = <String>[];
    for (final p in [calle, distrito, ciudad]) {
      final t = p?.trim() ?? '';
      if (t.isEmpty) continue;
      if (partes.any((x) => x.toLowerCase() == t.toLowerCase())) continue;
      partes.add(t);
    }
    if (calle.trim().isEmpty && (distrito ?? '').trim().isEmpty) return null;
    return partes.join(', ');
  }

  static String? _primero(List<String?> v) =>
      v.where((e) => e != null && e.trim().isNotEmpty).firstOrNull;

  static String _unir(List<String?> v, String sep) =>
      v.where((e) => e != null && e.trim().isNotEmpty).join(sep);
}

extension on String {
  String ifEmpty(String otro) => trim().isEmpty ? otro : this;
}
