import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';

import '../models/horario_atencion.dart';
import 'local/database.dart';

/// Cuentas ficticias locales: nunca modifica ni reemplaza cuentas existentes.
class DemoData {
  DemoData(this.local, {Future<List<Uint8List>> Function(String)? loadImages})
    : _loadImages = loadImages ?? _atlas;

  final LocalDatabase local;
  final Future<List<Uint8List>> Function(String) _loadImages;
  static const password = 'DemoTecni2026!';
  static const domain = 'demo.tecnicerca.example';

  static const perfiles = [
    (
      'computadoras',
      'María',
      'Quispe',
      'Técnica en computación',
      'Miraflores',
      'Mantenimiento de laptops, limpieza interna y recuperación de archivos.',
      'Laptop revisada y lista para trabajar',
    ),
    (
      'electricidad',
      'José',
      'Mamani',
      'Electricista',
      'Surquillo',
      'Instalaciones eléctricas, tableros, tomacorrientes e iluminación.',
      'Tablero eléctrico instalado y organizado',
    ),
    (
      'gasfiteria',
      'Luis',
      'Huamán',
      'Gasfitero',
      'San Borja',
      'Reparación de fugas, instalación de grifería y mantenimiento de desagües.',
      'Grifería y tuberías renovadas',
    ),
    (
      'electrodomesticos',
      'Rosa',
      'Cárdenas',
      'Técnica en electrodomésticos',
      'Santiago de Surco',
      'Diagnóstico y mantenimiento de lavadoras, refrigeradoras y cocinas.',
      'Mantenimiento de lavadora doméstica',
    ),
    (
      'pintura',
      'Andrea',
      'Vega',
      'Pintora de interiores',
      'Barranco',
      'Pintura de ambientes, preparación de paredes y acabados decorativos.',
      'Sala renovada con pintura de interiores',
    ),
    (
      'carpinteria',
      'Pedro',
      'Navarro',
      'Carpintero y ebanista',
      'Pueblo Libre',
      'Fabricación de muebles a medida, restauración y ajuste de puertas.',
      'Mueble de madera fabricado a medida',
    ),
    (
      'cerrajeria',
      'Carlos',
      'Rojas',
      'Cerrajero',
      'Jesús María',
      'Instalación y reparación de cerraduras, chapas y duplicado de llaves.',
      'Cerradura nueva instalada en puerta',
    ),
    (
      'aire-acondicionado',
      'Valeria',
      'Torres',
      'Técnica en climatización',
      'San Isidro',
      'Instalación de aire acondicionado, limpieza de filtros y mantenimiento.',
      'Mantenimiento de equipo de aire acondicionado',
    ),
    (
      'albanileria',
      'Miguel',
      'Flores',
      'Maestro albañil',
      'La Molina',
      'Resanes, instalación de mayólicas, reparación de pisos y obras menores.',
      'Pared terminada con revestimiento cerámico',
    ),
    (
      'limpieza',
      'Patricia',
      'Salazar',
      'Especialista en limpieza',
      'Lince',
      'Limpieza profunda de hogares, oficinas y ambientes después de obra.',
      'Cocina después de una limpieza profunda',
    ),
    (
      'jardineria',
      'Elena',
      'Castro',
      'Jardinera y paisajista',
      'San Miguel',
      'Poda, mantenimiento de jardines, plantas y diseño de áreas verdes.',
      'Jardín acondicionado y plantas cuidadas',
    ),
    (
      'celulares',
      'Diego',
      'Paredes',
      'Técnico en celulares',
      'Magdalena del Mar',
      'Cambio de pantallas y baterías, diagnóstico de carga y configuración.',
      'Revisión de un teléfono en el taller',
    ),
    (
      'camaras-seguridad',
      'Lucía',
      'Medina',
      'Instaladora de cámaras',
      'Los Olivos',
      'Instalación de cámaras de vigilancia, grabación y acceso remoto.',
      'Cámara de seguridad instalada en fachada',
    ),
    (
      'mecanica',
      'Jorge',
      'Chávez',
      'Mecánico automotriz',
      'San Martín de Porres',
      'Diagnóstico automotriz, mantenimiento preventivo y revisión de frenos.',
      'Revisión de motor en taller automotriz',
    ),
    (
      'soldadura',
      'Raúl',
      'Gutiérrez',
      'Soldador',
      'Chorrillos',
      'Fabricación y reparación de rejas, portones y estructuras metálicas.',
      'Portón metálico fabricado en el taller',
    ),
    (
      'otros',
      'Camila',
      'Soto',
      'Diseñadora de interiores',
      'San Borja',
      'Asesoría de distribución de espacios, decoración y renovación de interiores.',
      'Propuesta de diseño para una sala',
    ),
  ];

