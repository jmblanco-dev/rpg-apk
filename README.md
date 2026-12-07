# PROJECT AETHER

RPG de acción de fantasía medieval para Android, hecho con Godot 4.7 (GDScript, renderizador Mobile).
Estado: **MVP jugable**, una arena de combate con un caballero y slimes.

## Ejecutar

1. Abre Godot 4.7 → *Importar* → elige `project.godot`.
2. Pulsa **F5**.

Controles en PC: **WASD/flechas** para moverte, **Espacio/Shift** para esquivar. También funciona el
joystick táctil con el ratón (clic y arrastrar en la mitad izquierda) y un mando.
El ataque básico es automático contra el enemigo más cercano a tu alcance.

Desde terminal (macOS):

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path .
```

## Tests

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --import
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . -s res://tests/run_tests.gd
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . -s res://tests/smoke_main.gd
```

- `run_tests.gd`: reglas de fusión y progresión de armas (20 casos).
- `smoke_main.gd`: carga la escena de juego, aparecen enemigos, esquiva, derrota y reinicio.

Captura de vídeo con piloto automático (genera PNG + WAV):

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path . --write-movie /tmp/aether/f.png --fixed-fps 30 --quit-after 300 -- --demo
```

## Instalar en Android

Descarga `project-aether.apk` desde [la última release](https://github.com/jmblanco-dev/rpg-apk/releases/latest).
El juego avisa de nuevas versiones al arrancar. Cómo publicar una versión: [docs/RELEASES.md](docs/RELEASES.md).

## Documentación

- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md): estructura, componentes, sistema de armas y decisiones técnicas.
- [docs/ROADMAP.md](docs/ROADMAP.md): etapas del MVP y siguientes pasos.
- [docs/ASSETS.md](docs/ASSETS.md): recursos gráficos necesarios, fuentes y licencias.
