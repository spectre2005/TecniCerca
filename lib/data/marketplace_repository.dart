import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../core/geo.dart';
import '../models/notificacion.dart';
import '../models/solicitud.dart';
import '../models/tecnico.dart';
import '../models/usuario.dart';
import 'catalogo.dart';
import 'local/database.dart';

class MarketplaceRepository extends ChangeNotifier {
  MarketplaceRepository(this.local);
  final LocalDatabase local;

  Future<List<Tecnico>> especialistas(String servicioId) async {
    final rows = await (await local.database).rawQuery(
      '''SELECT u.id,p.nombre,p.apellido,p.latitud,p.longitud,d.foto,d.zona,d.tarifa,
      (SELECT AVG(estrellas) FROM valoraciones v WHERE v.tecnico_id=u.id) AS promedio,
      (SELECT COUNT(*) FROM valoraciones v WHERE v.tecnico_id=u.id) AS opiniones
      FROM usuarios u
      JOIN perfiles p ON p.usuario_id=u.id JOIN tecnico_categorias tc ON tc.usuario_id=u.id LEFT JOIN tecnico_detalles d ON d.usuario_id=u.id
      WHERE u.rol_id='tecnico' AND tc.categoria_id=? AND COALESCE(d.disponible,1)=1
      ORDER BY opiniones>0 DESC, promedio DESC, p.nombre, p.apellido''',
      [servicioId],
    );
    return rows
        .map(
          (r) => Tecnico(
            id: 'usuario-${r['id']}',
            foto: r['foto'] as Uint8List?,
            nombre: '${r['nombre']} ${r['apellido']}',
            especialidad: serviciosDisponibles
                .firstWhere((s) => s.id == servicioId)
                .nombre,
            experiencia: '',
            zona: r['zona'] as String? ?? '',
            tarifa: (r['tarifa'] as num?)?.toDouble(),
            latitud: _aprox(r['latitud']),
            longitud: _aprox(r['longitud']),
            horario: '',
            calificacion: (r['promedio'] as num?)?.toDouble() ?? 0,
            opiniones: (r['opiniones'] as num?)?.toInt() ?? 0,
            icono: Icons.handyman,
            color: const Color(0xFF238F78),
            servicioIds: [servicioId],
          ),
        )
        .toList();
  }

  static double? _aprox(Object? v) =>
      v is num ? Geo.aproximar(v.toDouble()) : null;

  Future<List<Solicitud>> solicitudes(Usuario user) async {
    final rows = await (await local.database).rawQuery(
      'SELECT t.*, v.estrellas FROM trabajos t '
      'LEFT JOIN valoraciones v ON v.trabajo_id=t.id '
      'WHERE ${user.rol == Rol.tecnico ? 't.tecnico_id' : 't.cliente_id'}=? '
      'ORDER BY t.fecha DESC',
      [user.id],
    );
    return rows.map((r) {
      final j = jsonDecode(r['datos'] as String) as Map<String, dynamic>;
      return Solicitud(
        id: r['id'] as String,
        servicio: serviciosDisponibles.firstWhere(
          (s) => s.id == r['servicio_id'],
        ),
        tecnico: Tecnico.fromJson(j['tecnico'] as Map<String, dynamic>),
        problema: j['problema'] as String,
        direccion: j['direccion'] as String,
        fecha: DateTime.parse(r['fecha'] as String),
        estado: r['estado'] as String,
        motivoCancelacion: j['motivoCancelacion'] as String? ?? '',
        latitud: (j['latitud'] as num?)?.toDouble(),
        longitud: (j['longitud'] as num?)?.toDouble(),
        clienteNombre: j['clienteNombre'] as String? ?? 'Cliente',
        fechaPreferida: DateTime.tryParse(j['fechaPreferida'] as String? ?? ''),
        franja: j['franja'] as String? ?? '',
        presupuesto: (j['presupuesto'] as num?)?.toDouble(),
        ofertaCliente: (j['ofertaCliente'] as num?)?.toDouble(),
        precioAcordado: j['precioAcordado'] == true,
        notaTecnico: j['notaTecnico'] as String? ?? '',
        valoracion: r['estrellas'] as int?,
        fechasEstado: {
          for (final e in ((j['fechasEstado'] as Map?) ?? const {}).entries)
            if (DateTime.tryParse('${e.value}') != null)
              '${e.key}': DateTime.parse('${e.value}'),
        },
      );
    }).toList();
  }

