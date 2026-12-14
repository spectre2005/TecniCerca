import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:servicios_tecnicos/core/geo.dart';
import 'package:servicios_tecnicos/data/catalogo.dart';
import 'package:servicios_tecnicos/data/demo_data.dart';
import 'package:servicios_tecnicos/data/local/database.dart';
import 'package:servicios_tecnicos/data/marketplace_repository.dart';
import 'package:servicios_tecnicos/data/tecnicos_repository.dart';
import 'package:servicios_tecnicos/data/usuarios_repository.dart';
import 'package:servicios_tecnicos/models/solicitud.dart';
import 'package:servicios_tecnicos/models/usuario.dart';
import 'package:servicios_tecnicos/state/app_state.dart';
import 'package:servicios_tecnicos/widgets/service_location_card.dart';

import 'marketplace_test.dart' show crearFixture;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  late LocalDatabase local;
  late UsuariosRepository users;
  late MarketplaceRepository market;
  late TecnicosRepository tecnicos;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    local = LocalDatabase(
      factory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    users = UsuariosRepository(local);
    market = MarketplaceRepository(local);
    tecnicos = TecnicosRepository(local);
  });
  tearDown(() async {
    market.dispose();
    tecnicos.dispose();
    await (await local.database).close();
  });

  Future<List<Uint8List>> sinImagenes(String _) async =>
      List.filled(16, Uint8List.fromList([1, 2, 3]));

  group('Geo', () {
    test('distancia, formato y tiempo estimado', () {
      const miraflores = LatLng(-12.1211, -77.0297);
      const sanIsidro = LatLng(-12.0970, -77.0360);
      final m = Geo.metros(miraflores, sanIsidro);
      expect(m, inInclusiveRange(2600, 2900));
      expect(Geo.distancia(m), matches(RegExp(r'^2,\d km$')));
      expect(Geo.distancia(340), '340 m');
      expect(Geo.estimado(m).inMinutes, inInclusiveRange(9, 12));
      expect(Geo.tiempo(const Duration(minutes: 75)), '1 h 15 min');
    });

    test('valida coordenadas y aproxima la zona a ~1 km', () {
      expect(Geo.valida(0, 0), isFalse);
      expect(Geo.valida(91, 0), isFalse);
      expect(Geo.valida(null, -77), isFalse);
      expect(Geo.valida(-12.1, -77), isTrue);
      expect(Geo.aproximar(-12.12345), -12.12);
    });
  });

  test('cada técnico demo está en el distrito que muestra', () async {
    await DemoData(local, loadImages: sinImagenes).cargar();
    final db = await local.database;
    for (final p in DemoData.perfiles) {
      final fila = (await db.rawQuery(
        'SELECT p.latitud, p.longitud, d.zona FROM usuarios u JOIN perfiles p ON p.usuario_id=u.id JOIN tecnico_detalles d ON d.usuario_id=u.id WHERE u.correo=?',
        ['${p.$1}@${DemoData.domain}'],
      )).single;
      final (lat, lon) = DemoData.ubicaciones[p.$1]!;
      expect(fila['latitud'], lat, reason: p.$1);
      expect(fila['longitud'], lon, reason: p.$1);
      expect('${fila['zona']}', startsWith(p.$5));
    }
    // Todas dentro de Lima Metropolitana y sin puntos repetidos.
    final puntos = DemoData.ubicaciones.values.toSet();
    expect(puntos, hasLength(16));
    for (final (lat, lon) in puntos) {
      expect(lat, inInclusiveRange(-12.3, -11.8));
      expect(lon, inInclusiveRange(-77.2, -76.8));
    }
  });

  test(
    'corrige las coordenadas antiguas sin tocar perfiles editados',
    () async {
      await DemoData(local, loadImages: sinImagenes).cargar();
      final db = await local.database;
      Future<int> idDe(String c) async =>
          (await db.query(
                'usuarios',
                where: 'correo=?',
                whereArgs: ['$c@${DemoData.domain}'],
              )).single['id']!
              as int;
      final molina = await idDe('albanileria');
      final editado = await idDe('pintura');
      // Valores que generaba la versión anterior (diagonal desde el Centro).
      await db.update(
        'perfiles',
        {'latitud': -12.056, 'longitud': -77.038},
        where: 'usuario_id=?',
        whereArgs: [molina],
      );
      await db.update(
        'perfiles',
        {'latitud': -12.05, 'longitud': -77.0, 'direccion': 'Mi taller propio'},
        where: 'usuario_id=?',
        whereArgs: [editado],
      );
      await DemoData(local, loadImages: sinImagenes).cargar();
      final m = (await users.obtener(molina));
      expect((m.latitud, m.longitud), DemoData.ubicaciones['albanileria']);
      final e = (await users.obtener(editado));
      expect((e.latitud, e.longitud), (-12.05, -77.0));
    },
  );

  test('los especialistas exponen solo una zona aproximada', () async {
    final t = await crearFixture(users, 't@example.com', Rol.tecnico, [
      'gasfiteria',
    ]);
    await users.actualizar(
      t,
      nombre: t.nombre,
      apellido: t.apellido,
      correo: t.correo,
      direccion: 'Mi casa',
      latitud: -12.107654,
      longitud: -76.999123,
    );
    final lista = await market.especialistas('gasfiteria');
    expect((lista.single.latitud, lista.single.longitud), (-12.11, -77.0));
    final mapa = await tecnicos.enMapa();
    expect(mapa.single.tecnico.latitud, -12.11);
  });

  test(
    'la solicitud usa el punto elegido aunque cambie la dirección',
    () async {
      final c = await crearFixture(users, 'c@example.com', Rol.cliente, []);
      final t = await crearFixture(users, 't@example.com', Rol.tecnico, [
        'computadoras',
      ]);
      final tecnico = (await market.especialistas('computadoras')).single;
      final state = AppState(
        usuario: c,
        repository: users,
        marketplace: market,
      );
      addTearDown(state.dispose);
      await state.cargar();
      final s = await state.crearSolicitud(
        servicio: serviciosDisponibles.firstWhere(
          (s) => s.id == 'computadoras',
        ),
        tecnico: tecnico,
        problema: 'No enciende',
        direccion: 'Av. Nueva 456, Miraflores',
        latitud: -12.12,
        longitud: -77.03,
        usarGpsGuardado: false,
      );
      expect((s.latitud, s.longitud), (-12.12, -77.03));
      // Se guarda en el perfil junto con la nueva dirección.
      expect(state.usuario!.direccion, 'Av. Nueva 456, Miraflores');
      expect(
        (state.usuario!.latitud, state.usuario!.longitud),
        (-12.12, -77.03),
      );
      // El técnico la recibe con el punto.
      final recibida = (await market.solicitudes(t)).single;
      expect((recibida.latitud, recibida.longitud), (-12.12, -77.03));

      // Sin punto explícito y con otra dirección, no se reutiliza el viejo.
      final otra = await state.crearSolicitud(
        servicio: serviciosDisponibles.firstWhere(
          (s) => s.id == 'computadoras',
        ),
        tecnico: tecnico,
        problema: 'Lenta',
        direccion: 'Jr. Otro 789, Lince',
        usarGpsGuardado: false,
      );
      expect(otra.latitud, isNull);
      expect(state.usuario!.latitud, isNull);
    },
  );

  test(
    'seguimiento en vivo: solo aceptados, privado y se borra al cerrar',
    () async {
      final c = await crearFixture(users, 'c@example.com', Rol.cliente, []);
      final t = await crearFixture(users, 't@example.com', Rol.tecnico, [
        'computadoras',
      ]);
      final intruso = await crearFixture(
        users,
        'x@example.com',
        Rol.cliente,
        [],
      );
      final tecnico = (await market.especialistas('computadoras')).single;
      final cliente = AppState(
        usuario: c,
        repository: users,
        marketplace: market,
      );
      addTearDown(cliente.dispose);
      await cliente.cargar();
      final s = await cliente.crearSolicitud(
        servicio: serviciosDisponibles.firstWhere(
          (s) => s.id == 'computadoras',
        ),
        tecnico: tecnico,
        problema: 'No enciende',
        direccion: 'Lima 123',
      );
      // Pendiente: aún no puede compartir.
      await expectLater(
        market.compartirPosicion(t, s.id, latitud: -12.1, longitud: -77.0),
        throwsStateError,
      );
      await market.cambiarEstado(t, s.id, 'Aceptada');
      await market.compartirPosicion(t, s.id, latitud: -12.1, longitud: -77.0);
      await market.compartirPosicion(
        t,
        s.id,
        latitud: -12.11,
        longitud: -77.01,
      );

      final vista = await market.posicionTecnico(c, s.id);
      expect((vista!.latitud, vista.longitud), (-12.11, -77.01));
      expect(vista.reciente, isTrue);
      expect(await market.posicionTecnico(intruso, s.id), isNull);
      // Un solo aviso de «va en camino», no uno por cada actualización.
      final avisos = await market.avisos(c.id);
      expect(avisos.where((a) => a.titulo.contains('en camino')), hasLength(1));

      await market.cambiarEstado(t, s.id, 'Finalizada');
      expect(await market.posicionTecnico(c, s.id), isNull);
      final db = await local.database;
      expect(await db.query('seguimiento'), isEmpty);
    },
  );

  testWidgets('el técnico no ve el GPS de trabajos cerrados', (tester) async {
    Solicitud solicitud(String estado) => Solicitud(
      id: 'x',
      servicio: serviciosDisponibles.first,
      tecnico: tecnicosDisponibles.first,
      problema: 'No enciende',
      direccion: 'Av. Prueba 123',
      fecha: DateTime(2026),
      estado: estado,
      latitud: -12.1,
      longitud: -77.03,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ServiceLocationCard(
              request: solicitud('Finalizada'),
              esTecnico: true,
            ),
          ),
        ),
      ),
    );
    expect(find.text('Copiar coordenadas'), findsNothing);
    expect(
      find.textContaining('mientras el trabajo está activo'),
      findsOneWidget,
    );

    var abierto = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ServiceLocationCard(
              request: solicitud('Aceptada'),
              esTecnico: true,
              origen: const LatLng(-12.12, -77.03),
              onSeguimiento: () => abierto = true,
            ),
          ),
        ),
      ),
    );
    expect(find.text('Cómo llegar'), findsOneWidget);
    expect(find.byKey(const ValueKey('distancia-servicio')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('abrir-seguimiento')));
    expect(abierto, isTrue);
  });
}
