# Integración local: cuentas, técnicos y trabajos

## Flujo

La aplicación abre el catálogo como invitado. Consultar categorías, especialistas y Aprender no exige una cuenta. Al elegir especialista, se abre Login/Registro; al acceder como cliente se conserva el especialista elegido y continúa el formulario. También se puede acceder desde Perfil. Si se accede como técnico, se abre su panel de trabajo.

`SessionStore` guarda el identificador local en almacenamiento seguro del sistema, sin contraseña. Al reiniciar, `AuthGate` restaura el usuario; al cerrar sesión, elimina ese dato y vuelve al modo invitado. Si el usuario almacenado ya no existe, descarta la sesión. Android desactiva la copia automática de datos para evitar restaurar credenciales cifradas sin su clave; iOS incluye la configuración de Keychain en `Runner.entitlements`.

Las cuentas y trabajos pertenecen al mismo celular. No hay conexión Firebase, sincronización entre celulares, pagos, recuperación de contraseña ni mensajes push. `MarketplaceRepository` concentra las operaciones de trabajos y avisos para facilitar una futura integración remota.

## SQLite versión 2

`lib/data/local/database.dart` contiene el DDL ejecutable y la migración `onUpgrade`. La versión 2 conserva las tablas de usuarios, roles, perfiles, categorías y especialidades de la versión 1; añade trabajos, avisos e índices. No se borra la base al actualizar.

| Tabla | Uso |
| --- | --- |
| `usuarios` | Correo único normalizado, rol, hash de contraseña y sal |
| `roles` | Cliente y técnico |
| `perfiles` | Nombre, apellido, dirección y par de coordenadas opcional |
| `categorias` | Cinco especialidades con agrupación Hogar/Tecnología |
| `tecnico_categorias` | Relación de muchas especialidades por técnico |
| `trabajos` | Cliente, técnico, servicio, estado, fecha y datos del destino |
| `avisos` | Avisos por cuenta y marca de lectura |

El catálogo mantiene las descripciones, problemas, colores e iconos. Los especialistas se consultan en SQLite: los perfiles ficticios del catálogo histórico ya no aparecen en la selección.

Las solicitudes y avisos anteriores a esta versión siguen conservados en `shared_preferences` por cuenta y se muestran junto con el historial nuevo. Las solicitudes antiguas dirigidas a especialistas de ejemplo no se reasignan a una cuenta real. Los nuevos trabajos y avisos se guardan en SQLite y son visibles para su cliente y técnico. Los datos anónimos antiguos permanecen bajo la clave histórica, separados de las cuentas registradas.

## Trabajos

- Al enviar: se comprueba que el destinatario es técnico y sigue ofreciendo esa especialidad. Se guarda el trabajo y un aviso para ambas cuentas en la misma transacción.
- El técnico asignado puede pasar de Pendiente a Aceptada o Rechazada; de Aceptada a Finalizada.
- El cliente propietario puede cancelar una solicitud Pendiente o Aceptada.
- Las transiciones inválidas o de otras cuentas se rechazan. Finalizadas, rechazadas y canceladas aparecen en Historial.
- Cambiar especialidades no borra trabajos recibidos. Los especialistas de categorías nuevas se consultan al entrar al servicio.
- Los cambios locales notifican al estado y refrescan las pantallas; también se refresca al volver a la app.

Cada trabajo conserva una copia de dirección, coordenadas, problema y nombres al crearse. Editar el perfil no cambia el destino de un trabajo previo.

## Contraseñas y respuesta de la interfaz

Se conserva PBKDF2-HMAC-SHA256, 600000 iteraciones, 256 bits y sal aleatoria de 32 bytes. No se guardan contraseñas en texto plano y la base no está cifrada.

Android utiliza `SecretKeyFactory` mediante `tecnicerca/password`, registrado en `MainActivity.kt` con una cola de fondo para no bloquear la interfaz. Si la plataforma no lo soporta, o en iOS, se usa el cálculo compatible Dart en un isolate. La derivación intencionalmente requiere trabajo; el acceso no se promete instantáneo. La sesión persistente evita repetirlo al abrir la app.

