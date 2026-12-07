import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:servicios_tecnicos/app.dart';
import 'package:servicios_tecnicos/data/local/database.dart';
import 'package:servicios_tecnicos/data/usuarios_repository.dart';
import 'package:servicios_tecnicos/data/tecnicos_repository.dart';
import 'package:servicios_tecnicos/models/usuario.dart';
import 'package:servicios_tecnicos/state/app_state.dart';

import 'marketplace_test.dart' show crearFixture;

void main() {
  sqfliteFfiInit();

  testWidgets('menú alterna modos y conserva el perfil profesional', (
    tester,
  ) async {
    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      final local = LocalDatabase(
        factory: databaseFactoryFfi,
        databasePath: inMemoryDatabasePath,
      );
      final users = UsuariosRepository(local);
      final perfiles = TecnicosRepository(local);
      addTearDown(() async {
        perfiles.dispose();
        await (await local.database).close();
      });
      final cliente = await crearFixture(
        users,
        'modo@example.com',
        Rol.cliente,
        [],
      );
      final state = AppState(usuario: cliente, repository: users);
      addTearDown(state.dispose);
      await tester.pumpWidget(ServiciosTecnicosApp(state: state));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Menú').first);
      await tester.pumpAndSettle();
      expect(find.text('Quiero ofrecer mis servicios'), findsOneWidget);
      expect(find.text('Volver como profesional'), findsNothing);
      await tester.tap(find.byTooltip('Cerrar menú'));
      await tester.pumpAndSettle();

      await state.actualizarEspecialidades(['computadoras'], ofrecer: true);
      await tester.pumpAndSettle();
      expect(find.text('Mi espacio de trabajo'), findsOneWidget);
      await tester.tap(find.byTooltip('Menú').first);
      await tester.pumpAndSettle();
      final clienteActivo = Completer<void>();
      void esperarCliente() {
        if (state.usuario!.rol == Rol.cliente && !clienteActivo.isCompleted) {
          clienteActivo.complete();
        }
      }

      state.addListener(esperarCliente);
      await tester.tap(find.text('Volver como usuario'));
      await tester.pumpAndSettle();
      await clienteActivo.future.timeout(const Duration(seconds: 10));
      state.removeListener(esperarCliente);
      await tester.pumpAndSettle();
      expect(state.usuario!.rol, Rol.cliente);
      expect(state.usuario!.tienePerfilProfesional, isTrue);
      expect((await users.obtener(cliente.id)).rol, Rol.cliente);
      expect(await perfiles.contarEspecialistas(), 1);
      expect((await perfiles.ficha(cliente.id)).tecnico.servicioIds, [
        'computadoras',
      ]);
      await tester.tap(find.byTooltip('Menú').first);
      await tester.pumpAndSettle();
      expect(find.text('Quiero ofrecer mis servicios'), findsNothing);
      final profesionalActivo = Completer<void>();
      void esperarProfesional() {
        if (state.usuario!.rol == Rol.tecnico &&
            !profesionalActivo.isCompleted) {
          profesionalActivo.complete();
        }
      }

      state.addListener(esperarProfesional);
      await tester.tap(find.text('Volver como profesional'));
      await tester.pumpAndSettle();
      await profesionalActivo.future.timeout(const Duration(seconds: 10));
      state.removeListener(esperarProfesional);
      await tester.pumpAndSettle();
      expect(state.usuario!.rol, Rol.tecnico);
      expect((await users.obtener(cliente.id)).rol, Rol.tecnico);
      expect(state.usuario!.especialidades, ['computadoras']);
      expect(find.text('Mi espacio de trabajo'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
