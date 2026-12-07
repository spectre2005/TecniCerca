/// Formatos de fecha y texto en español para toda la app.
abstract final class Formato {
  static const _meses = [
    'ene',
    'feb',
    'mar',
    'abr',
    'may',
    'jun',
    'jul',
    'ago',
    'sep',
    'oct',
    'nov',
    'dic',
  ];
  static const _mesesLargos = [
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre',
  ];
  static const _dias = [
    'lunes',
    'martes',
    'miércoles',
    'jueves',
    'viernes',
    'sábado',
    'domingo',
  ];

  static String hora(DateTime d) {
    final l = d.toLocal();
    return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
  }

  /// 04/12/2026 · 10:12
  static String fechaHora(DateTime d) {
    final l = d.toLocal();
    return '${l.day.toString().padLeft(2, '0')}/${l.month.toString().padLeft(2, '0')}/${l.year} · ${hora(l)}';
  }

  /// 4 dic, 10:12
  static String corta(DateTime d) {
    final l = d.toLocal();
    return '${l.day} ${_meses[l.month - 1]}, ${hora(l)}';
  }

  /// Hoy / Mañana / martes 9 de diciembre
  static String dia(DateTime d, {DateTime? ahora}) {
    final now = (ahora ?? DateTime.now()).toLocal();
    final l = d.toLocal();
    final hoy = DateTime(now.year, now.month, now.day);
    final dia = DateTime(l.year, l.month, l.day);
    final diff = dia.difference(hoy).inDays;
    if (diff == 0) return 'Hoy';
    if (diff == 1) return 'Mañana';
    if (diff == -1) return 'Ayer';
    return '${_dias[l.weekday - 1]} ${l.day} de ${_mesesLargos[l.month - 1]}';
  }

  /// Hace 5 min, Hace 2 h, Ayer, 4 dic
  static String relativa(DateTime d, {DateTime? ahora}) {
    final now = ahora ?? DateTime.now();
    final diff = now.difference(d);
    if (diff.inSeconds < 60) return 'Ahora';
    if (diff.inMinutes < 60) return 'Hace ${diff.inMinutes} min';
    if (diff.inHours < 24 && now.day == d.toLocal().day) {
      return 'Hace ${diff.inHours} h';
    }
    if (diff.inDays < 2 && dia(d, ahora: now) == 'Ayer') return 'Ayer';
    final l = d.toLocal();
    return '${l.day} ${_meses[l.month - 1]}${l.year == now.year ? '' : ' ${l.year}'}';
  }

  static String saludo({DateTime? ahora}) {
    final h = (ahora ?? DateTime.now()).hour;
    if (h < 12) return 'Buenos días';
    if (h < 19) return 'Buenas tardes';
    return 'Buenas noches';
  }

  static String plural(int n, String uno, String varios) =>
      '$n ${n == 1 ? uno : varios}';

  /// S/ 120 o S/ 120.50
  static String monto(double valor) => valor == valor.roundToDouble()
      ? 'S/ ${valor.toStringAsFixed(0)}'
      : 'S/ ${valor.toStringAsFixed(2)}';
}
