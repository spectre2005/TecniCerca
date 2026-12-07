// Captura widgets reales de la aplicación con SQLite aislado y cuentas ficticias.
// Ejecutar: flutter test tool/capture_tutorial_test.dart
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:servicios_tecnicos/core/app_theme.dart';
import 'package:servicios_tecnicos/data/catalogo.dart';
import 'package:servicios_tecnicos/data/local/database.dart';
import 'package:servicios_tecnicos/data/marketplace_repository.dart';
import 'package:servicios_tecnicos/data/tecnicos_repository.dart';
import 'package:servicios_tecnicos/data/usuarios_repository.dart';
import 'package:servicios_tecnicos/models/usuario.dart';
import 'package:servicios_tecnicos/models/horario_atencion.dart';
import 'package:servicios_tecnicos/state/app_state.dart';
import 'package:servicios_tecnicos/features/home/cliente_shell.dart';
import 'package:servicios_tecnicos/features/home/tecnico_shell.dart';
import 'package:servicios_tecnicos/features/services/service_page.dart';
import 'package:servicios_tecnicos/features/services/tecnico_detail_page.dart';
import 'package:servicios_tecnicos/features/services/request_form_page.dart';
import 'package:servicios_tecnicos/features/favorites/favorites_page.dart';
import 'package:servicios_tecnicos/features/auth/auth_page.dart';
import 'package:servicios_tecnicos/features/requests/requests_page.dart';
import 'package:servicios_tecnicos/features/notifications/notifications_page.dart';
import 'package:servicios_tecnicos/features/profile/public_profile_editor.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  testWidgets('capturas reales del tutorial editable', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final root = GlobalKey();
    await tester.runAsync(() async {
      final fontPath =
          Platform.environment['TUTORIAL_FONT'] ??
          'assets/video_source/tutorial/fuentes/NotoSans-Regular.ttf';
      final boldPath =
          Platform.environment['TUTORIAL_FONT_BOLD'] ??
          'assets/video_source/tutorial/fuentes/NotoSans-Bold.ttf';
      for (final family in ['Ahem', 'Roboto', 'TutorialSans']) {
        final loader = FontLoader(family)
          ..addFont(
            Future.value(
              ByteData.sublistView(await File(fontPath).readAsBytes()),
            ),
          );
        if (await File(boldPath).exists()) {
          loader.addFont(
            Future.value(
              ByteData.sublistView(await File(boldPath).readAsBytes()),
            ),
          );
        }
        await loader.load();
      }
      final sdk = Directory(
        File(Platform.resolvedExecutable).parent.parent.parent.parent.path,
      );
      final iconsPath =
          Platform.environment['TUTORIAL_ICONS'] ??
          '${sdk.path}/artifacts/material_fonts/MaterialIcons-Regular.otf';
      final icons = FontLoader('MaterialIcons')
        ..addFont(
          Future.value(
            ByteData.sublistView(await File(iconsPath).readAsBytes()),
          ),
        );
      await icons.load();
    });
    // Capturador ejecutado exclusivamente mediante flutter test, fuera de test/ para no regenerar assets en la suite normal.
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    final local = LocalDatabase(
      factory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    final users = UsuariosRepository(local);
    final market = MarketplaceRepository(local);
    final perfiles = TecnicosRepository(local);
    late Usuario cliente, tecnico;
    await tester.runAsync(() async {
      final db = await local.database;
      Future<Usuario> cuenta(
        String nombre,
        String apellido,
        String correo,
        Rol rol,
        List<String> categorias,
      ) async {
        final id = await db.insert('usuarios', {
          'rol_id': rol.name,
          'correo': correo,
          'password_hash': base64Encode(List.filled(32, 0)),
          'salt': base64Encode(List.filled(32, 1)),
        });
        await db.insert('perfiles', {
          'usuario_id': id,
          'nombre': nombre,
          'apellido': apellido,
          'direccion': rol == Rol.cliente
              ? 'Av. Los Jardines 240, Pueblo Libre, Lima'
              : 'Lima',
        });
        for (final cat in categorias) {
          await db.insert('tecnico_categorias', {
            'usuario_id': id,
            'categoria_id': cat,
          });
        }
        return users.obtener(id);
      }

      cliente = await cuenta(
        'Valeria',
        'Mendoza',
        'valeria@ejemplo.com',
        Rol.cliente,
        [],
      );
      tecnico = await cuenta(
        'Mateo',
        'Rojas',
        'mateo@ejemplo.com',
        Rol.tecnico,
        ['computadoras', 'camaras-seguridad'],
      );
      const agenda = HorarioAtencion(
        dias: [1, 2, 3, 4, 5, 6],
        turnos: [Turno(480, 720), Turno(840, 1080)],
      );
      await perfiles.guardarFicha(
        tecnico,
        telefono: '+51900000000',
        whatsapp: '+51900000000',
        descripcion: '¿Tu computadora decidió tomarse el día libre? Te ayudo con diagnóstico, mantenimiento y reparación de laptops y PC. Atención clara, puntual y con el cuidado que tu equipo necesita.',
        zona: 'Pueblo Libre, Jesús María y Magdalena',
        experiencia: '6 años reparando equipos y recuperando sonrisas.',
        horario: agenda.resumen,
        horarioJson: agenda.toJson(),
      );
    });
    late AppState invitado, client, tech;
    await tester.runAsync(() async {
      invitado = AppState(
        repository: users,
        marketplace: market,
        tecnicos: perfiles,
        onLogin: () async => false,
      );
      client = AppState(
        usuario: cliente,
        repository: users,
        marketplace: market,
        tecnicos: perfiles,
      );
      tech = AppState(
        usuario: tecnico,
        repository: users,
        marketplace: market,
        tecnicos: perfiles,
      );
      await invitado.cargar();
      await client.cargar();
      await tech.cargar();
    });
    Future<void> settle() async {
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 60)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();
    }

    Future<void> montar(Widget page) async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.pumpWidget(
        RepaintBoundary(
          key: root,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light.copyWith(
              appBarTheme: AppTheme.light.appBarTheme.copyWith(
                titleTextStyle: AppTheme.light.appBarTheme.titleTextStyle!
                    .copyWith(fontFamily: 'TutorialSans'),
              ),
              textTheme: AppTheme.light.textTheme.apply(
                fontFamily: 'TutorialSans',
              ),
            ),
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
        await File('assets/video_source/tutorial/capturas/$name.png')
            .writeAsBytes(png!.buffer.asUint8List());
        im.dispose();
      });
      // ignore: avoid_print
      print('CAPTURA $name');
    }

    await montar(ClienteShell(state: invitado));
    await foto('01_inicio');
    await tester.tap(find.byTooltip('Menú'));
    await settle();
    await foto('02_menu');
    await tester.tap(find.byTooltip('Cerrar menú'));
    await settle();
    await tester.tap(find.text('Perfil'));
    await settle();
    await foto('03_invitado');
    await montar(ClienteShell(state: invitado));
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('service-search')),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(
      find.byKey(const ValueKey('service-search')),
      'computadoras',
    );
    await settle();
    await foto('04_busqueda');
    await montar(
      ServicePage(state: invitado, servicio: serviciosDisponibles.first),
    );
    await foto('05_especialistas');
    final ficha = await tester.runAsync(() => perfiles.ficha(tecnico.id));
    await montar(
      TecnicoDetailPage(
        state: invitado,
        tecnico: ficha!.tecnico,
        servicio: serviciosDisponibles.first,
      ),
    );
    await foto('06_ficha');
    await tester.scrollUntilVisible(
      find.text('Contratar'),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await settle();
    await foto('07_contacto');
    await montar(AuthPage(repository: users, onLogin: (_) async {}));
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'valeria@ejemplo.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'demo2026');
    await foto('08_login');
    await montar(
      TecnicoDetailPage(
        state: client,
        tecnico: ficha.tecnico,
        servicio: serviciosDisponibles.first,
      ),
    );
    await tester.tap(find.byTooltip('Guardar en favoritos'));
    await settle();
    await foto('09_estrella');
    await montar(FavoritesPage(state: client));
    await foto('10_favoritos');
    await montar(
      RequestFormPage(
        state: client,
        servicio: serviciosDisponibles.first,
        tecnico: ficha.tecnico,
      ),
    );
    await tester.tap(find.text('Mi computadora está lenta'));
    await foto('11_problema');
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('request-details')),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(
      find.byKey(const ValueKey('request-details')),
      'Se queda pensando al abrir programas. Empezó esta semana.',
    );
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('submit-request')),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await foto('12_direccion');
    final trabajo = await tester.runAsync(
      () => client.crearSolicitud(
        servicio: serviciosDisponibles.first,
        tecnico: ficha.tecnico,
        problema:
            'Mi computadora está lenta: se queda pensando al abrir programas.',
        direccion: cliente.direccion,
      ),
    );
    await montar(RequestsPage(state: client, onExplore: () {}));
    await foto('13_solicitud');
    await montar(NotificationsPage(state: client, onOpenRequest: (_) {}));
    await foto('14_avisos');
    await tester.runAsync(tech.refrescar);
    await montar(TecnicoShell(state: tech));
    await foto('15_tecnico');
    await montar(RequestsPage(state: tech, onExplore: () {}));
    await tester.tap(find.text('Computadoras'));
    await settle();
    await tester.scrollUntilVisible(
      find.text('Aceptar'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await foto('16_aceptar');
    await tester.tap(find.text('Aceptar'));
    await settle();
    await foto('17_en_curso');
    await tester.tap(find.text('Finalizar trabajo'));
    await settle();
    await foto('18_finalizada');
    await montar(PublicProfileEditor(state: tech));
    await tester.scrollUntilVisible(
      find.text('Horario de atención'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await foto('19_horarios');
    await tester.runAsync(client.refrescar);
    await montar(RequestsPage(state: client, onExplore: () {}));
    await tester.tap(find.textContaining('Historial'));
    await settle();
    await foto('20_historial');
    expect(trabajo, isNotNull);
    await tester.pumpWidget(const SizedBox.shrink());
    invitado.dispose();
    client.dispose();
    tech.dispose();
    perfiles.dispose();
    market.dispose();
    await tester.runAsync(() async => await (await local.database).close());
  }, timeout: const Timeout(Duration(minutes: 5)));
}
