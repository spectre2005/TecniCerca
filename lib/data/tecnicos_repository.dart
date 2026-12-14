import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../core/geo.dart';
import '../models/ficha_tecnico.dart';
import '../models/horario_atencion.dart';
import '../models/tecnico.dart';
import '../models/usuario.dart';
import 'catalogo.dart';
import 'local/database.dart';

class TecnicosRepository extends ChangeNotifier {
  TecnicosRepository(this.local);
  final LocalDatabase local;
  static int idDe(String id) {
    if (!id.startsWith('usuario-')) throw StateError('Técnico no registrado');
    return int.parse(id.substring(8));
  }

  Future<void> _rol(DatabaseExecutor db, int id, Rol rol) async {
    if ((await db.query(
      'usuarios',
      columns: ['id'],
      where: rol == Rol.cliente
          ? "id=? AND (rol_id='cliente' OR modo_cliente=1)"
          : "id=? AND rol_id='tecnico'",
      whereArgs: [id],
    )).isEmpty) {
      throw StateError('Cuenta no autorizada');
    }
  }

  Future<int> contarEspecialistas() async {
    final filas = await (await local.database).rawQuery(
      "SELECT COUNT(*) AS total FROM usuarios WHERE rol_id='tecnico'",
    );
    return (filas.single['total'] as num).toInt();
  }

