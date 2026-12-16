# BRILLORIA — Publicar versiones y actualizaciones

## Cómo funciona

1. Subes una etiqueta `vX.Y.Z` a GitHub.
2. El workflow `.github/workflows/android-release.yml` (Godot 4.7.2 + plantillas oficiales + Android
   SDK del runner) ejecuta los tests y publica una **Release** con tres archivos:
   - `project-aether.apk`: el juego completo, firmado.
   - `project-aether.pck`: sólo el contenido (escenas, scripts, shaders, recursos).
   - `update.json`: versión, *huella nativa*, tamaño y SHA-256 de los dos anteriores.
3. `UpdateService` lanza `UpdateChecker`, que consulta
   `https://api.github.com/repos/jmblanco-dev/rpg-apk/releases/latest`: al abrir el juego (desde la
   pantalla de carga, antes de «Comenzar», haya héroe o no) y al volver a la app desde segundo plano
   si han pasado `RECHECK_HOURS` (3 h). Cada versión se avisa una vez por sesión. Si hay una
   versión mayor, lee `update.json` y decide:

| Caso | Qué descarga | Cómo se aplica |
|---|---|---|
| La huella nativa coincide con la del APK instalado | `.pck` (parche) | Al volver a abrir el juego, sin reinstalar ni confirmar nada. |
| La huella nativa es distinta | `.apk` completo | Se abre el instalador de Android y el jugador confirma. |
| Release antigua sin `update.json` | `.apk` (sin verificar hash) | Igual que el anterior. |
| Release sin archivos | nada | Se abre la página de la release. |

`UpdateDialog` muestra novedades, tipo y tamaño, y una barra de progreso durante la descarga
(se puede pausar, con reintento). Toda descarga se verifica (tamaño y SHA-256) antes de usarse.

### Descargas en segundo plano y reanudables (`UpdateDownloader`)

El jugador puede minimizar el juego o bloquear el móvil a mitad de descarga.

#### En Android: el `DownloadManager` del sistema (`AndroidDownloads`)

La descarga se encarga al `DownloadManager` de Android, que la hace fuera del proceso del juego:
sigue aunque Android congele o mate el juego o se apague la pantalla, reintenta y reanuda solo,
y enseña su notificación con el progreso.

- Se llama desde GDScript con `JavaClassWrapper` y el singleton `AndroidRuntime` (Godot 4.4+).
  **No hace falta plugin, permisos nuevos ni tocar el manifiesto**: sólo `INTERNET`. No cambia
  la huella nativa, así que llega en un parche. Los constructores de clases anidadas se llaman
  con el último trozo del nombre (`DownloadManager$Request`); `remove(long...)` recibe un
  `PackedInt64Array`.
- El archivo va a la carpeta externa propia de la app
  (`Android/data/com.projectaether.game/files/Download/brilloria-<destino>`), que el juego lee
  sin permisos. Al terminar se comprueban tamaño y SHA-256 y se mueve (o copia) a
  `user://updates`; después se quita la descarga del sistema.
- El id se guarda en `<destino>.dm.json` (con URL, tamaño, hash, ruta y los últimos bytes
  vistos). Si el juego se cierra, al volver a abrirlo el aviso ofrece «Continuar» y se recupera
  esa misma descarga (puede que ya haya terminado) en lugar de encargar otra.
- En el diálogo: «Seguir jugando» la deja terminar sola, «Cancelar» la anula (el sistema no
  deja pausarla).
- El progreso se consulta cada 0,5 s (`DownloadManager.query`, sin filtro: sólo devuelve las
  descargas de esta app). Al volver a la app se consulta en el acto.
- Si el `DownloadManager` no está disponible, no acepta la descarga o falla (por ejemplo, no
  puede reanudar), se sigue con el descargador propio. Un SHA-256 que no cuadra es un error,
  como siempre.
- `SystemDownloads` es la interfaz; los tests usan un `DownloadManager` falso. El código JNI
  real sólo se puede probar en un móvil.

#### Respaldo: el descargador propio

En PC, o si el sistema no puede:

- **Hilo propio.** La transferencia usa `HTTPClient` en un `Thread`, no el bucle del juego. Android
  para el bucle (`_process`) al salir de la app, pero el hilo sigue bajando mientras el sistema
  no congele o mate el proceso. Si termina en segundo plano, se verifica y se guarda allí mismo;
  el diálogo pasa a «Listo» (o abre el instalador) al volver.
