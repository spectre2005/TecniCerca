import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:servicios_tecnicos/core/services/location_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('flutter.baseflow.com/geolocator');
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });
  test('solicita el permiso antes de capturar y permite al proveedor Android habilitar GPS', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final calls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call.method);
          switch (call.method) {
            case 'checkPermission':
              return 0; // denied
            case 'requestPermission':
              return 2; // whileInUse
            case 'getCurrentPosition':
              return {
                'latitude': -12.0,
                'longitude': -77.0,
                'timestamp': DateTime.now().millisecondsSinceEpoch,
                'accuracy': 10.0,
                'altitude': 0.0,
                'heading': 0.0,
                'speed': 0.0,
                'speed_accuracy': 0.0,
                'altitude_accuracy': 0.0,
                'heading_accuracy': 0.0,
              };
            case 'isLocationServiceEnabled':
              return false;
          }
          return null;
        });
    final p = await LocationService().capturar();
    expect(p.latitude, -12);
    expect(calls, [
      'checkPermission',
      'requestPermission',
      'getCurrentPosition',
    ]);
  });
  test(
    'permiso rechazado no captura; rechazo permanente abre ajustes',
    () async {
      var permanente = false;
      final calls = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call.method);
            if (call.method == 'checkPermission') return permanente ? 1 : 0;
            if (call.method == 'requestPermission') return 0;
            if (call.method == 'openAppSettings') return true;
            return null;
          });
      await expectLater(LocationService().capturar(), throwsException);
      expect(calls, ['checkPermission', 'requestPermission']);
      calls.clear();
      permanente = true;
      await expectLater(LocationService().capturar(), throwsException);
      expect(calls, ['checkPermission', 'openAppSettings']);
    },
  );
}
