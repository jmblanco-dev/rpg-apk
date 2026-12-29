---
name: brilloria-environment-art
description: Aspecto del mundo de Brilloria - suelo, agua (río, estanque, cascada), vegetación, rocas, acantilados y decorado, niebla, luz y color de cada zona y paraje, sombras de nubes, rayos de luz, la Penumbra y la vuelta del color. Úsalo siempre que vayas a crear o retocar un escenario o el ambiente de una zona (scripts/world/, PropFactory, MeshBatcher, ForestDecor, ZoneAtmosphere, ZoneLight, WaterFX, ground.gdshader, water.gdshader), o cuando se pida «enriquecer la zona», «más vida», «que no se vea plano» o mejorar la «cascada», la «niebla» o la «luz». Para decidir dónde va cada cosa y por dónde se camina usa brilloria-level-design; para armas, prendas, enemigos y PNJ, brilloria-art; para efectos de combate, brilloria-vfx; para el coste en el móvil, brilloria-android-performance.
---

# El mundo de Brilloria

Fantasía luminosa, low-poly y *toon*. El mundo se construye por código al entrar en cada
lugar: no hay escenas de nivel que abrir en el editor. Lo que ve el jugador es lo que hacen
los constructores, así que se trabaja mirando capturas.

## Bucle: captura, cambio, captura

```bash
tools/godot_bg.sh --path . -s res://tools/preview/capture_place.gd -- <lugar> [x,z] [nombre] [opciones]
```

`<lugar>`: `plaza`, `forest`, `dunes`, `cave`, `temple`… (los de `StoryProgress.location()`).
Sale en `.preview/place_<nombre>.png`. Opciones para el escenario: `--far` (cámara más
alta, para ver un edificio entero), `--size AxB`, `--quality low|medium|high`,
`--fresh` (el Bosque todavía gris), `--restore` (la onda de color; con `--seq`, avanzando),
`--floor N`, `--walk` (huellas y hierba apartada) y `--breakdown` (cuánto pesa cada parte
de la escena). La cabecera del script las lista todas.

Una pieza suelta, con el mismo código que la dibuja en el juego:

```bash
PIECES=pine,bush tools/godot_bg.sh --path . -s res://tools/preview/render_preview.gd -- node res://tools/preview/forest_pieces.gd
```

Hay hojas iguales para el templo, los atajos, las secundarias y el cántaro
(`tools/preview/*_pieces.gd`, `region_extras.gd`); los valores de `PIECES` están en la
cabecera de cada script.

Fotografía antes, cambia, fotografía el mismo punto y enseña las dos al usuario.

## Cómo está hecho

- **Constructores** (`scripts/world/`): `ArenaBuilder` (la Plaza) → `ClearingBuilder` (el
  claro del prólogo) → `ForestBuilder` (región 1), por herencia; `DunesBuilder`; los
  interiores, en `scripts/region/*_builder.gd`. Son deterministas (`layout_seed`): de eso
  dependen las capturas repetibles y la comprobación del trazado.
- **Bosque por trozos:** 240 × 200 m en trozos de 16 m. `ForestBuilder` pone lo fijo
  (aldea, fogatas, cascada, río, puertas); `ForestDecor` genera lo que se repite (suelo,
  árboles, hierba, rocas) y `ChunkStreamer` lo engancha (`scripts/world/streaming/`,
  docs/STREAMING.md). `ForestDecor` corre en hilos: produce datos y mallas y deja el árbol
  de escena al hilo principal.
- **Lo que da vida entre sitios:** `ForestDressing`, `SideProps` y
  `scripts/region/forest_extras.gd`. Lo que depende de la partida (cofres, esquirlas,
  enemigos) lo pone `RegionDirector`, y el decorado le deja sitio con
  `ForestLayout.reserved_points`.
- **Piezas:** `PropFactory` (mallas redondeadas y cacheadas: `pine`, `dead_tree`, `crag`,
  `stump`, `reeds`, `giant_mushroom`, `painted`…). Para rellenar, `blob_lite`, `pebble` y
  `mound`: `blob` son 396 triángulos, y el doble con contorno.
- **Lotes:** la pieza de decorado que se queda quieta entra en `MeshBatcher` (un
  `MultiMesh` por malla y material, partido en celdas para que la cámara descarte; los
  lotes pequeños y quietos se funden en una malla por celda). Lo que se mece con el viento
  entra en el lote sin fundir: el viento toma la fase del origen de cada instancia. Nodo
  propio sólo para el agua y para lo que se mueve, se usa o se esconde (las compuertas y
  palancas del canal, una roca que se aparta).