  Future<List<Notificacion>> avisos(int usuarioId) async {
    final rows = await (await local.database).query(
      'avisos',
      where: 'usuario_id=?',
      whereArgs: [usuarioId],
      orderBy: 'id DESC',
    );
    return rows
        .map(
          (r) => Notificacion(
            id: 'sql-${r['id']}',
            titulo: r['titulo'] as String,
            mensaje: r['mensaje'] as String,
            fecha: DateTime.parse(r['fecha'] as String),
            solicitudId: r['trabajo_id'] as String,
            leida: r['leida'] == 1,
          ),
        )
        .toList();
  }

  Future<void> _aviso(
    Transaction txn,
    int userId,
    String id,
    String titulo,
    String mensaje,
  ) async {
    await txn.insert('avisos', {
      'usuario_id': userId,
      'trabajo_id': id,
      'titulo': titulo,
      'mensaje': mensaje,
      'fecha': DateTime.now().toIso8601String(),
    });
  }

  Future<void> crear(Usuario cliente, Solicitud solicitud) async {
    if (cliente.rol != Rol.cliente) {
      throw StateError('Solo los clientes pueden contratar');
    }
    final oferta = solicitud.ofertaCliente;
    if (oferta != null && (oferta <= 0 || oferta > 1000000)) {
      throw ArgumentError('Revisa el monto que ofreces');
    }
    final tecnicoId = int.tryParse(
      solicitud.tecnico.id.replaceFirst('usuario-', ''),
    );
    if (tecnicoId == null) throw StateError('Selecciona un técnico registrado');
    await (await local.database).transaction((txn) async {
      final elegible = await txn.rawQuery(
        "SELECT tc.usuario_id FROM tecnico_categorias tc JOIN usuarios u ON u.id=tc.usuario_id WHERE u.rol_id='tecnico' AND tc.usuario_id=? AND tc.categoria_id=?",
        [tecnicoId, solicitud.servicio.id],
      );
      if (elegible.isEmpty) {
        throw StateError('El técnico ya no atiende esta especialidad');
      }
      final pausa = await txn.query(
        'tecnico_detalles',
        columns: ['disponible'],
        where: 'usuario_id=? AND disponible=0',
        whereArgs: [tecnicoId],
      );
      if (pausa.isNotEmpty) {
        throw StateError('El técnico no recibe solicitudes por ahora');
      }
      await txn.insert('trabajos', {
        'id': solicitud.id,
        'cliente_id': cliente.id,
        'tecnico_id': tecnicoId,
        'servicio_id': solicitud.servicio.id,
        'estado': 'Pendiente',
        'fecha': solicitud.fecha.toIso8601String(),
        'datos': jsonEncode(solicitud.toJson()),
      });
      await _aviso(
        txn,
        tecnicoId,
        solicitud.id,
        'Nueva solicitud',
        '${cliente.nombre} solicita ${solicitud.servicio.nombre}'
            '${solicitud.visitaPreferida.isEmpty ? '' : ' para ${solicitud.visitaPreferida}'}'
            '${oferta == null ? '' : ' y ofrece ${_soles(oferta)}'}.',
      );
      await _aviso(
        txn,
        cliente.id,
        solicitud.id,
        'Solicitud enviada',
        'Tu solicitud de ${solicitud.servicio.nombre} está pendiente.',
      );
    });
    notifyListeners();
  }