- **Archivo parcial + Range.** Los datos van a `<destino>.part` y lo que se espera a
  `<destino>.part.json` (URL, tamaño y SHA-256 de `update.json`). Cada intento pide sólo lo que
  falta (`Range: bytes=N-`) desde la URL original, siguiendo otra vez la redirección de GitHub
  (las URL firmadas del CDN caducan). Respuestas: `206` con `Content-Range` que empieza donde
  pedimos → se añade; `200` → el servidor ignoró el Range, se reescribe desde cero; `416` → ya
  está completo, se verifica; `206` que no cuadra → se descarta lo parcial.
- **Reintentos solos.** Un corte o 20 s sin datos cierran la conexión y se reintenta con esperas
  de 1, 2, 4, 8, 15 y 30 s. En primer plano se rinde tras 6 intentos seguidos sin recibir nada
  (el diálogo ofrece «Reintentar», que continúa donde iba); en segundo plano no se rinde.
  Al volver a la app (`NOTIFICATION_APPLICATION_RESUMED`) reconecta en el acto si estaba parado.
- **Si Android mata el proceso**, lo bajado sigue en disco: al abrir el juego, el aviso dice
  «Tienes la descarga a medias (X de Y)» y el botón «Continuar» sigue desde ahí. «Pausar» y
  «Más tarde» también conservan lo descargado. Si la versión que se ofrece cambia (otro
  SHA-256 o tamaño), lo parcial se descarta.
- **Pantalla encendida** mientras descarga (`DisplayServer.screen_set_keep_on`, sin permisos),
  para que no se bloquee sola a mitad.
- `UpdateStore.cleanup()` conserva `update-<v>.apk(.part|.dm.json)` y
  `download-<v>.pck(.part|.dm.json)` de versiones más nuevas que la instalada y borra el resto
  (con un `.dm.json` viejo, también el archivo que dejó el `DownloadManager`). Los parches se descargan como
  `download-<versión>.pck` antes de instalarse.

El descargador propio corre dentro del proceso del juego: Android lo congela en segundo plano al
cabo de un rato (el *cached apps freezer* de Android 14+ en segundos o minutos, antes Doze/App
Standby con la pantalla apagada; depende del fabricante). Mientras está congelado no baja nada;
al volver continúa donde se quedó. Por eso en Android va primero el `DownloadManager`.

### Huella nativa

Es un hash que calcula el workflow con todo lo que un `.pck` **no** puede cambiar: versión de Godot,
`project.godot` (salvo la versión), `export_presets.cfg` (salvo la versión), `icon.svg`, los PNG de icono y
splash (`assets/branding/icon_*.png`, `splash.png`) y el arranque
(`scenes/boot/boot.tscn` + `scripts/boot/boot.gd`). Se estampa en `application/config/native_build`
del APK. No tienes que decidir nada al publicar: si tocas algo de esa lista, la versión se distribuye
como APK; si no, como parche. En local vale `"dev"`.

Ojo: cambios en `project.godot` (acciones de entrada, capas, ajustes de render…) obligan a APK.

### Cómo se aplica un parche (`scripts/boot/boot.gd`)

La escena principal del proyecto es `scenes/boot/boot.tscn`. Antes de cargar el juego lee
`user://updates/state.json` y monta `user://updates/patch-<versión>.pck` con
`ProjectSettings.load_resource_pack()` (Godot registra también las clases `class_name` y UIDs
nuevos del parche). Después pasa a `scenes/main/main.tscn` y el juego se identifica con la versión
del parche. El parche se descarta si:

- es de otro APK (huella nativa distinta) o el APK instalado ya es igual o más nuevo;
- el archivo falta o no tiene el tamaño esperado;
- **falló al arrancar dos veces seguidas**: `main.gd` llama a `UpdateStore.confirm_boot()` al
  cargar; si no llega a hacerlo, se cuenta como fallo. Esa versión queda marcada como rechazada y,
  si se vuelve a ofrecer, se hará como APK.

`boot.gd` se ejecuta siempre desde el APK, así que sólo usa API del motor (ninguna `class_name`) y
cualquier cambio en él obliga a APK (forma parte de la huella). El formato de `state.json` es un
contrato entre `boot.gd` y `UpdateStore`: mantenlo compatible.

