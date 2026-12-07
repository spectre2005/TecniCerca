import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:servicios_tecnicos/data/catalogo.dart';
import 'package:servicios_tecnicos/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test(
    'cada servicio tiene tres especialistas propios y motivos de consulta',
    () {
      final ids = <String>{};
      for (final servicio in serviciosDisponibles.take(5)) {
        final especialistas = tecnicosPara(servicio);
        expect(especialistas, hasLength(3));
        expect(servicio.problemas.length, greaterThanOrEqualTo(5));
        for (final tecnico in especialistas) {
          expect(tecnico.servicioIds, contains(servicio.id));
          expect(ids.add(tecnico.id), isTrue);
        }
      }
      expect(ids, hasLength(15));
    },
  );

  test('la búsqueda entiende categoría, problemas, mayúsculas y acentos', () {
    expect(
      buscarServicios('  TECNOLOGIA ').map((s) => s.id),
      contains('computadoras'),
    );
    expect(buscarServicios('gasfiteria').single.id, 'gasfiteria');
    expect(
      buscarServicios('refrigeradora no enfria').single.id,
      'electrodomesticos',
    );
    expect(buscarServicios('fuga de agua').single.id, 'gasfiteria');
    expect(
      buscarServicios('hogar'),
      hasLength(
        serviciosDisponibles.where((s) => s.categoria == 'Hogar').length,
      ),
    );
    expect(buscarServicios(''), hasLength(serviciosDisponibles.length));
    expect(buscarServicios('aviones'), isEmpty);
  });

  test(
    'la dirección se reutiliza y cada solicitud conserva su dirección',
    () async {
      final state = AppState();
      addTearDown(state.dispose);
      await state.cargar();
      expect(state.direccionPrincipal, isEmpty);
      expect(state.notificaciones, isEmpty);

      await state.guardarDireccion('  Av. Los Olivos 123, Lima  ');
      final servicio = serviciosDisponibles.first;
      final primera = await state.crearSolicitud(
        servicio: servicio,
        tecnico: tecnicosPara(servicio).first,
        problema: servicio.problemas.first,
        direccion: state.direccionPrincipal,
      );
      await state.guardarDireccion('Calle Las Flores 456, Lima');
      expect(primera.direccion, 'Av. Los Olivos 123, Lima');
      final segunda = await state.crearSolicitud(
        servicio: servicio,
        tecnico: tecnicosPara(servicio).last,
        problema: servicio.problemas[1],
        direccion: 'Jr. Arequipa 789, Lima',
      );
      expect(state.direccionPrincipal, segunda.direccion);

      final recargado = AppState();
      addTearDown(recargado.dispose);
      await recargado.cargar();
      expect(recargado.direccionPrincipal, 'Jr. Arequipa 789, Lima');
      expect(recargado.solicitudes, hasLength(2));
      expect(recargado.solicitudes.last.id, primera.id);
      expect(recargado.solicitudes.last.direccion, 'Av. Los Olivos 123, Lima');
      expect(recargado.errorPersistencia, isNull);
    },
  );

  test(
    'los avisos leídos persisten y cada operación nueva vuelve a avisar',
    () async {
      final state = AppState();
      addTearDown(state.dispose);
      final servicio = serviciosDisponibles[1];
      final solicitud = await state.crearSolicitud(
        servicio: servicio,
        tecnico: tecnicosPara(servicio).first,
        problema: servicio.problemas.first,
        direccion: 'Av. Lima 123',
      );
      expect(state.noLeidas, 1);
      expect(state.notificaciones.single.solicitudId, solicitud.id);
      await state.marcarTodasLeidas();
      expect(state.noLeidas, 0);

      await state.cancelarSolicitud(solicitud.id);
      expect(state.solicitudes.single.estado, 'Cancelada');
      expect(state.noLeidas, 1);
      expect(state.notificaciones, hasLength(2));
      await state.cancelarSolicitud(solicitud.id);
      expect(state.notificaciones, hasLength(2));
      await state.marcarLeida(state.notificaciones.first.id);

      final recargado = AppState();
      addTearDown(recargado.dispose);
      await recargado.cargar();
      expect(recargado.noLeidas, 0);
      expect(recargado.solicitudes.single.estado, 'Cancelada');
      await recargado.crearSolicitud(
        servicio: servicio,
        tecnico: tecnicosPara(servicio).last,
        problema: servicio.problemas[1],
        direccion: recargado.direccionPrincipal,
      );
      expect(recargado.noLeidas, 1);
      expect(recargado.notificaciones, hasLength(3));
    },
  );

  test('un técnico de otra categoría no puede recibir una solicitud', () async {
    final state = AppState();
    addTearDown(state.dispose);
    await expectLater(
      state.crearSolicitud(
        servicio: serviciosDisponibles.first,
        tecnico: tecnicosPara(serviciosDisponibles[1]).first,
        problema: 'No enciende',
        direccion: 'Av. Lima 123',
      ),
      throwsArgumentError,
    );
    expect(state.solicitudes, isEmpty);
  });

  test(
    'carga dañada termina y permite volver a guardar una dirección',
    () async {
      SharedPreferences.setMockInitialValues({
        AppState.storageKey: '{incompleto',
      });
      final state = AppState();
      addTearDown(state.dispose);
      await state.cargar();
      expect(state.cargando, isFalse);
      expect(state.errorPersistencia, isNotNull);
      await state.guardarDireccion('Av. Nueva 123');
      expect(state.errorPersistencia, isNull);
      final recargado = AppState();
      addTearDown(recargado.dispose);
      await recargado.cargar();
      expect(recargado.direccionPrincipal, 'Av. Nueva 123');
    },
  );

  test(
    'una solicitud corrupta no descarta los demás datos guardados',
    () async {
      SharedPreferences.setMockInitialValues({
        AppState.storageKey: jsonEncode({
          'version': 1,
          'direccionPrincipal': 'Av. Guardada 123',
          'solicitudes': [
            {'id': 'incompleta'},
            {
              'id': 'solicitud-valida',
              'servicioId': serviciosDisponibles.first.id,
              'tecnicoId': tecnicosDisponibles.first.id,
              'problema': 'Mantenimiento',
              'direccion': 'Av. Anterior 456',
              'fecha': '2026-10-01T10:00:00.000',
              'estado': 'Pendiente',
            },
          ],
          'notificaciones': [],
        }),
      });
      final state = AppState();
      addTearDown(state.dispose);
      await state.cargar();
      expect(state.direccionPrincipal, 'Av. Guardada 123');
      expect(state.solicitudes.single.id, 'solicitud-valida');
      expect(state.errorPersistencia, isNotNull);
    },
  );

  test(
    'guardar durante la carga y en paralelo conserva la última revisión',
    () async {
      final state = AppState();
      addTearDown(state.dispose);
      await Future.wait([
        state.guardarDireccion('Av. Primera 123'),
        state.guardarDireccion('Av. Segunda 456'),
        state.guardarDireccion('Av. Última 789'),
      ]);
      final recargado = AppState();
      addTearDown(recargado.dispose);
      await recargado.cargar();
      expect(recargado.direccionPrincipal, 'Av. Última 789');
    },
  );

  test(
    'fallos de disco son visibles y se pueden reintentar sin duplicar datos',
    () async {
      final preferences = _PreferencesConFallo();
      final state = AppState(preferences: preferences);
      addTearDown(state.dispose);
      final servicio = serviciosDisponibles.first;
      await state.crearSolicitud(
        servicio: servicio,
        tecnico: tecnicosPara(servicio).first,
        problema: servicio.problemas.first,
        direccion: 'Av. Local 123',
      );
      expect(state.errorPersistencia, isNotNull);
      expect(state.solicitudes, hasLength(1));
      expect(state.notificaciones, hasLength(1));

      preferences.fallar = false;
      await state.reintentarGuardado();
      expect(state.errorPersistencia, isNull);
      final recargado = AppState(preferences: preferences);
      addTearDown(recargado.dispose);
      await recargado.cargar();
      expect(recargado.solicitudes, hasLength(1));
      expect(recargado.notificaciones, hasLength(1));
      expect(recargado.direccionPrincipal, 'Av. Local 123');
    },
  );
}

class _PreferencesConFallo extends Fake implements SharedPreferences {
  bool fallar = true;
  final Map<String, String> _datos = {};

  @override
  String? getString(String key) => _datos[key];

  @override
  Future<bool> setString(String key, String value) async {
    if (fallar) throw StateError('Disco no disponible');
    _datos[key] = value;
    return true;
  }
}
