import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';

import '../models/usuario.dart';
import 'local/database.dart';

class CuentaException implements Exception {
  const CuentaException(this.mensaje);
  final String mensaje;
  @override
  String toString() => mensaje;
}

class UsuariosRepository {
  UsuariosRepository(this.local);
  final LocalDatabase local;
  static String? validarCorreo(String? value) =>
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value?.trim() ?? '')
      ? null
      : 'Ingresa un correo válido';
  Future<String> _hash(String password, List<int> salt) async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final bytes = await const MethodChannel('tecnicerca/password')
            .invokeMethod<Uint8List>('derive', {
              'password': password,
              'salt': Uint8List.fromList(salt),
            });
        if (bytes != null && bytes.length == 32) return base64Encode(bytes);
      } on UnsupportedError {
        // La implementación Dart mantiene el mismo formato de credenciales.
      } on MissingPluginException {
        // Pruebas o plataforma sin plugin nativo.
      } on PlatformException {
        // Conserva compatibilidad con cuentas existentes.
      }
    }
    return compute(_derivePassword, (password, salt));
  }

  Future<Usuario> registrar({
    required String nombre,
    required String apellido,
    required String correo,
    required String password,
    required Rol rol,
    required List<String> especialidades,
    String profesion = '',
  }) async {
    if (profesion.trim().length > 100 ||
        nombre.trim().isEmpty ||
        apellido.trim().isEmpty ||
        validarCorreo(correo) != null ||
        password.length < 8) {
      throw const CuentaException(
        'Completa los datos y usa una contraseña de al menos 8 caracteres',
      );
    }
    if (rol == Rol.tecnico &&
        especialidades.isEmpty &&
        profesion.trim().isEmpty) {
      throw const CuentaException('Selecciona al menos una especialidad');
    }
    if (rol == Rol.cliente && especialidades.isNotEmpty) {
      throw const CuentaException('Un cliente no tiene especialidades');
    }
    final salt = List<int>.generate(32, (_) => Random.secure().nextInt(256));
    final hash = await _hash(password, salt);
    final db = await local.database;
    try {
      final id = await db.transaction((txn) async {
        final id = await txn.insert('usuarios', {
          'rol_id': rol.name,
          'correo': correo.trim().toLowerCase(),
          'password_hash': hash,
          'salt': base64Encode(salt),
        });
        await txn.insert('perfiles', {
          'usuario_id': id,
          'nombre': nombre.trim(),
          'apellido': apellido.trim(),
        });
        for (final categoria
            in (especialidades.isEmpty && rol == Rol.tecnico
                    ? ['otros']
                    : especialidades)
                .toSet()) {
          await txn.insert('tecnico_categorias', {
            'usuario_id': id,
            'categoria_id': categoria,
          });
        }
        if (rol == Rol.tecnico) {
          await txn.insert('tecnico_detalles', {
            'usuario_id': id,
            'profesion': profesion.trim(),
          });
        }
        return id;
      });
      return await obtener(id);
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        throw const CuentaException('Ese correo ya está registrado');
      }
      throw const CuentaException(
        'No se pudo registrar. Revisa las especialidades e intenta nuevamente',
      );
    }
  }

  Future<Usuario> login(String correo, String password) async {
    final db = await local.database;
    final rows = await db.query(
      'usuarios',
      where: 'correo = ?',
      whereArgs: [correo.trim().toLowerCase()],
    );
    if (rows.isEmpty || !await _coincide(rows.single, password)) {
      throw const CuentaException('Correo o contraseña incorrectos');
    }
    return obtener(rows.single['id'] as int);
  }

  /// Comparación en tiempo constante de la contraseña con su hash guardado.
  Future<bool> _coincide(Map<String, Object?> row, String password) async {
    final actual = base64Decode(
      await _hash(password, base64Decode(row['salt'] as String)),
    );
    final expected = base64Decode(row['password_hash'] as String);
    var diff = actual.length ^ expected.length;
    for (var i = 0; i < actual.length && i < expected.length; i++) {
      diff |= actual[i] ^ expected[i];
    }
    return diff == 0;
  }

  Future<Map<String, Object?>> _verificar(int id, String password) async {
    final rows = await (await local.database).query(
      'usuarios',
      where: 'id=?',
      whereArgs: [id],
    );
    if (rows.isEmpty || !await _coincide(rows.single, password)) {
      throw const CuentaException('La contraseña actual no es correcta');
    }
    return rows.single;
  }

  Future<void> cambiarPassword(
    Usuario usuario, {
    required String actual,
    required String nueva,
  }) async {
    if (nueva.length < 8) {
      throw const CuentaException('Usa al menos 8 caracteres');
    }
    if (nueva == actual) {
      throw const CuentaException('Elige una contraseña distinta a la actual');
    }
    await _verificar(usuario.id, actual);
    final salt = List<int>.generate(32, (_) => Random.secure().nextInt(256));
    final hash = await _hash(nueva, salt);
    await (await local.database).update(
      'usuarios',
      {'password_hash': hash, 'salt': base64Encode(salt)},
      where: 'id=?',
      whereArgs: [usuario.id],
    );
  }

  /// Elimina los datos personales de la cuenta y cancela sus trabajos activos.
  ///
  /// Los trabajos ya registrados se conservan de forma anónima para que la
  /// otra parte mantenga su historial; la cuenta deja de poder iniciar sesión.
  Future<void> eliminarCuenta(Usuario usuario, String password) async {
    await _verificar(usuario.id, password);
    final rnd = Random.secure();
    final basura = base64Encode(
      List<int>.generate(32, (_) => rnd.nextInt(256)),
    );
    final ahora = DateTime.now().toIso8601String();
    await (await local.database).transaction((txn) async {
      final trabajos = await txn.query(
        'trabajos',
        where: 'cliente_id=? OR tecnico_id=?',
        whereArgs: [usuario.id, usuario.id],
      );
      for (final t in trabajos) {
        final datos = jsonDecode(t['datos'] as String) as Map<String, dynamic>;
        final esCliente = t['cliente_id'] == usuario.id;
        if (esCliente) {
          datos['clienteNombre'] = 'Cliente eliminado';
          datos['direccion'] = 'Dirección eliminada';
          datos['latitud'] = null;
          datos['longitud'] = null;
        }
        final activo = ['Pendiente', 'Aceptada'].contains(t['estado']);
        if (activo) {
          datos['motivoCancelacion'] = 'La cuenta fue eliminada.';
          datos['fechasEstado'] = {
            ...((datos['fechasEstado'] as Map?) ?? const {}),
            'Cancelada': ahora,
          };
        }
        await txn.update(
          'trabajos',
          {'datos': jsonEncode(datos), if (activo) 'estado': 'Cancelada'},
          where: 'id=?',
          whereArgs: [t['id']],
        );
        if (activo) {
          await txn.insert('avisos', {
            'usuario_id': esCliente ? t['tecnico_id'] : t['cliente_id'],
            'trabajo_id': t['id'],
            'titulo': 'Solicitud cancelada',
            'mensaje':
                'El estado del trabajo cambió a Cancelada. '
                'La otra cuenta fue eliminada.',
            'fecha': ahora,
          });
        }
      }
      await txn.delete(
        'avisos',
        where: 'usuario_id=?',
        whereArgs: [usuario.id],
      );
      for (final tabla in ['favoritos', 'comentarios_tecnico']) {
        await txn.delete(
          tabla,
          where: 'cliente_id=? OR tecnico_id=?',
          whereArgs: [usuario.id, usuario.id],
        );
      }
      await txn.delete(
        'seguimiento',
        where: 'tecnico_id=? OR trabajo_id IN (SELECT id FROM trabajos WHERE cliente_id=?)',
        whereArgs: [usuario.id, usuario.id],
      );
      await txn.delete(
        'fotos_trabajo',
        where: 'tecnico_id=?',
        whereArgs: [usuario.id],
      );
      await txn.delete(
        'tecnico_categorias',
        where: 'usuario_id=?',
        whereArgs: [usuario.id],
      );
      await txn.delete(
        'tecnico_detalles',
        where: 'usuario_id=?',
        whereArgs: [usuario.id],
      );
      await txn.update(
        'valoraciones',
        {'comentario': ''},
        where: 'cliente_id=?',
        whereArgs: [usuario.id],
      );
      await txn.update(
        'perfiles',
        {
          'nombre': 'Cuenta',
          'apellido': 'eliminada',
          'direccion': '',
          'latitud': null,
          'longitud': null,
        },
        where: 'usuario_id=?',
        whereArgs: [usuario.id],
      );
      await txn.update(
        'usuarios',
        {
          'correo':
              'eliminada-${usuario.id}-${DateTime.now().microsecondsSinceEpoch}@tecnicerca.invalid',
          'password_hash': basura,
          'salt': basura,
          // Deja de aparecer en búsquedas y conteos de especialistas.
          'rol_id': 'cliente',
          'modo_cliente': 0,
        },
        where: 'id=?',
        whereArgs: [usuario.id],
      );
    });
  }

  Future<Usuario> obtener(int id) async {
    final db = await local.database;
    final row = (await db.rawQuery(
      'SELECT u.id,u.correo,u.rol_id,u.modo_cliente,p.* FROM usuarios u JOIN perfiles p ON p.usuario_id=u.id WHERE u.id=?',
      [id],
    )).single;
    final cats = await db.query(
      'tecnico_categorias',
      where: 'usuario_id=?',
      whereArgs: [id],
    );
    final detalles = await db.query(
      'tecnico_detalles',
      columns: ['profesion'],
      where: 'usuario_id=?',
      whereArgs: [id],
    );
    return Usuario(
      id: id,
      profesion: detalles.isEmpty ? '' : detalles.single['profesion'] as String,
      rol: row['modo_cliente'] == 1
          ? Rol.cliente
          : Rol.values.byName(row['rol_id'] as String),
      perfilProfesional: row['rol_id'] == 'tecnico',
      nombre: row['nombre'] as String,
      apellido: row['apellido'] as String,
      correo: row['correo'] as String,
      direccion: row['direccion'] as String,
      latitud: (row['latitud'] as num?)?.toDouble(),
      longitud: (row['longitud'] as num?)?.toDouble(),
      especialidades: List.unmodifiable(
        cats.map((r) => r['categoria_id'] as String),
      ),
    );
  }

  Future<Usuario> cambiarModo(Usuario user, Rol modo) async {
    final db = await local.database;
    final cuenta = await obtener(user.id);
    if (!cuenta.tienePerfilProfesional) {
      throw const CuentaException(
        'Primero configura tus servicios profesionales',
      );
    }
    await db.update(
      'usuarios',
      {'modo_cliente': modo == Rol.cliente ? 1 : 0},
      where: 'id=?',
      whereArgs: [user.id],
    );
    return obtener(user.id);
  }

  Future<Usuario> actualizarEspecialidades(
    Usuario user,
    List<String> categorias, {
    String? profesion,
    bool ofrecer = false,
  }) async {
    final texto = (profesion ?? user.profesion).trim();
    if (texto.length > 100 || (categorias.isEmpty && texto.isEmpty)) {
      throw const CuentaException('Elige una categoría o escribe tu profesión');
    }
    await (await local.database).transaction((txn) async {
      if (ofrecer) {
        await txn.update(
          'usuarios',
          {'rol_id': 'tecnico', 'modo_cliente': 0},
          where: 'id=?',
          whereArgs: [user.id],
        );
      }
      final cuenta = await txn.query(
        'usuarios',
        where: "id=? AND rol_id='tecnico'",
        whereArgs: [user.id],
      );
      if (cuenta.isEmpty) {
        throw const CuentaException('La cuenta no ofrece servicios');
      }
      await txn.delete(
        'tecnico_categorias',
        where: 'usuario_id=?',
        whereArgs: [user.id],
      );
      for (final id in (categorias.isEmpty ? ['otros'] : categorias).toSet()) {
        await txn.insert('tecnico_categorias', {
          'usuario_id': user.id,
          'categoria_id': id,
        });
      }
      final updated = await txn.update(
        'tecnico_detalles',
        {'profesion': texto},
        where: 'usuario_id=?',
        whereArgs: [user.id],
      );
      if (updated == 0) {
        await txn.insert('tecnico_detalles', {
          'usuario_id': user.id,
          'profesion': texto,
        });
      }
    });
    return obtener(user.id);
  }

  Future<Usuario> actualizar(
    Usuario usuario, {
    required String nombre,
    required String apellido,
    required String correo,
    required String direccion,
    double? latitud,
    double? longitud,
  }) async {
    if (nombre.trim().isEmpty ||
        apellido.trim().isEmpty ||
        validarCorreo(correo) != null) {
      throw const CuentaException('Revisa el nombre, apellido y correo');
    }
    final db = await local.database;
    try {
      await db.transaction((txn) async {
        await txn.update(
          'usuarios',
          {'correo': correo.trim().toLowerCase()},
          where: 'id=?',
          whereArgs: [usuario.id],
        );
        await txn.update(
          'perfiles',
          {
            'nombre': nombre.trim(),
            'apellido': apellido.trim(),
            'direccion': direccion.trim(),
            'latitud': latitud,
            'longitud': longitud,
          },
          where: 'usuario_id=?',
          whereArgs: [usuario.id],
        );
      });
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        throw const CuentaException('Ese correo ya está registrado');
      }
      rethrow;
    }
    return obtener(usuario.id);
  }
}

// PBKDF2 se ejecuta fuera del isolate de interfaz para mantener la app fluida.
Future<String> _derivePassword((String, List<int>) input) async {
  final kdf = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 600000,
    bits: 256,
  );
  final key = await kdf.deriveKey(
    secretKey: SecretKey(utf8.encode(input.$1)),
    nonce: input.$2,
  );
  return base64Encode(await key.extractBytes());
}