  Future<List<FichaTecnico>> buscar(String consulta) async {
    final rows = await (await local.database).query(
      'usuarios',
      columns: ['id'],
      where: "rol_id='tecnico'",
      orderBy: 'id DESC',
    );
    final fichas = await Future.wait(rows.map((r) => ficha(r['id'] as int)));
    final palabras = normalizarBusqueda(consulta)
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty);
    return fichas.where((f) {
      final texto = normalizarBusqueda(
        '${f.tecnico.nombre} ${f.profesion} ${f.tecnico.especialidad} ${f.zona}',
      );
      return palabras.every(texto.contains);
    }).toList();
  }

  /// Técnicos disponibles con zona conocida, para el mapa de especialistas.
  Future<List<FichaTecnico>> enMapa() async {
    final rows = await (await local.database).rawQuery(
      "SELECT u.id FROM usuarios u JOIN perfiles p ON p.usuario_id=u.id LEFT JOIN tecnico_detalles d ON d.usuario_id=u.id WHERE u.rol_id='tecnico' AND p.latitud IS NOT NULL AND p.longitud IS NOT NULL AND COALESCE(d.disponible,1)=1",
    );
    return Future.wait(rows.map((r) => ficha(r['id'] as int)));
  }

  Future<FichaTecnico> ficha(int id) async {
    final db = await local.database;
    final rows = await db.rawQuery(
      "SELECT u.id,u.correo,p.nombre,p.apellido,p.latitud,p.longitud,d.tarifa,d.telefono,d.whatsapp,d.descripcion,d.zona,d.experiencia,d.horario,d.foto,d.profesion,d.horario_json,d.disponible,(SELECT AVG(estrellas) FROM valoraciones v WHERE v.tecnico_id=u.id) AS promedio,(SELECT COUNT(*) FROM valoraciones v WHERE v.tecnico_id=u.id) AS opiniones FROM usuarios u JOIN perfiles p ON p.usuario_id=u.id LEFT JOIN tecnico_detalles d ON d.usuario_id=u.id WHERE u.id=? AND u.rol_id='tecnico'",
      [id],
    );
    if (rows.isEmpty) throw StateError('El técnico no está disponible');
    final r = rows.single;
    final cats = await db.query(
      'tecnico_categorias',
      columns: ['categoria_id'],
      where: 'usuario_id=?',
      whereArgs: [id],
    );
    final ids = cats.map((c) => c['categoria_id'] as String).toList();
    final agenda = HorarioAtencion.parse(r['horario_json'] as String? ?? '[]');
    return FichaTecnico(
      tecnico: Tecnico(
        id: 'usuario-$id',
        foto: r['foto'] as Uint8List?,
        nombre: '${r['nombre']} ${r['apellido']}',
        especialidad: [
          if ((r['profesion'] as String? ?? '').isNotEmpty)
            r['profesion'] as String,
          ...serviciosDisponibles
              .where((s) => ids.contains(s.id))
              .map((s) => s.nombre),
        ].join(' · '),
        experiencia: r['experiencia'] as String? ?? '',
        horario: agenda.turnos.isEmpty
            ? r['horario'] as String? ?? ''
            : agenda.resumen,
        calificacion: (r['promedio'] as num?)?.toDouble() ?? 0,
        opiniones: (r['opiniones'] as num?)?.toInt() ?? 0,
        disponible: (r['disponible'] as int? ?? 1) == 1,
        zona: r['zona'] as String? ?? '',
        tarifa: (r['tarifa'] as num?)?.toDouble(),
        latitud: r['latitud'] is num
            ? Geo.aproximar((r['latitud'] as num).toDouble())
            : null,
        longitud: r['longitud'] is num
            ? Geo.aproximar((r['longitud'] as num).toDouble())
            : null,
        icono: Icons.handyman,
        color: const Color(0xFF238F78),
        servicioIds: ids,
      ),
      disponible: (r['disponible'] as int? ?? 1) == 1,
      profesion: r['profesion'] as String? ?? '',
      horarioJson: r['horario_json'] as String? ?? '[]',
      correo: r['correo'] as String,
      telefono: r['telefono'] as String? ?? '',
      whatsapp: r['whatsapp'] as String? ?? '',
      descripcion: r['descripcion'] as String? ?? '',
      zona: r['zona'] as String? ?? '',
      foto: r['foto'] as Uint8List?,
    );
  }

  Future<void> guardarFicha(
    Usuario tecnico, {
    required String telefono,
    required String whatsapp,
    required String descripcion,
    required String zona,
    required String experiencia,
    required String horario,
    Uint8List? foto,
    String? horarioJson,
    double? tarifa,
  }) async {
    if (tarifa != null && (tarifa <= 0 || tarifa > 100000)) {
      throw ArgumentError('Revisa la tarifa de visita');
    }
    if (horarioJson != null) {
      final h = HorarioAtencion.parse(horarioJson);
      final raw = horarioJson;
      if (h.error != null || (raw != '[]' && h.toJson() != raw)) {
        throw ArgumentError('Revisa el horario de atención');
      }
    }
    if (telefono.isNotEmpty &&
        !RegExp(r'^\+[1-9][0-9]{6,14}$').hasMatch(telefono)) {
      throw ArgumentError(
        'Incluye el código de país en el teléfono, por ejemplo +51987654321',
      );
    }
    if (whatsapp.isNotEmpty &&
        !RegExp(r'^\+[1-9][0-9]{6,14}$').hasMatch(whatsapp)) {
      throw ArgumentError('Incluye el código de país en WhatsApp');
    }
    if (descripcion.length > 2000 ||
        zona.length > 150 ||
        experiencia.length > 200 ||
        horario.length > 200) {
      throw ArgumentError('Revisa la longitud de los campos');
    }
    if (foto != null && foto.length > 1536 * 1024) {
      throw ArgumentError('La foto debe ocupar menos de 1.5 MB');
    }
    await (await local.database).transaction((txn) async {
      await _rol(txn, tecnico.id, Rol.tecnico);
      final data = {
        'telefono': telefono,
        'whatsapp': whatsapp,
        'descripcion': descripcion.trim(),
        'zona': zona.trim(),
        'experiencia': experiencia.trim(),
        'horario': horario.trim(),
        'foto': foto,
        'tarifa': tarifa,
        'horario_json': ?horarioJson,
      };
      final changed = await txn.update(
        'tecnico_detalles',
        data,
        where: 'usuario_id=?',
        whereArgs: [tecnico.id],
      );
      if (changed == 0) {
        await txn.insert('tecnico_detalles', {
          'usuario_id': tecnico.id,
          ...data,
        });
      }
    });
    notifyListeners();
  }

  /// Pausa o reanuda la recepción de nuevas solicitudes.
  Future<void> cambiarDisponibilidad(Usuario tecnico, bool disponible) async {
    await (await local.database).transaction((txn) async {
      await _rol(txn, tecnico.id, Rol.tecnico);
      final changed = await txn.update(
        'tecnico_detalles',
        {'disponible': disponible ? 1 : 0},
        where: 'usuario_id=?',
        whereArgs: [tecnico.id],
      );
      if (changed == 0) {
        await txn.insert('tecnico_detalles', {
          'usuario_id': tecnico.id,
          'disponible': disponible ? 1 : 0,
        });
      }
    });
    notifyListeners();
  }

  Future<ResumenValoraciones> resumenValoraciones(int tecnicoId) async {
    final r = (await (await local.database).rawQuery(
      'SELECT AVG(estrellas) AS promedio, COUNT(*) AS total FROM valoraciones WHERE tecnico_id=?',
      [tecnicoId],
    )).single;
    return ResumenValoraciones(
      (r['promedio'] as num?)?.toDouble() ?? 0,
      (r['total'] as num?)?.toInt() ?? 0,
    );
  }

  /// Opiniones verificadas: cada una proviene de un trabajo finalizado.
  Future<List<Valoracion>> valoraciones(
    int tecnicoId, {
    int limite = 20,
  }) async =>
      (await (await local.database).rawQuery(
            'SELECT v.*, p.nombre, t.servicio_id FROM valoraciones v '
            'JOIN perfiles p ON p.usuario_id=v.cliente_id '
            'JOIN trabajos t ON t.id=v.trabajo_id '
            'WHERE v.tecnico_id=? ORDER BY v.fecha DESC LIMIT ?',
            [tecnicoId, limite],
          ))
          .map(
            (r) => Valoracion(
              trabajoId: r['trabajo_id'] as String,
              nombre: r['nombre'] as String,
              estrellas: r['estrellas'] as int,
              comentario: r['comentario'] as String,
              fecha: DateTime.parse(r['fecha'] as String),
              servicio:
                  serviciosDisponibles
                      .where((s) => s.id == r['servicio_id'])
                      .firstOrNull
                      ?.nombre ??
                  '',
            ),
          )
          .toList();

  Future<List<FotoTrabajo>> fotos(int tecnicoId) async =>
      (await (await local.database).query(
            'fotos_trabajo',
            where: 'tecnico_id=?',
            whereArgs: [tecnicoId],
            orderBy: 'id DESC',
          ))
          .map(
            (r) => FotoTrabajo(
              id: r['id'] as int,
              imagen: r['imagen'] as Uint8List,
              descripcion: r['descripcion'] as String,
            ),
          )
          .toList();
  Future<void> agregarFoto(
    Usuario tecnico,
    Uint8List imagen,
    String descripcion,
  ) async {
    if (imagen.isEmpty ||
        imagen.length > 1536 * 1024 ||
        descripcion.length > 200) {
      throw ArgumentError('Revisa la foto (máximo 1.5 MB) y su descripción');
    }
    await (await local.database).transaction((txn) async {
      await _rol(txn, tecnico.id, Rol.tecnico);
      if ((await txn.query(
            'fotos_trabajo',
            columns: ['id'],
            where: 'tecnico_id=?',
            whereArgs: [tecnico.id],
          )).length >=
          12) {
        throw StateError('Puedes guardar hasta 12 fotos de trabajos');
      }
      await txn.insert('fotos_trabajo', {
        'tecnico_id': tecnico.id,
        'imagen': imagen,
        'descripcion': descripcion.trim(),
      });
    });
    notifyListeners();
  }

  Future<void> eliminarFoto(Usuario tecnico, int fotoId) async {
    final db = await local.database;
    await _rol(db, tecnico.id, Rol.tecnico);
    await db.delete(
      'fotos_trabajo',
      where: 'id=? AND tecnico_id=?',
      whereArgs: [fotoId, tecnico.id],
    );
    notifyListeners();
  }

  Future<bool> esFavorito(Usuario cliente, int tecnicoId) async =>
      (await (await local.database).query(
        'favoritos',
        where: 'cliente_id=? AND tecnico_id=?',
        whereArgs: [cliente.id, tecnicoId],
      )).isNotEmpty;
  Future<void> favorito(Usuario cliente, int tecnicoId, bool guardar) async {
    await (await local.database).transaction((txn) async {
      await _rol(txn, cliente.id, cliente.rol);
      await _rol(txn, tecnicoId, Rol.tecnico);
      if (cliente.id == tecnicoId) {
        throw StateError('No puedes guardarte a ti mismo');
      }
      if (guardar) {
        await txn.insert('favoritos', {
          'cliente_id': cliente.id,
          'tecnico_id': tecnicoId,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      } else {
        await txn.delete(
          'favoritos',
          where: 'cliente_id=? AND tecnico_id=?',
          whereArgs: [cliente.id, tecnicoId],
        );
      }
    });
    notifyListeners();
  }

  Future<List<FichaTecnico>> favoritos(Usuario cliente) async {
    final rows = await (await local.database).query(
      'favoritos',
      columns: ['tecnico_id'],
      where: 'cliente_id=?',
      whereArgs: [cliente.id],
    );
    return Future.wait(rows.map((r) => ficha(r['tecnico_id'] as int)));
  }

  Future<List<ComentarioTecnico>> comentarios(int tecnicoId) async =>
      (await (await local.database).rawQuery(
            'SELECT c.*,p.nombre,p.apellido FROM comentarios_tecnico c JOIN perfiles p ON p.usuario_id=c.cliente_id WHERE c.tecnico_id=? ORDER BY c.fecha DESC',
            [tecnicoId],
          ))
          .map(
            (r) => ComentarioTecnico(
              clienteId: r['cliente_id'] as int,
              nombre: '${r['nombre']} ${r['apellido']}',
              texto: r['texto'] as String,
              fecha: DateTime.parse(r['fecha'] as String),
            ),
          )
          .toList();
  Future<bool> puedeComentar(Usuario cliente, int tecnicoId) async {
    if (cliente.rol != Rol.cliente) return false;
    return (await (await local.database).query(
      'usuarios',
      columns: ['id'],
      where: "id=? AND (rol_id='cliente' OR modo_cliente=1)",
      whereArgs: [cliente.id],
    )).isNotEmpty;
  }

  Future<void> comentar(Usuario cliente, int tecnicoId, String texto) async {
    final limpio = texto.trim();
    if (limpio.isEmpty || limpio.length > 1000) {
      throw ArgumentError('Escribe un comentario de 1 a 1000 caracteres');
    }
    await (await local.database).transaction((txn) async {
      await _rol(txn, cliente.id, Rol.cliente);
      await _rol(txn, tecnicoId, Rol.tecnico);
      await txn.insert('comentarios_tecnico', {
        'cliente_id': cliente.id,
        'tecnico_id': tecnicoId,
        'texto': limpio,
        'fecha': DateTime.now().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
    notifyListeners();
  }

  Future<void> eliminarComentario(Usuario cliente, int tecnicoId) async {
    final db = await local.database;
    await _rol(db, cliente.id, Rol.cliente);
    await db.delete(
      'comentarios_tecnico',
      where: 'cliente_id=? AND tecnico_id=?',
      whereArgs: [cliente.id, tecnicoId],
    );
    notifyListeners();
  }
}
