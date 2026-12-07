import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:servicios_tecnicos/core/services/tecnico_contact.dart';
import 'package:servicios_tecnicos/models/ficha_tecnico.dart';
import 'package:servicios_tecnicos/models/tecnico.dart';

void main() {
  const ficha = FichaTecnico(
    tecnico: Tecnico(
      id: 'usuario-1',
      nombre: 'Ana Pérez',
      especialidad: 'Electricidad',
      experiencia: '',
      horario: '',
      calificacion: 0,
      icono: Icons.handyman,
      color: Colors.teal,
      servicioIds: ['electricidad'],
    ),
    correo: 'ana@example.com',
    telefono: '+51987654321',
  );
  test('WhatsApp abre borrador con servicio, nombre y texto codificado', () {
    final uri = TecnicoContact.whatsapp(ficha, 'Electricidad');
    expect(uri.host, 'wa.me');
    expect(uri.path, '/51987654321');
    expect(uri.queryParameters['text'], contains('Ana Pérez'));
    expect(uri.queryParameters['text'], contains('Electricidad'));
    expect(uri.queryParameters['text'], contains('disponibilidad'));
    expect(uri.queryParameters.length, 1);
  });
  test('correo y teléfono se delegan al dispositivo sin enviar mensajes', () {
    expect(TecnicoContact.telefono(ficha).scheme, 'tel');
    expect(TecnicoContact.telefono(ficha).path, '+51987654321');
    final email = TecnicoContact.correo(ficha, 'Pintura y acabados');
    expect(email.scheme, 'mailto');
    expect(email.path, 'ana@example.com');
    expect(
      email.queryParameters['subject'],
      'Consulta sobre Pintura y acabados',
    );
    expect(email.toString(), contains('%20'));
  });
}
