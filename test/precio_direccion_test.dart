import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:servicios_tecnicos/core/services/geocodificador.dart';
import 'package:servicios_tecnicos/core/services/location_service.dart';
import 'package:servicios_tecnicos/data/catalogo.dart';
import 'package:servicios_tecnicos/data/local/database.dart';
import 'package:servicios_tecnicos/data/marketplace_repository.dart';
import 'package:servicios_tecnicos/data/tecnicos_repository.dart';
import 'package:servicios_tecnicos/data/usuarios_repository.dart';
import 'package:servicios_tecnicos/models/solicitud.dart';
import 'package:servicios_tecnicos/models/usuario.dart';
import 'package:servicios_tecnicos/state/app_state.dart';
import 'package:servicios_tecnicos/widgets/mapa/punto_editor.dart';

import 'marketplace_test.dart' show crearFixture;

class _GpsFijo extends LocationService {
  @override
  Future<Position> capturar() async => Position(
    latitude: -12.1211,
    longitude: -77.0297,
    timestamp: DateTime.now(),
    accuracy: 6,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
  );
}

class _GeoFalso extends Geocodificador {
  _GeoFalso(this.respuesta) : super(usarSistema: false);
  final String? respuesta;
  LatLng? pedido;
  @override
  Future<String?> direccion(LatLng p) async {
    pedido = p;
    return respuesta;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  group('Geocodificador', () {
    test('formatea calle, distrito y ciudad sin repetir', () {
      expect(
        Geocodificador.formatear(
          calle: 'Avenida José Larco 345',
          distrito: 'Miraflores',
          ciudad: 'Lima',
        ),
        'Avenida José Larco 345, Miraflores, Lima',
      );
      expect(
        Geocodificador.formatear(calle: '', distrito: 'Lima', ciudad: 'Lima'),
        'Lima',
      );
      expect(Geocodificador.formatear(calle: '', ciudad: 'Lima'), isNull);
    });

    test('usa OpenStreetMap con idioma español y lee el distrito', () async {
      Uri? pedido;
      final geo = Geocodificador(
        usarSistema: false,
        cliente: MockClient((r) async {
          pedido = r.url;
          expect(r.headers['User-Agent'], contains('TecniCerca'));
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'address': {
                  'road': 'Avenida José Larco',
                  'house_number': '345',
                  'suburb': 'Miraflores',
                  'city': 'Lima',
                },
              }),
            ),
            200,
          );
        }),
      );
      final texto = await geo.direccion(const LatLng(-12.1211, -77.0297));
      expect(texto, 'Avenida José Larco 345, Miraflores, Lima');
      expect(pedido!.queryParameters['accept-language'], 'es');
      expect(pedido!.queryParameters['lat'], '-12.1211');
    });

    test('sin red devuelve null en vez de fallar', () async {
      final geo = Geocodificador(
        usarSistema: false,
        cliente: MockClient((_) async => throw http.ClientException('sin red')),
      );
      expect(await geo.direccion(const LatLng(-12, -77)), isNull);
    });
  });

  testWidgets('«Usar mi ubicación actual» completa la calle y el distrito', (
    tester,
  ) async {
    final campo = TextEditingController();
    LatLng? punto;
    final geo = _GeoFalso('Avenida José Larco 345, Miraflores, Lima');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => SingleChildScrollView(
              child: Column(
                children: [
                  TextField(controller: campo),
                  PuntoEditor(
                    punto: punto,
                    location: _GpsFijo(),
                    geocodificador: geo,
                    onChanged: (p) => setState(() => punto = p),
                    onDireccion: (t) => setState(() => campo.text = t),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Usar mi ubicación actual'));
    await tester.pumpAndSettle();
    expect(campo.text, 'Avenida José Larco 345, Miraflores, Lima');
    expect(punto, const LatLng(-12.1211, -77.0297));
    expect(geo.pedido, punto);
    expect(find.byKey(const ValueKey('punto-adjunto')), findsOneWidget);
  });

  testWidgets('si no encuentra la calle conserva el punto y lo explica', (
    tester,
  ) async {
    LatLng? punto;
    var llamado = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => SingleChildScrollView(
              child: PuntoEditor(
                punto: punto,
                location: _GpsFijo(),
                geocodificador: _GeoFalso(null),
                onChanged: (p) => setState(() => punto = p),
                onDireccion: (_) => llamado = true,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Usar mi ubicación actual'));
    await tester.pumpAndSettle();
    expect(punto, isNotNull);
    expect(llamado, isFalse);
    expect(find.textContaining('no encontramos el nombre'), findsOneWidget);
  });

  group('acuerdo de precio', () {
    late LocalDatabase local;
    late UsuariosRepository users;
    late MarketplaceRepository market;
    late TecnicosRepository tecnicos;
    late Usuario c, t;
    late AppState cliente;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      local = LocalDatabase(
        factory: databaseFactoryFfi,
        databasePath: inMemoryDatabasePath,
      );
      users = UsuariosRepository(local);
      market = MarketplaceRepository(local);
      tecnicos = TecnicosRepository(local);
      c = await crearFixture(users, 'c@example.com', Rol.cliente, []);
      t = await crearFixture(users, 't@example.com', Rol.tecnico, [
        'computadoras',
      ]);
      cliente = AppState(usuario: c, repository: users, marketplace: market);
      await cliente.cargar();
    });
    tearDown(() async {
      cliente.dispose();
      market.dispose();
      tecnicos.dispose();
      await (await local.database).close();
    });

    Future<Solicitud> pedir({double? oferta}) async => cliente.crearSolicitud(
      servicio: serviciosDisponibles.firstWhere((s) => s.id == 'computadoras'),
      tecnico: (await market.especialistas('computadoras')).single,
      problema: 'No enciende',
      direccion: 'Lima 123',
      ofertaCliente: oferta,
    );

    Future<Solicitud> actual(String id) async =>
        (await market.solicitudes(c)).firstWhere((s) => s.id == id);

    test('aceptar sin cambiar el monto deja el precio acordado', () async {
      final s = await pedir(oferta: 30);
      final avisoTecnico = (await market.avisos(t.id)).single;
      expect(avisoTecnico.mensaje, contains('ofrece S/ 30'));
      await market.cambiarEstado(t, s.id, 'Aceptada');
      final r = await actual(s.id);
      expect(r.presupuesto, 30);
      expect(r.precioAcordado, isTrue);
      expect(r.precioPendiente, isFalse);
    });

    test('contraoferta: el cliente acepta o rechaza', () async {
      final s = await pedir(oferta: 30);
      await market.cambiarEstado(t, s.id, 'Aceptada', presupuesto: 50);
      var r = await actual(s.id);
      expect((r.ofertaCliente, r.presupuesto), (30, 50));
      expect(r.precioPendiente, isTrue);
      expect(
        (await market.avisos(c.id)).first.mensaje,
        contains('Precio propuesto: S/ 50. El cliente debe aceptarlo.'),
      );

      await cliente.aceptarPrecio(s.id);
      r = await actual(s.id);
      expect(r.precioAcordado, isTrue);
      expect((await market.avisos(t.id)).first.titulo, 'Precio aceptado');
      // No se puede aceptar dos veces.
      await expectLater(cliente.aceptarPrecio(s.id), throwsStateError);

      final otra = await pedir(oferta: 30);
      await market.cambiarEstado(t, otra.id, 'Aceptada', presupuesto: 80);
      await cliente.cancelarSolicitud(
        otra.id,
        motivo: 'El cliente no aceptó el precio propuesto de S/ 80.',
      );
      expect((await actual(otra.id)).estado, 'Cancelada');
    });

    test('sin oferta, un precio del técnico requiere confirmación', () async {
      final s = await pedir();
      await market.cambiarEstado(t, s.id, 'Aceptada', presupuesto: 40);
      expect((await actual(s.id)).precioPendiente, isTrue);
      final sinPrecio = await pedir();
      await market.cambiarEstado(t, sinPrecio.id, 'Aceptada');
      final r = await actual(sinPrecio.id);
      expect(r.presupuesto, isNull);
      expect(r.precioPendiente, isFalse);
    });

    test('ofertas inválidas se rechazan y solo el cliente acepta', () async {
      await expectLater(pedir(oferta: -5), throwsArgumentError);
      final s = await pedir(oferta: 20);
      await market.cambiarEstado(t, s.id, 'Aceptada', presupuesto: 35);
      final otro = await crearFixture(users, 'o@example.com', Rol.cliente, []);
      await expectLater(market.aceptarPrecio(otro, s.id), throwsStateError);
      await expectLater(market.aceptarPrecio(t, s.id), throwsStateError);
    });

    test('la tarifa de visita se guarda y se muestra al buscar', () async {
      await tecnicos.guardarFicha(
        t,
        telefono: '',
        whatsapp: '',
        descripcion: '',
        zona: 'Lima',
        experiencia: '',
        horario: '',
        tarifa: 45,
      );
      expect((await tecnicos.ficha(t.id)).tecnico.tarifa, 45);
      expect((await market.especialistas('computadoras')).single.tarifa, 45);
      await expectLater(
        tecnicos.guardarFicha(
          t,
          telefono: '',
          whatsapp: '',
          descripcion: '',
          zona: '',
          experiencia: '',
          horario: '',
          tarifa: 0,
        ),
        throwsArgumentError,
      );
    });
  });
}
