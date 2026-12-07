import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:servicios_tecnicos/data/local/database.dart';
import 'package:servicios_tecnicos/data/catalogo.dart';
import 'package:servicios_tecnicos/data/usuarios_repository.dart';
import 'package:servicios_tecnicos/data/tecnicos_repository.dart';
import 'package:servicios_tecnicos/models/usuario.dart';
import 'package:servicios_tecnicos/models/horario_atencion.dart';
import 'package:servicios_tecnicos/widgets/horario_editor.dart';
import 'package:servicios_tecnicos/widgets/app_menu.dart';
import 'package:servicios_tecnicos/state/app_state.dart';

import 'marketplace_test.dart' show crearFixture;

void main() {
  sqfliteFfiInit();
  test('profesión personalizada, conversión y búsqueda sin acentos', () async {
    final local = LocalDatabase(
      factory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    final users = UsuariosRepository(local);
    final perfiles = TecnicosRepository(local);
    final c = await crearFixture(users, 'cliente@example.com', Rol.cliente, []);
    final t = await users.actualizarEspecialidades(
      c,
      [],
      profesion: 'Técnico en tapicería',
      ofrecer: true,
    );
    expect(t.id, c.id);
    expect(t.rol, Rol.tecnico);
    expect(t.especialidades, ['otros']);
    expect(t.profesion, 'Técnico en tapicería');
    expect(
      (await perfiles.buscar('TAPICERIA')).single.tecnico.id,
      'usuario-${c.id}',
    );
    expect(
      (await perfiles.buscar('cliente tapic')).single.profesion,
      t.profesion,
    );
    expect(await perfiles.buscar('astronauta'), isEmpty);
    await users.actualizarEspecialidades(t, [
      'carpinteria',
    ], profesion: 'Ebanista');
    expect(await perfiles.buscar('tapiceria'), isEmpty);
    expect((await perfiles.buscar('ebanista')).single.tecnico.servicioIds, [
      'carpinteria',
    ]);
    expect((await users.obtener(c.id)).correo, c.correo);
    perfiles.dispose();
    await (await local.database).close();
  });
  test(
    'migración v3 amplía categorías y conserva perfiles existentes',
    () async {
      const ruta = '/tmp/tecnicerca_catalogo_v4_test.db';
      final factory = databaseFactoryFfi;
      await factory.deleteDatabase(ruta);
      final old = await factory.openDatabase(
        ruta,
        options: OpenDatabaseOptions(
          version: 3,
          onCreate: (db, v) async {
            for (final sql in [
              ...LocalDatabase.schema,
              ...LocalDatabase.marketplaceSchema,
              ...LocalDatabase.publicProfileSchema,
            ]) {
              await db.execute(
                sql
                    .replaceFirst(
                      ', modo_cliente INTEGER NOT NULL DEFAULT 0',
                      '',
                    )
                    .replaceFirst(
                      ", profesion TEXT NOT NULL DEFAULT '', horario_json TEXT NOT NULL DEFAULT '[]'",
                      '',
                    ),
              );
            }
            await db.insert('roles', {'id': 'tecnico'});
            await db.insert('usuarios', {
              'id': 33,
              'rol_id': 'tecnico',
              'correo': 'previo@example.com',
              'password_hash': 'hash',
              'salt': 'sal',
            });
            await db.insert('perfiles', {
              'usuario_id': 33,
              'nombre': 'Técnico',
              'apellido': 'Previo',
            });
            await db.insert('tecnico_detalles', {
              'usuario_id': 33,
              'descripcion': 'Perfil conservado',
              'horario': 'Horario anterior',
            });
          },
        ),
      );
      await old.close();
      final local = LocalDatabase(factory: factory, databasePath: ruta);
      final repo = TecnicosRepository(local);
      expect((await repo.ficha(33)).descripcion, 'Perfil conservado');
      expect((await repo.ficha(33)).tecnico.horario, 'Horario anterior');
      expect(await (await local.database).query('categorias'), hasLength(16));
      repo.dispose();
      await (await local.database).close();
      await factory.deleteDatabase(ruta);
    },
  );

  test('horarios con descansos, validación y persistencia', () async {
    const horario = HorarioAtencion(
      dias: [1, 2, 3, 4, 5],
      turnos: [Turno(480, 720), Turno(840, 1080)],
    );
    expect(horario.error, isNull);
    expect(horario.resumen, contains('08:00–12:00 / 14:00–18:00'));
    expect(HorarioAtencion.parse(horario.toJson()).toJson(), horario.toJson());
    expect(
      const HorarioAtencion(turnos: [Turno(500, 720), Turno(700, 1000)]).error,
      isNotNull,
    );
    expect(const HorarioAtencion(turnos: [Turno(720, 480)]).error, isNotNull);
    expect(
      const HorarioAtencion(dias: [], turnos: [Turno(480, 720)]).error,
      isNotNull,
    );
    final local = LocalDatabase(
      factory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    final users = UsuariosRepository(local);
    final repo = TecnicosRepository(local);
    final t = await crearFixture(users, 'tec@example.com', Rol.tecnico, [
      'carpinteria',
    ]);
    await repo.guardarFicha(
      t,
      telefono: '',
      whatsapp: '',
      descripcion: '',
      zona: '',
      experiencia: '',
      horario: horario.resumen,
      horarioJson: horario.toJson(),
    );
    expect((await repo.ficha(t.id)).horarioJson, horario.toJson());
    repo.dispose();
    await (await local.database).close();
  });
  test('catálogo ampliado conserva identificadores y añade profesiones', () {
    expect(serviciosDisponibles.length, 16);
    expect(serviciosDisponibles.map((s) => s.id).toSet().length, 16);
    expect(buscarServicios('carpinteria').single.id, 'carpinteria');
    expect(buscarServicios('mecanica').single.id, 'mecanica');
  });
  testWidgets('horario abre reloj visual sin campo de texto', (tester) async {
    var h = const HorarioAtencion(turnos: [Turno(480, 720), Turno(840, 1080)]);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => SingleChildScrollView(
              child: HorarioEditor(
                value: h,
                onChanged: (value) => setState(() => h = value),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('08:00'), findsOneWidget);
    expect(find.text('14:00'), findsOneWidget);
    await tester.tap(find.text('08:00'));
    await tester.pumpAndSettle();
    expect(find.byType(TimePickerDialog), findsOneWidget);
    expect(
      tester
          .widget<TimePickerDialog>(find.byType(TimePickerDialog))
          .initialEntryMode,
      TimePickerEntryMode.dialOnly,
    );
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
  });
  testWidgets(
    'menú de cliente ofrece servicios y menú técnico explora y previsualiza',
    (tester) async {
      final state = AppState(
        usuario: const Usuario(
          id: 1,
          rol: Rol.cliente,
          nombre: 'Ana',
          apellido: 'Pérez',
          correo: 'a@example.com',
          direccion: '',
          especialidades: [],
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: AppBar(actions: [AppMenu(state: state)]),
          ),
        ),
      );
      await tester.tap(find.byTooltip('Menú'));
      await tester.pumpAndSettle();
      expect(find.text('Quiero ofrecer mis servicios'), findsOneWidget);
      expect(find.text('Favoritos'), findsOneWidget);
      expect(find.text('Aprender'), findsOneWidget);
      await tester.tapAt(const Offset(5, 500));
      await tester.pumpAndSettle();
      state.usuario = const Usuario(
        id: 1,
        rol: Rol.tecnico,
        nombre: 'Ana',
        apellido: 'Pérez',
        correo: 'a@example.com',
        direccion: '',
        especialidades: ['otros'],
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: AppBar(actions: [AppMenu(state: state)]),
          ),
        ),
      );
      await tester.tap(find.byTooltip('Menú'));
      await tester.pumpAndSettle();
      expect(find.text('Explorar perfiles'), findsOneWidget);
      expect(find.text('Ver mi perfil público'), findsOneWidget);
      expect(find.text('Quiero ofrecer mis servicios'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      state.dispose();
    },
  );
}
