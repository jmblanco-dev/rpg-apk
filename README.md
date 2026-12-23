# PROJECT AETHER

RPG de acción de fantasía medieval para Android, hecho con Godot 4.7 (GDScript, renderizador Mobile).
Estado: **MVP jugable**, una arena de combate con un caballero, slimes y hongos lanzaesporas.

## Ejecutar

1. Abre Godot 4.7 → *Importar* → elige `project.godot`.
2. Pulsa **F5**.

Controles en PC: **WASD/flechas** para moverte, **J/Enter** para atacar (mantener = seguir atacando),
**Espacio/Shift** para rodar, **E** habilidad secundaria, **Q/R** habilidad principal, **C/Tab** ficha,
**Esc/M** menú, **F** interactuar.
Mando: A atacar, B rodar, X secundaria, RB principal, Y ficha, Start menú, LB interactuar. También funciona el joystick táctil
con el ratón (clic y arrastrar en la mitad izquierda). Al pulsar atacar, el golpe se orienta solo
hacia el enemigo más cercano a tu alcance.

Desde terminal (macOS):

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path .
```

## Tests

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --import
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . -s res://tests/run_tests.gd
/Applications/Godot.app/Contents/MacOS/Godot --headless --fixed-fps 60 --path . -s res://tests/smoke_main.gd
```

El smoke con `--fixed-fps 60` avanza el juego fotograma a fotograma sin esperar al reloj:
unos 30 s en vez de 4,5 min, con el mismo resultado (sin la opción también pasa).

- `run_tests.gd`: armas (fusión, mejora, pasivas, habilidades, tipos de daño), actualizaciones, progresión del
  héroe (nombre, XP, atributos, talentos) y guardado.
- `smoke_main.gd`: creación del héroe, escena de juego, enemigos, esquiva, XP, ficha y talentos,
  guardado y recarga, derrota y reinicio. Usa una carpeta de guardado aparte (`user://tests`).

Abrir la ficha del héroe: tocar el retrato (o el menú ≡), o pulsar **C** / **Tab** (en mando, **Y**).
La partida se guarda en `user://save/profile.json`. Para empezar de cero, borra esa carpeta.

Captura de vídeo con piloto automático (genera PNG + WAV):

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path . --write-movie /tmp/aether/f.png --fixed-fps 30 --quit-after 300 -- --demo
```

## Instalar en Android

Descarga `project-aether.apk` desde [la última release](https://github.com/jmblanco-dev/rpg-apk/releases/latest).
El juego avisa de nuevas versiones al arrancar. Cómo publicar una versión: [docs/RELEASES.md](docs/RELEASES.md).

## Documentación

- [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md): estructura, componentes, sistema de armas y decisiones técnicas.
- [docs/CHARACTER.md](docs/CHARACTER.md): creación del héroe, nivel, atributos, talentos y guardado.
- [docs/TALENTS.md](docs/TALENTS.md): sendas de talentos, estados de los enemigos y diseño de las habilidades por clase.
- [docs/WEAPONS.md](docs/WEAPONS.md): las armas, sus pasivas y habilidades, y la fórmula de daño.
- [docs/HUD.md](docs/HUD.md): el HUD de exploración y combate, sus componentes y cómo ampliarlo.
- [docs/ROADMAP.md](docs/ROADMAP.md): etapas del MVP y siguientes pasos.
- [docs/ASSETS.md](docs/ASSETS.md): recursos gráficos necesarios, fuentes y licencias.
