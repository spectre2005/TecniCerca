enum Rol { cliente, tecnico }

class Usuario {
  const Usuario({
    required this.id,
    required this.rol,
    required this.nombre,
    required this.apellido,
    required this.correo,
    required this.direccion,
    required this.especialidades,
    this.profesion = '',
    this.perfilProfesional = false,
    this.latitud,
    this.longitud,
  });
  final bool perfilProfesional;
  bool get tienePerfilProfesional => rol == Rol.tecnico || perfilProfesional;
  final int id;
  final Rol rol;
  final String nombre, apellido, correo, direccion;
  final String profesion;
  final List<String> especialidades;
  final double? latitud, longitud;
}
