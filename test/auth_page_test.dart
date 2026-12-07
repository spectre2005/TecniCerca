import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:servicios_tecnicos/data/local/database.dart';
import 'package:servicios_tecnicos/data/usuarios_repository.dart';
import 'package:servicios_tecnicos/features/auth/auth_page.dart';
import 'package:servicios_tecnicos/models/usuario.dart';

class _Repository extends UsuariosRepository {
  _Repository() : super(LocalDatabase(factory: databaseFactoryFfi));
  List<String>? seleccion;
  @override
  Future<Usuario> registrar({
    required String nombre,
    required String apellido,
    required String correo,
    required String password,
    required Rol rol,
    required List<String> especialidades,
    String profesion = '',
  }) async {
    seleccion = especialidades;
    return Usuario(
      id: 1,
      rol: rol,
      nombre: nombre,
      apellido: apellido,
      correo: correo,
      direccion: '',
      especialidades: especialidades,
    );
  }
}

void main() {
  testWidgets('registro técnico valida y envía varias especialidades', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repo = _Repository();
    Usuario? result;
    await tester.pumpWidget(
      MaterialApp(
        home: AuthPage(
          repository: repo,
          onLogin: (u) async {
            result = u;
          },
        ),
      ),
    );
    await tester.tap(find.text('Crear cuenta'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<Rol>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Técnico').last);
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    for (final e in [
      (0, 'Ana'),
      (1, 'Pérez'),
      (3, 'ana@example.com'),
      (4, 'clave1234'),
      (5, 'clave1234'),
    ]) {
      await tester.enterText(fields.at(e.$1), e.$2);
    }
    await tester.ensureVisible(find.text('Registrarme'));
    await tester.tap(find.text('Registrarme'));
    await tester.pumpAndSettle();
    expect(find.text('Selecciona al menos una especialidad'), findsOneWidget);
    await tester.ensureVisible(find.text('Computadoras'));
    await tester.tap(find.text('Computadoras'));
    await tester.tap(find.text('Pintura'));
    await tester.ensureVisible(find.text('Registrarme'));
    await tester.tap(find.text('Registrarme'));
    await tester.pumpAndSettle();
    expect(result!.rol, Rol.tecnico);
    expect(repo.seleccion, unorderedEquals(['computadoras', 'pintura']));
    expect(tester.takeException(), isNull);
  });
}
