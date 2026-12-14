import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

class LocationService {
  bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<Position> capturar() async {
    await asegurarPermiso();
    final android = _android;
    // FusedLocationProvider solicita habilitar la ubicación sin ir manualmente a Ajustes.
    if (!android && !await Geolocator.isLocationServiceEnabled()) {
      await Geolocator.openLocationSettings();
      throw Exception(
        'Activa la ubicación en Ajustes y vuelve para capturarla.',
      );
    }
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: android
            ? AndroidSettings(
                accuracy: LocationAccuracy.high,
                forceLocationManager: false,
                timeLimit: const Duration(seconds: 30),
              )
            : const LocationSettings(
                accuracy: LocationAccuracy.high,
                timeLimit: Duration(seconds: 30),
              ),
      );
    } on TimeoutException {
      // Sin señal suficiente, una posición reciente es mejor que nada.
      final ultima = await ultimaConocida();
      if (ultima != null) return ultima;
      throw Exception(
        'La ubicación está tardando demasiado. Busca un lugar con mejor señal y vuelve a intentarlo.',
      );
    } on LocationServiceDisabledException {
      throw Exception(
        'La ubicación sigue desactivada. Acepta el diálogo del sistema o actívala en Ajustes.',
      );
    }
  }

  /// Última posición del sistema si tiene menos de [maxEdad]; no la pide de nuevo.
  Future<Position?> ultimaConocida({
    Duration maxEdad = const Duration(minutes: 2),
  }) async {
    try {
      final p = await Geolocator.getLastKnownPosition();
      if (p == null) return null;
      return DateTime.now().difference(p.timestamp) <= maxEdad ? p : null;
    } catch (_) {
      return null;
    }
  }

  /// Posiciones continuas para el mapa en vivo. Se emite al moverse
  /// [metros] o más, para no gastar batería mientras el usuario está quieto.
  Stream<Position> seguir({int metros = 10}) {
    final settings = _android
        ? AndroidSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: metros,
            intervalDuration: const Duration(seconds: 3),
          )
        : LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: metros,
          );
    return Geolocator.getPositionStream(locationSettings: settings);
  }

  /// Pide el permiso de ubicación y explica cómo resolverlo si se niega.
  Future<void> asegurarPermiso() async {
    // Pedir el permiso primero permite que aparezca el diálogo del sistema.
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      await Geolocator.openAppSettings();
      throw Exception(
        'Habilita la ubicación para esta app en Ajustes y vuelve a pulsar Usar mi ubicación actual.',
      );
    }
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      throw Exception(
        'No se concedió el permiso. Puedes guardar tu dirección escrita o volver a intentarlo.',
      );
    }
  }
}
