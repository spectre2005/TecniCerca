import 'package:flutter/material.dart';

import 'app.dart';
import 'core/theme_controller.dart';

export 'app.dart' show ServiciosTecnicosApp;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ThemeController.instance.cargar();
  runApp(const ServiciosTecnicosApp());
}
