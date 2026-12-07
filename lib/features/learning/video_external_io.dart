import 'dart:io';

import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// En escritorio, entrega el MP4 incluido al reproductor del sistema.
Future<bool> openServiceVideo() async {
  final data = await rootBundle.load('assets/videos/mantenimiento_equipo.mp4');
  final directory = await Directory.systemTemp.createTemp('tecnicerca_video_');
  final file = File('${directory.path}/mantenimiento_equipo.mp4');
  await file.writeAsBytes(
    data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
  );
  return launchUrl(file.uri, mode: LaunchMode.externalApplication);
}
