import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preferencia de apariencia (sistema, claro u oscuro) guardada en el equipo.
class ThemeController extends ValueNotifier<ThemeMode> {
  ThemeController._() : super(ThemeMode.system);

  static final instance = ThemeController._();
  static const _key = 'tecnicerca.apariencia';

  Future<void> cargar() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      value = ThemeMode.values.firstWhere(
        (m) => m.name == prefs.getString(_key),
        orElse: () => ThemeMode.system,
      );
    } catch (_) {
      // Sin almacenamiento disponible se mantiene la apariencia del sistema.
    }
  }

  Future<void> cambiar(ThemeMode mode) async {
    value = mode;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, mode.name);
    } catch (_) {
      // El cambio sigue aplicado durante esta sesión.
    }
  }
}
