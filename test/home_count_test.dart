import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:servicios_tecnicos/data/local/database.dart';
import 'package:servicios_tecnicos/features/home/home_page.dart';
import 'package:servicios_tecnicos/state/app_state.dart';

import 'support/tecnicos_fake.dart';

import 'package:servicios_tecnicos/models/usuario.dart';

const constDummyUser = Usuario(
  id: 1,
  rol: Rol.cliente,
  nombre: 'Cliente',
  apellido: 'Prueba',
  correo: 'c@example.com',
  direccion: '',
  especialidades: [],
);

void main() {
  testWidgets(
    'inicio usa conteo real y se actualiza cuando cambian los perfiles',
    (tester) async {
      final repo = TecnicosFake(LocalDatabase(factory: databaseFactoryFfi));
      final state = AppState(tecnicos: repo);
      await tester.pumpWidget(
        MaterialApp(
          home: HomePage(
            state: state,
            onNotifications: () {},
            onLearning: () {},
            onRequests: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('1 especialista'), findsOneWidget);
      expect(find.text('16 especialidades'), findsNothing);
      repo.totalEspecialistas = 2;
      // Una actualización de perfiles activa el mismo aviso que refresca el conteo.
      await repo.favorito(constDummyUser, 3, true);
      await tester.pumpAndSettle();
      expect(find.text('2 especialistas'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      state.dispose();
      repo.dispose();
    },
  );
}
