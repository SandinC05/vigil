# Arquitectura de Vigil

App nativa de macOS (Swift + SwiftUI) que vive en el notch del MacBook y vigila agentes de
IA. Dos targets:

| Target | Qué es | Dónde acaba |
|---|---|---|
| `Vigil` | La app. `LSUIElement`, sin icono en el Dock, sin ventana principal | `Vigil.app` |
| `vigil-hook` | Binario CLI de ~180 KB que Claude Code ejecuta como hook | `Vigil.app/Contents/Resources/Helpers/vigil-hook` |

Entrada: `Vigil/VigilApp.swift` → `Vigil/AppDelegate.swift`, que es dueño de `AppState` y
de los controladores de ventana.

---

## 1. El radio de impacto: los hooks corren en TODAS las sesiones

⚠️ **Esto es lo primero que hay que entender antes de tocar `VigilHook/main.swift`.**

Vigil se instala escribiendo tres hooks en `~/.claude/settings.json` de Christian, con
matcher `*`:

| Hook | Comando | Cuándo dispara |
|---|---|---|
| `PreToolUse` | `vigil-hook` | Antes de **cada** llamada a herramienta |
| `PostToolUse` | `vigil-hook --event posttool` | Después de cada llamada |
| `Stop` | `vigil-hook --event stop` | Al terminar el turno del agente |

Ese archivo es **global al usuario, no a este proyecto**. Consecuencias:

- Una compilación rota del binario afecta a **todas** las sesiones de Claude Code de
  Christian, en todos los proyectos, incluida la sesión que esté usando en ese momento.
- `PreToolUse` está en la ruta crítica de cada herramienta. Un cuelgue del hook se siente
  como que Claude Code se congela.
- La versión que se ejecuta es la del bundle instalado (`/Applications/Vigil.app`), no la
  del build de Xcode. Compilar no cambia nada hasta que el bundle instalado se reemplaza.

Por eso `vigil-hook` está escrito a la defensiva: **si algo falla, sale `exit(0)` sin
emitir decisión**, y Claude Code cae en su propio prompt nativo. Socket inaccesible, JSON
malformado, timeout, respuesta indescifrable: todos los caminos terminan en salida limpia.
Nunca bloquea al usuario. Esa propiedad no se negocia al modificar el archivo.

## 2. El flujo completo

```
Claude Code
   │  ejecuta el hook, le pasa el JSON de la herramienta por stdin
   ▼
vigil-hook                     (VigilHook/main.swift)
   │  conecta al socket Unix
   │  ~/Library/Application Support/Vigil/vigil.sock
   ▼
SocketServer                   (Services/SocketServer.swift)
   │  accept en su propia cola, cada conexión a una cola IO concurrente
   ▼
PermissionEvaluator            decide según el modo
   │
   ├── .approve / .deny  ──────────────► respuesta inmediata
   │
   └── .ask ──► PermissionResolver ──► UI en el notch ──► el usuario hace clic
                     (semáforo)                            │
   ┌─────────────────────────────────────────────────────┘
   ▼
vigil-hook emite en stdout:
   {"hookSpecificOutput": {"hookEventName": "PreToolUse",
                           "permissionDecision": "allow" | "deny", ...}}
   y sale con exit(0)
```

**Un JSON por línea en cada dirección.** El `exit(0)` a secas solo significa "no bloquees":
Claude Code todavía mostraría su prompt nativo. Para suprimirlo hace falta el sobre
`hookSpecificOutput`. Eso es lo que evita el doble prompt.

## 3. Los tres modos

Definidos en `Models/VigilMode.swift`, aplicados en `Services/PermissionEvaluator.swift`.

| Modo | Comportamiento real |
|---|---|
| `VIGIL OFF` | Devuelve `.ask`: **todo** pasa por aprobación manual en el notch |
| `VIGIL GUARD` | Aprueba solo; si el comando parece destructivo, devuelve `.ask` |
| `VIGIL FULL` | Aprueba todo sin preguntar |

**OFF no es "denegar todo".** Lo fue al principio y se cambió: denegar todo se auto-bloquea
(las herramientas de Vigil para arreglar Vigil quedaban denegadas). Hoy OFF significa
"pregúntame siempre", que es lo que el nombre sugiere.

**GUARD tampoco deniega en silencio.** También escala a la misma UI de Allow/Deny, solo que
acotado a los casos sospechosos. La denegación silenciosa escondía la intención: se veía a
Claude fallar un paso sin explicación.

La detección de destructivo (`isDestructive`) hace tres pasadas sobre el comando: split por
tokens respetando separadores de shell (`|`, `;`, `&`), regex con límite de palabra, y
patrones completos. Los patrones cubren `curl|wget` tubeado a una shell, `git push --force`,
`git reset --hard`, `git clean -f*` y `git branch -D`.

El modo por defecto tras el onboarding es **GUARD**.

## 4. Intercepción de preguntas (`AskUserQuestion`)

