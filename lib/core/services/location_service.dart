import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

class LocationService {
  Future<Position> capturar() async {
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
    final android = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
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
      throw Exception(
        'La ubicación está tardando demasiado. Busca un lugar con mejor señal y vuelve a intentarlo.',
      );
    } on LocationServiceDisabledException {
      throw Exception(
        'La ubicación sigue desactivada. Acepta el diálogo del sistema o actívala en Ajustes.',
      );
    }
  }
}
