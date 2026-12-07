import 'package:servicios_tecnicos/data/tecnicos_repository.dart';
import 'package:servicios_tecnicos/models/ficha_tecnico.dart';
import 'package:servicios_tecnicos/models/tecnico.dart';
import 'package:servicios_tecnicos/models/usuario.dart';
import 'package:flutter/material.dart';

class TecnicosFake extends TecnicosRepository {
  TecnicosFake(super.local);
  final Set<int> guardados = {};
  int totalEspecialistas = 1;
  @override
  Future<int> contarEspecialistas() async => totalEspecialistas;
  @override
  Future<FichaTecnico> ficha(int id) async => FichaTecnico(
    tecnico: Tecnico(
      id: 'usuario-$id',
      nombre: 'Técnico Registrado',
      especialidad: 'Computadoras',
      experiencia: 'Experiencia técnica',
      horario: 'Lunes a viernes',
      calificacion: 0,
      icono: Icons.handyman,
      color: Colors.teal,
      servicioIds: ['computadoras'],
    ),
    correo: 't@example.com',
    telefono: '+51987654321',
    zona: 'Lima',
    descripcion: 'Reparación de computadoras',
  );
  @override
  Future<List<FotoTrabajo>> fotos(int id) async => [];
  @override
  Future<List<ComentarioTecnico>> comentarios(int id) async => [];
  @override
  Future<bool> esFavorito(Usuario cliente, int id) async =>
      guardados.contains(id);
  @override
  Future<void> favorito(Usuario cliente, int id, bool guardar) async {
    if (guardar) {
      guardados.add(id);
    } else {
      guardados.remove(id);
    }
    notifyListeners();
  }

  @override
  Future<List<FichaTecnico>> favoritos(Usuario cliente) async =>
      Future.wait(guardados.map(ficha));
}
