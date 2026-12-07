import 'dart:convert';

class Turno {
  const Turno(this.inicio, this.fin);
  final int inicio, fin;
  Map<String, int> toJson() => {'inicio': inicio, 'fin': fin};
}

class HorarioAtencion {
  const HorarioAtencion({
    this.dias = const [1, 2, 3, 4, 5, 6, 7],
    this.turnos = const [],
  });
  final List<int> dias;
  final List<Turno> turnos;
  String? get error {
    if (turnos.isEmpty) return null;
    if (dias.isEmpty || dias.any((d) => d < 1 || d > 7)) {
      return 'Selecciona al menos un día de atención';
    }
    final ordenados = List<Turno>.of(turnos)
      ..sort((a, b) => a.inicio.compareTo(b.inicio));
    for (var i = 0; i < ordenados.length; i++) {
      final t = ordenados[i];
      if (t.inicio < 0 || t.fin >= 1440 || t.inicio >= t.fin) {
        return 'La hora de salida debe ser posterior a la de entrada';
      }
      if (i > 0 && ordenados[i - 1].fin > t.inicio) {
        return 'Los turnos no pueden superponerse';
      }
    }
    return null;
  }

  static String hora(int valor) =>
      '${(valor ~/ 60).toString().padLeft(2, '0')}:${(valor % 60).toString().padLeft(2, '0')}';
  String get resumen {
    if (turnos.isEmpty) return '';
    const nombres = [
      'lunes',
      'martes',
      'miércoles',
      'jueves',
      'viernes',
      'sábado',
      'domingo',
    ];
    final seleccion = dias.toSet().toList()..sort();
    final grupos = <String>[];
    for (var i = 0; i < seleccion.length; i++) {
      final inicio = seleccion[i];
      var fin = inicio;
      while (i + 1 < seleccion.length && seleccion[i + 1] == fin + 1) {
        i++;
        fin = seleccion[i];
      }
      grupos.add(
        inicio == fin
            ? nombres[inicio - 1]
            : 'de ${nombres[inicio - 1]} a ${nombres[fin - 1]}',
      );
    }
    final texto = grupos.join(', ');
    final diasResumen = texto.isEmpty
        ? ''
        : '${texto[0].toUpperCase()}${texto.substring(1)}';
    final orden = List<Turno>.of(turnos)
      ..sort((a, b) => a.inicio.compareTo(b.inicio));
    return '$diasResumen · ${orden.map((t) => '${hora(t.inicio)}–${hora(t.fin)}').join(' / ')}';
  }

  String toJson() => jsonEncode({
    'dias': dias,
    'turnos': turnos.map((t) => t.toJson()).toList(),
  });
  factory HorarioAtencion.parse(String value) {
    try {
      final j = jsonDecode(value);
      if (j is! Map) return const HorarioAtencion();
      final result = HorarioAtencion(
        dias: List<int>.from(j['dias'] as List),
        turnos: (j['turnos'] as List)
            .map((t) => Turno(t['inicio'] as int, t['fin'] as int))
            .toList(),
      );
      return result.error == null ? result : const HorarioAtencion();
    } catch (_) {
      return const HorarioAtencion();
    }
  }
}
