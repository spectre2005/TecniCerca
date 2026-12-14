// Capturas reales para los anexos de la documentación (mapa, precios y
// ubicación). Usa SQLite en memoria, las cuentas demo y teselas reales de
// OpenStreetMap (requiere red).
// Ejecutar: flutter test tool/capture_docs_test.dart
// Resultado: docs/capturas/*.png
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/io_client.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:servicios_tecnicos/core/app_theme.dart';
import 'package:servicios_tecnicos/core/services/location_service.dart';
import 'package:servicios_tecnicos/data/catalogo.dart';
import 'package:servicios_tecnicos/data/demo_data.dart';
import 'package:servicios_tecnicos/data/local/database.dart';
import 'package:servicios_tecnicos/data/marketplace_repository.dart';
import 'package:servicios_tecnicos/data/tecnicos_repository.dart';
import 'package:servicios_tecnicos/data/usuarios_repository.dart';
import 'package:servicios_tecnicos/features/home/cliente_shell.dart';
import 'package:servicios_tecnicos/features/map/mapa_especialistas_page.dart';
import 'package:servicios_tecnicos/features/map/seguimiento_page.dart';
import 'package:servicios_tecnicos/features/profile/edit_profile_page.dart';
import 'package:servicios_tecnicos/features/requests/requests_page.dart';
import 'package:servicios_tecnicos/features/services/request_form_page.dart';
import 'package:servicios_tecnicos/features/services/service_page.dart';
import 'package:servicios_tecnicos/features/services/tecnico_detail_page.dart';
import 'package:servicios_tecnicos/models/usuario.dart';
import 'package:servicios_tecnicos/state/app_state.dart';
import 'package:servicios_tecnicos/widgets/mapa/mapa_base.dart';

/// Permite un HttpClient real dentro de la zona de pruebas.
class _RedReal extends HttpOverrides {}

