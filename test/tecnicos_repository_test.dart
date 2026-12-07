import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:servicios_tecnicos/data/local/database.dart';
import 'package:servicios_tecnicos/data/marketplace_repository.dart';
import 'package:servicios_tecnicos/data/tecnicos_repository.dart';
import 'package:servicios_tecnicos/data/usuarios_repository.dart';
import 'package:servicios_tecnicos/models/usuario.dart';

import 'marketplace_test.dart' show crearFixture;

void main() {
  sqfliteFfiInit();
  late LocalDatabase local;
  late UsuariosRepository users;
  late TecnicosRepository tecnicos;
  late Usuario tecnico, cliente, otro;
  final foto = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/l9sAAAAASUVORK5CYII=',
  );
  setUp(() async {
    local = LocalDatabase(
      factory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    users = UsuariosRepository(local);
    tecnicos = TecnicosRepository(local);
    tecnico = await crearFixture(users, 't@example.com', Rol.tecnico, [
      'computadoras',
      'pintura',
    ]);
    cliente = await crearFixture(users, 'c@example.com', Rol.cliente, []);
    otro = await crearFixture(users, 'o@example.com', Rol.cliente, []);
  });
  tearDown(() async {
    tecnicos.dispose();
    await (await local.database).close();
  });
  Future<void> guardar(Usuario user) => tecnicos.guardarFicha(
    user,
    telefono: '+51987654321',
    whatsapp: '',
    descripcion: 'Mantenimiento y reparación',
    zona: 'Miraflores, Lima',
    experiencia: 'Cinco años de experiencia',
    horario: 'Lunes a viernes',
    foto: foto,
  );
  test(
    'conteo cuenta personas una vez aunque tengan varias categorías',
    () async {
      expect(await tecnicos.contarEspecialistas(), 1);
      await crearFixture(users, 'segundo@example.com', Rol.tecnico, [
        'computadoras',
        'pintura',
        'electricidad',
      ]);
      expect(await tecnicos.contarEspecialistas(), 2);
    },
  );
  test('perfil y foto persistentes; el listado muestra foto; dirección privada separada', () async {
    await guardar(tecnico);
    final ficha = await tecnicos.ficha(tecnico.id);
    expect(ficha.foto, foto);
    expect(ficha.zona, 'Miraflores, Lima');
    expect(ficha.telefono, '+51987654321');
    expect(
      ficha.tecnico.servicioIds,
      unorderedEquals(['computadoras', 'pintura']),
    );
    expect(ficha.zona, isNot(tecnico.direccion));
    final market = MarketplaceRepository(local);
    addTearDown(market.dispose);
    expect((await market.especialistas('computadoras')).single.foto, foto);
    final reopened = TecnicosRepository(local);
    addTearDown(reopened.dispose);
    expect(
      (await reopened.ficha(tecnico.id)).descripcion,
      'Mantenimiento y reparación',
    );
    await expectLater(guardar(cliente), throwsStateError);
  });
  test(
    'favoritos únicos, separados por cliente y solo hacia técnicos',
    () async {
      await tecnicos.favorito(cliente, tecnico.id, true);
      await tecnicos.favorito(cliente, tecnico.id, true);
      expect(await tecnicos.esFavorito(cliente, tecnico.id), isTrue);
      expect(await tecnicos.favoritos(cliente), hasLength(1));
      expect(await tecnicos.favoritos(otro), isEmpty);
      await expectLater(
        tecnicos.favorito(tecnico, cliente.id, true),
        throwsStateError,
      );
      await expectLater(
        tecnicos.favorito(cliente, otro.id, true),
        throwsStateError,
      );
      await tecnicos.favorito(cliente, tecnico.id, false);
      expect(await tecnicos.favoritos(cliente), isEmpty);
    },
  );
  test(
    'fotos de trabajo tienen límite y no se eliminan desde otra cuenta',
    () async {
      await tecnicos.agregarFoto(tecnico, foto, 'Instalación');
      final id = (await tecnicos.fotos(tecnico.id)).single.id;
      expect(
        (await tecnicos.fotos(tecnico.id)).single.descripcion,
        'Instalación',
      );
      final segundo = await crearFixture(users, 't2@example.com', Rol.tecnico, [
        'pintura',
      ]);
      await tecnicos.eliminarFoto(segundo, id);
      expect(await tecnicos.fotos(tecnico.id), hasLength(1));
      await expectLater(
        tecnicos.agregarFoto(cliente, foto, ''),
        throwsStateError,
      );
      for (var i = 1; i < 12; i++) {
        await tecnicos.agregarFoto(tecnico, foto, 'Foto $i');
      }
      await expectLater(
        tecnicos.agregarFoto(tecnico, foto, 'Exceso'),
        throwsStateError,
      );
      await tecnicos.eliminarFoto(tecnico, id);
      expect(await tecnicos.fotos(tecnico.id), hasLength(11));
      await expectLater(
        tecnicos.agregarFoto(tecnico, Uint8List(3 * 1024 * 1024), ''),
        throwsArgumentError,
      );
    },
  );
  test(
    'cualquier cliente autenticado comenta, edita y elimina solo su comentario',
    () async {
      expect(await tecnicos.puedeComentar(cliente, tecnico.id), isTrue);
      await tecnicos.comentar(cliente, tecnico.id, 'Buen trato');
      await tecnicos.comentar(cliente, tecnico.id, 'Buen trato y puntualidad');
      await tecnicos.comentar(otro, tecnico.id, 'Buena comunicación');
      expect(await tecnicos.comentarios(tecnico.id), hasLength(2));
      expect(
        (await tecnicos.comentarios(tecnico.id))
            .where((c) => c.clienteId == cliente.id)
            .single
            .texto,
        'Buen trato y puntualidad',
      );
      await expectLater(
        tecnicos.comentar(tecnico, tecnico.id, 'Autocomentario'),
        throwsStateError,
      );
      await expectLater(
        tecnicos.comentar(cliente, tecnico.id, '   '),
        throwsArgumentError,
      );
      await tecnicos.eliminarComentario(cliente, tecnico.id);
      expect(
        (await tecnicos.comentarios(tecnico.id)).single.clienteId,
        otro.id,
      );
    },
  );
  test(
    'migración v2 conserva usuario y añade perfil público, fotos y favoritos',
    () async {
      const ruta = '/tmp/tecnicerca_perfil_v3_test.db';
      final factory = databaseFactoryFfi;
      await factory.deleteDatabase(ruta);
      final db = await factory.openDatabase(
        ruta,
        options: OpenDatabaseOptions(
          version: 2,
          onCreate: (db, v) async {
            for (final sql in [
              ...LocalDatabase.schema,
              ...LocalDatabase.marketplaceSchema,
            ]) {
              await db.execute(
                sql.replaceFirst(
                  ', modo_cliente INTEGER NOT NULL DEFAULT 0',
                  '',
                ),
              );
            }
            await db.insert('roles', {'id': 'tecnico'});
            await db.insert('usuarios', {
              'id': 44,
              'rol_id': 'tecnico',
              'correo': 'previo@example.com',
              'password_hash': 'hash',
              'salt': 'salt',
            });
            await db.insert('perfiles', {
              'usuario_id': 44,
              'nombre': 'Previo',
              'apellido': 'Técnico',
              'direccion': 'Dirección privada',
            });
          },
        ),
      );
      await db.close();
      final migrated = LocalDatabase(factory: factory, databasePath: ruta);
      final repo = TecnicosRepository(migrated);
      expect((await repo.ficha(44)).tecnico.nombre, 'Previo Técnico');
      expect((await migrated.database).isOpen, isTrue);
      expect(await repo.fotos(44), isEmpty);
      repo.dispose();
      await (await migrated.database).close();
      await factory.deleteDatabase(ruta);
    },
  );
}
