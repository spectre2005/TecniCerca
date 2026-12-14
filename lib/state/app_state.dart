import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/geo.dart';
import '../data/catalogo.dart';
import '../data/marketplace_repository.dart';
import '../data/tecnicos_repository.dart';
import '../data/usuarios_repository.dart';
import '../models/usuario.dart';
import '../models/notificacion.dart';
import '../models/servicio.dart';
import '../models/solicitud.dart';
import '../models/tecnico.dart';

/// Estado compartido de la demostración, persistido únicamente en el dispositivo.
class AppState extends ChangeNotifier {
  // Conserva un parámetro público para inyectar almacenamiento en las pruebas.
  AppState({
    SharedPreferences? preferences,
    this.usuario,
    this.repository,
    this.onLogout,
    this.onLogin,
    this.marketplace,
    this.tecnicos,
    // ignore: prefer_initializing_formals
  }) : _preferences = preferences;

  Usuario? usuario;
  final UsuariosRepository? repository;
  final VoidCallback? onLogout;
  final Future<bool> Function()? onLogin;
  final MarketplaceRepository? marketplace;
  final TecnicosRepository? tecnicos;
  bool get esInvitado => usuario == null && onLogin != null;
  final List<Solicitud> _legacySolicitudes = [];
  final List<Notificacion> _legacyAvisos = [];
  Future<void> _refreshQueue = Future.value();
  Future<void> refrescar() {
    _refreshQueue = _refreshQueue.catchError((Object _) {}).then((_) async {
      if (marketplace == null || usuario == null || _disposed) return;
      final solicitudes = await marketplace!.solicitudes(usuario!);
      final avisos = await marketplace!.avisos(usuario!.id);
      if (_disposed) return;
      _solicitudes
        ..clear()
        ..addAll([...solicitudes, ..._legacySolicitudes]);
      _notificaciones
        ..clear()
        ..addAll([...avisos, ..._legacyAvisos]);
      _avisar();
    });
    return _refreshQueue;
  }

  Future<void> iniciarSesion(Usuario user) async {
    usuario = user;
    _solicitudes.clear();
    _notificaciones.clear();
    _legacySolicitudes.clear();
    _legacyAvisos.clear();
    _direccionPrincipal = '';
    _carga = null;
    await cargar();
    _avisar();
  }

  Future<void> cambiarModo(Rol modo) async {
    final actual = usuario;
    if (actual == null || repository == null) return;
    final actualizado = await repository!.cambiarModo(actual, modo);
    await iniciarSesion(actualizado);
  }

  Future<void> cambiarEstado(
    String id,
    String estado, {
    String motivo = '',
    double? presupuesto,
    String nota = '',
  }) async {
    await marketplace!.cambiarEstado(
      usuario!,
      id,
      estado,
      motivo: motivo,
      presupuesto: presupuesto,
      nota: nota,
    );
    await refrescar();
  }

  /// El cliente acepta el precio que propuso el técnico.
  Future<void> aceptarPrecio(String trabajoId) async {
    final actual = usuario;
    if (actual == null || marketplace == null) {
      throw StateError('Inicia sesión para aceptar el precio');
    }
    await marketplace!.aceptarPrecio(actual, trabajoId);
    await refrescar();
  }

  /// El técnico comparte su posición en un trabajo aceptado.
  Future<void> compartirPosicion(
    String trabajoId,
    double latitud,
    double longitud, {
    double? precision,
  }) async {
    final actual = usuario;
    if (actual == null || marketplace == null) return;
    await marketplace!.compartirPosicion(
      actual,
      trabajoId,
      latitud: latitud,
      longitud: longitud,
      precision: precision,
    );
  }

  Future<void> dejarDeCompartir(String trabajoId) async {
    final actual = usuario;
    if (actual == null || marketplace == null) return;
    await marketplace!.dejarDeCompartir(actual, trabajoId);
  }

  Future<PosicionEnVivo?> posicionTecnico(String trabajoId) async {
    final actual = usuario;
    if (actual == null || marketplace == null) return null;
    return marketplace!.posicionTecnico(actual, trabajoId);
  }

  /// Valoración del cliente a un trabajo finalizado.
  Future<void> valorar(
    String id,
    int estrellas, {
    String comentario = '',
  }) async {
    final actual = usuario;
    if (actual == null || marketplace == null) {
      throw StateError('Inicia sesión para valorar');
    }
    await marketplace!.valorar(actual, id, estrellas, comentario: comentario);
    await refrescar();
  }

  Future<void> cambiarPassword(String actual, String nueva) async {
    final user = usuario;
    if (user == null || repository == null) {
      throw StateError('Inicia sesión para cambiar tu contraseña');
    }
    await repository!.cambiarPassword(user, actual: actual, nueva: nueva);
  }

