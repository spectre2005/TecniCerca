import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:servicios_tecnicos/data/catalogo.dart';
import 'package:servicios_tecnicos/models/solicitud.dart';
import 'package:servicios_tecnicos/widgets/service_location_card.dart';

Solicitud solicitud({bool gps = true}) => Solicitud(
  id: 'ubicacion',
  servicio: serviciosDisponibles.first,
  tecnico: tecnicosDisponibles.first,
  problema: 'No enciende',
  direccion: 'Av. Prueba 123, Lima',
  fecha: DateTime(2026),
  latitud: gps ? -12.046374 : null,
  longitud: gps ? -77.042793 : null,
);

void main() {
  testWidgets('abre el punto GPS recibido y copia sus coordenadas', (
    tester,
  ) async {
    String? opened;
    String? copied;
    const launcher = MethodChannel('plugins.flutter.io/url_launcher');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(launcher, (call) async {
      if (call.method == 'launch') {
        opened = (call.arguments as Map)['url'] as String;
        return true;
      }
      return null;
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(launcher, null);
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ServiceLocationCard(request: solicitud())),
      ),
    );
    await tester.tap(find.text('Ver punto en el mapa'));
    await tester.pumpAndSettle();
    expect(opened, isNotNull);
    expect(
      Uri.parse(opened!).queryParameters['query'],
      '-12.046374,-77.042793',
    );
    await tester.tap(find.text('Copiar coordenadas'));
    await tester.pumpAndSettle();
    expect(copied, '-12.046374, -77.042793');
    expect(find.text('Coordenadas copiadas'), findsOneWidget);
  });

  testWidgets('sin GPS muestra dirección y explica que falta el punto', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ServiceLocationCard(
            request: solicitud(gps: false),
            esTecnico: true,
          ),
        ),
      ),
    );
    expect(find.text('Av. Prueba 123, Lima'), findsOneWidget);
    expect(find.textContaining('no adjuntó un punto GPS'), findsOneWidget);
    expect(find.text('Ver punto en el mapa'), findsNothing);
    expect(find.text('Copiar coordenadas'), findsNothing);
  });
}
