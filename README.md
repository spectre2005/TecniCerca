# TecniCerca · Servicios técnicos

[![CI](https://github.com/spectre2005/TecniCerca/actions/workflows/ci.yml/badge.svg)](https://github.com/spectre2005/TecniCerca/actions/workflows/ci.yml)
[![Release](https://github.com/spectre2005/TecniCerca/actions/workflows/release.yml/badge.svg)](https://github.com/spectre2005/TecniCerca/releases)

Aplicación Flutter para Android e iOS, con cuentas y servicios locales en SQLite. Se puede explorar como invitado; al elegir un especialista se solicita iniciar sesión o registrarse. La sesión permanece activa hasta cerrarla.

## Funcionalidades

- Clientes: catálogo, búsqueda, categorías, fichas de especialistas registrados, favoritos, comentarios, solicitudes, cancelación, historial y avisos.
- Técnicos: inicio con resumen de trabajos, solicitudes de clientes, aceptación, rechazo y finalización, perfil público con foto, contacto y portafolio de imágenes, y edición de especialidades.
- Catálogo de 16 categorías, profesión personalizada y búsqueda de especialistas por profesión.
- Panel lateral derecho de altura completa y 75 % de ancho; navegación inferior con Explorar, Solicitudes y Perfil. Incluye conversión de cliente a técnico y vista del perfil publicado.
- Horarios con días resumidos y turnos mediante reloj visual, incluyendo descansos.
- Cancelación de trabajos aceptados con motivo obligatorio, visible para ambas cuentas.
- Perfil: “Mis datos” para nombre, apellido y correo; “Mi dirección” para dirección escrita y GPS opcional.
- Aprender: consejos, video con controles centrales, doble toque de ±5 segundos y barra para desplazarse; guías oficiales que abren en el navegador.
- Notificaciones: lectura individual o completa; el contador de la campanita se actualiza al leer.

Las cuentas del mismo dispositivo comparten los trabajos. Para probarlo, crea una cuenta de técnico, cierra sesión, contrátala desde una cuenta de cliente y vuelve a entrar como técnico. Solo aparecen técnicos registrados en las especialidades seleccionadas. No hay Firebase, sincronización entre celulares, pagos ni notificaciones push en esta etapa.

## Técnicos de prueba

Al abrir la app se cargan 16 perfiles ficticios, uno por cada categoría, con retrato,
profesión, experiencia, dirección/GPS de ejemplo, zona, contacto, horario con descanso
y una foto de trabajo. Están identificados con “(Demo)”. La carga es local, se ejecuta
una sola vez por cuenta y no sobrescribe perfiles existentes ni cambios posteriores.

- Correo: `<id-de-categoría>@demo.tecnicerca.example`.
- Ejemplo: `computadoras@demo.tecnicerca.example`.
- Contraseña de todas las cuentas demo: `DemoTecni2026!`.
- Los teléfonos y ubicaciones son ficticios. Las imágenes fueron generadas con IA.
- Para iniciar una instalación sin cargar estas cuentas: `flutter run --dart-define=DEMO_DATA=false`.
  Esta opción no elimina cuentas que ya se hayan cargado.

Los atlas de imágenes están en [assets/demo](assets/demo/README.md) y se incluyen en
la app para funcionar sin conexión. Cada imagen se guarda por separado en SQLite.

## Organización

```text
lib/
  core/services/       # Ubicación y sesión segura
  data/local/          # SQLite versionado y migraciones
  data/                # Catálogo, usuarios y repositorio de trabajos/avisos
  models/              # Usuario, técnico, solicitud, servicio y notificación
  state/               # Estado compartido y compatibilidad con datos anteriores
  features/auth/       # Login, registro, sesión y acceso como invitado
  features/home/       # Navegación y paneles de cliente/técnico
  features/profile/    # Datos personales, dirección/GPS y especialidades
  features/services/   # Especialistas y formulario de solicitud
  features/favorites/  # Técnicos favoritos del cliente
  features/requests/   # Trabajos activos, historial y acciones por rol
  features/notifications/
  features/learning/   # Consejos, video y enlaces externos
```

Consulta [la documentación de integración](docs/autenticacion_local.md) para el esquema, migraciones, consultas SQL y alcance. El cálculo nativo Android de contraseñas está en `MainActivity.kt`; conserva las credenciales existentes y se ejecuta en una cola de fondo. iOS utiliza el cálculo Dart en un isolate.

## Ejecutar y comprobar

```bash
flutter pub get
flutter run -d <dispositivo>
flutter analyze
flutter test
flutter build apk --debug -t lib/main.dart
```

La prueba nativa opcional utiliza una base y una clave de sesión separadas:

```bash
flutter test integration_test/mobile_smoke_test.dart -d <dispositivo>
```

Esta prueba instala temporalmente el ejecutable de pruebas; para volver a ejecutar la aplicación normal usa `flutter run -t lib/main.dart -d <dispositivo>`. No usa las cuentas ni la sesión reales.

Para iOS se requiere macOS/Xcode. La ubicación y los permisos deben comprobarse en un dispositivo. Android puede mostrar el diálogo del sistema para habilitar ubicación; el usuario debe conceder el permiso y aceptar la activación. Las opciones dependen de la versión del sistema y de permisos concedidos previamente.

El video incluido es una animación original de 32 segundos, sin audio. Su fuente está en `assets/video_source/generate_video.py`. Las guías HTML del avance previo permanecen como archivos históricos; ya no se incluyen como recursos ni se muestran en la aplicación. La sección Guía web usa enlaces externos y no requiere WebView.

## CI/CD

Cada push y cada Pull Request a `main` ejecutan formato, `flutter analyze`, los tests y un APK de prueba en GitHub Actions. Al subir un tag `vX.Y.Z` se genera el App Bundle (`.aab`) firmado y ofuscado, que se publica en [Releases](https://github.com/spectre2005/TecniCerca/releases). La configuración, la firma y los Secrets se explican en [docs/devops_cicd.md](docs/devops_cicd.md).
