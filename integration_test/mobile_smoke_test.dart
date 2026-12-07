import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:servicios_tecnicos/core/services/session_store.dart';
import 'package:servicios_tecnicos/data/local/database.dart';
import 'package:servicios_tecnicos/data/usuarios_repository.dart';
import 'package:servicios_tecnicos/data/marketplace_repository.dart';
import 'package:servicios_tecnicos/data/catalogo.dart';
import 'package:servicios_tecnicos/features/auth/auth_gate.dart';
import 'package:servicios_tecnicos/models/usuario.dart';
import 'package:servicios_tecnicos/state/app_state.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Android: credenciales compatibles, sesión segura, invitado y trabajos locales',
    (tester) async {
      final ruta =
          '${await getDatabasesPath()}/tecnicerca_smoke_${DateTime.now().microsecondsSinceEpoch}.db';
      final local = LocalDatabase(databasePath: ruta);
      final repo = UsuariosRepository(local);
      final market = MarketplaceRepository(local);
      const session = SessionStore(key: 'tecnicerca.test.session');
      try {
        await session.cerrar();
        final timer = Stopwatch()..start();
        final c = await repo.registrar(
          nombre: 'Cliente',
          apellido: 'Prueba',
          correo: 'c@example.com',
          password: 'contraseña-ñ123',
          rol: Rol.cliente,
          especialidades: [],
        );
        debugPrint('Registro nativo: ${timer.elapsedMilliseconds} ms');
        timer.reset();
        expect((await repo.login(c.correo, 'contraseña-ñ123')).id, c.id);
        debugPrint('Login nativo: ${timer.elapsedMilliseconds} ms');
        // Cuenta generada con PBKDF2 Dart: verifica compatibilidad de cuentas previas.
        final salt = List<int>.generate(
          32,
          (_) => Random.secure().nextInt(256),
        );
        final key =
            await Pbkdf2(
              macAlgorithm: Hmac.sha256(),
              iterations: 600000,
              bits: 256,
            ).deriveKey(
              secretKey: SecretKey(utf8.encode('anterior-ñ123')),
              nonce: salt,
            );
        await (await local.database).update(
          'usuarios',
          {
            'password_hash': base64Encode(await key.extractBytes()),
            'salt': base64Encode(salt),
          },
          where: 'id=?',
          whereArgs: [c.id],
        );
        expect((await repo.login(c.correo, 'anterior-ñ123')).id, c.id);
        final t = await repo.registrar(
          nombre: 'Técnico',
          apellido: 'Prueba',
          correo: 't@example.com',
          password: 'tecnico123',
          rol: Rol.tecnico,
          especialidades: ['computadoras', 'pintura'],
        );
        expect(await market.especialistas('computadoras'), hasLength(1));
        expect(await market.especialistas('pintura'), hasLength(1));
        final cliente = AppState(
          usuario: c,
          repository: repo,
          marketplace: market,
        );
        await cliente.cargar();
        final job = await cliente.crearSolicitud(
          servicio: serviciosDisponibles.first,
          tecnico: (await market.especialistas('computadoras')).single,
          problema: 'Falla de prueba',
          direccion: 'Dirección de prueba',
        );
        expect((await market.solicitudes(t)).single.id, job.id);
        await market.cambiarEstado(t, job.id, 'Aceptada');
        await market.cambiarEstado(t, job.id, 'Finalizada');
        await cliente.refrescar();
        expect(cliente.solicitudes.single.estado, 'Finalizada');
        await cliente.marcarTodasLeidas();
        expect(cliente.noLeidas, 0);
        cliente.dispose();
        await session.guardar(c.id);
        expect(await session.leer(), c.id);
        await tester.pumpWidget(
          MaterialApp(
            home: AuthGate(
              repository: repo,
              marketplace: market,
              sessionStore: session,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Perfil'));
        await tester.pumpAndSettle();
        expect(find.text('Cliente Prueba'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Cerrar sesión'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cerrar sesión'));
        await tester.pumpAndSettle();
        expect(await session.leer(), isNull);
        expect(find.text('TecniCerca'), findsOneWidget);
        expect(find.text('Iniciar sesión'), findsNothing);
        expect(find.text('Agrega tu dirección'), findsNothing);
        expect(find.text('Un poco de ayuda, antes de empezar'), findsNothing);
        await tester.tap(find.text('Perfil'));
        await tester.pumpAndSettle();
        expect(find.text('Iniciar sesión'), findsOneWidget);
        expect(find.text('Mis datos'), findsNothing);
        expect(find.text('Mi dirección'), findsNothing);
        // El invitado conserva el especialista elegido después de iniciar sesión.
        await tester.tap(find.text('Explorar'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('service-computadoras')),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.byKey(const ValueKey('service-computadoras')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Ver perfil'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Contratar'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Contratar'));
        await tester.pumpAndSettle();
        expect(find.text('Iniciar sesión'), findsOneWidget);
        await tester.enterText(find.byType(TextFormField).at(0), c.correo);
        await tester.enterText(
          find.byType(TextFormField).at(1),
          'anterior-ñ123',
        );
        await tester.ensureVisible(find.text('Entrar'));
        await tester.tap(find.text('Entrar'));
        await tester.pumpAndSettle();
        expect(find.text('Confirma tu solicitud'), findsOneWidget);
        expect(await session.leer(), c.id);
        await tester.pumpWidget(const SizedBox.shrink());
      } finally {
        await session.cerrar();
        market.dispose();
        await (await local.database).close();
        await deleteDatabase(ruta);
      }
    },
  );
}
