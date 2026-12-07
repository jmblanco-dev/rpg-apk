# PROJECT AETHER — Publicar versiones y actualizaciones

## Cómo funciona

1. Subes una etiqueta `vX.Y.Z` a GitHub.
2. El workflow `.github/workflows/android-release.yml` compila el APK firmado en GitHub Actions
   (Godot 4.7.2 + plantillas oficiales + Android SDK del runner), ejecuta los tests y publica una
   **Release** con el archivo `project-aether.apk`.
3. Al abrir el juego en Android, `UpdateChecker` consulta
   `https://api.github.com/repos/jmblanco-dev/rpg-apk/releases/latest`. Si `tag_name` es mayor que
   la versión instalada, `UpdateDialog` muestra las novedades y el botón **Actualizar**, que abre la
   descarga del APK. Android pide confirmación para instalar encima de la versión actual.

## Publicar una versión

```bash
git tag -a v0.2.0 -m "Nuevo enemigo: arquero. Mejoras en la esquiva."
git push origin v0.2.0
```

El mensaje de la etiqueta se convierte en las notas de la release, y el juego las muestra en el aviso.
La versión sale de la etiqueta: el workflow sobrescribe `config/version` y `version/code`
(`versionCode = mayor·10000 + menor·100 + parche`, así que siempre crece).

Para probar la compilación sin publicar: *Actions → Android release → Run workflow*. Genera el APK
como artefacto descargable, sin crear una release.

## Instalar en el móvil

1. En el móvil, abre `https://github.com/jmblanco-dev/rpg-apk/releases/latest` y descarga `project-aether.apk`.
2. Ábrelo. La primera vez Android pedirá permiso para "instalar apps desconocidas" desde el navegador.
3. Las siguientes versiones se instalan desde el aviso del propio juego.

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
- Más adelante, con Google Play, las actualizaciones las gestionará la tienda.
