import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:servicios_tecnicos/data/local/database.dart';
import 'package:servicios_tecnicos/data/marketplace_repository.dart';
import 'package:servicios_tecnicos/data/usuarios_repository.dart';
import 'package:servicios_tecnicos/data/catalogo.dart';
import 'package:servicios_tecnicos/models/usuario.dart';
import 'package:servicios_tecnicos/models/solicitud.dart';
import 'package:servicios_tecnicos/models/horario_atencion.dart';
import 'package:servicios_tecnicos/state/app_state.dart';
import 'package:servicios_tecnicos/widgets/app_menu.dart';
import 'package:servicios_tecnicos/features/profile/profile_page.dart';
import 'package:servicios_tecnicos/features/home/cliente_shell.dart';
import 'package:servicios_tecnicos/features/requests/requests_page.dart';

import 'marketplace_test.dart' show crearFixture;

const _cliente = Usuario(
  id: 1,
  rol: Rol.cliente,
  nombre: 'Cliente',
  apellido: 'Prueba',
  correo: 'c@example.com',
  direccion: 'Lima',
  especialidades: [],
);

class _State extends AppState {
  _State() : super(usuario: _cliente);
  Solicitud item = Solicitud(
    id: 'test',
    servicio: serviciosDisponibles.first,
    tecnico: tecnicosDisponibles.first,
    problema: 'Falla',
    direccion: 'Lima',
    fecha: DateTime(2026),
    estado: 'Aceptada',
  );
  @override
  List<Solicitud> get solicitudes => [item];
  @override
  Future<void> cancelarSolicitud(String id, {String motivo = ''}) async {
    item = item.copyWith(estado: 'Cancelada', motivoCancelacion: motivo);
    notifyListeners();
  }
}

void main() {
  sqfliteFfiInit();
  test(
    'cancelación aceptada requiere motivo y persiste para ambas cuentas',
    () async {
      final local = LocalDatabase(
        factory: databaseFactoryFfi,
        databasePath: inMemoryDatabasePath,
      );
      final repo = UsuariosRepository(local);
      final market = MarketplaceRepository(local);
      final c = await crearFixture(repo, 'c@example.com', Rol.cliente, []);
      final t = await crearFixture(repo, 't@example.com', Rol.tecnico, [
        'computadoras',
      ]);
      final state = AppState(usuario: c, repository: repo, marketplace: market);
      await state.cargar();
      final s = await state.crearSolicitud(
        servicio: serviciosDisponibles.first,
        tecnico: (await market.especialistas('computadoras')).single,
        problema: 'No enciende',
        direccion: c.direccion,
      );
      await market.cambiarEstado(t, s.id, 'Aceptada');
      await expectLater(state.cancelarSolicitud(s.id), throwsStateError);
      expect((await market.solicitudes(t)).single.estado, 'Aceptada');
      await state.cancelarSolicitud(s.id, motivo: 'Cambio de planes');
      expect(
        (await market.solicitudes(t)).single.motivoCancelacion,
        'Cambio de planes',
      );
      expect((await market.solicitudes(c)).single.estado, 'Cancelada');
      expect(
        (await market.avisos(t.id)).first.mensaje,
        contains('Cambio de planes'),
      );
      state.dispose();
      market.dispose();
      await (await local.database).close();
    },
  );
  test('horario resume días consecutivos y conserva descansos', () {
    expect(
      const HorarioAtencion(
        dias: [1, 2, 3, 4, 5, 6],
        turnos: [Turno(480, 720), Turno(840, 1080)],
      ).resumen,
      'De lunes a sábado · 08:00–12:00 / 14:00–18:00',
    );
    expect(
      const HorarioAtencion(turnos: [Turno(480, 720)]).resumen,
      startsWith('De lunes a domingo'),
    );
    expect(
      const HorarioAtencion(dias: [6, 1, 3], turnos: [Turno(480, 720)]).resumen,
      startsWith('Lunes, miércoles, sábado'),
    );
  });
  testWidgets(
    'panel lateral ocupa 75 por ciento, altura completa y muestra logo',
    (tester) async {
      final state = AppState(usuario: _cliente);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: AppBar(actions: [AppMenu(state: state)]),
          ),
        ),
      );
      await tester.tap(find.byTooltip('Menú'));
      await tester.pumpAndSettle();
      final panel = tester.getRect(find.byKey(const ValueKey('app-sidebar')));
      final pantalla = tester.view.physicalSize / tester.view.devicePixelRatio;
      expect(panel.width, pantalla.width * .75);
      expect(panel.height, pantalla.height);
      expect(panel.right, pantalla.width);
      expect(find.text('TecniCerca'), findsOneWidget);
      expect(find.text('Favoritos'), findsOneWidget);
      await tester.tap(find.byTooltip('Cerrar menú'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('app-sidebar')), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      state.dispose();
    },
  );
  testWidgets(
    'perfil invitado solo muestra inicio de sesión y barra cliente tiene tres destinos',
    (tester) async {
      final state = AppState(onLogin: () async => false);
      await tester.pumpWidget(
        MaterialApp(
          home: ProfilePage(state: state, onRequests: () {}, onLearning: () {}),
        ),
      );
      expect(find.text('Iniciar sesión'), findsOneWidget);
      expect(find.text('Mis datos'), findsNothing);
      expect(find.text('Mi dirección'), findsNothing);
      expect(find.byTooltip('Menú'), findsNothing);
      await tester.pumpWidget(MaterialApp(home: ClienteShell(state: state)));
      expect(find.byType(NavigationDestination), findsNWidgets(3));
      expect(find.text('Aprender'), findsNothing);
      expect(find.text('Favoritos'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      state.dispose();
    },
  );
  testWidgets('cancelación en pantalla valida el motivo antes de cerrar', (
    tester,
  ) async {
    final state = _State();
    await tester.pumpWidget(
      MaterialApp(
        home: RequestsPage(state: state, onExplore: () {}),
      ),
    );
    await tester.tap(find.text('Computadoras'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Cancelar solicitud'),
      250,
      scrollable: find
          .descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('Cancelar solicitud'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sí, cancelar'));
    await tester.pumpAndSettle();
    expect(find.text('Escribe el motivo de cancelación'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('cancel-reason')),
      'Ya solucioné el problema',
    );
    await tester.tap(find.text('Sí, cancelar'));
    await tester.pumpAndSettle();
    expect(state.item.estado, 'Cancelada');
    expect(state.item.motivoCancelacion, 'Ya solucioné el problema');
    await tester.pumpWidget(const SizedBox.shrink());
    state.dispose();
  });
}
