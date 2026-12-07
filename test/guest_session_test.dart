import 'package:flutter/material.dart';

import 'support/tecnicos_fake.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:servicios_tecnicos/core/services/session_store.dart';
import 'package:servicios_tecnicos/data/local/database.dart';
import 'package:servicios_tecnicos/data/usuarios_repository.dart';
import 'package:servicios_tecnicos/data/marketplace_repository.dart';
import 'package:servicios_tecnicos/models/usuario.dart';
import 'package:servicios_tecnicos/models/tecnico.dart';
import 'package:servicios_tecnicos/models/solicitud.dart';
import 'package:servicios_tecnicos/models/notificacion.dart';
import 'package:servicios_tecnicos/features/auth/auth_gate.dart';

const _user = Usuario(
  id: 1,
  rol: Rol.cliente,
  nombre: 'Cliente',
  apellido: 'Persistente',
  correo: 'c@example.com',
  direccion: 'Lima 123',
  especialidades: [],
);

class _Session extends SessionStore {
  int? id;
  @override
  Future<int?> leer() async => id;
  @override
  Future<void> guardar(int value) async {
    id = value;
  }

  @override
  Future<void> cerrar() async {
    id = null;
  }
}

class _Users extends UsuariosRepository {
  _Users(super.local);
  @override
  Future<Usuario> login(String correo, String password) async => _user;
}

class _Market extends MarketplaceRepository {
  _Market(super.local);
  @override
  Future<List<Tecnico>> especialistas(String id) async => [
    const Tecnico(
      id: 'usuario-2',
      nombre: 'Técnico Registrado',
      especialidad: 'Computadoras',
      experiencia: '',
      horario: '',
      calificacion: 0,
      icono: Icons.handyman,
      color: Colors.teal,
      servicioIds: ['computadoras'],
    ),
  ];
  @override
  Future<List<Solicitud>> solicitudes(Usuario u) async => [];
  @override
  Future<List<Notificacion>> avisos(int id) async => [];
}

void main() {
  testWidgets(
    'invitado explora, inicia sesión al contratar y conserva el especialista',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final local = LocalDatabase(factory: databaseFactoryFfi);
      final session = _Session();
      final users = _Users(local);
      final market = _Market(local);
      await tester.pumpWidget(
        MaterialApp(
          home: AuthGate(
            repository: users,
            marketplace: market,
            sessionStore: session,
            tecnicos: TecnicosFake(local),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Iniciar sesión'), findsNothing);
      expect(find.text('Agrega tu dirección'), findsNothing);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('service-computadoras')),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('service-computadoras')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('service-computadoras')));
      await tester.pumpAndSettle();
      expect(find.text('Cuéntanos qué sucede'), findsNothing);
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
      await tester.enterText(find.byType(TextFormField).at(0), 'c@example.com');
      await tester.enterText(find.byType(TextFormField).at(1), 'password123');
      await tester.ensureVisible(find.text('Entrar'));
      await tester.tap(find.text('Entrar'));
      await tester.pumpAndSettle();
      expect(find.text('Confirma tu solicitud'), findsOneWidget);
      expect(session.id, 1);
      expect(find.textContaining('Técnico Registrado'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Perfil'));
      await tester.pumpAndSettle();
      expect(find.text('Cliente Persistente'), findsOneWidget);
      expect(find.text('Mis datos'), findsOneWidget);
      expect(find.text('Mi dirección'), findsOneWidget);
      await tester.tap(find.text('Mis datos'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextFormField, 'Nombre'), findsOneWidget);
      expect(find.text('Usar mi ubicación actual'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mi dirección'));
      await tester.pumpAndSettle();
      expect(find.text('Usar mi ubicación actual'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Nombre'), findsNothing);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Cerrar sesión'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Cerrar sesión'));
      await tester.pumpAndSettle();
      expect(session.id, isNull);
      await tester.tap(find.text('Perfil'));
      await tester.pumpAndSettle();
      expect(find.text('Iniciar sesión'), findsOneWidget);
      expect(find.text('Mis datos'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      market.dispose();
    },
  );
}
