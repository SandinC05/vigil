# Vigil

App nativa de macOS que vive en el notch del MacBook y vigila a los agentes de IA que
tienes trabajando: Claude Code, Codex y Gemini CLI.

Cuando un agente pide permiso para ejecutar algo, Vigil te lo muestra en el notch y tú
decides ahí mismo, sin cambiar de ventana. Cuando termina, te avisa. Mientras tanto ves qué
está haciendo cada agente en tiempo real.

Creado por Christian Sandin en [Kalia Code](https://kaliacode.com), Querétaro. Código abierto bajo
licencia [MIT](LICENSE). Gratis, sin cuenta y sin telemetría.

## Para quién es

Para alguien que corre varios agentes de IA a la vez y quiere dos cosas al mismo tiempo:
no aprobar cada comando a mano, pero tampoco dejarlos sueltos. De ahí los tres modos.

| Modo | Qué hace |
|---|---|
| **OFF** | Te pregunta todo. Nada se aprueba solo |
| **GUARD** | Aprueba lo normal y te pregunta cuando el comando parece destructivo |
| **FULL** | Aprueba todo sin preguntar |

GUARD es el default y es el que tiene sentido casi siempre. Lo que considera destructivo:
`curl` o `wget` tubeados a una shell, `git push --force`, `git reset --hard`,
`git clean -f` y `git branch -D`, entre otros.

## Qué más hace

- Lista de agentes activos con lo que cada uno está haciendo ahora mismo.
- Intercepta las preguntas de opción múltiple del agente y las contesta desde el notch.
- Toast de aviso cuando un agente termina, con chimes de 8 bits.
- Mantiene el Mac despierto mientras un agente trabaja (por agente, no global).
- Muestra qué estás escuchando en Spotify o Music.
- Interfaz en 7 idiomas: inglés, español, portugués de Brasil, francés, alemán, japonés y
  chino simplificado.
- Se actualiza sola vía Sparkle.

Cada función tiene su interruptor en Ajustes. Si algo estorba, se apaga.

## ⚠️ Antes de tocar el código: dónde se instala

Vigil funciona escribiendo tres hooks en **`~/.claude/settings.json`**, el archivo global
de Claude Code del usuario: `PreToolUse`, `PostToolUse` y `Stop`, todos con matcher `*`.

Eso significa que **un binario roto afecta a todas las sesiones de Claude Code de
Christian**, en todos sus proyectos, incluida la que esté usando en ese momento. `PreToolUse`
corre antes de cada llamada a herramienta: si se cuelga, Claude Code parece congelado.

`vigil-hook` está escrito para fallar en silencio y salir con `exit(0)` ante cualquier
problema, de modo que Claude Code caiga en su prompt nativo. Esa propiedad se conserva al
modificarlo. Detalle en [`docs/arquitectura.md`](docs/arquitectura.md).

## Requisitos

- macOS 13 Ventura o superior
- Xcode 15+ y [`xcodegen`](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`)

## Compilar y correr

```bash
xcodegen generate
xcodebuild -project Vigil.xcodeproj -scheme Vigil -configuration Debug build CODE_SIGN_IDENTITY="-"
open ~/Library/Developer/Xcode/DerivedData/Vigil-*/Build/Products/Debug/Vigil.app
```

`CODE_SIGN_IDENTITY="-"` no es opcional: `CODE_SIGNING_ALLOWED=NO` quita la identidad y
rompe APIs del sistema.

Vigil no tiene icono en el Dock ni ventana principal (`LSUIElement`). En una MacBook con
notch verás la píldora cobrar vida; se abre al pasar el cursor, sin clic. En un Mac sin
notch, la píldora se dibuja igual en la parte superior de la pantalla.

## Publicar

```bash
scripts/release.sh <version> [--notes "..."]
```

El destino de la publicación no vive en el repo: el script lo lee de `VIGIL_RSYNC_DEST`
(y `VIGIL_SSH_PORT` si no es 22). Detalle en [`docs/build-y-release.md`](docs/build-y-release.md).

## Estructura

```
Vigil/           app principal (Models, ViewModels, Services, Views)
VigilHook/       binario vigil-hook que ejecuta Claude Code
docs/            documentación larga
scripts/         release.sh, build-dmg.sh, generate-app-icon.swift
web/             sitio de vigil-notch.app + appcast.xml
vendor/          herramientas CLI de Sparkle
assets/          arte fuente (logo maestro 4096×4096)
Reference/       DynamicNotchKit, de consulta
_scratch/        pruebas y capturas, fuera de git
```

## Documentación

| Archivo | Qué contiene |
|---|---|
| [`docs/arquitectura.md`](docs/arquitectura.md) | Cómo funciona por dentro, el flujo de hooks, los servicios |
| [`docs/build-y-release.md`](docs/build-y-release.md) | Compilar, firmar, publicar, Sparkle |
| [`docs/infraestructura.md`](docs/infraestructura.md) | Servidores, dominio y el estado real de producción |
| [`docs/gotchas.md`](docs/gotchas.md) | Lo que ya se rompió una vez |
| [`bitacora.md`](bitacora.md) | Bitácora append-only del proyecto |
| [`CLAUDE.md`](CLAUDE.md) | Instrucciones para la consola que trabaja aquí |

## Créditos

El diseño visual del overlay se adapta de [DynamicNotchKit](https://github.com/MrKai77/DynamicNotchKit)
(MIT) y la máquina de estados de hover se inspira en
[NotchDrop](https://github.com/Lakr233/NotchDrop) (MIT). Detalle en [`NOTICE.md`](NOTICE.md).

## Licencia

[MIT](LICENSE) © 2026 Christian Sandin. Las partes adaptadas de terceros conservan su
licencia y su aviso en [`NOTICE.md`](NOTICE.md).