/// GPS fijo: la captura no depende del dispositivo.
class _GpsFijo extends LocationService {
  _GpsFijo(this.lat, this.lon);
  final double lat, lon;
  Position get _p => Position(
    latitude: lat,
    longitude: lon,
    timestamp: DateTime.now(),
    accuracy: 12,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
  );
  @override
  Future<void> asegurarPermiso() async {}
  @override
  Future<Position?> ultimaConocida({Duration maxEdad = Duration.zero}) async =>
      _p;
  @override
  Future<Position> capturar() async => _p;
  @override
  Stream<Position> seguir({int metros = 10}) => Stream.value(_p);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  testWidgets('capturas de la documentación', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final root = GlobalKey();
    const salida = 'docs/capturas';
    Directory(salida).createSync(recursive: true);

    await tester.runAsync(() async {
      const base = 'assets/video_source/tutorial/fuentes';
      for (final family in ['Ahem', 'Roboto', 'TutorialSans']) {
        final loader = FontLoader(family);
        for (final f in ['NotoSans-Regular.ttf', 'NotoSans-Bold.ttf']) {
          loader.addFont(
            Future.value(
              ByteData.sublistView(await File('$base/$f').readAsBytes()),
            ),
          );
        }
        await loader.load();
      }
      // Fuente real de la app (botones, chips y etiquetas la usan).
      final onest = FontLoader('Onest');
      for (final f in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
        onest.addFont(
          Future.value(
            ByteData.sublistView(
              await File('assets/fonts/Onest-$f.ttf').readAsBytes(),
            ),
          ),
        );
      }
      await onest.load();
      final sdk = Directory(
        File(Platform.resolvedExecutable).parent.parent.parent.parent.path,
      );
      final icons = FontLoader('MaterialIcons')
        ..addFont(
          Future.value(
            ByteData.sublistView(
              await File(
                '${sdk.path}/artifacts/material_fonts/MaterialIcons-Regular.otf',
              ).readAsBytes(),
            ),
          ),
        );
      await icons.load();
    });

    final http = HttpOverrides.runWithHttpOverrides(
      () => IOClient(HttpClient()),
      _RedReal(),
    );
    MapaBase.teselas = true;
    MapaBase.proveedor = NetworkTileProvider(
      httpClient: http,
      silenceExceptions: true,
      cachingProvider: const DisabledMapCachingProvider(),
    );

    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    final local = LocalDatabase(
      factory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    final users = UsuariosRepository(local);
    final market = MarketplaceRepository(local);
    final perfiles = TecnicosRepository(local);
    late Usuario cliente, jose;
    // Cliente en Miraflores (cerca del Parque Kennedy).
    const casaLat = -12.1195, casaLon = -77.0335;
    // Posición del técnico en camino (Surquillo, ~1,5 km).
    const rutaLat = -12.1128, rutaLon = -77.0215;

    await tester.runAsync(() async {
      await DemoData(local).cargar();
      final db = await local.database;
      Future<int> idDe(String c) async =>
          (await db.query(
                'usuarios',
                where: 'correo=?',
                whereArgs: ['$c@${DemoData.domain}'],
              )).single['id']!
              as int;
      // Más electricistas para mostrar el orden por distancia.
      for (final c in ['cerrajeria', 'albanileria']) {
        await db.insert('tecnico_categorias', {
          'usuario_id': await idDe(c),
          'categoria_id': 'electricidad',
        });
      }
      final id = await db.insert('usuarios', {
        'rol_id': 'cliente',
        'correo': 'valeria@ejemplo.com',
        'password_hash': base64Encode(List.filled(32, 0)),
        'salt': base64Encode(List.filled(32, 1)),
      });
      await db.insert('perfiles', {
        'usuario_id': id,
        'nombre': 'Valeria',
        'apellido': 'Mendoza',
        'direccion': 'Avenida José Larco 345, dpto 501, Miraflores, Lima',
        'latitud': casaLat,
        'longitud': casaLon,
      });
      cliente = await users.obtener(id);
      jose = await users.obtener(await idDe('electricidad'));
    });

    late AppState client, tech;
    await tester.runAsync(() async {
      client = AppState(
        usuario: cliente,
        repository: users,
        marketplace: market,
        tecnicos: perfiles,
      );
      tech = AppState(
        usuario: jose,
        repository: users,
        marketplace: market,
        tecnicos: perfiles,
      );
      await client.cargar();
      await tech.cargar();
    });

    Future<void> settle({int ciclos = 5}) async {
      for (var i = 0; i < ciclos; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();
    }

    // Las teselas llegan por red y se decodifican fuera del reloj falso.
    Future<void> esperarMapa() => settle(ciclos: 30);

    Future<void> montar(Widget page) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.pumpWidget(
        RepaintBoundary(
          key: root,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            home: page,
          ),
        ),
      );
      await settle();
    }

    Future<void> foto(String name) async {
      FocusManager.instance.primaryFocus?.unfocus();
      await settle();
      await tester.runAsync(() async {
        final boundary =
            root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final im = await boundary.toImage(pixelRatio: 2);
        final png = await im.toByteData(format: ui.ImageByteFormat.png);
        await File('$salida/$name.png').writeAsBytes(png!.buffer.asUint8List());
        im.dispose();
      });
      // ignore: avoid_print
      print('CAPTURA $name');
    }

    Future<void> verKey(Key key) async {
      await tester.scrollUntilVisible(
        find.byKey(key),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -120));
      await settle();
    }