  Future<void> cambiarEstado(
    Usuario user,
    String id,
    String destino, {
    String motivo = '',
    double? presupuesto,
    String nota = '',
  }) async {
    if (presupuesto != null && (presupuesto < 0 || presupuesto > 1000000)) {
      throw ArgumentError('Revisa el monto estimado');
    }
    if (nota.trim().length > 300) {
      throw ArgumentError('El mensaje no debe superar 300 caracteres');
    }
    await (await local.database).transaction((txn) async {
      final rows = await txn.query('trabajos', where: 'id=?', whereArgs: [id]);
      if (rows.isEmpty) throw StateError('La solicitud no existe');
      final row = rows.single;
      final actual = row['estado'] as String;
      final tecnico = user.rol == Rol.tecnico && row['tecnico_id'] == user.id;
      final cliente = user.rol == Rol.cliente && row['cliente_id'] == user.id;
      final valido =
          (tecnico &&
              ((actual == 'Pendiente' &&
                      ['Aceptada', 'Rechazada'].contains(destino)) ||
                  (actual == 'Aceptada' && destino == 'Finalizada'))) ||
          (cliente &&
              ['Pendiente', 'Aceptada'].contains(actual) &&
              destino == 'Cancelada');
      if (!valido) throw StateError('Esta acción ya no está disponible');
      final razon = motivo.trim();
      if (destino == 'Cancelada' && actual == 'Aceptada' && razon.isEmpty) {
        throw StateError(
          'Indica el motivo de cancelación del trabajo aceptado',
        );
      }
      if (razon.length > 500) {
        throw ArgumentError('El motivo no debe superar 500 caracteres');
      }
      final datos = jsonDecode(row['datos'] as String) as Map<String, dynamic>;
      if (destino == 'Cancelada') datos['motivoCancelacion'] = razon;
      if (destino == 'Aceptada') {
        final oferta = (datos['ofertaCliente'] as num?)?.toDouble();
        // Sin monto propio, el técnico acepta lo que ofreció el cliente.
        final precio = presupuesto ?? oferta;
        if (precio != null) {
          datos['presupuesto'] = precio;
          // Si coincide con la oferta ya hay acuerdo; si no, el cliente
          // debe confirmarlo o cancelar.
          datos['precioAcordado'] = oferta != null && precio == oferta;
        }
        if (nota.trim().isNotEmpty) datos['notaTecnico'] = nota.trim();
        presupuesto = precio;
      }
      datos['fechasEstado'] = {
        ...((datos['fechasEstado'] as Map?) ?? const {}),
        destino: DateTime.now().toIso8601String(),
      };
      final cambiados = await txn.update(
        'trabajos',
        {'estado': destino, 'datos': jsonEncode(datos)},
        where: 'id=? AND estado=?',
        whereArgs: [id, actual],
      );
      if (cambiados != 1) throw StateError('Esta acción ya no está disponible');
      if (destino != 'Aceptada') {
        // El seguimiento en vivo termina con el trabajo.
        await txn.delete('seguimiento', where: 'trabajo_id=?', whereArgs: [id]);
      }
      for (final uid in [row['cliente_id'] as int, row['tecnico_id'] as int]) {
        await _aviso(
          txn,
          uid,
          id,
          'Solicitud ${destino.toLowerCase()}',
          _mensajeEstado(
            destino,
            razon: razon,
            presupuesto: destino == 'Aceptada' ? presupuesto : null,
            acordado: datos['precioAcordado'] == true,
            nota: destino == 'Aceptada' ? nota.trim() : '',
          ),
        );
      }
    });
    notifyListeners();
  }

  static String _mensajeEstado(
    String destino, {
    String razon = '',
    double? presupuesto,
    bool acordado = false,
    String nota = '',
  }) {
    final partes = ['El estado del trabajo cambió a $destino.'];
    if (destino == 'Cancelada' && razon.isNotEmpty) {
      partes.add('Motivo: $razon');
    }
    if (presupuesto != null) {
      partes.add(
        acordado
            ? 'Precio acordado: ${_soles(presupuesto)}.'
            : 'Precio propuesto: ${_soles(presupuesto)}. El cliente debe aceptarlo.',
      );
    }
    if (nota.isNotEmpty) partes.add('Mensaje: $nota');
    return partes.join(' ');
  }

