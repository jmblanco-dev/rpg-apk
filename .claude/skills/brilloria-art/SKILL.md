---
name: brilloria-art
description: Guía de estilo y bucle de trabajo para diseñar o retocar lo que tiene silueta propia en Brilloria (Project Aether, Godot) - el héroe, armas, prendas y armaduras, adornos de conjunto, enemigos, jefes y PNJ, con sus colores y materiales. Úsalo siempre que vayas a crear o cambiar uno de ellos (scripts/visuals/, HeroModel, Wardrobe, ToonMaterials, resources/weapons, resources/items/armor, resources/enemies, tools/sculta/), aunque no se diga «diseño» ni «arte». Para el escenario (suelo, agua, vegetación, rocas, luz de la zona) usa brilloria-environment-art; para partículas, tajos y brillos de habilidad, brilloria-vfx; para pantallas e iconos de interfaz, brilloria-ui-ux; para el coste en el móvil, brilloria-android-performance.
---

# Arte de Brilloria

Fantasía medieval luminosa, low-poly y *toon*, vista desde una cámara isométrica alta en un
móvil Android. Todo lo que diseñes tiene que leerse en una silueta de unos 100 px.

## Bucle de trabajo: nunca diseñes a ciegas

1. Antes de tocar nada, fotografía lo que existe (sirve de referencia):
   ```bash
   tools/godot_bg.sh --path . -s res://tools/preview/render_preview.gd -- <qué> [id] [opciones]
   ```
   `<qué>`: `hero [aspecto]`, `weapon <variant_id|all>`, `armor <id,id…>`, `enemy <id|all>`,
   `npc <id|all>` (bram, rama, pip, sefi, brezo, tilo, cano, tamsa),
   `node <res://….gd|.tscn|.glb>` (un modelo nuevo antes de meterlo en una escena).
   Opciones: `--weapon`, `--armor`,
   `--quality 0-5`, `--anim <clip>`, `--time <s>`, `--female`, `--look <aspecto>`, `--leader`
   (enemigo como jefe de grupo), `--cell <px>`, `--out <carpeta>`; la cabecera del script las
   lista todas.
   Sin `--headless` (no dibujaría). `tools/godot_bg.sh` es el binario de Godot en segundo
   plano: la ventana se abre minimizada y no quita el foco a quien esté usando el Mac.
2. Lee el PNG con Read (`.preview/<nombre>.png`). Fila 1: frente, 3/4, perfil, espalda y
   la **isométrica del juego a tamaño real** en un móvil 1080p. Con `weapon`, fila 2: el
   arma sola desde los mismos ángulos más una vista cenital.
3. Cambia el código, vuelve a fotografiar y compara. Repite hasta que la viñeta isométrica
   se lea bien: es la que ve el jugador. Las otras sirven para ver errores de forma.
4. Revisa la línea de coste que imprime (`triángulos · mallas · materiales · alto`) contra
   el presupuesto de abajo.
5. Enseña al usuario la hoja final (SendUserFile) antes de dar el trabajo por hecho.

## Cómo se construye cada cosa

- **Armas**: piezas primitivas en `HeroModel._build_<estilo>()` (`scripts/visuals/hero_model.gd`),
  una función por `WeaponData.Style`. La empuñadura está en el origen del pivote y la hoja
  sale hacia **−Y**. Las partes que brillan con la calidad van a `_blade_parts`. Los colores
  salen del recurso (`blade_color`, `accent_color`, `slash_color` en `resources/weapons/*.tres`):
  una variante nueva del mismo estilo suele ser sólo un `.tres` con otros colores. Si cambias
  la longitud de la hoja, ajusta también `get_trail_segments()`.
- **Iconos de arma**: salen del modelo (`tools/preview/render_weapon_icons.gd`, v0.70.0).
  Tras crear o cambiar un arma, vuelve a sacarlos y `--import` (pasos en `docs/ASSETS.md`).