  /// Punto de referencia de cada distrito del perfil demo. Antes las
  /// coordenadas se generaban en diagonal desde el Centro de Lima y no
  /// coincidían con el distrito mostrado (p. ej. «La Molina» caía en Lince).
  static const ubicaciones = <String, (double, double)>{
    'computadoras': (-12.1211, -77.0297), // Miraflores
    'electricidad': (-12.1125, -77.0200), // Surquillo
    'gasfiteria': (-12.1076, -76.9990), // San Borja
    'electrodomesticos': (-12.1460, -76.9930), // Santiago de Surco
    'pintura': (-12.1490, -77.0210), // Barranco
    'carpinteria': (-12.0740, -77.0630), // Pueblo Libre
    'cerrajeria': (-12.0770, -77.0480), // Jesús María
    'aire-acondicionado': (-12.0970, -77.0360), // San Isidro
    'albanileria': (-12.0850, -76.9400), // La Molina
    'limpieza': (-12.0840, -77.0350), // Lince
    'jardineria': (-12.0770, -77.0850), // San Miguel
    'celulares': (-12.0910, -77.0700), // Magdalena del Mar
    'camaras-seguridad': (-11.9910, -77.0700), // Los Olivos
    'mecanica': (-12.0030, -77.0600), // San Martín de Porres
    'soldadura': (-12.1700, -77.0150), // Chorrillos
    'otros': (-12.0990, -76.9870), // San Borja (otro sector)
  };

  /// Tarifa de visita de referencia por categoría (soles).
  static const tarifas = <String, double>{
    'computadoras': 40,
    'electricidad': 50,
    'gasfiteria': 45,
    'electrodomesticos': 50,
    'pintura': 60,
    'carpinteria': 50,
    'cerrajeria': 35,
    'aire-acondicionado': 80,
    'albanileria': 60,
    'limpieza': 70,
    'jardineria': 50,
    'celulares': 30,
    'camaras-seguridad': 60,
    'mecanica': 80,
    'soldadura': 60,
    'otros': 90,
  };

