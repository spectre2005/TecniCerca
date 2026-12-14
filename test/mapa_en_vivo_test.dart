import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:servicios_tecnicos/core/services/location_service.dart';
import 'package:servicios_tecnicos/data/catalogo.dart';
import 'package:servicios_tecnicos/data/local/database.dart';
import 'package:servicios_tecnicos/data/marketplace_repository.dart';
import 'package:servicios_tecnicos/features/map/mapa_especialistas_page.dart';
import 'package:servicios_tecnicos/features/map/seguimiento_page.dart';
import 'package:servicios_tecnicos/models/ficha_tecnico.dart';
import 'package:servicios_tecnicos/models/solicitud.dart';
import 'package:servicios_tecnicos/models/tecnico.dart';
import 'package:servicios_tecnicos/models/usuario.dart';
import 'package:servicios_tecnicos/state/app_state.dart';

import 'support/tecnicos_fake.dart';

const _cliente = Usuario(
  id: 1,
  rol: Rol.cliente,
  nombre: 'Ana',
  apellido: 'Cliente',
  correo: 'ana@example.com',
  direccion: 'Av. Larco 100, Miraflores',
  especialidades: [],
  latitud: -12.1211,
  longitud: -77.0297,
);

Position _pos(double lat, double lon) => Position(
  latitude: lat,
  longitude: lon,
  timestamp: DateTime.now(),
  accuracy: 8,
  altitude: 0,
  altitudeAccuracy: 0,
  heading: 0,
  headingAccuracy: 0,
  speed: 0,
  speedAccuracy: 0,
);

/// GPS simulado: emite las posiciones que el test empuja.
class _GpsFalso extends LocationService {
  _GpsFalso({this.permiso = true});
  final bool permiso;
  // Sin broadcast: guarda las posiciones hasta que la pantalla escuche.
  final posiciones = StreamController<Position>();
  @override
  Future<void> asegurarPermiso() async {
    if (!permiso) throw Exception('No se concedió el permiso.');
  }

  @override
  Future<Position?> ultimaConocida({Duration maxEdad = Duration.zero}) async =>
      null;
  @override
  Stream<Position> seguir({int metros = 10}) => posiciones.stream;
}

class _MapaRepo extends TecnicosFake {
  _MapaRepo(super.local);
  @override
  Future<List<FichaTecnico>> enMapa() async => [
    _ficha(2, 'Luis Gasfitero', 'gasfiteria', -12.11, -77.0),
    _ficha(3, 'Rosa Pintora', 'pintura', -12.17, -77.02),
  ];

  FichaTecnico _ficha(
    int id,
    String nombre,
    String cat,
    double la,
    double lo,
  ) => FichaTecnico(
    tecnico: Tecnico(
      id: 'usuario-$id',
      nombre: nombre,
      especialidad: cat,
      experiencia: '',
      horario: '',
      calificacion: 0,
      icono: Icons.handyman,
      color: Colors.teal,
      servicioIds: [cat],
      latitud: la,
      longitud: lo,
    ),
    correo: '$id@example.com',
    zona: 'Lima',
  );
}

class _MarketFalso extends MarketplaceRepository {
  _MarketFalso(super.local);
  PosicionEnVivo? actual;
  @override
  Future<PosicionEnVivo?> posicionTecnico(Usuario user, String id) async =>
      actual;
}