### Instalación del APK

El APK se descarga en `user://updates/update-<versión>.apk` y se abre con `OS.shell_open()`. En
Android, Godot convierte las rutas locales en un URI de su `FileProvider` y lanza el instalador del
sistema; el permiso `REQUEST_INSTALL_PACKAGES` está en `permissions/custom_permissions` del preset.
La primera vez Android pide permitir "instalar apps desconocidas" **a Brilloria**. Si el
jugador pospone la instalación, el APK descargado se reutiliza; se borra cuando ya no es más nuevo
que la versión instalada. Igual con una descarga a medias (`update-<versión>.apk.part`).

## Publicar una versión

```bash
git tag -a v0.2.0 -m "Nuevo enemigo: arquero. Mejoras en la esquiva."
git push origin v0.2.0
```

El mensaje de la etiqueta se convierte en las notas de la release, y el juego las muestra en el aviso.
La versión sale de la etiqueta: el workflow sobrescribe `config/version` y `version/code`
(`versionCode = mayor·10000 + menor·100 + parche`, así que siempre crece).

Para probar la compilación sin publicar: *Actions → Android release → Run workflow*. Genera el APK,
el `.pck` y `update.json` como artefacto descargable, sin crear una release.

### Probar un parche en el ordenador

1. Exporta el parche desde una copia modificada del proyecto:
   `godot --headless --path <copia> --export-pack "Android" patch.pck`
2. Cópialo como `patch-0.9.0.pck` en la carpeta `updates` de los datos del juego
   (macOS: `~/Library/Application Support/Godot/app_userdata/Brilloria/updates/`).
3. Crea `state.json` junto a él:
   `{"version":"0.9.0","native_build":"dev","file":"patch-0.9.0.pck","size":<bytes>,"pending_boots":0}`
4. Arranca el proyecto: la consola muestra `Actualización: parche 0.9.0 aplicado…`.

## Instalar en el móvil

1. En el móvil, abre `https://github.com/jmblanco-dev/rpg-apk/releases/latest` y descarga `project-aether.apk`.
2. Ábrelo. La primera vez Android pedirá permiso para "instalar apps desconocidas" desde el navegador.
3. Las siguientes versiones se instalan desde el aviso del propio juego.

Quien tenga la v0.1.2 o anterior aún usa el aviso antiguo (abre el navegador). Al instalar la primera
versión con el sistema nuevo, las siguientes ya se descargan dentro del juego.

## Clave de firma (¡importante!)

- Android sólo acepta una actualización si el APK está firmado con **la misma clave** que la versión
  instalada. Si se pierde, no hay forma de actualizar: habría que desinstalar (perdiendo los datos).
- La clave está en `signing/` (ignorada por git) y en los secrets del repositorio:
  `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`.
- **Haz una copia de seguridad** de `signing/` en un sitio seguro fuera de este ordenador
  (gestor de contraseñas o almacenamiento cifrado).
- El identificador del paquete `com.projectaether.game` tampoco puede cambiar sin romper las actualizaciones.

## Alternativas descartadas (requieren código nativo)

| Opción | Cómo | Pros | Contras |
|---|---|---|---|
| Servicio en primer plano (plugin nativo) | Plugin Android (AAR) con un `Service` tipo `dataSync` y notificación; permisos `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_DATA_SYNC` y `POST_NOTIFICATIONS`. | Control total; el proceso del juego sigue vivo. | Cambia `export_presets.cfg` y el manifiesto → **APK nuevo** (reinstalar); build con Gradle; Android 14+ limita `dataSync` a 6 h/día y Google Play revisa su uso. |
| `WorkManager` (plugin nativo) | Trabajo en segundo plano con red garantizada. | Sobrevive a reinicios del móvil. | Mismo coste que el anterior (plugin + APK) y Android puede retrasarlo. |

## Limitaciones

- La API de GitHub sin autenticar permite 60 consultas por hora por IP: suficiente porque el juego
  sólo consulta una vez por sesión.
- Las versiones marcadas como *pre-release* no cuentan como "latest".
- Un parche se aplica al volver a abrir el juego: Android no permite reiniciar la app desde dentro.
- Google Play no permite descargar código fuera de la tienda. Si se publica allí, los parches `.pck`
  se sustituirán por las actualizaciones de Play (In-App Updates); el diálogo y la barra se reutilizan.