## Dirección y ubicación

Perfil tiene dos entradas separadas: “Mis datos” y “Mi dirección”. GPS solo aparece dentro de dirección. Al pulsar “Usar mi ubicación actual” se solicita el permiso del sistema y se captura la ubicación. Android permite que el proveedor de ubicación muestre el diálogo para activar GPS cuando sea necesario; el usuario debe aceptarlo. iOS dirige a Ajustes si la ubicación global está desactivada. Si el permiso está bloqueado permanentemente, se abre Ajustes de la aplicación.

No se puede activar GPS ni conceder permisos silenciosamente. Los textos y opciones del diálogo son del sistema operativo. No se solicita seguimiento en segundo plano. GPS es opcional; se puede guardar la dirección escrita sin concederlo.

Capturar GPS no convierte coordenadas en dirección ni comprueba que ambas coincidan. Capturarlo estando en la dirección correcta. Cambiar el texto elimina las coordenadas previas para evitar asociarlas con otro destino.

## Aprender e interfaz

- Inicio cliente sin la entrada de dirección ni el bloque final de ayuda.
- Servicio muestra especialistas directamente; problema y detalles solo se completan en el formulario de solicitud.
- Video: doble toque izquierdo −5 segundos, derecho +5, respetando los límites; reproducción y pausa centrales. Reanudar oculta el botón y un toque vuelve a mostrarlo. Se conserva la barra para desplazarse.
- Guía web: tarjetas con enlaces HTTPS externos a Microsoft, Apple, Samsung y LG, sin páginas HTML propias ni navegador integrado. Los enlaces requieren internet.
- La navegación cliente escucha al estado para retirar el contador de la campanita cuando se leen los avisos.

## Consultas útiles

```sql
PRAGMA foreign_keys = ON;

SELECT u.id, p.nombre, p.apellido
FROM usuarios u
JOIN perfiles p ON p.usuario_id = u.id
JOIN tecnico_categorias tc ON tc.usuario_id = u.id
WHERE u.rol_id = 'tecnico' AND tc.categoria_id = ?;

SELECT * FROM trabajos WHERE tecnico_id = ? ORDER BY fecha DESC;
SELECT * FROM trabajos WHERE cliente_id = ? ORDER BY fecha DESC;
SELECT COUNT(*) FROM avisos WHERE usuario_id = ? AND leida = 0;
UPDATE avisos SET leida = 1 WHERE usuario_id = ? AND id = ?;
```

Las acciones de estado deben pasar por el repositorio para mantener la validación y los avisos transaccionales.

## Comprobación

`flutter analyze`, `flutter test` y `flutter build apk --debug -t lib/main.dart` verifican análisis, pruebas y compilación. Las pruebas cubren migración desde v1, registro/login, especialidades, recepción y estados de trabajos, aislamiento por cuenta, destino inmutable, lectura de avisos, modo invitado, continuidad después del login, perfil separado, ubicación y gestos de video.

`integration_test/mobile_smoke_test.dart` usa SQLite nativo y una clave de sesión exclusiva de pruebas. Incluye compatibilidad de contraseñas con caracteres Unicode, almacenamiento seguro, trabajos entre cuentas, restauración/cierre de sesión y navegación como invitado. La instalación por USB necesita autorización del dispositivo. GPS real e iOS deben verificarse manualmente en el equipo correspondiente.