  Future<void> cargar() async {
    final db = await local.database;
    await _corregirUbicaciones(db);
    final existentes = await db.query('usuarios', columns: ['correo']);
    final correos = existentes.map((r) => r['correo']).toSet();
    if (perfiles.every((p) => correos.contains('${p.$1}@$domain'))) return;
    final retratos = await _loadImages('assets/demo/profesionales.png');
    final trabajos = await _loadImages('assets/demo/trabajos.png');
    await db.transaction((txn) async {
      for (var i = 0; i < perfiles.length; i++) {
        final p = perfiles[i];
        final correo = '${p.$1}@$domain';
        if ((await txn.query(
          'usuarios',
          columns: ['id'],
          where: 'correo=?',
          whereArgs: [correo],
        )).isNotEmpty) {
          continue;
        }
        final id = await txn.insert('usuarios', {
          'rol_id': 'tecnico',
          'correo': correo,
          // PBKDF2-SHA256, 600000 iteraciones. Solo para cuentas demo.
          'password_hash': 'wfXpxKnv5izbJTnAif8D9ZfNkWEgEwmLL419uHXh/ZQ=',
          'salt': 'dGVjbmljZXJjYS1kZW1vLWZpeHR1cmVzLXYxLW9ubHkhIQ==',
        });
        await txn.insert('perfiles', {
          'usuario_id': id,
          'nombre': p.$2,
          'apellido': '${p.$3} (Demo)',
          'direccion': 'Calle de prueba ${100 + i}, ${p.$5}, Lima',
          'latitud': ubicaciones[p.$1]!.$1,
          'longitud': ubicaciones[p.$1]!.$2,
        });
        await txn.insert('tecnico_categorias', {
          'usuario_id': id,
          'categoria_id': p.$1,
        });
        final agenda = HorarioAtencion(
          dias: i.isEven ? const [1, 2, 3, 4, 5, 6] : const [1, 2, 3, 4, 5],
          turnos: [Turno(480 + (i % 3) * 60, 780), const Turno(840, 1080)],
        );
        final telefono = '+510${(i + 1).toString().padLeft(8, '0')}';
        await txn.insert('tecnico_detalles', {
          'usuario_id': id,
          'profesion': p.$4,
          'telefono': telefono,
          'whatsapp': telefono,
          'descripcion':
              'Perfil ficticio de demostración. ${p.$6} Atención previa coordinación. Los datos de contacto y trabajos son de prueba.',
          'zona': '${p.$5} y distritos cercanos, Lima',
          'experiencia':
              '${4 + i % 9} años de experiencia · Datos de demostración',
          'horario': agenda.resumen,
          'horario_json': agenda.toJson(),
          'tarifa': tarifas[p.$1],
          'foto': retratos[i],
        });
        await txn.insert('fotos_trabajo', {
          'tecnico_id': id,
          'imagen': trabajos[i],
          'descripcion': '${p.$7}. Imagen de demostración.',
        });
      }
    });
  }

  /// Repara instalaciones con las coordenadas antiguas. Solo toca perfiles
  /// demo cuya dirección de prueba no fue editada por el usuario.
  Future<void> _corregirUbicaciones(Database db) async {
    await db.transaction((txn) async {
      for (final p in perfiles) {
        final (lat, lon) = ubicaciones[p.$1]!;
        await txn.rawUpdate(
          "UPDATE perfiles SET latitud=?, longitud=? WHERE usuario_id=(SELECT id FROM usuarios WHERE correo=?) AND direccion LIKE 'Calle de prueba %' AND (latitud IS NULL OR latitud<>? OR longitud<>?)",
          [lat, lon, '${p.$1}@$domain', lat, lon],
        );
        await txn.rawUpdate(
          'UPDATE tecnico_detalles SET tarifa=? WHERE tarifa IS NULL AND usuario_id=(SELECT id FROM usuarios WHERE correo=?)',
          [tarifas[p.$1], '${p.$1}@$domain'],
        );
      }
    });
  }

  /// Los recursos son atlas 4×4; cada perfil guarda su propia imagen en SQLite.
  static Future<List<Uint8List>> _atlas(String path) async {
    final data = await rootBundle.load(path);
    final codec = await ui.instantiateImageCodec(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    final frame = await codec.getNextFrame();
    final source = frame.image;
    final result = <Uint8List>[];
    try {
      for (var i = 0; i < 16; i++) {
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder);
        final width = source.width / 4;
        final height = source.height / 4;
        canvas.drawImageRect(
          source,
          ui.Rect.fromLTWH((i % 4) * width, (i ~/ 4) * height, width, height),
          const ui.Rect.fromLTWH(0, 0, 320, 320),
          ui.Paint()..filterQuality = ui.FilterQuality.high,
        );
        final picture = recorder.endRecording();
        final image = await picture.toImage(320, 320);
        try {
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          result.add(
            bytes!.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
          );
        } finally {
          image.dispose();
          picture.dispose();
        }
      }
    } finally {
      source.dispose();
      codec.dispose();
    }
    return result;
  }
}