  /// Borra los datos personales de la cuenta y cierra la sesión.
  Future<void> eliminarCuenta(String password) async {
    final user = usuario;
    if (user == null || repository == null) {
      throw StateError('Inicia sesión para eliminar tu cuenta');
    }
    await repository!.eliminarCuenta(user, password);
    try {
      _preferences ??= await SharedPreferences.getInstance();
      await _preferences!.remove(_storageKey);
    } catch (_) {
      // Los datos locales antiguos no impiden cerrar la sesión.
    }
    onLogout?.call();
  }

  Future<void> actualizarEspecialidades(
    List<String> ids, {
    String? profesion,
    bool ofrecer = false,
  }) async {
    usuario = await repository!.actualizarEspecialidades(
      usuario!,
      ids,
      profesion: profesion,
      ofrecer: ofrecer,
    );
    if (ofrecer) {
      _solicitudes.clear();
      _notificaciones.clear();
      _legacySolicitudes.clear();
      _legacyAvisos.clear();
      _carga = null;
      await cargar();
    }
    _avisar();
  }

  String get _storageKey =>
      usuario == null ? storageKey : '$storageKey.usuario.${usuario!.id}';

  static const storageKey = 'tecnicerca.estado.v1';

  SharedPreferences? _preferences;
  Future<void>? _carga;
  Future<void> _escrituraPendiente = Future<void>.value();
  bool _cargando = true;
  bool _disposed = false;
  int _secuencia = 0;
  String _direccionPrincipal = '';
  String? _errorPersistencia;
  final List<Solicitud> _solicitudes = [];
  final List<Notificacion> _notificaciones = [];

  bool get cargando => _cargando;
  String get direccionPrincipal => _direccionPrincipal;
  String? get errorPersistencia => _errorPersistencia;
  List<Solicitud> get solicitudes => List.unmodifiable(_solicitudes);
  List<Notificacion> get notificaciones => List.unmodifiable(_notificaciones);
  int get noLeidas => _notificaciones.where((aviso) => !aviso.leida).length;

  Future<void> cargar() => _carga ??= _cargar();

  Future<void> _cargar() async {
    try {
      _preferences ??= await SharedPreferences.getInstance();
      final guardado = _preferences!.getString(_storageKey);
      if (guardado == null) return;
      final json = jsonDecode(guardado) as Map<String, dynamic>;
      if (json['version'] != 1) {
        throw const FormatException('Versión de datos no reconocida');
      }
      final direccion = json['direccionPrincipal'];
      if (direccion is String) _direccionPrincipal = direccion;

      // Un elemento dañado no impide recuperar los demás datos de la cuenta.
      var hayElementosInvalidos = false;
      final solicitudes = json['solicitudes'];
      if (solicitudes is List) {
        for (final elemento in solicitudes) {
          try {
            final solicitud = _leerSolicitud(elemento as Map<String, dynamic>);
            if (_solicitudes.any((item) => item.id == solicitud.id)) continue;
            _solicitudes.add(solicitud);
          } catch (_) {
            hayElementosInvalidos = true;
          }
        }
      } else if (solicitudes != null) {
        hayElementosInvalidos = true;
      }
      final avisos = json['notificaciones'];
      if (avisos is List) {
        for (final elemento in avisos) {
          try {
            final aviso = Notificacion.fromJson(
              elemento as Map<String, dynamic>,
            );
            if (_notificaciones.any((item) => item.id == aviso.id)) continue;
            _notificaciones.add(aviso);
          } catch (_) {
            hayElementosInvalidos = true;
          }
        }
      } else if (avisos != null) {
        hayElementosInvalidos = true;
      }
      _solicitudes.sort((a, b) => b.fecha.compareTo(a.fecha));
      _notificaciones.sort((a, b) => b.fecha.compareTo(a.fecha));
      if (hayElementosInvalidos) {
        _errorPersistencia =
            'Algunos datos guardados no pudieron recuperarse. '
            'Revisa tus solicitudes antes de continuar.';
      }
    } catch (_) {
      _errorPersistencia =
          'No se pudieron recuperar los datos de este dispositivo.';
    } finally {
      if (usuario != null) _direccionPrincipal = usuario!.direccion;
      if (marketplace != null && usuario != null) {
        _legacySolicitudes.addAll(_solicitudes);
        _legacyAvisos.addAll(_notificaciones);
        await refrescar();
      }
      _cargando = false;
      _avisar();
    }
  }

