# Trampas conocidas

Cada una de estas costó una sesión de depuración. Léelas antes de proponer un arreglo:
varias parecen bugs y son decisiones.

## macOS y SwiftUI

- **`NSAppleScript` bloquea el hilo principal**, incluso dentro de `Task.detached` (salta a
  main internamente). Siempre usar `/usr/bin/osascript` con `Process`. Ver
  `NowPlayingService`.

- **`MediaRemote.framework` devuelve "Operation not permitted" en Sequoia y superiores.**
  Por eso NowPlaying sigue con osascript para Spotify y Music, aunque sea más feo.

- **`Timer.scheduledTimer` deja de disparar durante las animaciones de SwiftUI**, porque
  corre en modo `.default`. Los timers interactivos se construyen con
  `Timer(timeInterval:repeats:)` y se registran con
  `RunLoop.main.add(timer, forMode: .common)`.

- **No redimensionar el `NSPanel`.** Ver [`arquitectura.md`](arquitectura.md#6-reglas-de-arquitectura):
  lanza NSException en macOS 26.

- **El toast de completado tiene que conservar su tamaño intrínseco.** Nunca volver a
  ponerle `.frame(maxWidth: .infinity)` ni `Spacer()` de ancho completo a
  `NotchOverlayView.completionToast`. La consecuencia es una franja de 440 pt × ~40 pt que
  se come los clics mientras el toast está visible.

## Firma y build

- **`CODE_SIGN_IDENTITY="-"` es obligatorio**; `CODE_SIGNING_ALLOWED=NO` rompe las APIs del
  sistema. Detalle y el resto de trampas de compilación en
  [`build-y-release.md`](build-y-release.md#trampas-del-build).

## Hooks e integración con Claude Code

- **La ruta del hook se queda vieja cuando el bundle se mueve.** `ClaudeHookManager.install`
  escribe la ruta absoluta del bundle que estaba corriendo cuando se hizo el onboarding (o
  cuando se pulsó "Reinstalar hooks"). Si el onboarding se hizo desde un build de Debug en
  DerivedData y después se pasó a `/Applications/Vigil.app`, los hooks siguen apuntando al
  build viejo; y un clean de Xcode borra DerivedData, con lo que Claude Code ya no puede
  ejecutar el hook. Cae a sus prompts nativos y parece que Vigil está roto.

  Mitigación ya puesta: `AppDelegate.applicationDidFinishLaunching` llama a
  `ClaudeHookManager.healIfNeeded()` después del onboarding, que reinstala si
  `isInstalled(binaryPath:)` da false para el bundle en ejecución. El deduplicado de
  `upsertHook` empareja tanto por `name == "vigil"` como por cualquier comando que contenga
  `vigil-hook`, así que limpia a la vez las entradas viejas sin etiqueta y las rutas
  muertas.

- **El encuadre de "hook denied" no es aceptable por defecto para `AskUserQuestion`.** Se
  ve como error rojo en la terminal aunque el usuario haya contestado bien. El toggle
  `interceptQuestions` es la salida de emergencia. Ver
  [`arquitectura.md`](arquitectura.md#4-intercepción-de-preguntas-askuserquestion).

- **El modo por defecto del onboarding es GUARD, no OFF.** OFF solía colapsar a denegar
  todo, y eso creaba un bloqueo circular: las propias llamadas de Vigil para arreglar Vigil
  quedaban denegadas. Hoy OFF devuelve `.ask` y el flujo manual vive en el semáforo de
  `PermissionResolver`.

  > Corregido el 2026-08-02: este archivo antes afirmaba que "OFF devuelve `.approve`". No
  > es lo que hace el código. `PermissionEvaluator.evaluate` devuelve `.ask` para `.off`
  > (`Services/PermissionEvaluator.swift:69-74`). La intención descrita era correcta, la
  > mecánica no.

- **Cambiar `vigil-hook` afecta a todas las sesiones de Claude Code de Christian**, no solo
  a este proyecto. Es la trampa más cara de todas y tiene su propia sección en
  [`arquitectura.md`](arquitectura.md#1-el-radio-de-impacto-los-hooks-corren-en-todas-las-sesiones).

## Infraestructura

- **El sitio y el feed de updates llevan caídos desde el 2026-07-17**, y `release.sh`
  publica al servidor equivocado. Todo el detalle verificado en
  [`infraestructura.md`](infraestructura.md).
