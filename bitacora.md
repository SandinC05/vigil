# Bitácora

> Append-only. Nunca se reescribe una entrada previa.

---

### [2026-08-01] · #1 · Respaldo — Bajo control de versiones

**Análisis / decisión:** el proyecto estaba en el disco sin git ni respaldo fuera de la
máquina. Se versiona con exclusiones según `_sandia/estandar/ARCHIVOS-GRANDES.md`.

**Estado:** ✅ versionado.

---

### [2026-08-02] · #2 · Infraestructura — Producción caída desde el 2026-07-17 y el deploy apunta al servidor de Flyzz

**Cómo apareció:** documentando la infraestructura para el encargo #001 se verificó el
sitio en vivo en vez de creerle al `CLAUDE.md`. Devolvió HTTP 525.

**Qué se encontró, verificado servidor por servidor:**

1. **El sitio y el appcast llevan caídos desde el 2026-07-17.** El certificado TLS de
   `vigil-notch.app` en srv-01 venció ese día
   (`notAfter=Jul 17 04:07:13 2026 GMT`). Como el dominio está proxied en Cloudflare y el
   TLD `.app` obliga HTTPS, el handshake falla y Cloudflare responde 525. Comprobado
   también contra el origen directo con `curl --resolve`: HTTP 000.
2. **Sparkle no puede actualizar ninguna instalación.** El feed es la única vía de update y
   vive en ese mismo sitio. Las Vigil instaladas llevan ~16 días consultando un feed muerto.
3. **Los archivos ya no están en srv-01.** No existe `/opt/vigil/`, no existe el contenedor
   `vigil-web`, no hay ningún archivo llamado `vigil` en ese disco. Lo que corre ahí es
   Flyzz. Solo sobrevive un proxy host huérfano en el NPM (`13.conf`) apuntando a un
   upstream inexistente.
4. **Los archivos sí están en srv-03**, en `/opt/landings/vigil-web/`,
   con su `docker-compose.yml`, el sitio, el `appcast.xml` y el `Vigil-1.0.1.dmg`. Pero
   **el contenedor nunca se levantó** (no aparece ni en `docker ps -a`) y **no se creó el
   proxy host** en el NPM de srv-03. La migración copió archivos y se quedó a medias.
5. **`scripts/release.sh` publica a srv-01 (`/opt/vigil/site/`)**, es decir al
   servidor de producción de Flyzz y a una ruta que ya no existe. Correrlo hoy escribe
   contra el servidor de otro proyecto.

**Decisión:** no se arregla nada en esta sesión. El encargo era documentar y dice
explícitamente "no toques producción, no despliegues". Levantar el contenedor, emitir
certificado, mover el origen de Cloudflare y corregir el destino de `release.sh` son cinco
movimientos sobre producción que necesitan autorización del CEO. Quedan escritos como
receta en [`docs/infraestructura.md`](docs/infraestructura.md) para que no haya que volver
a investigarlo.

**No se sabe cuándo** se migró a srv-03 ni quién dejó el contenedor sin levantar. El
directorio en srv-03 tiene fecha del 2026-06-15 y `infra/INVENTARIO.md` ya lo registraba
como "✅ migrado", pero la migración no está en ninguna bitácora que se haya podido
localizar.

**Estado:** 🔴 producción caída, documentada, sin autorización para repararla.

---

### [2026-08-02] · #3 · Documentación — Puesta al corriente con el estándar

**Qué se hizo:** encargo #001 del CTO. Se creó `docs/` con cuatro archivos
(`arquitectura.md`, `build-y-release.md`, `infraestructura.md`, `gotchas.md`), se reescribió
el `README.md`, se adelgazó el `CLAUDE.md` para que apunte al detalle en vez de contenerlo,
y se arrancó esta bitácora con el estado real.

**Correcciones a documentación que ya no era cierta:**

- El `README.md` describía el proyecto como **"v0.1 — base project + notch overlay
  scaffolding"**, con `ProcessMonitor`, `SocketServer`, `vigil-hook`, `ClaudeHookManager`,
  `PermissionEvaluator` y `NotificationService` marcados como pendientes en un roadmap. Los
  seis existen y están en producción desde la 1.0.1. El README describía una app que dejó
  de ser cierta hace meses.
- Ese mismo README documentaba un **fallback de barra de menú** para Macs sin notch
  (`MenuBarController`, `Views/MenuBar/`). Ese componente ya no existe: no hay ningún
  `NSStatusItem` en el código. Hoy `NotchDetector` dibuja una píldora sintética de 200 pt
  centrada arriba. También listaba `NotchDetector` como "el único servicio de la v0.1";
  hoy hay 13.
- El bloque de **VPS del `CLAUDE.md`** (host, contenedor, puerto 8092, ruta
  `/opt/vigil/site/`) era falso en los cuatro campos. Ver entrada #2.
- El `CLAUDE.md` afirmaba que en modo OFF `PermissionEvaluator` **devuelve `.approve`**. El
  código devuelve `.ask` (`Services/PermissionEvaluator.swift:69-74`). La intención descrita
  (que OFF ya no colapsa a denegar todo, para no auto-bloquearse) era correcta; la mecánica
  no. Corregido en `docs/gotchas.md`.

**Decisión sobre `vigil_logo.png`:** el encargo pedía mover las imágenes sueltas de la raíz
a `_scratch/`. No se hizo. Ese archivo es el logo maestro de 4096×4096, está versionado, y
`_scratch/` está en `.gitignore`: moverlo ahí habría borrado del repositorio el arte fuente
de la marca justo el día después de que el proyecto consiguiera su primer respaldo fuera
del disco de Christian. Se movió a `assets/vigil_logo.png`, versionado. La raíz queda
igual de limpia.

**Estado:** ✅ documentado.

---

### [2026-12-09] · #4 · Código abierto — Vigil se publica bajo MIT

**Qué se hizo:** por decisión del CEO, Vigil se libera como código abierto (licencia MIT) y
se presenta en kaliacode.com, en la sección «Lo que liberamos».

**Limpieza antes de publicar:** el historial privado traía direcciones de servidores y
comandos de acceso SSH. La versión pública arranca con un historial nuevo y sin ellos:
- `docs/infraestructura.md` describe las piezas y el estado sin direcciones ni accesos.
- `scripts/release.sh` lee el destino de `VIGIL_RSYNC_DEST` / `VIGIL_SSH_PORT`; ya no trae
  un host fijo (el anterior apuntaba al servidor de otro proyecto).
- En las entradas #2 de esta bitácora se tacharon las direcciones; el resto del texto no
  se tocó.

**Estado:** ✅ código publicado. El sitio vigil-notch.app sigue caído (sin registro A).
