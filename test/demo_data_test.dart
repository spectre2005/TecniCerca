import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:servicios_tecnicos/data/catalogo.dart';
import 'package:servicios_tecnicos/data/demo_data.dart';
import 'package:servicios_tecnicos/data/local/database.dart';
import 'package:servicios_tecnicos/data/marketplace_repository.dart';
import 'package:servicios_tecnicos/data/tecnicos_repository.dart';
import 'package:servicios_tecnicos/data/usuarios_repository.dart';
import 'package:servicios_tecnicos/models/horario_atencion.dart';
import 'package:servicios_tecnicos/models/usuario.dart';
import 'package:servicios_tecnicos/models/solicitud.dart';

import 'marketplace_test.dart' show crearFixture;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  test(
    '16 perfiles completos con imágenes, acceso y carga sin duplicados',
    () async {
      final local = LocalDatabase(
        factory: databaseFactoryFfi,
        databasePath: inMemoryDatabasePath,
      );
      final users = UsuariosRepository(local);
      final tecnicos = TecnicosRepository(local);
      final market = MarketplaceRepository(local);
      addTearDown(() async {
        tecnicos.dispose();
        market.dispose();
        await (await local.database).close();
      });
      final original = await crearFixture(
        users,
        'real@example.com',
        Rol.tecnico,
        ['computadoras'],
      );
      await DemoData(local).cargar();
      expect(await tecnicos.contarEspecialistas(), 17);
      final fotos = <String>{};
      final trabajos = <String>{};
      for (final service in serviciosDisponibles) {
        final perfiles = await market.especialistas(service.id);
        final demo = perfiles.firstWhere((p) => p.nombre.contains('(Demo)'));
        final ficha = await tecnicos.ficha(TecnicosRepository.idDe(demo.id));
        expect(ficha.correo, '${service.id}@${DemoData.domain}');
        expect(ficha.descripcion, contains('ficticio'));
        expect(ficha.telefono, isNotEmpty);
        expect(ficha.zona, contains('Lima'));
        expect(HorarioAtencion.parse(ficha.horarioJson).turnos, hasLength(2));
        final portfolio = await tecnicos.fotos(
          TecnicosRepository.idDe(demo.id),
        );
        expect(portfolio, hasLength(1));
        fotos.add(base64Encode(ficha.foto!));
        trabajos.add(base64Encode(portfolio.single.imagen));
        final codec = await ui.instantiateImageCodec(ficha.foto!);
        final frame = await codec.getNextFrame();
        expect(frame.image.width, 320);
        expect(frame.image.height, 320);
        frame.image.dispose();
        codec.dispose();
      }
      expect(fotos, hasLength(16));
      expect(trabajos, hasLength(16));
      final cuenta = await users.login(
        'computadoras@${DemoData.domain}',
        DemoData.password,
      );
      expect(cuenta.rol, Rol.tecnico);
      final cliente = await crearFixture(
        users,
        'cliente@example.com',
        Rol.cliente,
        [],
      );
      final tecnico = (await market.especialistas('computadoras'))
          .firstWhere((t) => t.id == 'usuario-${cuenta.id}');
      await market.crear(
        cliente,
        Solicitud(
          id: 'solicitud-demo',
          servicio: serviciosDisponibles.first,
          tecnico: tecnico,
          problema: 'Mi laptop no enciende',
          direccion: cliente.direccion,
          fecha: DateTime(2026),
        ),
      );
      await market.cambiarEstado(cuenta, 'solicitud-demo', 'Aceptada');
      expect((await market.solicitudes(cliente)).single.estado, 'Aceptada');
      await users.actualizarEspecialidades(cuenta, [
        'computadoras',
      ], profesion: 'Profesión editada');
      await DemoData(local).cargar();
      expect(await tecnicos.contarEspecialistas(), 17);
      expect((await users.obtener(cuenta.id)).profesion, 'Profesión editada');
      expect((await users.obtener(original.id)).correo, original.correo);
      final db = await local.database;
      expect((await db.query('fotos_trabajo')).length, 16);
    },
  );
}
