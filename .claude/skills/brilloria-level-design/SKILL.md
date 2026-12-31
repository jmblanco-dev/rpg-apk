---
name: brilloria-level-design
description: Trazado y recorrido de las regiones de Brilloria - por dónde se camina y dónde va cada cosa (caminos, río y cruces, acantilados, lomas con escalera, atajos, fogatas, campamentos, cofres, esquirlas, secretos, puertas e interiores), verticalidad, navegación (flecha de objetivo, minimapa, mapa) y ritmo (dificultad, experiencia, oro y duración). Úsalo siempre que vayas a mover, añadir o quitar algo del mapa, diseñar una zona nueva o un sitio elevado, o cuando el jugador «se pierde», el recorrido «se hace largo» o en un sitio «no hay nada que hacer» (RegionOne, ForestLayout, Terrace, RegionEncounters, tools/region/). Para el aspecto del lugar (piezas, agua, luz) usa brilloria-environment-art; para las pantallas del mapa y el HUD, brilloria-ui-ux.
---

# Trazado de Brilloria

El diseño de la región 1, sus tablas y el porqué de cada decisión están en docs/REGION1.md.
Léelo antes de proponer nada; aquí va el método y lo que ese documento no dice.

## Dónde viven los datos

- **`RegionOne`** (`scripts/region/region_one.gd`) es la única fuente de posiciones:
  lugares, subzonas, fogatas, cofres, esquirlas, semillas, campamentos y niveles. Los
  constructores dibujan desde ahí, y el HUD y los mapas leen de ahí.
- **`ForestLayout`** (`scripts/region/forest_layout.gd`) es el trazado: caminos, río y
  cruces, acantilados, raíces, zarzas, atajos y lomas. Son datos y funciones puras, porque
  lo usan a la vez el constructor, los hilos que generan los trozos, el minimapa, el mapa
  grande y los tests.
- Lo que depende de la partida lo coloca `RegionDirector`. Encuentros hechos a mano:
  `RegionEncounters`. Pasos del cántaro: `SapSpots`. Secundarias: `SideQuests`. Templo:
  `TempleLayout` y `TempleRooms` (celdas columna, fila); el nivel de la savia, sus
  estanques, compuertas y brotes, en `TempleSap` (lo recorre `tools/region/temple_check.gd`).

## Convenciones

- La cámara mira desde +X+Z: avanzar hacia −X−Z es subir por la pantalla. La llegada está
  en la esquina cercana (+X+Z); lo alto y lo final, en la lejana.
- Exterior continuo (240 × 200 m) e interiores con carga propia. El templo, un piso por
  carga: así cabe en la memoria del móvil y los puzzles no se estorban.
- Los ids de fogatas, cofres, esquirlas y banderas son estables: los usan la historia y
  los tests. Lo nuevo lleva id nuevo.
- Campamentos fijos (`RegionOne.CAMPS`); vuelven al descansar en una fogata o al morir.
- Una fogata de viaje por subzona, y una sola misión seguida que guía la flecha.
- La revelación global de la historia avanza a su ritmo (docs/STORY.md §5): el trazado y
  los textos de una región cuentan sólo lo suyo.

## Verticalidad

Conviven dos recursos; mira cuál usa el sitio antes de tocarlo.

**Alturas reales** (`Ground`, `Terrace`, `TerraceBuilder`, `Ladder`): lomas, cornisas,
gradas y mesetas. En el bosque, las mesetas son datos (`ForestLayout.PLATEAUS`): el suelo de
los trozos sube en ellas y el decorado va arriba.

- **Sólo se pelea en el mismo nivel** (`Ground.same_level`): ni golpe, ni habilidad, ni
  proyectil, ni apuntado entre dos alturas, para el héroe y para los enemigos.
- **Escalinata** (`add_stairs`): se sube andando y los enemigos también. Úsala donde quieras
  combate arriba (una zona entera, un campamento). Cada una, al pie de un camino.
- **Escala** (`add_ladder`): con el botón de acción; ningún enemigo la usa y quien te
  perseguía se rinde. Úsala para sitios tranquilos: un mirador, un cofre, un secreto.
- **Escala de cuerda** (`add_ladder(..., true, id)`): atajo de un solo sentido hasta que se
  suelta desde arriba; después queda puesta.
