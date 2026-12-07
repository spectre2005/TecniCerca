import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:servicios_tecnicos/data/catalogo.dart';
import 'package:servicios_tecnicos/data/local/database.dart';
import 'package:servicios_tecnicos/data/marketplace_repository.dart';
import 'package:servicios_tecnicos/data/tecnicos_repository.dart';
import 'package:servicios_tecnicos/data/usuarios_repository.dart';
import 'package:servicios_tecnicos/models/solicitud.dart';
import 'package:servicios_tecnicos/models/usuario.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  late LocalDatabase local;
  late UsuariosRepository users;
  late MarketplaceRepository market;
  late TecnicosRepository tecnicos;
  late Usuario cliente, tecnico;
  final servicio = serviciosDisponibles.firstWhere(
    (s) => s.id == 'computadoras',
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    local = LocalDatabase(
      factory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
    users = UsuariosRepository(local);
    market = MarketplaceRepository(local);
    tecnicos = TecnicosRepository(local);
    cliente = await users.registrar(
      nombre: 'Lucía',
      apellido: 'Ramos',
      correo: 'lucia@example.com',
      password: 'clave-cliente',
      rol: Rol.cliente,
      especialidades: const [],
    );
    tecnico = await users.registrar(
      nombre: 'Mario',
      apellido: 'Soto',
      correo: 'mario@example.com',
      password: 'clave-tecnico',
      rol: Rol.tecnico,
      especialidades: const ['computadoras'],
    );
  });

  tearDown(() async {
    market.dispose();
    tecnicos.dispose();
    await (await local.database).close();
  });

  Future<String> solicitar({DateTime? dia, String franja = ''}) async {
    final t = (await market.especialistas('computadoras')).single;
    final id = 'sol-${DateTime.now().microsecondsSinceEpoch}';
    await market.crear(
      cliente,
      Solicitud(
        id: id,
        servicio: servicio,
        tecnico: t,
        problema: 'No enciende',
        direccion: 'Av. Lima 123',
        fecha: DateTime.now(),
        fechaPreferida: dia,
        franja: franja,
      ),
    );
    return id;
  }

  test('aceptar guarda presupuesto, nota y visita preferida', () async {
    final dia = DateTime(2027, 1, 15);
    final id = await solicitar(dia: dia, franja: 'Por la tarde');
    await market.cambiarEstado(
      tecnico,
      id,
      'Aceptada',
      presupuesto: 120,
      nota: 'Llevo repuestos',
    );
    final s = (await market.solicitudes(cliente)).single;
    expect(s.estado, 'Aceptada');
    expect(s.presupuesto, 120);
    expect(s.notaTecnico, 'Llevo repuestos');
    expect(s.fechaPreferida, dia);
    expect(s.franja, 'Por la tarde');
    expect(s.fechasEstado.keys, contains('Aceptada'));
  });

  test(
    'solo se valoran trabajos finalizados y la valoración es única',
    () async {
      final id = await solicitar();
      await expectLater(market.valorar(cliente, id, 5), throwsStateError);
      await market.cambiarEstado(tecnico, id, 'Aceptada');
      await market.cambiarEstado(tecnico, id, 'Finalizada');
      await expectLater(market.valorar(cliente, id, 0), throwsArgumentError);
      await market.valorar(cliente, id, 4, comentario: 'Puntual');
      await market.valorar(cliente, id, 5, comentario: 'Excelente');
      final resumen = await tecnicos.resumenValoraciones(tecnico.id);
      expect(resumen.total, 1);
      expect(resumen.promedio, 5);
      final lista = await tecnicos.valoraciones(tecnico.id);
      expect(lista.single.comentario, 'Excelente');
      expect(lista.single.servicio, servicio.nombre);
      expect((await market.solicitudes(cliente)).single.valoracion, 5);
      final ficha = await tecnicos.ficha(tecnico.id);
      expect(ficha.tecnico.opiniones, 1);
      // El técnico no puede valorarse a sí mismo.
      await expectLater(market.valorar(tecnico, id, 5), throwsStateError);
    },
  );

  test('un técnico en pausa no aparece ni recibe solicitudes', () async {
    final t = (await market.especialistas('computadoras')).single;
    await tecnicos.cambiarDisponibilidad(tecnico, false);
    expect(await market.especialistas('computadoras'), isEmpty);
    expect((await tecnicos.ficha(tecnico.id)).disponible, isFalse);
    await expectLater(
      market.crear(
        cliente,
        Solicitud(
          id: 'pausa',
          servicio: servicio,
          tecnico: t,
          problema: 'x',
          direccion: 'y',
          fecha: DateTime.now(),
        ),
      ),
      throwsStateError,
    );
    await tecnicos.cambiarDisponibilidad(tecnico, true);
    expect(await market.especialistas('computadoras'), hasLength(1));
  });

  test('cambiar contraseña exige la actual', () async {
    await expectLater(
      users.cambiarPassword(cliente, actual: 'mala', nueva: 'nueva-clave'),
      throwsA(isA<CuentaException>()),
    );
    await expectLater(
      users.cambiarPassword(cliente, actual: 'clave-cliente', nueva: 'corta'),
      throwsA(isA<CuentaException>()),
    );
    await users.cambiarPassword(
      cliente,
      actual: 'clave-cliente',
      nueva: 'nueva-clave',
    );
    await expectLater(
      users.login('lucia@example.com', 'clave-cliente'),
      throwsA(isA<CuentaException>()),
    );
    expect(
      (await users.login('lucia@example.com', 'nueva-clave')).id,
      cliente.id,
    );
  });

  test('eliminar cuenta cancela trabajos, avisa y anonimiza', () async {
    final id = await solicitar();
    await expectLater(
      users.eliminarCuenta(cliente, 'incorrecta'),
      throwsA(isA<CuentaException>()),
    );
    await users.eliminarCuenta(cliente, 'clave-cliente');
    await expectLater(
      users.login('lucia@example.com', 'clave-cliente'),
      throwsA(isA<CuentaException>()),
    );
    final trabajo = (await market.solicitudes(tecnico)).single;
    expect(trabajo.id, id);
    expect(trabajo.estado, 'Cancelada');
    expect(trabajo.clienteNombre, isNot(contains('Lucía')));
    final db = await local.database;
    final avisos = await db.query(
      'avisos',
      where: 'usuario_id=?',
      whereArgs: [tecnico.id],
    );
    expect(avisos, isNotEmpty);
    final perfil = await db.query(
      'perfiles',
      where: 'usuario_id=?',
      whereArgs: [cliente.id],
    );
    expect(perfil.single['nombre'], isNot('Lucía'));
    expect(perfil.single['direccion'] ?? '', isEmpty);
  });
}
