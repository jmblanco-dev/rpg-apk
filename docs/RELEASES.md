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
(cancelable, con reintento). Toda descarga se verifica (tamaño y SHA-256) antes de usarse.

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
que la versión instalada.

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

## Limitaciones

- La API de GitHub sin autenticar permite 60 consultas por hora por IP: suficiente porque el juego
  sólo consulta una vez por sesión.
- Las versiones marcadas como *pre-release* no cuentan como "latest".
- Un parche se aplica al volver a abrir el juego: Android no permite reiniciar la app desde dentro.
- Google Play no permite descargar código fuera de la tienda. Si se publica allí, los parches `.pck`
  se sustituirán por las actualizaciones de Play (In-App Updates); el diálogo y la barra se reutilizan.
