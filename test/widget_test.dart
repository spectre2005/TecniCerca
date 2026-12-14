import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:servicios_tecnicos/app.dart';
import 'package:servicios_tecnicos/core/app_theme.dart';
import 'package:servicios_tecnicos/data/catalogo.dart';
import 'package:servicios_tecnicos/features/home/home_page.dart';
import 'package:servicios_tecnicos/features/services/request_form_page.dart';
import 'package:servicios_tecnicos/state/app_state.dart';
import 'package:servicios_tecnicos/data/marketplace_repository.dart';
import 'package:servicios_tecnicos/data/local/database.dart';
import 'package:servicios_tecnicos/models/tecnico.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _Marketplace extends MarketplaceRepository {
  _Marketplace() : super(LocalDatabase(factory: databaseFactoryFfi));
  @override
  Future<List<Tecnico>> especialistas(String servicioId) async => [
    Tecnico(
      id: 'usuario-1',
      nombre: 'María Registrada',
      especialidad: 'Computadoras',
      experiencia: '',
      horario: '',
      calificacion: 0,
      icono: Icons.handyman,
      color: Colors.teal,
      servicioIds: ['computadoras'],
    ),
  ];
}

Future<AppState> loadedState({MarketplaceRepository? marketplace}) async {
  SharedPreferences.setMockInitialValues({});
  final state = AppState(
    preferences: await SharedPreferences.getInstance(),
    marketplace: marketplace,
  );
  await state.cargar();
  return state;
}

void main() {
  testWidgets(
    'dirección, problema, especialista, solicitud y avisos conectados',
    (tester) async {
      final state = await loadedState(marketplace: _Marketplace());
      addTearDown(state.dispose);
      await state.guardarDireccion('Av. Arequipa 123, Lima');
      await tester.pumpWidget(ServiciosTecnicosApp(state: state));
      await tester.pumpAndSettle();
      expect(find.text('TecniCerca'), findsOneWidget);
      expect(
        tester
            .widget<Badge>(find.byKey(const ValueKey('notification-badge')))
            .isLabelVisible,
        isFalse,
      );
      final service = find.byKey(const ValueKey('service-computadoras'));
      await tester.scrollUntilVisible(
        service,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(service);
      await tester.pumpAndSettle();

      expect(find.text('José Salazar'), findsNothing);
      final problem = serviciosDisponibles.first.problemas.first;
      expect(find.text('Cuéntanos qué sucede'), findsNothing);
      final specialist = find.byKey(const ValueKey('choose-usuario-1'));
      await tester.scrollUntilVisible(
        specialist,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('María Registrada'), findsOneWidget);
      await tester.tap(specialist);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Contratar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(problem));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('request-address')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      final address = tester.widget<TextFormField>(
        find.byKey(const ValueKey('request-address')),
      );
      expect(address.controller!.text, 'Av. Arequipa 123, Lima');
      final submit = find.byKey(const ValueKey('submit-request'));
      await tester.scrollUntilVisible(
        submit,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(state.solicitudes, hasLength(1));
      expect(state.solicitudes.single.problema, problem);
      expect(state.solicitudes.single.tecnico.nombre, 'María Registrada');
      expect(state.noLeidas, 1);
      expect(find.text('Mis solicitudes'), findsOneWidget);
      await tester.tap(find.text('Explorar'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Badge>(find.byKey(const ValueKey('notification-badge')))
            .isLabelVisible,
        isTrue,
      );
      await tester.tap(find.byTooltip('Notificaciones'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Marcar todas como leídas'));
      await tester.pumpAndSettle();
      expect(state.noLeidas, 0);
      expect(find.text('Solicitud registrada'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Badge>(find.byKey(const ValueKey('notification-badge')))
            .isLabelVisible,
        isFalse,
      );
      await state.cancelarSolicitud(state.solicitudes.single.id);
      await tester.pumpAndSettle();
      expect(state.noLeidas, 1);
      expect(
        tester
            .widget<Badge>(find.byKey(const ValueKey('notification-badge')))
            .isLabelVisible,
        isTrue,
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final size in [const Size(360, 800), const Size(800, 600)]) {
    testWidgets('búsqueda y cuadrícula de servicios en $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final state = await loadedState();
      addTearDown(state.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: HomePage(
            state: state,
            onNotifications: () {},
            onLearning: () {},
            onRequests: () {},
          ),
        ),
      );
      final homeGrid = tester.widget<SliverGrid>(find.byType(SliverGrid));
      expect(homeGrid.delegate.estimatedChildCount, 9);
      await tester.ensureVisible(find.text('Ver más'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver más'));
      await tester.pumpAndSettle();
      expect(find.text('Todas las categorías'), findsOneWidget);
      final categoriesGrid = tester.widget<GridView>(find.byType(GridView));
      expect(
        categoriesGrid.childrenDelegate.estimatedChildCount,
        serviciosDisponibles.length,
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('service-otros')),
        150,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.byKey(const ValueKey('service-otros')), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      final search = find.byKey(const ValueKey('service-search'));
      await tester.scrollUntilVisible(
        search,
        -150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.enterText(search, 'FUGA');
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('service-gasfiteria')),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('service-gasfiteria')), findsOneWidget);
      final gas = find.byKey(const ValueKey('service-gasfiteria'));
      await tester.ensureVisible(gas);
      await tester.pumpAndSettle();
      expect(gas, findsOneWidget);
      expect(find.byKey(const ValueKey('service-electricidad')), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.byTooltip('Limpiar búsqueda'),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Limpiar búsqueda'));
      await tester.pumpAndSettle();
      await tester.enterText(search, 'Tecnología');
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('service-computadoras')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('service-computadoras')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('service-gasfiteria')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'otro problema exige descripción y dirección, sin crear duplicados',
    (tester) async {
      final state = await loadedState();
      addTearDown(state.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: RequestFormPage(
            state: state,
            servicio: serviciosDisponibles.first,
            tecnico: tecnicosPara(serviciosDisponibles.first).first,
            problema: 'Otro problema',
          ),
        ),
      );
      final submit = find.byKey(const ValueKey('submit-request'));
      await tester.scrollUntilVisible(
        submit,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(state.solicitudes, isEmpty);
      expect(find.text('Cuéntanos qué necesitas reparar.'), findsOneWidget);
      expect(
        find.text('Ingresa la dirección o usa tu ubicación actual.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