  Solicitud _leerSolicitud(Map<String, dynamic> json) {
    final servicio = serviciosDisponibles.firstWhere(
      (item) => item.id == json['servicioId'],
    );
    final tecnico = json['tecnico'] is Map
        ? Tecnico.fromJson(json['tecnico'] as Map<String, dynamic>)
        : tecnicosDisponibles.firstWhere(
            (item) => item.id == json['tecnicoId'],
          );
    if (!tecnico.servicioIds.contains(servicio.id)) {
      throw const FormatException('Técnico no asociado al servicio');
    }
    final estado = json['estado'] as String? ?? 'Pendiente';
    if (![
      'Pendiente',
      'Aceptada',
      'Rechazada',
      'Finalizada',
      'Cancelada',
    ].contains(estado)) {
      throw const FormatException('Estado no reconocido');
    }
    return Solicitud(
      id: json['id'] as String,
      servicio: servicio,
      tecnico: tecnico,
      problema: json['problema'] as String,
      direccion: json['direccion'] as String,
      fecha: DateTime.parse(json['fecha'] as String),
      estado: estado,
      motivoCancelacion: json['motivoCancelacion'] as String? ?? '',
      clienteNombre: json['clienteNombre'] as String? ?? '',
      latitud: (json['latitud'] as num?)?.toDouble(),
      longitud: (json['longitud'] as num?)?.toDouble(),
    );
  }

  Future<void> actualizarPerfil({
    required String nombre,
    required String apellido,
    required String correo,
    required String direccion,
    double? latitud,
    double? longitud,
  }) async {
    final actual = usuario;
    if (actual == null || repository == null) {
      throw StateError('Inicia sesión para editar tu perfil');
    }
    usuario = await repository!.actualizar(
      actual,
      nombre: nombre,
      apellido: apellido,
      correo: correo,
      direccion: direccion,
      latitud: latitud,
      longitud: longitud,
    );
    _direccionPrincipal = usuario!.direccion;
    _avisar();
  }

  /// Guarda la dirección principal. Si no se indican coordenadas, conserva
  /// el GPS solo cuando la dirección no cambió (un punto viejo no debe quedar
  /// asociado a una dirección nueva).
  Future<void> guardarDireccion(
    String direccion, {
    double? latitud,
    double? longitud,
  }) async {
    final limpia = direccion.trim();
    if (limpia.isEmpty) {
      throw ArgumentError.value(
        direccion,
        'direccion',
        'Ingresa una dirección',
      );
    }
    await cargar();
    if (usuario != null) {
      await actualizarPerfil(
        nombre: usuario!.nombre,
        apellido: usuario!.apellido,
        correo: usuario!.correo,
        direccion: limpia,
        latitud: Geo.valida(latitud, longitud)
            ? latitud
            : limpia == usuario!.direccion
            ? usuario!.latitud
            : null,
        longitud: Geo.valida(latitud, longitud)
            ? longitud
            : limpia == usuario!.direccion
            ? usuario!.longitud
            : null,
      );
    }
    _direccionPrincipal = limpia;
    _avisar();
    await _persistir();
  }

  Future<Solicitud> crearSolicitud({
    required Servicio servicio,
    required Tecnico tecnico,
    required String problema,
    required String direccion,
    DateTime? fechaPreferida,
    String franja = '',
    double? latitud,
    double? longitud,
    bool usarGpsGuardado = true,
    double? ofertaCliente,
  }) async {
    if (esInvitado) throw StateError('Inicia sesión para contratar');
    if (problema.trim().isEmpty || direccion.trim().isEmpty) {
      throw ArgumentError('El problema y la dirección son obligatorios');
    }
    if (!tecnico.servicioIds.contains(servicio.id)) {
      throw ArgumentError('El técnico no pertenece a este servicio');
    }
    await cargar();
    if (usuario?.rol == Rol.tecnico) {
      throw StateError('Solo los clientes pueden solicitar servicios');
    }
    final dir = direccion.trim();
    // Punto explícito del formulario; si no hay, el GPS guardado solo vale
    // para la misma dirección del perfil.
    var lat = Geo.valida(latitud, longitud) ? latitud : null;
    var lon = lat == null ? null : longitud;
    if (lat == null && usarGpsGuardado && dir == usuario?.direccion) {
      lat = usuario?.latitud;
      lon = usuario?.longitud;
    }
    if (usuario != null &&
        (dir != _direccionPrincipal ||
            (lat != null &&
                (lat != usuario!.latitud || lon != usuario!.longitud)))) {
      await guardarDireccion(dir, latitud: lat, longitud: lon);
    }
    final fecha = DateTime.now();
    final solicitud = Solicitud(
      id: _nuevoId('solicitud'),
      servicio: servicio,
      tecnico: tecnico,
      problema: problema.trim(),
      direccion: direccion.trim(),
      fecha: fecha,
      clienteNombre: usuario == null
          ? ''
          : '${usuario!.nombre} ${usuario!.apellido}',
      latitud: lat,
      longitud: lon,
      fechaPreferida: fechaPreferida,
      franja: franja,
      ofertaCliente: ofertaCliente,
    );
    if (marketplace != null && usuario != null) {
      await marketplace!.crear(usuario!, solicitud);
      await refrescar();
      return solicitud;
    }
    _direccionPrincipal = solicitud.direccion;
    _solicitudes.insert(0, solicitud);
    _notificaciones.insert(
      0,
      Notificacion(
        id: _nuevoId('aviso'),
        titulo: 'Solicitud registrada',
        mensaje:
            '${servicio.nombre} con ${tecnico.nombre}. '
            'Tu solicitud de demostración está pendiente.',
        fecha: fecha,
        solicitudId: solicitud.id,
      ),
    );
    _avisar();
    await _persistir();
    return solicitud;
  }