    /// Deja [key] visible con algo de contexto encima.
    Future<void> verConContexto(Key key) async {
      await tester.scrollUntilVisible(
        find.byKey(key),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.drag(find.byType(Scrollable).last, const Offset(0, 160));
      await settle();
    }

    final electricidad = serviciosDisponibles.firstWhere(
      (s) => s.id == 'electricidad',
    );

    // 1. Inicio con acceso al mapa.
    await montar(ClienteShell(state: client));
    await foto('01_inicio');

    // 2. Especialistas ordenados por cercanía, con tarifa y distancia.
    await montar(ServicePage(state: client, servicio: electricidad));
    await tester.tap(find.byKey(const ValueKey('orden-cercanos')));
    await settle();
    await foto('02_especialistas_cercanos');

    // 3. Mapa en vivo de especialistas con un técnico elegido.
    await montar(
      MapaEspecialistasPage(
        state: client,
        location: _GpsFijo(casaLat, casaLon),
      ),
    );
    await esperarMapa();
    await tester.tap(find.byKey(ValueKey('pin-usuario-${jose.id}')));
    await esperarMapa();
    await foto('03_mapa_especialistas');

    // 4. Perfil del técnico con la tarifa de visita.
    final joseTecnico = (await tester.runAsync(() => perfiles.ficha(jose.id)))!
        .tecnico;
    await montar(
      TecnicoDetailPage(
        state: client,
        tecnico: joseTecnico,
        servicio: electricidad,
      ),
    );
    await tester.scrollUntilVisible(
      find.text('Precio'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 380));
    await settle();
    await foto('04_perfil_precio');

    // 5. Formulario: oferta, dirección completada y punto en el mapa.
    await montar(
      RequestFormPage(
        state: client,
        servicio: electricidad,
        tecnico: joseTecnico,
        problema: electricidad.problemas.first,
      ),
    );
    await tester.enterText(find.byKey(const ValueKey('request-offer')), '30');
    await verKey(const ValueKey('elegir-en-mapa'));
    await esperarMapa();
    await foto('05_formulario_oferta_ubicacion');

    // 6. Mi dirección con el punto marcado.
    await montar(EditProfilePage(state: client, direccion: true));
    await esperarMapa();
    await foto('06_mi_direccion');

    // Solicitud con oferta de S/ 30.
    final solicitud = (await tester.runAsync(
      () => client.crearSolicitud(
        servicio: electricidad,
        tecnico: joseTecnico,
        problema: '${electricidad.problemas.first}: el tomacorriente chispea',
        direccion: cliente.direccion,
        ofertaCliente: 30,
      ),
    ))!;
    await tester.runAsync(tech.refrescar);

    // 7. El técnico acepta con contraoferta.
    await montar(
      RequestsPage(state: tech, solicitudId: solicitud.id, onExplore: () {}),
    );
    await verKey(const ValueKey('service-location'));
    await esperarMapa();
    await foto('07_tecnico_ubicacion_pendiente');
    await tester.scrollUntilVisible(
      find.text('Aceptar'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.text('Aceptar'));
    await settle();
    await tester.enterText(find.byKey(const ValueKey('accept-amount')), '50');
    await tester.enterText(
      find.byKey(const ValueKey('accept-note')),
      'Incluye revisión del circuito. Llego hoy por la tarde.',
    );
    await settle();
    await foto('08_tecnico_contraoferta');

    await tester.runAsync(() async {
      await market.cambiarEstado(
        jose,
        solicitud.id,
        'Aceptada',
        presupuesto: 50,
        nota: 'Incluye revisión del circuito. Llego hoy por la tarde.',
      );
      await client.refrescar();
    });

    // 8. El cliente responde al precio propuesto.
    await montar(
      RequestsPage(state: client, solicitudId: solicitud.id, onExplore: () {}),
    );
    await verConContexto(const ValueKey('monto-oferta'));
    await foto('09_cliente_responde_precio');

    await tester.runAsync(() async {
      await client.aceptarPrecio(solicitud.id);
      await market.compartirPosicion(
        jose,
        solicitud.id,
        latitud: rutaLat,
        longitud: rutaLon,
        precision: 10,
      );
      await tech.refrescar();
      await client.refrescar();
    });
    final aceptada = client.solicitudes.firstWhere((s) => s.id == solicitud.id);

    // 9. Seguimiento en vivo: técnico y cliente.
    await montar(
      SeguimientoPage(
        state: tech,
        request: tech.solicitudes.firstWhere((s) => s.id == solicitud.id),
        location: _GpsFijo(rutaLat, rutaLon),
      ),
    );
    await esperarMapa();
    await tester.tap(find.byKey(const ValueKey('compartir-ubicacion')));
    await esperarMapa();
    await foto('10_seguimiento_tecnico');

    // Al cerrar su pantalla el técnico deja de compartir: se desmonta,
    // se espera ese borrado y se reanuda para mostrar la vista del cliente.
    await tester.pumpWidget(const SizedBox.shrink());
    await settle();
    await tester.runAsync(
      () => market.compartirPosicion(
        jose,
        solicitud.id,
        latitud: rutaLat,
        longitud: rutaLon,
        precision: 10,
      ),
    );
    await montar(
      SeguimientoPage(
        state: client,
        request: aceptada,
        intervalo: const Duration(hours: 1),
      ),
    );
    await esperarMapa();
    await foto('11_seguimiento_cliente');

    // 10. El técnico ve el precio acordado.
    await tester.runAsync(tech.refrescar);
    await montar(
      RequestsPage(state: tech, solicitudId: solicitud.id, onExplore: () {}),
    );
    await verConContexto(const ValueKey('monto-precio'));
    await foto('12_precio_acordado');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() async {
      http.close();
      await (await local.database).close();
    });
  });
}