- Una pieza baja sobre la que haya paso mide más de `Ground.LEVEL_GAP` (hoy, 1,2 m).
- El suelo tiene una sola altura por punto: no se pasa por debajo de un puente ni de una
  cornisa. Una ruta alta no puede cruzar un camino.
- Dos piezas del mismo alto se unen con un hueco (`openings`) en cada una.
- Lo que se dibuja a ras de suelo se coloca con `Ground.on(punto, alto)`.
- Las cubren `tests/test_ground.gd` y, en el juego, `tools/region/heights_check.gd`.

**Niveles en el mismo plano** (la cueva): galería alta y cámara honda separadas por paredes
y una sima, y se cambia de nivel trepando por raíces con un fundido. Es la decisión
«Verticalidad sin alturas reales» de docs/REGION1.md (v0.49.0), anterior a `Ground`.

## Lo que comprueba la máquina

`tools/region/layout_check.gd` recorre el mapa en una rejilla de 1 m desde el portal (lo
ejecuta `tests/test_forest_layout.gd`):

- Todo lo que importa se alcanza andando sin cruzar río, acantilados ni raíces, **con los
  atajos cerrados**.
- Cada atajo ahorra al menos 40 m, se abre sólo desde su lado bueno y abierto une sus dos
  lados.
- Lo que guarda un paso del cántaro sólo se alcanza con su raíz; su semillero, sin ella.
- Ningún camino atraviesa un obstáculo.

Saca la planta antes y después de cambiar el trazado:

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . -s res://tools/region/layout_map.gd -- --out .preview/layout.png
```

El suelo que no se alcanza sale teñido de rojo y la salida acaba en «Problemas: N» (0 si
se llega a todo). Los puntos rojos son campamentos, no fallos; los naranjas, fogatas; los
verdes, higueras; los rosas, esquirlas; los amarillos, cofres; los blancos, lo demás.

## Ritmo: cada cosa nueva mueve las cuentas

| Cuenta | Herramienta | Lo que exigen los tests |
|---|---|---|
| Experiencia por tramos | `tools/region/xp_budget.gd` | nivel 8–9 al salir del bosque y 10–12 al acabar la región |
| Duración | `tools/region/time_budget.gd` | entre 2 h y 4 h 30 min toda la región (v1.2: hoy 4 h 12 min) |
| Oro que entra y en qué se va | `tools/region/gold_budget.gd -- [pasadas]` | informe |
| Dificultad de cada campamento | `tools/balance/camp_bot.gd` | informe |
| Jefes | `tools/balance/boss_duel.gd` | informe |

La cabecera de cada script dice su comando. Un campamento, un cofre, una misión o un
atajo nuevos cambian esas cifras: vuelve a pasar las herramientas y pon al día las tablas
de docs/REGION1.md.

## Navegación

- **Flecha de objetivo** (`ObjectiveArrow`): apunta al paso de la misión seguida; si está
  en otro lugar, a la puerta que lleva allí (en la cueva, a la raíz por la que se cambia
  de nivel). Se oculta a menos de 4 m. En el templo no sale: es una mazmorra de enigmas
  que se recorre con su mapa y su brújula, así que allí la sala guía sola (luz, forma,
  puertas).
- **Marcas:** un `MinimapMarker` hijo del objeto, con su `kind`. Esquirlas y cofres
  escondidos aparecen al pasar cerca; los secretos no se marcan.
- **Sin misión en curso**, el objetivo de pantalla lo decide `Main.idle_objective()`.
- Para ver el mapa grande con tu cambio: `capture_place.gd -- forest x,z nombre --map`.

## Antes de terminar

- [ ] Planta (`layout_map`) de antes y de después, y captura del sitio con
      `capture_place.gd`, enseñadas al usuario.
- [ ] Si tocaste alturas: `tools/region/heights_check.gd` en verde.
- [ ] `tests/run_tests.gd` (cubre `test_forest_layout`, `test_region`, `test_ground`,
      `test_story` y `test_world_regions`) y la prueba del juego.
- [ ] Cuentas de experiencia, duración y oro pasadas de nuevo si añadiste o quitaste
      contenido.
- [ ] docs/REGION1.md al día: tabla del mapa, atajos, campamentos y cifras.
