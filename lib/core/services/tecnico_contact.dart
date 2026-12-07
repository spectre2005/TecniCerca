import '../../models/ficha_tecnico.dart';

class TecnicoContact {
  static String mensaje(FichaTecnico ficha, String servicio) =>
      'Hola, ${ficha.tecnico.nombre}. Me interesa contratar su servicio de $servicio. ¿Podría indicarme su disponibilidad y una cotización inicial? Gracias.';
  static Uri telefono(FichaTecnico f) => Uri(scheme: 'tel', path: f.telefono);
  static Uri whatsapp(FichaTecnico f, String servicio) => Uri.https(
    'wa.me',
    '/${(f.whatsapp.isEmpty ? f.telefono : f.whatsapp).replaceAll(RegExp(r'[^0-9]'), '')}',
    {'text': mensaje(f, servicio)},
  );
  static Uri correo(FichaTecnico f, String servicio) => Uri(
    scheme: 'mailto',
    path: f.correo,
    query:
        'subject=${Uri.encodeComponent('Consulta sobre $servicio')}&body=${Uri.encodeComponent(mensaje(f, servicio))}',
  );
}