- **Armas con forma propia** (hojas curvas, púas, guardas con forma): **en Sculta**, por
  script: copia `tools/sculta/plantilla.sculta` a `tools/sculta/<id>.sculta` y construye con
  `sh tools/sculta/build.sh <id>` → `assets/weapons/<id>.glb`, asignado en `WeaponData.model`.
  Piezas con nombre de papel (`Blade`, `Core`, `Gem`, `Guard`, `Pommel`, `Grip`, `Gold`,
  `Haft`: `HeroModel.MODEL_ROLES`), `| flat()`, unos 300 triángulos por pieza de mano. Lee
  `.preview/sculta_<id>.png` y luego `render_preview -- weapon <variante>`. Los pasos, en
  `docs/ASSETS.md` («Armas hechas en Sculta»). Las cuatro armas de Blender
  (`tools/blender/`) se quedan allí; sólo se tocan con Blender.
  Criterio: si sólo cambian colores o proporciones, código; si necesita una forma que las
  primitivas no dan, Sculta.
- **Armaduras y prendas**: no se modelan. Son piezas de los personajes KayKit
  (`Wardrobe.LOOKS`, esqueleto `Rig_Medium`) teñidas con `ArmorData.dye` (el alfa es la
  fuerza del tinte; la piel no se tiñe). Una prenda nueva = `.tres` en
  `resources/items/armor/` con un `look` existente y un `dye` propio. Un aspecto nuevo de
  verdad necesita mallas con *skin* sobre `Rig_Medium`: no se hace con primitivas.
  Collar y anillo los dibuja `HeroModel._add_trinkets()`.
- **Adornos de conjunto avanzado** (v1.0): la silueta propia de un conjunto la da un adorno
  rígido colgado de un hueso, hecho en Sculta (`sh tools/sculta/build.sh <id> armor` →
  `assets/armor/<id>.glb`, nombrado en `ArmorData.ornament`). Sólo en casco y pechera. Cada
  pieza se pinta por el prefijo de su nombre (`Base`, `Dark`, `Trim`, `Glow`, `Leaf`,
  `Gold`) y los dos adornos de un conjunto suman como mucho 600 triángulos
  (`tests/test_advanced_sets.gd`). Ejes, medidas y prefijos, en docs/ASSETS.md («Adornos de
  armadura hechos en Sculta»).
  Las de **conjunto** van a dos tonos: `ArmorData.trim` (ribete: cuero, correas y capa),
  `glow` (el ribete brilla; sólo conjuntos avanzados), `true_dye` (el tinte sale del color
  exacto) y `cape`. Para darles **silueta propia**, un adorno rígido en casco o pechera
  (`ArmorData.ornament`): `tools/sculta/<id>.sculta` con piezas `Base`, `Dark`, `Trim`,
  `Glow`, `Leaf` o `Gold`, `sh tools/sculta/build.sh <id> armor` → `assets/armor/<id>.glb`
  (≤ 600 triángulos entre los dos adornos de un conjunto). Los colores se escriben en
  `tools/items/make_armor.gd` (`WEAR`), no en el `.tres`. Pasos en `docs/ASSETS.md`.
- **Enemigos**: escena `scenes/enemies/<id>.tscn` con un nodo `Model` cuyo script
  (`scripts/visuals/*_model.gd`) cumple el contrato `apply_data(EnemyData)`,
  `get_meshes()`, `flash(color, duración)` y `set_overlay(material)`. Colores en
  `EnemyData.body_color` / `accent_color`; tamaño en `model_scale`. Si es una variante,
  reutiliza un modelo con `shape` (`BeastModel.Shape`) o con otros colores antes de crear
  uno nuevo. Al acabar de montarlo, funde las piezas como hace `BeastModel`
  (`ModelMerger.whole`): una sola malla con el color, el brillo y el contorno de cada pieza
  en el vértice. Los materiales que el modelo cambia durante la pelea (el brillo de un
  jefe) se pasan en `live` y quedan aparte.
  Las piezas pegadas de un mismo volumen (una hoja y su punta) hazlas en una malla: las
  caras de la unión asoman en el contorno como una raya. Lo exige `tests/test_performance.gd`.
- **PNJ**: `scripts/visuals/*_model.gd`. El escenario (`scripts/world/`, `PropFactory`) es
  cosa de brilloria-environment-art.

Para todos: mira hacia **+Z** y tiene el pivote en el suelo (escalar en Y aplasta sin
hundir). Las piezas se colocan con un `_part(...)` local, con `cast_shadow = OFF`. Bajo
cada criatura va `ToonMaterials.make_blob_shadow(radio)`.

