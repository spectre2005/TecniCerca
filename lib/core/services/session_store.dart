import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SessionStore {
  const SessionStore({this.key = 'tecnicerca.session.usuario'});
  final String key;
  static const _storage = FlutterSecureStorage();
  Future<int?> leer() async =>
      int.tryParse(await _storage.read(key: key) ?? '');
  Future<void> guardar(int id) => _storage.write(key: key, value: '$id');
  Future<void> cerrar() => _storage.delete(key: key);
}