void main() {
  testWidgets('mapa de especialistas: filtra, muestra distancia y tarjeta', (
    tester,
  ) async {
    final gps = _GpsFalso(permiso: false);
    final state = AppState(
      usuario: _cliente,
      tecnicos: _MapaRepo(LocationDatabase.memoria),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: MapaEspecialistasPage(state: state, location: gps),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('2 especialistas en el mapa'), findsOneWidget);
    // Sin permiso usa la dirección guardada como referencia.
    expect(find.textContaining('usamos tu dirección guardada'), findsOneWidget);
    expect(
      find.textContaining('El más cercano: Luis Gasfitero'),
      findsOneWidget,
    );

    await tester.tap(
      find.descendant(
        of: find.byType(ChoiceChip),
        matching: find.text(
          serviciosDisponibles.firstWhere((s) => s.id == 'pintura').nombre,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 especialista en el mapa'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('pin-usuario-3')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tarjeta-usuario-3')), findsOneWidget);
    expect(find.text('Ver perfil y contratar'), findsOneWidget);
    unawaited(gps.posiciones.close());
  });

  testWidgets('el cliente ve al técnico acercarse en vivo', (tester) async {
    final market = _MarketFalso(LocationDatabase.memoria);
    final state = AppState(usuario: _cliente, marketplace: market);
    final request = Solicitud(
      id: 'trabajo-1',
      servicio: serviciosDisponibles.first,
      tecnico: tecnicosDisponibles.first,
      problema: 'No enciende',
      direccion: _cliente.direccion,
      fecha: DateTime(2026),
      estado: 'Aceptada',
      latitud: -12.1211,
      longitud: -77.0297,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: SeguimientoPage(
          state: state,
          request: request,
          intervalo: const Duration(seconds: 1),
        ),
      ),
    );
    await tester.pump();
    expect(find.textContaining('aún no comparte'), findsOneWidget);

    market.actual = PosicionEnVivo(
      latitud: -12.0970,
      longitud: -77.0360,
      fecha: DateTime.now(),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.textContaining(RegExp(r'Faltan 2,\d km')), findsOneWidget);
    expect(find.textContaining('Actualizado'), findsOneWidget);

    market.actual = PosicionEnVivo(
      latitud: -12.1212,
      longitud: -77.0298,
      fecha: DateTime.now(),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('Tu técnico llegó a tu dirección.'), findsOneWidget);
    // Cierra la pantalla para detener el sondeo.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('el técnico comparte su posición desde el mapa en vivo', (
    tester,
  ) async {
    final compartidas = <(double, double)>[];
    final market = _MarketCompartir(LocationDatabase.memoria, compartidas);
    const tecnico = Usuario(
      id: 2,
      rol: Rol.tecnico,
      nombre: 'Luis',
      apellido: 'Técnico',
      correo: 'luis@example.com',
      direccion: '',
      especialidades: ['computadoras'],
    );
    final state = AppState(usuario: tecnico, marketplace: market);
    final gps = _GpsFalso();
    await tester.pumpWidget(
      MaterialApp(
        home: SeguimientoPage(
          state: state,
          location: gps,
          request: Solicitud(
            id: 'trabajo-1',
            servicio: serviciosDisponibles.first,
            tecnico: tecnicosDisponibles.first,
            problema: 'No enciende',
            direccion: 'Av. Larco 100',
            clienteNombre: 'Ana Cliente',
            fecha: DateTime(2026),
            estado: 'Aceptada',
            latitud: -12.1211,
            longitud: -77.0297,
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Buscando tu ubicación…'), findsOneWidget);
    gps.posiciones.add(_pos(-12.0970, -77.0360));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('Faltan'), findsOneWidget);
    expect(compartidas, isEmpty);

    await tester.tap(find.byKey(const ValueKey('compartir-ubicacion')));
    await tester.pump();
    expect(compartidas, [(-12.0970, -77.0360)]);
    gps.posiciones.add(_pos(-12.11, -77.03));
    await tester.pump(const Duration(milliseconds: 100));
    expect(compartidas.last, (-12.11, -77.03));

    await tester.pumpWidget(const SizedBox());
    expect(market.detenido, isTrue);
    unawaited(gps.posiciones.close());
  });
}

class _MarketCompartir extends MarketplaceRepository {
  _MarketCompartir(super.local, this.compartidas);
  final List<(double, double)> compartidas;
  bool detenido = false;
  @override
  Future<void> compartirPosicion(
    Usuario tecnico,
    String trabajoId, {
    required double latitud,
    required double longitud,
    double? precision,
  }) async => compartidas.add((latitud, longitud));
  @override
  Future<void> dejarDeCompartir(Usuario tecnico, String trabajoId) async =>
      detenido = true;
}

/// Base sin abrir: los repositorios falsos no la usan.
abstract final class LocationDatabase {
  static final memoria = LocalDatabase(
    factory: databaseFactoryFfi,
    databasePath: inMemoryDatabasePath,
  );
}
