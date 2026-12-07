import 'package:flutter/foundation.dart';

import 'package:image_picker/image_picker.dart';

class TecnicoPhotos {
  final _picker = ImagePicker();
  Future<Uint8List?> seleccionar(
    ImageSource source, {
    bool perfil = false,
  }) async {
    final file = await _picker.pickImage(
      source: source,
      maxWidth: perfil ? 640 : 1400,
      maxHeight: perfil ? 640 : 1400,
      imageQuality: 80,
      requestFullMetadata: false,
    );
    return file == null ? null : leer(file);
  }

  Future<Uint8List> leer(XFile file) async {
    if (await file.length() > 1536 * 1024) {
      throw StateError(
        'La imagen debe ocupar menos de 1.5 MB. Elige una foto más pequeña.',
      );
    }
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) throw StateError('No se pudo leer la imagen');
    return bytes;
  }

  Future<List<XFile>> recuperar() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return [];
    final response = await _picker.retrieveLostData();
    if (response.exception != null) throw response.exception!;
    return response.files ?? [];
  }
}
