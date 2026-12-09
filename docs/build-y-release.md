# Build y publicación

## Requisitos

- macOS 13 Ventura o superior (`MACOSX_DEPLOYMENT_TARGET: 13.0`)
- Xcode 15+
- [`xcodegen`](https://github.com/yonaskolb/XcodeGen) — `brew install xcodegen`

El `.xcodeproj` se genera desde `project.yml`. Los cambios de configuración van en el YAML,
no en el proyecto de Xcode: se sobrescribe en cada `xcodegen generate`.

## Compilar y correr

```bash
xcodegen generate
xcodebuild -project Vigil.xcodeproj -scheme Vigil -configuration Debug build CODE_SIGN_IDENTITY="-"
open ~/Library/Developer/Xcode/DerivedData/Vigil-*/Build/Products/Debug/Vigil.app
```

**Siempre `CODE_SIGN_IDENTITY="-"` (ad-hoc), nunca `CODE_SIGNING_ALLOWED=NO`.** El segundo
quita la identidad por completo y bloquea APIs del sistema como MediaRemote.

## Reiniciar estado

```bash
defaults delete app.vigil.Vigil vigil.onboardingCompleted   # vuelve a mostrar el onboarding
defaults delete app.vigil.Vigil vigil.mode                  # regresa a GUARD, el default
```

## Publicar una versión

```bash
scripts/release.sh <version> [--notes "..."]
```

Hace, en orden: sube la versión en `project.yml`, regenera el proyecto, compila en Release
ad-hoc, **re-firma el bundle en profundidad**, arma el DMG, lo firma con `sign_update`,
actualiza `web/appcast.xml`, hace rsync de ambos al servidor y verifica con curl.

El destino del rsync no está en el repo. Antes de correrlo:

```bash
export VIGIL_RSYNC_DEST="usuario@servidor:/ruta/del/sitio"   # sin "/" final
export VIGIL_SSH_PORT=22                                     # opcional
```

Los accesos reales viven en el repo privado de infraestructura de Kalia Code, no aquí.

`scripts/build-dmg.sh` es el camino viejo, solo arma el DMG. `release.sh` es el canónico.

## Sparkle 2

La dependencia entra por SPM desde `project.yml` (`packages.Sparkle`, desde 2.6.4).
`UpdateService` es un adaptador delgado sobre `SPUStandardUpdaterController` que conserva
las propiedades `@Published` a las que se enlaza `SettingsView`.

Configuración en el Info.plist, generada desde `project.yml`:

| Clave | Valor |
|---|---|
| `SUFeedURL` | `https://vigil-notch.app/appcast.xml` |
| `SUPublicEDKey` | `AJ4fWMSMjRmBLoYE3JTdC/uHWvqldVY3wI9W2alRgTY=` |
| `SUScheduledCheckInterval` | 3600 (una vez por hora) |

**La clave privada EdDSA vive en el Llavero de macOS** (entrada
"https://sparkle-project.org"). No se commitea, no se manda por correo y no se pierde: sin
ella no se pueden firmar versiones nuevas que las instalaciones existentes acepten. Es la
pieza irreemplazable del pipeline. Las herramientas CLI de Sparkle están en `vendor/bin/`.

## Estado publicado

| Campo | Valor |
|---|---|
| Versión | **1.0.1** (`CFBundleVersion` 202605202025) |
| DMG | `Vigil-1.0.1.dmg`, 4,245,657 bytes |
| Fecha del appcast | 2026-05-22 |
| Instalada en este Mac | 1.0.1, en `/Applications/Vigil.app` |

El appcast local (`web/appcast.xml`) y el que está en el servidor coinciden en 1.0.1.

## Trampas del build

- **Re-firmar en profundidad después de `xcodebuild`.** Sparkle trae
  `Sparkle.framework` con XPC services adentro (`Installer.xpc`, `Downloader.xpc`) y
  `Updater.app`, ya firmados. `xcodebuild` firma el bundle externo pero no vuelve a cubrir
  esas piezas internas, así que el binario principal y el framework quedan con cadenas de
  firma distintas y dyld se niega con `"different Team IDs"`. Solución:

  ```bash
  codesign --force --deep --sign - --preserve-metadata=entitlements Vigil.app
  ```

  antes de armar el DMG. `release.sh` ya lo hace; si compilas a mano con `xcodebuild`,
  tienes que repetirlo tú.

- **`sign_update` se cuelga sin TTY.** Desde una terminal lee el Llavero al instante
  (después del primer "Permitir siempre"). Desde una subshell en segundo plano sin TTY se
  queda esperando la ventana del Llavero para siempre. Por eso `release.sh` se corre en
  primer plano. Si algún día hace falta publicar desatendido, se exporta la clave una vez
  con `security find-generic-password ... -w` y se pasa con `sign_update -s <clave>`.

- **`xcodegen dependencies.copy` no funciona para targets de tipo tool.** Por eso
  `vigil-hook` se embebe con el bloque `postCompileScripts` de `project.yml`, que lo copia
  a `Contents/Resources/Helpers/` y le da permiso de ejecución.