Referencias de implementación: [canales y colas de fondo de Flutter](https://docs.flutter.dev/platform-integration/platform-channels), [diálogo de ubicación de Android](https://developer.android.com/develop/sensors-and-location/location/change-location-settings), [Geolocator](https://pub.dev/packages/geolocator) y [almacenamiento seguro](https://pub.dev/packages/flutter_secure_storage).

## Fichas públicas, fotos y favoritos (SQLite versión 3)

La migración a versión 3 añade `tecnico_detalles`, `fotos_trabajo`, `favoritos` y `comentarios_tecnico` conservando las cuentas, especialidades y trabajos existentes.

El técnico edita **Perfil → Mi perfil público**: foto, teléfono internacional, WhatsApp opcional, zona de atención, descripción, experiencia y horario. El correo de contacto procede de Mis datos. La zona pública es un dato independiente de su dirección privada; no se muestran sus coordenadas ni su dirección privada en la ficha.

Las fotos se seleccionan desde galería o cámara. La foto de perfil se publica con “Guardar perfil público”; las fotos de trabajos se guardan inmediatamente al añadirlas, con descripción opcional. Se admiten hasta 12 fotos de trabajos, de hasta 1.5 MB cada una; las imágenes se redimensionan al seleccionarlas y sus bytes se guardan en SQLite, sin depender de archivos temporales del selector. En Android, si el sistema interrumpe el selector por falta de memoria, al reabrir Mi perfil público se intenta recuperar la selección pendiente de esa cuenta. Cancelar la selección conserva la foto anterior.

El cliente ve foto, nombre, categoría y estrella en el listado. Abrir el técnico muestra su ficha pública; **Contratar** abre entonces el formulario de solicitud. El invitado puede consultar fichas, fotos y comentarios; al contratar o guardar un favorito se le pide iniciar sesión y se conserva el técnico seleccionado.

**Favoritos** es una nueva pestaña de la navegación del cliente. Los favoritos son únicos por cliente/técnico, se conservan al reiniciar y pueden quitarse mediante la estrella. Desde un favorito se puede abrir la ficha y seleccionar una de las especialidades actuales del técnico para contratar.

Cualquier cliente autenticado puede publicar un comentario sin tener un trabajo previo. Se conserva un comentario por cliente y técnico: el cliente puede actualizarlo o eliminarlo; no puede modificar comentarios de otras cuentas. Los técnicos pueden leer los comentarios y no pueden comentarse a sí mismos desde su cuenta de técnico. No se añaden puntuaciones: la estrella representa un favorito.

Los botones de contacto abren el marcador telefónico, el correo o WhatsApp. El enlace de WhatsApp lleva un texto breve con el nombre del técnico y el servicio consultado; no envía mensajes automáticamente. El correo también abre un borrador. Los botones sin datos de contacto aparecen deshabilitados. WhatsApp utiliza su número específico, o el teléfono si no se ha añadido otro número. Los números deben incluir `+` y el código de país.

Archivos principales: `lib/data/tecnicos_repository.dart`, `lib/features/profile/public_profile_editor.dart`, `lib/features/services/tecnico_detail_page.dart`, `lib/features/favorites/favorites_page.dart`, `lib/widgets/favorite_button.dart` y los servicios `tecnico_photos.dart` / `tecnico_contact.dart`.

Las pruebas adicionales cubren migración v2→v3, fotos persistentes y límites, autorización, aislamiento y unicidad de favoritos, comentarios sin trabajo previo, URI de contacto, la ficha antes de contratar y el panel de favoritos. Cámara, galería, llamadas, WhatsApp y correo requieren comprobación manual con aplicaciones compatibles en el celular. La información sigue siendo local a la instalación; aún no se suben fotos a un servidor ni se sincronizan comentarios entre celulares.

## Catálogo ampliado, profesión y horarios (SQLite versión 4)

El catálogo ahora contiene 16 categorías: las cinco originales más carpintería, cerrajería, aire acondicionado, albañilería, limpieza, jardinería, celulares y tablets, cámaras de seguridad, mecánica automotriz, soldadura y metal, y Otros profesionales. La migración añade las categorías sin borrar sus identificadores ni los trabajos previos.

Registro y Mis especialidades incluyen “Profesión u oficio”. Si no se marca ninguna categoría y se escribe una profesión, la cuenta se asocia a Otros profesionales. El buscador de Inicio muestra tanto categorías como perfiles registrados coincidentes por nombre, profesión, categoría o zona, sin distinguir mayúsculas ni acentos. Desde los resultados se abre la ficha pública.

Mi perfil público tiene un selector de días y hasta cuatro turnos mediante reloj visual, sin escribir las horas. Se pueden crear, por ejemplo, 08:00–12:00 y 14:00–18:00; el intervalo queda como descanso. Se impiden horarios invertidos o superpuestos. La estructura se guarda en `horario_json` y se muestra un resumen en la ficha. Los textos de horario antiguos se conservan hasta que el técnico los actualice con el selector.

El icono de tres líneas abre un menú en la parte superior derecha. Cliente/invitado: Favoritos, Aprender, Quiero ofrecer mis servicios e Iniciar/Cerrar sesión. Técnico: Favoritos, Aprender, Explorar perfiles, Ver mi perfil público y Cerrar sesión. Explorar perfiles consulta especialistas reales registrados en esta instalación; no añade perfiles ficticios.

Quiero ofrecer mis servicios abre la selección de categorías y profesión. Al guardar, la misma cuenta pasa de cliente a técnico y muestra su panel de trabajo. Se conservan identidad, credenciales, sesión, datos personales y trabajos previos en SQLite; la vista de trabajos del técnico muestra los que le asignan como prestador. Los favoritos existentes siguen disponibles y el técnico puede guardar otros especialistas; no puede guardarse a sí mismo.

Ver mi perfil público está disponible también desde Perfil para consultar la ficha publicada. Los cambios de edición deben guardarse antes de revisar su resultado.

## Panel lateral y cancelaciones

El botón de tres líneas abre un panel que se desliza desde la derecha, con altura completa y 75 % del ancho de pantalla. Muestra la identidad de TecniCerca y las opciones de la cuenta. El panel se cierra con la X o tocando fuera. En Inicio del técnico, el menú queda al extremo derecho, después de la campanita.

La barra inferior del cliente/invitado contiene únicamente Explorar, Solicitudes y Perfil. Favoritos y Aprender se mantienen en el panel lateral. Al abrir Perfil sin sesión se muestra únicamente el botón de iniciar sesión; los datos y opciones de cuenta aparecen después de acceder.

Los horarios agrupan días consecutivos: De lunes a sábado, De lunes a domingo o grupos separados para días discontinuos. Las fichas con horarios estructurados existentes también muestran el resumen actualizado sin volver a guardarlas.

El detalle de solicitudes usa acciones compactas, alineadas a la derecha y adaptables al ancho. Si un cliente cancela un trabajo aceptado, debe escribir un motivo de hasta 500 caracteres. El repositorio comprueba esta condición antes de modificar el estado y guarda el motivo en los datos del trabajo dentro de la misma transacción; ambas cuentas pueden verlo en el detalle y en el aviso de cancelación. Las solicitudes pendientes conservan la cancelación con confirmación sin exigir motivo. No se necesita una nueva migración porque el campo se añade al documento JSON de cada trabajo; los trabajos anteriores lo interpretan como vacío.

Mejoras siguientes elegidas por el usuario: conversación dentro de la app y calificación de una a cinco estrellas después de finalizar el trabajo. Estas dos funciones quedan para una etapa posterior y no forman parte de esta entrega.

## Conteo y bienvenida de invitado

Inicio muestra el número real de usuarios con rol técnico en SQLite, sin multiplicar a una persona por sus categorías. El texto distingue 1 especialista de 0 o varios especialistas. El dato se consulta al abrir Inicio y se refresca cuando el repositorio de perfiles notifica un cambio.

Perfil de invitado muestra una tarjeta de bienvenida con icono de usuario, explicación de los beneficios y una sola acción para iniciar sesión. No muestra opciones de edición de cuenta. El panel lateral mantiene sus dimensiones y ahora tiene mayor elevación, sombra oscura y esquinas izquierdas redondeadas.
