import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:servicios_tecnicos/data/local/database.dart';
import 'package:servicios_tecnicos/data/marketplace_repository.dart';
import 'package:servicios_tecnicos/data/usuarios_repository.dart';
import 'package:servicios_tecnicos/data/catalogo.dart';
import 'package:servicios_tecnicos/models/usuario.dart';
import 'package:servicios_tecnicos/state/app_state.dart';

Future<Usuario> crearFixture(
  UsuariosRepository repo,
  String correo,
  Rol rol,
  List<String> cats,
) async {
  final db = await repo.local.database;
  final id = await db.insert('usuarios', {
    'rol_id': rol.name,
    'correo': correo,
    'password_hash': base64Encode(List.filled(32, 0)),
    'salt': base64Encode(List.filled(32, 1)),
  });
  await db.insert('perfiles', {
    'usuario_id': id,
    'nombre': rol == Rol.tecnico ? 'Técnico' : 'Cliente',
    'apellido': 'Registrado',
    'direccion': 'Lima 123',
  });
  for (final cat in cats) {
    await db.insert('tecnico_categorias', {
      'usuario_id': id,
      'categoria_id': cat,
    });
  }
  return repo.obtener(id);
}

void main() {
  sqfliteFfiInit();
  late LocalDatabase local;
  late UsuariosRepository users;
  late MarketplaceRepository market;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    local = LocalDatabase(
      factory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    users = UsuariosRepository(local);
    market = MarketplaceRepository(local);
  });
  tearDown(() async {
    market.dispose();
    await (await local.database).close();
  });
  test(
    'técnicos registrados aparecen en cada especialidad y pueden cambiarla',
    () async {
      expect(await market.especialistas('computadoras'), isEmpty);
      final t = await crearFixture(users, 'tec@example.com', Rol.tecnico, [
        'computadoras',
        'pintura',
      ]);
      expect(
        (await market.especialistas('computadoras')).single.id,
        'usuario-${t.id}',
      );
      expect(
        (await market.especialistas('pintura')).single.id,
        'usuario-${t.id}',
      );
      await users.actualizarEspecialidades(t, ['electricidad']);
      expect(await market.especialistas('computadoras'), isEmpty);
      expect(await market.especialistas('pintura'), isEmpty);
      expect(
        (await market.especialistas('electricidad')).single.id,
        'usuario-${t.id}',
      );
      await expectLater(
        users.actualizarEspecialidades(t, ['no-existe']),
        throwsA(isA<DatabaseException>()),
      );
      expect((await users.obtener(t.id)).especialidades, ['electricidad']);
    },
  );
  test('cliente contrata, técnico recibe, acepta y finaliza; avisos se marcan y persisten', () async {
    final c = await crearFixture(users, 'cliente@example.com', Rol.cliente, []);
    final t = await crearFixture(users, 'tecnico@example.com', Rol.tecnico, [
      'computadoras',
    ]);
    final otro = await crearFixture(users, 'otro@example.com', Rol.tecnico, [
      'computadoras',
    ]);
    final state = AppState(usuario: c, repository: users, marketplace: market);
    addTearDown(state.dispose);
    await state.cargar();
    final tecnico = (await market.especialistas('computadoras'))
        .firstWhere((s) => s.id == 'usuario-${t.id}');
    final request = await state.crearSolicitud(
      servicio: serviciosDisponibles.first,
      tecnico: tecnico,
      problema: 'No enciende',
      direccion: c.direccion,
    );
    expect((await market.solicitudes(t)).single.id, request.id);
    expect(await market.solicitudes(otro), isEmpty);
    expect(state.noLeidas, 1);
    await state.marcarTodasLeidas();
    expect(state.noLeidas, 0);
    await state.refrescar();
    expect(state.noLeidas, 0);
    await expectLater(
      market.cambiarEstado(otro, request.id, 'Aceptada'),
      throwsStateError,
    );
    await expectLater(
      market.cambiarEstado(c, request.id, 'Aceptada'),
      throwsStateError,
    );
    await expectLater(
      market.cambiarEstado(t, request.id, 'Finalizada'),
      throwsStateError,
    );
    await market.cambiarEstado(t, request.id, 'Aceptada');
    await users.actualizarEspecialidades(t, [
      'pintura',
    ]); // No borra trabajos en curso.
    await market.cambiarEstado(t, request.id, 'Finalizada');
    await state.refrescar();
    expect(state.solicitudes.single.estado, 'Finalizada');
    expect(state.noLeidas, 2);
    await state.marcarLeida(state.notificaciones.first.id);
    expect(state.noLeidas, 1);
    await state.marcarTodasLeidas();
    expect(state.noLeidas, 0);
    final reloaded = AppState(
      usuario: c,
      repository: users,
      marketplace: market,
    );
    addTearDown(reloaded.dispose);
    await reloaded.cargar();
    expect(reloaded.solicitudes.single.estado, 'Finalizada');
    expect(reloaded.noLeidas, 0);
  });
  test(
    'rechazo, cancelación y protección frente a solicitudes obsoletas',
    () async {
      final c = await crearFixture(users, 'c@example.com', Rol.cliente, []);
      final t = await crearFixture(users, 't@example.com', Rol.tecnico, [
        'computadoras',
      ]);
      final state = AppState(
        usuario: c,
        repository: users,
        marketplace: market,
      );
      addTearDown(state.dispose);
      await state.cargar();
      final tecnico = (await market.especialistas('computadoras')).single;
      final rejected = await state.crearSolicitud(
        servicio: serviciosDisponibles.first,
        tecnico: tecnico,
        problema: 'Falla',
        direccion: c.direccion,
      );
      await market.cambiarEstado(t, rejected.id, 'Rechazada');
      await expectLater(
        market.cambiarEstado(t, rejected.id, 'Aceptada'),
        throwsStateError,
      );
      final cancelled = await state.crearSolicitud(
        servicio: serviciosDisponibles.first,
        tecnico: tecnico,
        problema: 'Otra falla',
        direccion: c.direccion,
      );
      await state.cancelarSolicitud(cancelled.id);
      await expectLater(
        market.cambiarEstado(t, cancelled.id, 'Aceptada'),
        throwsStateError,
      );
      await users.actualizarEspecialidades(t, ['pintura']);
      await expectLater(
        state.crearSolicitud(
          servicio: serviciosDisponibles.first,
          tecnico: tecnico,
          problema: 'Falla',
          direccion: c.direccion,
        ),
        throwsStateError,
      );
      expect((await market.solicitudes(c)), hasLength(2));
    },
  );
  test('migración v1 conserva cuentas y añade trabajos y avisos', () async {
    final factory = databaseFactoryFfi;
    const ruta = '/tmp/tecnicerca_migracion_test.db';
    await factory.deleteDatabase(ruta);
    final v1 = await factory.openDatabase(
      ruta,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (db, v) async {
          for (final sql in LocalDatabase.schema) {
            await db.execute(
              sql.replaceFirst(', modo_cliente INTEGER NOT NULL DEFAULT 0', ''),
            );
          }
          await db.insert('roles', {'id': 'cliente'});
          await db.insert('usuarios', {
            'id': 9,
            'rol_id': 'cliente',
            'correo': 'existente@example.com',
            'password_hash': 'hash',
            'salt': 'salt',
          });
        },
      ),
    );
    await v1.close();
    final upgraded = LocalDatabase(factory: factory, databasePath: ruta);
    final db = await upgraded.database;
    expect((await db.query('usuarios')).single['id'], 9);
    expect(await db.query('trabajos'), isEmpty);
    expect(await db.query('avisos'), isEmpty);
    await db.close();
    await factory.deleteDatabase(ruta);
  });
}