  Future<void> marcarLeida(String id) async {
    await cargar();
    if (marketplace != null && usuario != null && id.startsWith('sql-')) {
      await marketplace!.marcarLeidas(usuario!.id, id: id);
      await refrescar();
      return;
    }
    final indice = _notificaciones.indexWhere((aviso) => aviso.id == id);
    if (indice == -1 || _notificaciones[indice].leida) return;
    _notificaciones[indice] = _notificaciones[indice].copyWith(leida: true);
    _avisar();
    await _persistir();
  }

  Future<void> marcarTodasLeidas() async {
    await cargar();
    if (noLeidas == 0) return;
    if (marketplace != null && usuario != null) {
      await marketplace!.marcarLeidas(usuario!.id);
    }
    for (var i = 0; i < _notificaciones.length; i++) {
      _notificaciones[i] = _notificaciones[i].copyWith(leida: true);
    }
    _avisar();
    await _persistir();
  }

  Future<void> cancelarSolicitud(String id, {String motivo = ''}) async {
    await cargar();
    if (marketplace != null &&
        usuario != null &&
        !_legacySolicitudes.any((s) => s.id == id)) {
      await cambiarEstado(id, 'Cancelada', motivo: motivo);
      return;
    }
    final indice = _solicitudes.indexWhere((solicitud) => solicitud.id == id);
    if (indice == -1 || _solicitudes[indice].estado == 'Cancelada') return;
    final solicitud = _solicitudes[indice];
    if (solicitud.estado == 'Aceptada' && motivo.trim().isEmpty) {
      throw StateError('Indica el motivo de cancelación');
    }
    _solicitudes[indice] = solicitud.copyWith(
      estado: 'Cancelada',
      motivoCancelacion: motivo.trim(),
    );
    _notificaciones.insert(
      0,
      Notificacion(
        id: _nuevoId('aviso'),
        titulo: 'Solicitud cancelada',
        mensaje: 'Cancelaste tu solicitud de ${solicitud.servicio.nombre}.',
        fecha: DateTime.now(),
        solicitudId: solicitud.id,
      ),
    );
    _avisar();
    await _persistir();
  }

  /// Reintenta guardar la revisión actual sin duplicar solicitudes ni avisos.
  Future<void> reintentarGuardado() async {
    await cargar();
    await _persistir();
  }

  String _nuevoId(String prefijo) =>
      '$prefijo-${DateTime.now().microsecondsSinceEpoch}-${_secuencia++}';

  Future<void> _persistir() {
    if (marketplace != null && usuario != null) {
      final ids = _legacySolicitudes.map((s) => s.id).toSet();
      final avisosIds = _legacyAvisos.map((s) => s.id).toSet();
      final solicitudes = _solicitudes
          .where((s) => ids.contains(s.id))
          .toList();
      final avisos = _notificaciones
          .where((s) => avisosIds.contains(s.id))
          .toList();
      _legacySolicitudes
        ..clear()
        ..addAll(solicitudes);
      _legacyAvisos
        ..clear()
        ..addAll(avisos);
    }
    // Se captura cada revisión y se escribe en orden para evitar que una
    // escritura lenta sobrescriba un cambio más reciente.
    final contenido = jsonEncode({
      'version': 1,
      'direccionPrincipal': _direccionPrincipal,
      'solicitudes':
          (marketplace == null || usuario == null
                  ? _solicitudes
                  : _legacySolicitudes)
              .map((solicitud) => solicitud.toJson())
              .toList(),
      'notificaciones':
          (marketplace == null || usuario == null
                  ? _notificaciones
                  : _legacyAvisos)
              .map((aviso) => aviso.toJson())
              .toList(),
    });
    _escrituraPendiente = _escrituraPendiente.then((_) async {
      try {
        _preferences ??= await SharedPreferences.getInstance();
        final guardado = await _preferences!.setString(_storageKey, contenido);
        if (!guardado) throw StateError('El almacenamiento rechazó el cambio');
        _errorPersistencia = null;
      } catch (_) {
        _errorPersistencia =
            'Los cambios están disponibles durante esta sesión, pero no '
            'pudieron guardarse en el dispositivo. Intenta nuevamente.';
      }
      _avisar();
    });
    return _escrituraPendiente;
  }

  void _avisar() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