`vigil-hook` detecta el tool `AskUserQuestion` con un pre-parseo barato de `tool_name` y lo
rutea como `type:"question"` en vez de `type:"permission"`. Vigil muestra el selector en el
notch y la respuesta vuelve como `permissionDecision: "deny"` con
`permissionDecisionReason: "User selected: X"`.

Ese encuadre de "deny" es un hack: Claude Code lo pinta como **error rojo** en la terminal
aunque el usuario haya elegido bien. Por eso existe la salida de emergencia: con
`interceptQuestions` apagado, Vigil responde `{"passthrough": true}`, el hook sale 0 sin
sobre y Claude Code muestra su selector nativo.

**Timeouts, en dos capas:**

- `SocketServer.handleQuestion` espera con `semaphore.wait(timeout:)` según
  `appState.questionTimeoutSeconds` (240 s por defecto); al vencer responde passthrough y
  limpia la entrada de la cola.
- `vigil-hook.readLineWithTimeout` usa `select(2)` con techo de 300 s, deliberadamente por
  encima del anterior para que el servidor alcance a responder su passthrough primero.

Solo se maneja la primera pregunta del array `questions[]`.

## 5. Servicios

Todos viven en `Vigil/Services/` y son propiedad del `AppDelegate`.

| Servicio | Qué hace |
|---|---|
| `ProcessMonitor` | Escanea `/bin/ps` cada 2 s fuera del hilo principal y clasifica agentes |
| `SocketServer` | Socket Unix, un JSON por línea |
| `ClaudeHookManager` | Escribe y repara los hooks de `~/.claude/settings.json` |
| `PermissionEvaluator` | Lógica OFF / GUARD / FULL |
| `PermissionResolver` | Puente entre el socket y la UI (semáforo) |
| `NotificationService` | Toast de completado, banner de denegación en GUARD, chimes |
| `NowPlayingService` | Spotify y Music vía DistributedNotifications + osascript |
| `ChipTuneSynth` | Jingles de 8 bits con AVAudioEngine |
| `SleepAssertionService` | Mantiene el Mac despierto por agente, vía IOKit |
| `UpdateService` | Adaptador de Sparkle 2 |
| `NotchDetector` | Presencia y geometría del notch |
| `LoginItemService` | Arranque al iniciar sesión |
| `L` / `LocalizationService` / `Language` | Tabla de strings en 7 idiomas |

Idiomas reales: inglés, español, portugués (Brasil), francés, alemán, japonés y chino
simplificado, más la opción "system" que hereda del sistema.

Agentes que detecta (`AgentKind`): Claude Code, Codex, Gemini CLI.

## 6. Reglas de arquitectura

Estas no son preferencias, son cosas que ya se rompieron una vez.

- **Hover, nunca clic.** No hay click-to-pin en la píldora. `NotchHoverController` conmuta
  `panel.ignoresMouseEvents` con hit testing del cursor en coordenadas de pantalla. Dos
  fuentes de eventos: un timer a 30 Hz en modo `.common` y monitores global y local de
  `NSEvent.mouseMoved`.
- **Ventana de tamaño fijo, máscara guiada por contenido.** El `NSPanel` es fijo; lo que
  anima es la máscara `NotchShape` en SwiftUI. **Nunca** llamar a `panel.setFrame(...)`
  para redimensionar: pelea con `NSHostingView.sizingOptions` y lanza una NSException en
  macOS 26.
- **Un toggle por función.** Cada función visible tiene un `@Published var` en `AppState`
  respaldado por UserDefaults con el patrón `object(forKey:) as? Bool ?? true`, para que el
  primer arranque no quede forzado a false. Hoy: `interceptQuestions`,
  `interceptPermissions`, `showCompletionToast`, `showNowPlaying`, `muteSounds`, más
  `questionTimeoutSeconds`. Las funciones nuevas siguen el mismo patrón, no se entierran.
- **Todo string visible pasa por `LocalizationService.shared.t(.key)`**, con la clave
  declarada en el enum `L` y en el diccionario `translations` de `Services/L.swift`. Los
  strings de desarrollo (NSLog, protocolo del hook, `"User selected: X"`) se quedan en
  inglés.
- **`ProcessMonitor` fuera del hilo principal y con caché por pid.** El escaneo de 2 s
  corre en una cola `.utility`, y `lsof` y `lstart` solo se consultan para pids que aún no
  estén en `AppState.agents`. Cualquier enriquecimiento por pid que se agregue después
  tiene que respetar esa compuerta de "solo pids nuevos": son subprocesos y se acumulan.

## 7. Verificación manual obligatoria

Al cambiar cómo se dibuja el panel de agentes, los tests de SwiftUI no cubren la
matemática de hit testing. Hay que probar a mano: apertura por hover, cierre por hover,
click-through sobre las partes visibles de la píldora, y que los clics debajo de la píldora
lleguen a las apps de abajo.
