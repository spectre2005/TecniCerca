import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';

import '../catalogo.dart';

class LocalDatabase {
  LocalDatabase({DatabaseFactory? factory, this.databasePath})
    : _factory = factory ?? databaseFactory;
  final DatabaseFactory _factory;
  final String? databasePath;
  Future<Database>? _opening;
  Future<Database> get database => _opening ??= _open();
  Future<Database> _open() async {
    try {
      return await _factory.openDatabase(
        databasePath ??
            path.join(await _factory.getDatabasesPath(), 'tecnicerca.db'),
        options: OpenDatabaseOptions(
          version: 8,
          onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
          onUpgrade: (db, oldVersion, newVersion) async {
            if (oldVersion < 5) {
              await db.execute(
                'ALTER TABLE usuarios ADD COLUMN modo_cliente INTEGER NOT NULL DEFAULT 0',
              );
            }
            if (oldVersion < 2) {
              for (final sql in marketplaceSchema) {
                await db.execute(sql);
              }
            }
            if (oldVersion < 3) {
              for (final sql in publicProfileSchema) {
                await db.execute(sql);
              }
            }
            if (oldVersion < 4) {
              if (oldVersion >= 3) {
                await db.execute(
                  "ALTER TABLE tecnico_detalles ADD COLUMN profesion TEXT NOT NULL DEFAULT ''",
                );
                await db.execute(
                  "ALTER TABLE tecnico_detalles ADD COLUMN horario_json TEXT NOT NULL DEFAULT '[]'",
                );
              }
              for (final servicio in serviciosDisponibles) {
                await db.insert('categorias', {
                  'id': servicio.id,
                  'nombre': servicio.nombre,
                  'grupo': servicio.categoria,
                }, conflictAlgorithm: ConflictAlgorithm.ignore);
              }
            }
            if (oldVersion < 6) {
              for (final sql in launchSchema) {
                await db.execute(sql);
              }
            }
            if (oldVersion < 7) {
              for (final sql in trackingSchema) {
                await db.execute(sql);
              }
            }
            if (oldVersion < 8) {
              for (final sql in priceSchema) {
                await db.execute(sql);
              }
            }
          },
          onCreate: (db, version) async {
            for (final sql in schema) {
              await db.execute(sql);
            }
            for (final sql in marketplaceSchema) {
              await db.execute(sql);
            }
            for (final sql in publicProfileSchema) {
              await db.execute(sql);
            }
            for (final sql in launchSchema) {
              await db.execute(sql);
            }
            for (final sql in trackingSchema) {
              await db.execute(sql);
            }
            for (final sql in priceSchema) {
              await db.execute(sql);
            }
            for (final rol in ['cliente', 'tecnico']) {
              await db.insert('roles', {'id': rol});
            }
            for (final servicio in serviciosDisponibles) {
              await db.insert('categorias', {
                'id': servicio.id,
                'nombre': servicio.nombre,
                'grupo': servicio.categoria,
              });
            }
          },
        ),
      );
    } catch (_) {
      _opening = null;
      rethrow;
    }
  }

  /// Versión 8: tarifa de visita publicada por el técnico.
  static const priceSchema = [
    'ALTER TABLE tecnico_detalles ADD COLUMN tarifa REAL CHECK(tarifa IS NULL OR (tarifa > 0 AND tarifa <= 100000))',
  ];

  /// Versión 7: última posición del técnico mientras va en camino.
  /// Solo existe para trabajos aceptados y se borra al cerrarlos.
  static const trackingSchema = [
    'CREATE TABLE seguimiento (trabajo_id TEXT PRIMARY KEY REFERENCES trabajos(id) ON DELETE CASCADE, tecnico_id INTEGER NOT NULL REFERENCES usuarios(id) ON DELETE CASCADE, latitud REAL NOT NULL CHECK(latitud BETWEEN -90 AND 90), longitud REAL NOT NULL CHECK(longitud BETWEEN -180 AND 180), precision REAL, fecha TEXT NOT NULL)',
  ];

  /// Versión 6: valoraciones verificadas y disponibilidad del técnico.
  static const launchSchema = [
    'ALTER TABLE tecnico_detalles ADD COLUMN disponible INTEGER NOT NULL DEFAULT 1',
    "CREATE TABLE valoraciones (trabajo_id TEXT PRIMARY KEY REFERENCES trabajos(id) ON DELETE CASCADE, cliente_id INTEGER NOT NULL REFERENCES usuarios(id), tecnico_id INTEGER NOT NULL REFERENCES usuarios(id), estrellas INTEGER NOT NULL CHECK(estrellas BETWEEN 1 AND 5), comentario TEXT NOT NULL DEFAULT '' CHECK(length(comentario) <= 500), fecha TEXT NOT NULL)",
    'CREATE INDEX valoraciones_tecnico ON valoraciones(tecnico_id, fecha)',
  ];

