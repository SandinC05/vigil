# Infraestructura de Vigil

> Este repo es público: aquí no van direcciones de servidores, usuarios, puertos ni llaves.
> Los accesos reales viven en el repo privado de infraestructura de Kalia Code, que es la
> fuente de verdad de servidores y dominios. Cuando este archivo y ese repo discrepen, gana
> el de infraestructura.

## Resumen en una línea

El sitio y el feed de actualizaciones de Vigil **están caídos desde el 2026-07-17**. Al
2026-12-09 el dominio no apunta a ningún servidor: la zona solo tiene los registros de
correo.

---

## 1. Lo que Vigil publica

| Pieza | Para qué | URL |
|---|---|---|
| Sitio | Landing del producto. `Vigil.html` es la entrada | `vigil-notch.app` |
| Appcast | Feed que Sparkle consulta cada hora para buscar updates | `vigil-notch.app/appcast.xml` |
| DMG | El instalador que Sparkle descarga | `vigil-notch.app/releases/Vigil-<version>.dmg` |

Las tres viven en el mismo contenedor nginx. Si el contenedor se cae, **se cae también la
capacidad de actualizar cualquier Vigil ya instalado**: Sparkle no tiene feed alternativo.

## 2. Dominio y DNS

| Campo | Valor |
|---|---|
| Dominio | `vigil-notch.app` |
| Registrador | Namecheap |
| DNS | Cloudflare desde 2026-06-08 |
| Registro A / CNAME | **Ninguno** (verificado 2026-12-09); solo MX y SPF del reenvío de correo |

El `.app` es un TLD con HSTS preload: **HTTPS obligatorio**, no existe fallback a HTTP.
Con el registro en modo proxied de Cloudflare, un fallo de TLS en el origen se ve como
**HTTP 525** desde fuera: apunta al certificado del origen, no al contenedor.

## 3. Qué pasó

- **2026-07-17:** venció el certificado del proxy que servía el sitio en el servidor viejo
  (srv-01). Cloudflare empezó a responder 525.
- **Migración a medias:** los archivos del sitio (`Vigil.html`, `appcast.xml`,
  `releases/Vigil-1.0.1.dmg`) se copiaron a srv-03, en `/opt/landings/vigil-web/`, con su
  `docker-compose.yml`, pero el contenedor nunca se levantó ni se creó el proxy host.
- **Después:** el registro A del dominio se retiró de Cloudflare. Hoy no resuelve.

## 4. Qué haría falta para revivirlo

1. Levantar el contenedor en el servidor de destino (`docker compose up -d` en la carpeta
   del sitio; la red externa `proxy_net` ya existe).
2. Crear el proxy host de `vigil-notch.app` en el NPM de ese servidor, apuntando al
   contenedor `vigil-web`, y emitir certificado Let's Encrypt.
3. Crear el registro A en Cloudflare hacia ese servidor.
4. Publicar con `scripts/release.sh`, con `VIGIL_RSYNC_DEST` apuntando a la carpeta del
   sitio (ver [`build-y-release.md`](build-y-release.md)).
