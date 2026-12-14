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
- Perfil: “Mis datos” para nombre, apellido y correo; “Mi dirección” para dirección escrita y punto en el mapa (GPS actual o pin elegido a mano). Al usar la ubicación o el mapa, la calle y el distrito se completan solos (geocodificador del sistema y, como respaldo, OpenStreetMap).
- Precios: el técnico publica su tarifa de visita (“desde S/ X”); el cliente puede ofrecer un monto al contratar. Si el técnico acepta ese monto, queda acordado; si propone otro, el cliente lo acepta o cancela sin costo antes de la visita.
- Mapa en vivo (OpenStreetMap, sin API key): tu posición en tiempo real, especialistas cercanos con filtro por categoría, distancia y tiempo estimado. La ubicación de cada técnico se muestra aproximada (~1 km) para proteger su domicilio.
- Especialistas ordenables por “Más cercanos” y con distancia en cada tarjeta.
- Solicitudes con punto en el mapa: el cliente puede marcarlo en el formulario; el técnico ve mini mapa, “Cómo llegar” y el punto exacto solo mientras el trabajo está activo.
- Seguimiento en vivo: con el trabajo aceptado, el técnico comparte su recorrido y el cliente lo ve acercarse con distancia y tiempo restante. Se detiene al salir de la pantalla o al cerrar el trabajo.
- Aprender: consejos, video con controles centrales, doble toque de ±5 segundos y barra para desplazarse; guías oficiales que abren en el navegador.
- Notificaciones: lectura individual o completa; el contador de la campanita se actualiza al leer.

Las cuentas del mismo dispositivo comparten los trabajos. Para probarlo, crea una cuenta de técnico, cierra sesión, contrátala desde una cuenta de cliente y vuelve a entrar como técnico. Solo aparecen técnicos registrados en las especialidades seleccionadas. No hay Firebase, sincronización entre celulares, pagos ni notificaciones push en esta etapa: por eso el seguimiento en vivo funciona entre las cuentas del mismo dispositivo.

## Técnicos de prueba

Al abrir la app se cargan 16 perfiles ficticios, uno por cada categoría, con retrato,
profesión, experiencia, dirección/GPS de ejemplo ubicada en su distrito, zona, contacto, horario con descanso
y una foto de trabajo, además de una tarifa de visita de referencia. Están identificados con “(Demo)”. La carga es local, se ejecuta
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
  core/geo.dart        # Distancias, tiempos estimados y zona aproximada
  core/services/       # GPS, geocodificación (calle y distrito) y sesión segura
  data/local/          # SQLite versionado y migraciones
  data/                # Catálogo, usuarios y repositorio de trabajos/avisos
  models/              # Usuario, técnico, solicitud, servicio y notificación
  state/               # Estado compartido y compatibilidad con datos anteriores
  features/auth/       # Login, registro, sesión y acceso como invitado
  features/home/       # Navegación y paneles de cliente/técnico
  features/profile/    # Datos personales, dirección/GPS y especialidades
  features/services/   # Especialistas, tarifa y formulario con oferta y punto en el mapa
  features/map/        # Mapa en vivo, selector de punto y seguimiento del técnico
  widgets/mapa/        # Mapa base (OpenStreetMap), marcadores y editor de punto
  features/favorites/  # Técnicos favoritos del cliente
  features/requests/   # Trabajos, acuerdo de precio, historial y acciones por rol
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

## Mapas y servicios externos

Los mapas usan teselas de OpenStreetMap con `flutter_map`, sin claves de API. Para convertir un punto en
calle y distrito se usa primero el geocodificador del sistema (Android/iOS) y, si no responde,
Nominatim de OpenStreetMap. Ambos necesitan internet; el resto de la app funciona sin conexión. Si la
app crece, conviene revisar las [políticas de uso de las teselas](https://operations.osmfoundation.org/policies/tiles/)
y de [Nominatim](https://operations.osmfoundation.org/policies/nominatim/) o pasar a un proveedor comercial.

## Documentación y capturas

La documentación técnica (Word) se guarda fuera del repositorio, en `../documentacion-app.docx`; sus
versiones anteriores están en `docs/respaldo/`. Las capturas de los anexos se generan con datos de
demostración y mapas reales (requiere internet):

```bash
flutter test tool/capture_docs_test.dart   # crea docs/capturas/*.png
```

## CI/CD

Cada push y cada Pull Request a `main` ejecutan formato, `flutter analyze`, los tests y un APK de prueba en GitHub Actions. Al subir un tag `vX.Y.Z` se generan el App Bundle (`.aab`, para Play Store) y el APK (`.apk`, para instalar directo en un celular), firmados y ofuscados, que se publican en [Releases](https://github.com/spectre2005/TecniCerca/releases). La versión publicada es la 1.0.0; el mapa en vivo y el acuerdo de precio llegarán en la siguiente. La configuración, la firma y los Secrets se explican en [docs/devops_cicd.md](docs/devops_cicd.md).