  static const publicProfileSchema = [
    "CREATE TABLE tecnico_detalles (usuario_id INTEGER PRIMARY KEY REFERENCES usuarios(id) ON DELETE CASCADE, telefono TEXT NOT NULL DEFAULT '', whatsapp TEXT NOT NULL DEFAULT '', descripcion TEXT NOT NULL DEFAULT '', zona TEXT NOT NULL DEFAULT '', experiencia TEXT NOT NULL DEFAULT '', horario TEXT NOT NULL DEFAULT '', foto BLOB, profesion TEXT NOT NULL DEFAULT '', horario_json TEXT NOT NULL DEFAULT '[]')",
    'CREATE TABLE favoritos (cliente_id INTEGER NOT NULL REFERENCES usuarios(id) ON DELETE CASCADE, tecnico_id INTEGER NOT NULL REFERENCES usuarios(id) ON DELETE CASCADE, PRIMARY KEY(cliente_id,tecnico_id))',
    "CREATE TABLE fotos_trabajo (id INTEGER PRIMARY KEY AUTOINCREMENT, tecnico_id INTEGER NOT NULL REFERENCES usuarios(id) ON DELETE CASCADE, imagen BLOB NOT NULL, descripcion TEXT NOT NULL DEFAULT '')",
    'CREATE INDEX fotos_tecnico ON fotos_trabajo(tecnico_id)',
    'CREATE TABLE comentarios_tecnico (cliente_id INTEGER NOT NULL REFERENCES usuarios(id) ON DELETE CASCADE, tecnico_id INTEGER NOT NULL REFERENCES usuarios(id) ON DELETE CASCADE, texto TEXT NOT NULL CHECK(length(trim(texto)) BETWEEN 1 AND 1000), fecha TEXT NOT NULL, PRIMARY KEY(cliente_id,tecnico_id))',
    'CREATE INDEX comentarios_tecnico_fecha ON comentarios_tecnico(tecnico_id,fecha)',
  ];

  static const marketplaceSchema = [
    "CREATE TABLE trabajos (id TEXT PRIMARY KEY, cliente_id INTEGER NOT NULL REFERENCES usuarios(id), tecnico_id INTEGER NOT NULL REFERENCES usuarios(id), servicio_id TEXT NOT NULL REFERENCES categorias(id), estado TEXT NOT NULL CHECK(estado IN ('Pendiente','Aceptada','Rechazada','Finalizada','Cancelada')), fecha TEXT NOT NULL, datos TEXT NOT NULL)",
    'CREATE INDEX trabajos_cliente ON trabajos(cliente_id, fecha)',
    'CREATE INDEX trabajos_tecnico ON trabajos(tecnico_id, fecha)',
    'CREATE TABLE avisos (id INTEGER PRIMARY KEY AUTOINCREMENT, usuario_id INTEGER NOT NULL REFERENCES usuarios(id), trabajo_id TEXT NOT NULL REFERENCES trabajos(id), titulo TEXT NOT NULL, mensaje TEXT NOT NULL, fecha TEXT NOT NULL, leida INTEGER NOT NULL DEFAULT 0 CHECK(leida IN (0,1)))',
    'CREATE INDEX avisos_usuario ON avisos(usuario_id, fecha)',
  ];

  static const schema = [
    'CREATE TABLE roles (id TEXT PRIMARY KEY CHECK(id IN (\'cliente\',\'tecnico\')))',
    'CREATE TABLE usuarios (id INTEGER PRIMARY KEY AUTOINCREMENT, rol_id TEXT NOT NULL REFERENCES roles(id), correo TEXT NOT NULL COLLATE NOCASE UNIQUE, password_hash TEXT NOT NULL, salt TEXT NOT NULL, modo_cliente INTEGER NOT NULL DEFAULT 0)',
    '''CREATE TABLE perfiles (usuario_id INTEGER PRIMARY KEY REFERENCES usuarios(id) ON DELETE CASCADE,
      nombre TEXT NOT NULL, apellido TEXT NOT NULL, direccion TEXT NOT NULL DEFAULT '',
      latitud REAL, longitud REAL,
      CHECK ((latitud IS NULL AND longitud IS NULL) OR
      (latitud IS NOT NULL AND longitud IS NOT NULL AND latitud BETWEEN -90 AND 90 AND longitud BETWEEN -180 AND 180)))''',
    'CREATE TABLE categorias (id TEXT PRIMARY KEY, nombre TEXT NOT NULL UNIQUE, grupo TEXT NOT NULL)',
    '''CREATE TABLE tecnico_categorias (usuario_id INTEGER NOT NULL REFERENCES usuarios(id) ON DELETE CASCADE,
      categoria_id TEXT NOT NULL REFERENCES categorias(id), PRIMARY KEY(usuario_id,categoria_id))''',
    '''CREATE TRIGGER especialidad_solo_tecnico BEFORE INSERT ON tecnico_categorias
      WHEN (SELECT rol_id FROM usuarios WHERE id=NEW.usuario_id) != 'tecnico'
      BEGIN SELECT RAISE(ABORT, 'Solo los técnicos tienen especialidades'); END''',
  ];
}
