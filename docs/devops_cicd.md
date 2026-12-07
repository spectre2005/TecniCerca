# DevOps y despliegue (CI/CD) en TecniCerca

Este documento explica cómo se prueba, firma y publica la aplicación de forma automática con GitHub Actions.

```text
 push / PR ──► CI (ci.yml) ──► formato → analyze → tests → APK debug
                                   ✗ si algo falla, el check queda en rojo

 git tag v1.2.0 ──► Release (release.yml) ──► tests → keystore desde Secrets
                    → AAB + APK firmados y ofuscados → GitHub Releases
```

| Archivo | Para qué sirve |
|---|---|
| `.github/workflows/ci.yml` | Integración continua en cada push a `main` y en cada Pull Request |
| `.github/workflows/release.yml` | Genera la versión firmada al subir un tag `vX.Y.Z` |
| `android/app/build.gradle.kts` | Lee `android/key.properties` y firma el release |
| `android/key.properties` | Contraseñas del keystore. **Solo local, nunca en git** |

Identificador de la app en Play Store: `com.tecnicerca.app`.

## 1. Crear el keystore (una sola vez)

El keystore es la identidad de la app. Si se pierde, no se puede actualizar la app en Play Store (salvo que uses Play App Signing). Guárdalo fuera del proyecto y haz un respaldo.

```bash
mkdir -p ~/keys
keytool -genkeypair -v \
  -keystore ~/keys/tecnicerca-upload.jks \
  -storetype JKS -keyalg RSA -keysize 2048 -validity 10000 \
  -alias upload
```

`keytool` pide dos contraseñas (la del almacén y la de la clave) y tus datos (nombre, organización, país).

## 2. Firmar en tu PC

Crea `android/key.properties` (ya está en `.gitignore`):

```properties
storePassword=TU_CONTRASEÑA_DEL_ALMACEN
keyPassword=TU_CONTRASEÑA_DE_LA_CLAVE
keyAlias=upload
storeFile=/home/TU_USUARIO/keys/tecnicerca-upload.jks
```

```bash
flutter build appbundle --release        # build/app/outputs/bundle/release/app-release.aab
flutter build apk --release              # build/app/outputs/flutter-apk/app-release.apk
```

Sin `key.properties`, el release se firma con la clave debug: sirve para probar, pero no para Play Store.

## 3. Cargar los Secrets en GitHub

Convierte el keystore a texto:

```bash
base64 -w 0 ~/keys/tecnicerca-upload.jks > ~/keys/tecnicerca-upload.jks.base64
```

En GitHub ve a **Settings → Secrets and variables → Actions → New repository secret** y crea:

| Secret | Valor |
|---|---|
| `KEYSTORE_BASE64` | El contenido completo de `tecnicerca-upload.jks.base64` |
| `KEYSTORE_PASSWORD` | La contraseña del almacén |
| `KEY_ALIAS` | `upload` |
| `KEY_PASSWORD` | La contraseña de la clave |

## 4. Publicar una versión

```bash
git tag v1.0.0
git push origin v1.0.0
```

En la pestaña **Actions** aparece el workflow *Release*. Al terminar, en **Releases** quedan estos archivos:

- `tecnicerca-1.0.0.aab`: el que se sube a Play Console.
- `tecnicerca-1.0.0.apk`: para instalar directo en un celular.
- `simbolos-depuracion-1.0.0.zip`: sirve para leer los stack traces del código ofuscado (`flutter symbolize`).

El `versionCode` lo pone el número de ejecución del workflow, así que siempre aumenta, como exige Play Store.

## 5. Subir a Play Store (manual, requiere cuenta de US$25)

1. En Play Console, crea la app y activa **Play App Signing**.
2. Ve a **Pruebas → Prueba interna → Crear versión** y sube el `.aab`.
3. Completa la ficha (descripción, capturas, clasificación de contenido, política de privacidad) y envíala a revisión.

Para automatizarlo, se agregaría al `release.yml` la acción `r0adkll/upload-google-play` con una *service account* de Google Cloud.

## 6. iOS (referencia)

Para publicar en iOS se necesita macOS con Xcode, una cuenta de Apple Developer (US$99 al año), un certificado de distribución y un provisioning profile. El comando es `flutter build ipa --export-options-plist=...`, y el resultado se sube con Transporter o con `fastlane pilot` a TestFlight. En GitHub Actions se usaría `runs-on: macos-latest`.

## Errores comunes

| Síntoma | Causa |
|---|---|
| `Falta el secret KEYSTORE_BASE64` | No se cargaron los Secrets (paso 3) |
| `Keystore was tampered with, or password was incorrect` | `KEYSTORE_PASSWORD` está mal |
| `Cannot recover key` | `KEY_PASSWORD` o `KEY_ALIAS` están mal |
| Play Console: *"Version code 1 has already been used"* | Sube un tag nuevo: el número de build aumenta solo |
| El CI falla en *Verificar formato* | Ejecuta `dart format lib test integration_test` y vuelve a hacer commit |