En PNJ y muñecos, `_part` no crea un `MeshInstance3D` por pieza: las añade a un
`MergedParts`, que al final las junta en dos mallas (con contorno y sin él). Cada pieza
suelta costaba una llamada de dibujo y otra su contorno. Lo que se mueve por su cuenta
(un brazo, las orejas) lleva su propio `MergedParts` colgado del nodo que se mueve; lo que
cambia de material (un farol que se enciende, brillo de latón) va aparte.

## Materiales: sólo ToonMaterials

Nunca un `StandardMaterial3D` suelto en un personaje: se rompe el estilo y la caché.

| Uso | Llamada |
|---|---|
| Pieza normal | `ToonMaterials.toon(color, rim=0.3, outlined, emission, energy, gloss)` |
| Metal o dorado | `toon(color, 0.4, true, Color.BLACK, 1.0, 0.5–0.6)` (más `gloss`) |
| Gema, núcleo o Éter que brilla | `toon(color, 0.5, true, color, 0.6–1.0, 0.7)` (emisión del mismo color) |
| Detalles pequeños (correas, cruces, pupilas) | `outlined = false`: el contorno los emborrona |
| Ojos y brillos | `ToonMaterials.unshaded(color)` |
| Mallas KayKit | `toon_textured(textura, 0.3, true, tinte, dye)` |

Contorno: `OUTLINE_COLOR` (0.14, 0.08, 0.1), 3,4 px en personajes y 2,4 px en objetos.
Los materiales se cachean por parámetros: reutiliza colores exactos, no variaciones de ±0,01.

## Paleta y lectura

- Fondo de juego verde medio (0.3, 0.52, 0.3). Evita verdes medios en siluetas importantes:
  se pierden contra el suelo. Los enemigos del bosque usan verdes más claros o saturados
  con un acento cálido.
- Calidad (`WeaponQuality._COLORS`): común gris, poco común verde, rara azul, épica violeta,
  legendaria naranja, mítica rosa-rojo. Ese color es sólo el brillo de la hoja y el marco del
  icono: no pintes la pieza entera de ese color.
- Oro de acento (1.0, 0.78, 0.3), cuero (0.42, 0.27, 0.18), metal (0.78, 0.82, 0.9).
- Valores claros contra oscuros: cada pieza grande necesita una vecina de otro valor.
- Desde la cámara alta (−48°) los objetos verticales y planos se ven de canto. Inclínalos
  hacia la cámara (`BOW_CANT` del arco) o dales grosor.
- Exagera: cabezas, hojas, cabezales y gemas grandes. Lo que mide menos de ~0,05 m no se
  ve en la isométrica.

## Presupuesto (gama media Android, docs/ASSETS.md)

- Enemigo: ≤ 1 500 triángulos. Héroe: ≤ 3 000, que el personaje KayKit ya supera: en la
  hoja de vista previa mide entre 6 350 y 9 900 según el conjunto, y en el juego se cambia
  por una versión ligera (`HeroModel.lite_mesh`, docs/AUDIT_V1.md §28). Que no suba.
  Escena: ≤ 100 000 triángulos y ≤ 150 llamadas de dibujo. Cómo medirlo dentro del juego:
  brilloria-android-performance.
- Primitivas con pocos segmentos: cilindros de 6–8, esferas de 8–14 y cápsulas de 8–16
  `radial_segments`. Sólo lo grande y curvo lleva más.
- Cada malla es al menos una llamada de dibujo y su contorno otra: mejor menos piezas
  grandes que muchas pequeñas.

## Originalidad y licencias

Diseños propios: nada que copie personajes, armas o el aspecto de un juego existente.
Recursos externos sólo CC0 u OFL, con su licencia junto al archivo y una línea en
`docs/ASSETS.md`.

## Antes de terminar

- [ ] Hoja de vista previa nueva revisada, también la viñeta isométrica.
- [ ] Coste dentro del presupuesto.
- [ ] Tests: `Godot --headless --path . -s res://tests/run_tests.gd` (y `smoke_main.gd`
      si tocaste HeroModel, Wardrobe o un enemigo).
- [ ] Documentación al día si cambió algo descrito (`docs/WEAPONS.md`, `docs/EQUIPMENT.md`,
      `docs/ASSETS.md`).