  /// El cliente valora un trabajo finalizado (1 a 5 estrellas).
  Future<void> valorar(
    Usuario cliente,
    String trabajoId,
    int estrellas, {
    String comentario = '',
  }) async {
    if (estrellas < 1 || estrellas > 5) {
      throw ArgumentError('Elige de 1 a 5 estrellas');
    }
    final texto = comentario.trim();
    if (texto.length > 500) {
      throw ArgumentError('El comentario no debe superar 500 caracteres');
    }
    await (await local.database).transaction((txn) async {
      final rows = await txn.query(
        'trabajos',
        where: "id=? AND cliente_id=? AND estado='Finalizada'",
        whereArgs: [trabajoId, cliente.id],
      );
      if (cliente.rol != Rol.cliente || rows.isEmpty) {
        throw StateError('Solo puedes valorar trabajos finalizados');
      }
      final tecnicoId = rows.single['tecnico_id'] as int;
      final previa = await txn.query(
        'valoraciones',
        where: 'trabajo_id=?',
        whereArgs: [trabajoId],
      );
      await txn.insert('valoraciones', {
        'trabajo_id': trabajoId,
        'cliente_id': cliente.id,
        'tecnico_id': tecnicoId,
        'estrellas': estrellas,
        'comentario': texto,
        'fecha': DateTime.now().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      if (previa.isEmpty) {
        await _aviso(
          txn,
          tecnicoId,
          trabajoId,
          'Nueva valoración',
          '${cliente.nombre} calificó tu trabajo con $estrellas '
              '${estrellas == 1 ? 'estrella' : 'estrellas'}.',
        );
      }
    });
    notifyListeners();
  }

  /// El cliente confirma el precio propuesto por el técnico.
  Future<void> aceptarPrecio(Usuario cliente, String trabajoId) async {
    await (await local.database).transaction((txn) async {
      final rows = await txn.query(
        'trabajos',
        where: "id=? AND cliente_id=? AND estado='Aceptada'",
        whereArgs: [trabajoId, cliente.id],
      );
      if (cliente.rol != Rol.cliente || rows.isEmpty) {
        throw StateError('Esta acción ya no está disponible');
      }
      final datos =
          jsonDecode(rows.single['datos'] as String) as Map<String, dynamic>;
      final precio = (datos['presupuesto'] as num?)?.toDouble();
      if (precio == null || datos['precioAcordado'] == true) {
        throw StateError('No hay un precio por confirmar');
      }
      datos['precioAcordado'] = true;
      await txn.update(
        'trabajos',
        {'datos': jsonEncode(datos)},
        where: 'id=?',
        whereArgs: [trabajoId],
      );
      await _aviso(
        txn,
        rows.single['tecnico_id'] as int,
        trabajoId,
        'Precio aceptado',
        '${cliente.nombre} aceptó ${_soles(precio)}. Ya puedes coordinar la visita.',
      );
    });
    notifyListeners();
  }

  static String _soles(double v) =>
      'S/ ${v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2)}';

  /// El técnico comparte su posición con el cliente mientras va en camino.
  /// Solo se permite en trabajos aceptados que le pertenecen.
  Future<void> compartirPosicion(
    Usuario tecnico,
    String trabajoId, {
    required double latitud,
    required double longitud,
    double? precision,
  }) async {
    if (!Geo.valida(latitud, longitud)) {
      throw ArgumentError('Ubicación no válida');
    }
    await (await local.database).transaction((txn) async {
      final rows = await txn.query(
        'trabajos',
        columns: ['cliente_id'],
        where: "id=? AND tecnico_id=? AND estado='Aceptada'",
        whereArgs: [trabajoId, tecnico.id],
      );
      if (tecnico.rol != Rol.tecnico || rows.isEmpty) {
        throw StateError('Solo puedes compartir trabajos aceptados');
      }
      final previa = await txn.query(
        'seguimiento',
        columns: ['trabajo_id'],
        where: 'trabajo_id=?',
        whereArgs: [trabajoId],
      );
      await txn.insert('seguimiento', {
        'trabajo_id': trabajoId,
        'tecnico_id': tecnico.id,
        'latitud': latitud,
        'longitud': longitud,
        'precision': precision,
        'fecha': DateTime.now().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      if (previa.isEmpty) {
        await _aviso(
          txn,
          rows.single['cliente_id'] as int,
          trabajoId,
          'Tu técnico va en camino',
          '${tecnico.nombre} comparte su ubicación en vivo. '
              'Ábrela desde el detalle de la solicitud.',
        );
      }
    });
    notifyListeners();
  }

  /// Deja de compartir la posición (no borra el trabajo).
  Future<void> dejarDeCompartir(Usuario tecnico, String trabajoId) async {
    await (await local.database).delete(
      'seguimiento',
      where: 'trabajo_id=? AND tecnico_id=?',
      whereArgs: [trabajoId, tecnico.id],
    );
    notifyListeners();
  }

  /// Última posición compartida, visible solo para el cliente y el técnico
  /// del trabajo. Devuelve null si no hay seguimiento activo.
  Future<PosicionEnVivo?> posicionTecnico(
    Usuario user,
    String trabajoId,
  ) async {
    final rows = await (await local.database).rawQuery(
      "SELECT s.* FROM seguimiento s JOIN trabajos t ON t.id=s.trabajo_id WHERE s.trabajo_id=? AND t.estado='Aceptada' AND (t.cliente_id=? OR t.tecnico_id=?)",
      [trabajoId, user.id, user.id],
    );
    if (rows.isEmpty) return null;
    final r = rows.single;
    return PosicionEnVivo(
      latitud: (r['latitud'] as num).toDouble(),
      longitud: (r['longitud'] as num).toDouble(),
      precision: (r['precision'] as num?)?.toDouble(),
      fecha: DateTime.parse(r['fecha'] as String),
    );
  }

  Future<void> marcarLeidas(int userId, {String? id}) async {
    await (await local.database).update(
      'avisos',
      {'leida': 1},
      where: id == null ? 'usuario_id=?' : 'usuario_id=? AND id=?',
      whereArgs: id == null
          ? [userId]
          : [userId, int.parse(id.replaceFirst('sql-', ''))],
    );
    notifyListeners();
  }
}

/// Posición del técnico compartida en un trabajo aceptado.
class PosicionEnVivo {
  const PosicionEnVivo({
    required this.latitud,
    required this.longitud,
    required this.fecha,
    this.precision,
  });
  final double latitud, longitud;
  final double? precision;
  final DateTime fecha;

  /// Una posición de hace más de 2 minutos ya no se considera «en vivo».
  bool get reciente =>
      DateTime.now().difference(fecha) < const Duration(minutes: 2);
}