- **Materiales:** `ToonMaterials.vertex_colored`, `terrain` y los de viento (`Sway.GRASS`,
  `Sway.FOLIAGE`); contorno de decorado de 2,4 px. El material del lugar se apaga con la
  Penumbra y recupera el color por focos (`penumbra.gdshaderinc`, hasta cuatro a la vez).

## Suelo, agua y luz

- **Suelo** (`ground.gdshader`): colores por píxel desde una máscara (R camino, G
  variación de hierba, B manchas oscuras, A exterior). Las sombras de nubes también las
  pinta este shader (`CloudShadows`).
- **Agua:** un solo material para todo (`WaterFX.material()`, `water.gdshader`) con `kind`
  por instancia: 0 estanque, 1 canal, 2 cascada, 3 río. La profundidad se deduce de la
  distancia a la orilla, sin leer pantalla ni profundidad. Espuma de obstáculos y ondas
  van por `WaterFX` y se quitan en calidad Baja (`apply_quality`). La textura de espuma se
  regenera con `tools/textures/make_water_foam.gd`. Pruebas: `tests/test_water.gd`.
- **Luz de cada lugar:** `ZoneAtmosphere.ZONES` (sol, luz ambiente, contraste, saturación,
  brillo, niebla, nubes y la gradación `shade` / `light`).
- **Luz de cada paraje del Bosque y de cada momento** (Penumbra, jefe, victoria):
  `ZoneLight.LOOKS`. La gradación es lo que más se nota: el sombreado toon apenas usa la
  luz ambiente.
- **La atmósfera sólo cambia valores del `Environment` y del sol que ya existen** en
  `scenes/main/main.tscn`: coste cero. Un efecto de pantalla nuevo (oclusión ambiental,
  niebla volumétrica, profundidad de campo) es una decisión de rendimiento: consulta
  brilloria-android-performance y pregunta al usuario.
- **Niebla por profundidad** entre 30 y 44 m (la cámara está a 30 m del foco): tiñe lo de
  arriba de la pantalla y deja limpio al héroe. El fondo toma el color de la niebla y el
  borde del mapa se funde con él.
- **Un solo sol con sombras.** Las luces puntuales (fogatas, cofres, cristales) son pocas
  y sin sombra.
- Saturación, brillo y fuerza del sol los anima `RestoreWave` al volver el color;
  `ZoneLight` trabaja sólo con colores, luz ambiente y contraste.
- **Ambiente alrededor de la cámara**, no repartido por el mapa: `AmbientDrift` (hojas,
  ceniza, brasas) y `LightShafts` (rayos de luz, sólo en calidad Alta).

## Leer desde la cámara

- La cámara mira desde +X+Z. Lo alto (acantilados, cascada, templo) va en los lados
  lejanos (−X, −Z), donde no tapa el camino. Si algo tapa al héroe se ve su silueta
  (`hero_silhouette.gdshader`); aun así, deja despejado donde se combate.
- Fondo verde medio (0.3, 0.52, 0.3): lo importante se separa con otro valor u otro tono.
- Cada subzona tiene piezas y tono propios (`ForestLayout.style_at`, `ZoneLight.LOOKS`):
  al enriquecer una, refuerza lo suyo.
- La Penumbra y la vuelta del color cuentan la historia (docs/STORY.md §7): mira cada
  cambio en gris (`--fresh`) y en color.

## Calidad gráfica

`GraphicsSettings.decor_scale()` coloca el 60 / 80 / 100 % de la hierba, las flores y los
adornos, y las sombras de nubes salen en Media y Alta. Un adorno nuevo respeta esa escala,
y el sitio se sostiene también sin él.

## Antes de terminar

- [ ] Captura de antes y de después del mismo punto, comparadas y enseñadas.
- [ ] Visto en gris y en color; en calidad Baja si añadiste adorno.
- [ ] `--breakdown` del encuadre contra el presupuesto (brilloria-android-performance).
- [ ] `tests/run_tests.gd` (cubre `test_forest_layout`, `test_streaming`, `test_water` y
      `test_performance`) y la prueba del juego.
- [ ] Pieza nueva apuntada en su tabla de docs/ASSETS.md; cambio de mapa, en
      docs/REGION1.md.
