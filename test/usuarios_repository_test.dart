import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:servicios_tecnicos/data/local/database.dart';
import 'package:servicios_tecnicos/data/usuarios_repository.dart';
import 'package:servicios_tecnicos/models/usuario.dart';
import 'package:servicios_tecnicos/state/app_state.dart';
import 'package:servicios_tecnicos/data/catalogo.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  late LocalDatabase local;
  late UsuariosRepository repo;
  setUp(() {
    local = LocalDatabase(
      factory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    repo = UsuariosRepository(local);
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(() async => (await local.database).close());
  Future<Usuario> register(
    String email, {
    Rol rol = Rol.cliente,
    List<String> cats = const [],
  }) => repo.registrar(
    nombre: 'Ana',
    apellido: 'Pérez',
    correo: email,
    password: 'clave-segura',
    rol: rol,
    especialidades: cats,
  );
  test('registro, login normalizado, credenciales y correo único', () async {
    final u = await register('ANA@example.com');
    expect((await repo.login(' ana@EXAMPLE.com ', 'clave-segura')).id, u.id);
    await expectLater(
      repo.login(u.correo, 'incorrecta'),
      throwsA(isA<CuentaException>()),
    );
    await expectLater(
      register('ana@example.com'),
      throwsA(isA<CuentaException>()),
    );
    final row = (await (await local.database).query('usuarios')).single;
    expect(row['password_hash'], isNot('clave-segura'));
    expect(row['salt'], isNotEmpty);
  });
  test('especialidades múltiples y rollback de categoría inválida', () async {
    final u = await register(
      'tec@example.com',
      rol: Rol.tecnico,
      cats: ['electricidad', 'pintura'],
    );
    expect(u.especialidades, unorderedEquals(['electricidad', 'pintura']));
    await expectLater(
      register('bad@example.com', rol: Rol.tecnico, cats: ['inexistente']),
      throwsA(isA<CuentaException>()),
    );
    expect(
      await (await local.database).query(
        'usuarios',
        where: 'correo=?',
        whereArgs: ['bad@example.com'],
      ),
      isEmpty,
    );
    await expectLater(
      register('sin@example.com', rol: Rol.tecnico),
      throwsA(isA<CuentaException>()),
    );
  });
  test('perfil transaccional y coordenadas', () async {
    final a = await register('a@example.com');
    await register('b@example.com');
    final changed = await repo.actualizar(
      a,
      nombre: 'Ana María',
      apellido: a.apellido,
      correo: 'nuevo@example.com',
      direccion: 'Lima 123',
      latitud: -12.04,
      longitud: -77.03,
    );
    expect(changed.latitud, -12.04);
    await expectLater(
      repo.actualizar(
        changed,
        nombre: 'Cambio',
        apellido: a.apellido,
        correo: 'b@example.com',
        direccion: 'Otra',
      ),
      throwsA(isA<CuentaException>()),
    );
    expect((await repo.obtener(a.id)).nombre, 'Ana María');
  });
  test('cuentas aisladas y solicitud conserva dirección y GPS', () async {
    var a = await register('a@example.com');
    final b = await register('b@example.com');
    a = await repo.actualizar(
      a,
      nombre: a.nombre,
      apellido: a.apellido,
      correo: a.correo,
      direccion: 'Lima 123',
      latitud: -12,
      longitud: -77,
    );
    final state = AppState(usuario: a, repository: repo);
    final other = AppState(usuario: b, repository: repo);
    addTearDown(state.dispose);
    addTearDown(other.dispose);
    await state.cargar();
    final s = await state.crearSolicitud(
      servicio: serviciosDisponibles.first,
      tecnico: tecnicosDisponibles.first,
      problema: 'No enciende',
      direccion: state.direccionPrincipal,
    );
    await state.guardarDireccion('Otra dirección');
    expect(s.direccion, 'Lima 123');
    expect(s.latitud, -12);
    expect(state.usuario!.latitud, isNull);
    await other.cargar();
    expect(other.solicitudes, isEmpty);
    expect(other.direccionPrincipal, isEmpty);
    final restored = AppState(
      usuario: await repo.obtener(a.id),
      repository: repo,
    );
    addTearDown(restored.dispose);
    await restored.cargar();
    expect(restored.solicitudes.single.latitud, -12);
  });
}
