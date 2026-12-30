# BRILLORIA — Recursos gráficos

## Estado actual

- **Héroe:** personajes **KayKit Adventurers 2.0** y animaciones **KayKit Character Animations 1.1**
  (Kay Lousberg, www.kaylousberg.com), licencia **CC0**. Las licencias originales están en
  `assets/characters/kaykit/LICENSE_*.txt`. La atribución no es obligatoria; la damos igualmente.
- **Armas, enemigos y escenario:** generados por código (`scripts/visuals/`, `scripts/world/`):
  primitivas low-poly, material *toon* con borde (*rim*) y contorno.
- **Armas con forma propia** (diseño propio): modeladas **por script**. Las nuevas, en
  Sculta: `tools/sculta/<id>.sculta` → `assets/weapons/<id>.glb`. Las cuatro avanzadas de la
  v0.64.1 siguen en Blender (`tools/blender/<id>.py`): Colmillos de gel, Égida real (con su
  escudo, `<id>_shield.glb`), Cuchilla del Rey y Cetro gelatinoso.
- **Adornos de armadura** (diseño propio, v1.0): el casco y la pechera de los conjuntos
  avanzados llevan un adorno rígido hecho en Sculta (`assets/armor/<id>.glb`). Abajo.

## Armas hechas en Sculta (las nuevas)

[Sculta](https://github.com/wrong-nebula/sculta) es un modelador sin ventana, de código
abierto (GPL-3.0; la licencia es del programa, no de los modelos que salen de él). El modelo
sale de un script en su lenguaje (Sculta-Pipe), versionado junto al `.glb`:

```
cp tools/sculta/plantilla.sculta tools/sculta/<id>.sculta   # y se edita
sh tools/sculta/build.sh <id>
```

- `build.sh` usa la versión fijada (`sculta-3d@0.4.7`, por `npx`; sólo hace falta Node). En
  `--strict`, si una pieza no sale cerrada no escribe nada. Deja el `.glb`, reimporta en Godot
  y guarda el render de 4 vistas de Sculta en `.preview/sculta_<id>.png`. Unos 5 s en total.
- Ejes y nombres como en Blender (abajo): Z arriba, la empuñadura en el origen y la hoja hacia
  −Z; cada pieza es una variable con el nombre de su papel (`Blade`, `Core`, `Gem`, `Guard`,
  `Pommel`, `Grip`, `Gold`, `Haft`). Las variables que empiezan por `_` no se exportan (piezas
  de ayuda para unir con `union([...])`).
- `cyl` y `cone` van centrados en `at=`, `rot=` en grados, `| flat()` para caras planas.
  `loft` toma secciones a z constante; para inclinar una punta, `deform("lattice", ...)` (lo
  hace la plantilla). Referencia: `npx -y -p sculta-3d@0.4.7 sculta spec`.
- La plantilla es la Cuchilla del Rey rehecha en Sculta: comparada en `render_preview` con la
  de Blender, sale igual (30 triángulos más). Se asigna y se comprueba como abajo.

## Adornos de armadura hechos en Sculta (v1.0)

Las prendas no se modelan (son piezas KayKit teñidas), pero un conjunto avanzado necesita una
silueta propia. La da un **adorno rígido** colgado de un hueso, sin *skin*:

```
sh tools/sculta/build.sh <id> armor      # → assets/armor/<id>.glb
```

- `ArmorData.ornament` nombra el `.glb`. Sólo lo llevan casco (hueso `head`) y pechera (hueso
  `chest`): `HeroModel.ORNAMENT_BONES`. El origen del modelo es el del hueso.
- Ejes de Sculta: Z arriba, y el frente del héroe mira a **−Y** (Sculta (x, y, z) → Godot
  (x, z, −y)). Medidas útiles en el espacio del hueso del pecho (Godot): hombros en
  (±0,21, 0,13, 0), cabeza en (0, 0,27, 0). Los cascos llegan a y ≈ 1,16 sobre el hueso de la
  cabeza (el sombrero de mago, a 1,41).
- Cada pieza se pinta **por el prefijo de su nombre**, así el mismo modelo sirve aunque cambien
  los colores del conjunto:

  | Prefijo | Color |
  |---|---|
  | `Base` | El tinte de la prenda (`ArmorData.dye`) |
  | `Dark` | El tinte, oscurecido |
  | `Trim` | El ribete (`ArmorData.trim`) |
  | `Glow` | El ribete, con luz propia y sin contorno (puntas, cristales, brasas) |
  | `Leaf` | Verde hoja claro (`HeroModel.ORNAMENT_LEAF`) |
  | `Gold` | Oro de acento |

- **Piezas sueltas, no `union`**: unir barridos que se cruzan triplica los triángulos. En Godot,
  `ModelMerger` funde todas las piezas opacas del adorno en **una malla** (color por vértice) y
  las `Glow` en otra: dos mallas por adorno. Las opacas comparten borde y brillo para poder
  fundirse.
- Presupuesto: los dos adornos de un conjunto, ≤ 600 triángulos (lo comprueba
  `tests/test_advanced_sets.gd`, junto con que toda pieza tenga un prefijo conocido).
- Los diez del Bosque: `antler_crown` / `antler_mantle` (cornamenta y hombreras de asta),
  `cinder_horns` / `cinder_mantle` (cuernos y púas de brasa), `bark_crest` / `bark_mantle`
  (cresta y hombros de hojas), `sap_crown` / `sap_mantle` (corona flotante y cristales de
  ámbar), `moss_crown` / `moss_mantle` (plumas y una hombrera con musgo y setas).

### Dos tonos, brillo y aura (`toon.gdshader`, `Wardrobe`, `HeroModel`)

- **Ribete** (`ArmorData.trim`, uniforme `trim` del sombreador): las zonas de acento de la
  textura KayKit (cuero y telas cálidas: mucho rojo, poco verde y menos azul; y el azul puro
  del explorador) toman el color del ribete en vez del tinte. La piel no se toca.
- **Brillo** (`ArmorData.glow` → `trim_glow`): el ribete emite, con un latido lento. Sólo en
  los conjuntos avanzados.
- **Tinte exacto** (`ArmorData.true_dye` → `dye_ref`): el tinte clásico conserva la
  luminosidad de la textura, así que un tinte claro sobre una prenda oscura salía oscuro. Con
  `dye_ref` (la luminosidad media de la prenda, `Wardrobe.DYE_REFERENCE` por personaje) el
  color sale como se escribe y la textura sólo aporta el sombreado. Las prendas anteriores a
  v1.0 siguen con el tinte clásico.
- **Capa** (`ArmorData.cape`): la capa entera va de un color, el del ribete si la pieza no
  dice otro. Es lo que más se ve desde la cámara.
- **Aura** (`set_aura.gdshader`, `HeroModel._add_aura`): con las seis piezas de un conjunto
  avanzado (`Wardrobe.AURA` en el atuendo), un anillo aditivo en el suelo y diez motas del
  color del conjunto. Dos llamadas de dibujo.
- Coste medido en `render_preview` (héroe entero, arma incluida): Guardia de Asta 6 774
  triángulos y 20 mallas (16 sin adornos ni aura); Ceniza Viva 7 782 / 16; Acecho de Corteza
  8 292 / 24; Manto de Savia 6 438 / 17; Senda del Musgo 9 745 / 19. Los estándar, 6 350–9 900
  y 12–15 mallas: lo que pesa es el personaje KayKit, no los adornos.

## Armas hechas en Blender (las de la v0.64.1)

Para lo que las primitivas no dan (hojas curvas, púas, guardas con forma). Blender se usa sin
ventana y el modelo sale de un script Python versionado, no de un `.blend`:

```
/Applications/Blender.app/Contents/MacOS/Blender --background --factory-startup --python tools/blender/bark_fangs.py
godot --headless --path . --import
```

- La empuñadura en el origen y la hoja hacia −Z de Blender (−Y en Godot); el grosor en Y.
- Las piezas comunes (lofts de hoja, púas, exportar) están en `tools/blender/weapon_kit.py`.
- Cada pieza es un objeto con nombre: `Blade`, `Core`, `Gem`, `Guard`, `Pommel`, `Grip`, `Gold`
  (oro fijo) y `Haft` (asta de gel del color de acento).
  `HeroModel` ignora los materiales del `.glb` y pone los toon según el nombre
  (`HeroModel.MODEL_ROLES`): la hoja, el brillo de calidad; núcleo y gema, el color del tajo;
  guarda y pomo, `accent_color`; empuñadura, cuero.
- Se asigna en `WeaponData.model`: espada, mandoble, dagas (en las dos manos) y bastón (sube
  por +Z con el cabezal arriba; el orbe es `Blade`). El escudo propio va en
  `WeaponData.offhand_model`, con la cara hacia −X. El arco sigue siendo procedural. Para las avanzadas, `tools/items/make_advanced.gd` lo recoge solo si existe
  `assets/weapons/<id>.glb`, así no se pierde al regenerarlas.
- Comprobar con `render_preview.gd -- weapon <id>` y con
  `render_preview.gd -- node res://assets/weapons/<id>.glb` (el modelo suelto).

## Retratos (`assets/icons/portraits/`, v1.0.1)

Propios, sacados de los modelos 3D del juego (160 px, en círculo). `<id>.png`: quien habla en los
diálogos (`DialogueBox`). `enemy_<id>.png`: los enemigos del códice (`CodexScreen.ENEMIES`). Lumo se
dibuja por código; Noctra y los ecos no tienen modelo y siguen con su inicial.

```
tools/godot_bg.sh --path . -s res://tools/preview/render_portraits.gd [-- <id>]
godot --headless --path . --import
```

Hay que repetirlo si cambia el modelo. Un vecino o enemigo nuevo sin retrato hace fallar
`tests/test_hud.gd`.

## Iconos de arma (`assets/icons/weapons/`, v0.70.0)

Salen de los modelos 3D: cada variante del catálogo se monta como en el héroe, se separa de
la mano y se fotografía sola, con fondo transparente (128 px). El eje largo de cada pieza
va en diagonal y su cara ancha mira a la cámara. El escudo o la otra daga van detrás.

```
tools/godot_bg.sh --path . -s res://tools/preview/render_weapon_icons.gd [-- <variant_id>]
godot --headless --path . --import
```

`tools/godot_bg.sh` lanza Godot en segundo plano. Las herramientas de `tools/preview`
minimizan su ventana nada más abrirse y dibujan igual (`background_window.gd`). Si Godot
se pone delante, el foco vuelve a la app que se estaba usando. Las pruebas
(`--headless`) no abren ventana.

**Con el driver de Android (v1.0).** En el Mac, Godot dibuja con Metal, que entrega la
memoria nueva a cero y esconde lo que dependa de memoria sin escribir. Android usa
Vulkan. Para ver lo que verá el móvil, añadir `--rendering-driver vulkan
--rendering-method mobile` a cualquier herramienta con ventana. Así se reprodujo la franja
de luz (AUDIT §52), y así se comprueba que no vuelve:

```
tools/godot_bg.sh --rendering-driver vulkan --rendering-method mobile --path . \
    -s res://tools/preview/check_idle_particles.gd [-- --shots]
```

Un `CPUParticles3D` creado con `emitting = false` se dibujaba con el búfer sin escribir;
`ParticleGuard` lo evita para todos los que entren en el árbol. Un `MultiMesh` hecho a
mano tiene que escribir todas sus instancias antes de dibujarse.

Hay que repetirlo al añadir o cambiar el aspecto de un arma. `ItemIcon` usa estos PNG si
el arma no trae su propio `icon` (y si no hay PNG, el glifo dibujado de su estilo).

## Personajes del héroe (`assets/characters/kaykit/`)

| Archivo | Aspecto (`resources/appearance/*.tres`) |
|---|---|
| `Knight.glb` | Caballero (`knight`) |
| `Rogue.glb` | Pícara (`rogue`) |
| `Barbarian.glb` | Bárbaro (`barbarian`) |
| `Ranger.glb` | Explorador (`ranger`) |
| `Mage.glb` | Arcanista (`mage`) |
| `Rogue_Hooded.glb` | Piezas de la Pícara: capucha, máscara, jubón, capa (antes la clase Sombra) |

Todos comparten el esqueleto `Rig_Medium`. `HeroModel` instancia el `.glb` del rostro de su sexo
(`HairKit.FACE_SOURCE`: Caballero o Pícara) y sólo conserva su cabeza (`*_Head`), sin pelo ni barba.
`HairKit` parte las cabezas de los cinco personajes en rostro, cejas, pelo y barba para combinar
peinado y barba con su color. El resto lo visten las prendas puestas con piezas de cualquiera de
los cinco personajes (`Wardrobe`). Sustituye su material por el toon con su textura de paleta
(contorno extruido por la normal, tinte `dye` de la prenda sin tocar la piel; desde v1.0 también ribete, brillo y adornos, arriba) y cuelga nuestras
armas procedurales de los huesos `handslot.r` / `handslot.l`.

### Animaciones (`hero_animations.res`)

No se guardan los `.glb` de animación (≈5 MB con maniquí incluido): la biblioteca la genera
`tools/kaykit/build_hero_animations.gd` a partir de la carpeta `Animations/gltf/Rig_Medium` del pack:

```
godot --headless --path . --script res://tools/kaykit/build_hero_animations.gd -- <carpeta Rig_Medium>
```

Copia sólo los clips usados (36), quita la traslación de la raíz (el movimiento lo hace la física),
mide el instante de impacto de cada ataque (máxima velocidad de la punta del arma, guardado como
metadato `contact`) y comprime la biblioteca (~140 KB). Para usar otro clip: añadirlo a `CLIPS` en la
herramienta, regenerar y referenciarlo en `HeroClips`.

El gesto de **beber** (`HeroClips.DRINK`, v0.62.1) no viene en el pack: `HeroClips.ensure_drink`
lo calcula al empezar a partir de `Idle_A`, con el esqueleto del héroe. Lleva la mano izquierda a
la boca con cinemática inversa de dos huesos y echa la cabeza atrás. Se ve con
`render_preview.gd -- hero knight --anim Drink --time 0.6`.

### Texturas generadas (`assets/shaders/`)

- `water_foam.png` (v0.62.1, 256 px, se repite sin costuras): en rojo, los bordes de unas celdas
  de Voronoi (la red de espuma del río); en verde, manchas suaves. La hace
  `tools/textures/make_water_foam.gd` (`godot --headless --path . -s res://tools/textures/make_water_foam.gd`).
  Desde la v0.63.0 el agua usa la textura de tres maneras: dos capas de la red y las manchas
  para el color y la espuma, y una tercera más fina para las chispas. Además, hebras estiradas
  de las manchas para las estelas. Todo lo reparte `WaterFX`.

Para añadir un personaje: copiar su `.glb` (esqueleto `Rig_Medium`) a `assets/characters/kaykit/`,
crear su `.tres` de `HeroAppearance` y añadirlo a `HeroAppearance.PATHS`.

## Qué falta

| Recurso | Uso | Fuente propuesta | Licencia |
|---|---|---|---|
| Slimes y criaturas | Enemigos | Quaternius *Ultimate Monsters* / KayKit *Skeletons* | CC0 |
| Árboles, rocas, vallas, ruinas | Escenario | KayKit *Forest Nature Pack*, Kenney *Nature Kit* | CC0 |
| Iconos de UI | Botones, calidades | Kenney *Game Icons* / diseño propio | CC0 |
| Sonido | Golpes, pasos, esquiva | Kenney *RPG Audio*, *Impact Sounds* | CC0 |

**Fuente del juego**: Nunito (The Nunito Project Authors, github.com/googlefonts/nunito),
variable de peso, licencia **OFL 1.1** (`assets/fonts/nunito/OFL.txt`). La carga
`UiStyle.font()` con peso 800; es la única fuente del juego.

CC0 y OFL permiten uso comercial sin atribución obligatoria. Guardar una copia de cada licencia
junto a los recursos al incorporar un pack.

## Presupuesto orientativo (gama media Android)

- Personaje: ≤ 3 000 triángulos, 1 material.
- Enemigo: ≤ 1 500 triángulos.
- Escena visible: ≤ 100 000 triángulos, ≤ 150 llamadas de dibujo (3D, sombras y HUD; el HUD
  son ~30 con `CanvasBatch`), 1 luz direccional con sombras.
- Texturas: atlas de paleta 256×256 o 512×512, compresión ETC2/ASTC.
- Modelos hechos de piezas (PNJ, muñecos, v0.69.0): juntar las piezas fijas con
  `MergedParts` (dos mallas: con contorno y sin él). Cada pieza suelta es una llamada de
  dibujo y su contorno otra.
- Decorado de los mapas (v0.68.1): `PropFactory.blob_lite`, `pebble` y `mound` en lugar de
  `blob` (396 triángulos, y el doble con contorno). Medir con
  `capture_place.gd -- <sitio> [x,z] [nombre] [--walk] [--breakdown]`.
- Ojo al medir (v1.0): `capture_place` y el monitor cuentan sólo las llamadas **visibles**
  (`VIEWPORT_RENDER_INFO_TYPE_VISIBLE`). Las de sombras van aparte (unas 35–70 en el
  bosque) y el HUD también: el presupuesto de 150 las incluye. Para una pelea medida sin
  ruido (héroe invulnerable, cámara fija, campamentos retirados, IA congelada) está
  `measure_combat.gd`:

  ```
  godot --path . -s res://tools/preview/measure_combat.gd -- forest -40,-30 [--group N]
      [--census] [--detail] [--parts] [--casters] [--loose]
  ```

  Da la escena sola, el héroe, cada enemigo de campamento y un grupo de N, con visibles,
  sombras y triángulos (mediana de 15 fotogramas). `--census` agrupa el encuadre por nodo.
- Decorado sólido de los trozos (piedras, tocones, troncos, v1.0): una sola malla fundida
  por trozo (`ForestDecor._merge_solid`) con el contorno por pieza en TANGENT. Las espinas y
  las fogatas, igual (`MergedParts.piece_outline`). Lo que se mece (hierba, juncos, copas)
  no se funde: el viento toma la fase del origen de cada instancia.

## Vista previa de modelos

`tools/preview/render_preview.gd` fotografía un modelo con la luz, el sombreado y la cámara del
juego y guarda una hoja PNG en `.preview/` (ignorada por git y por Godot):

```
godot --path . -s res://tools/preview/render_preview.gd -- weapon knight_sword --quality 4
godot --path . -s res://tools/preview/render_preview.gd -- enemy all
godot --path . -s res://tools/preview/render_preview.gd -- armor squire_helm,squire_plate
```

Modos: `hero`, `weapon`, `armor`, `enemy`, `npc` y `node <res://….gd|.tscn>` (para un modelo
nuevo). La cabecera del script lista las opciones. Fila 1: frente, 3/4, perfil, espalda y la
isométrica del juego a tamaño real en 1080p; con `weapon`, fila 2: el arma sola. Imprime
triángulos, mallas y materiales para compararlos con el presupuesto. Necesita ventana (no
funciona con `--headless`).

Las piezas del bosque de la región 1 se fotografían con el mismo código que los trozos:

```
PIECES=mushroom godot --path . -s res://tools/preview/render_preview.gd -- node res://tools/preview/forest_pieces.gd
```

`PIECES`: `mushroom`, `pine`, `dry_pine`, `dead_tree`, `round_tree`, `bush`, `stump`,
`boulder`, `rock`, `cliff`, `puddle`, `reeds`, `grass` (separadas por comas; sin la variable,
todas en fila).

### Piezas pintadas del bosque (v0.53.0)

`PropFactory.painted()` une primitivas en una malla con el color de cada parte en los
vértices: una pieza de varios colores es una sola instancia del MultiMesh (el color de la
instancia sólo la aclara u oscurece). Coste de cada una (sin la sombra de contacto):

| Pieza | Dónde | Triángulos | Antes |
|---|---|---|---|
| `giant_mushroom(color)` (3 sombreros) | Hondonada húmeda | 464 | 2 instancias, 456 (un disco) |
| `pine(false)` | bosque, Claro | 192 | 4 instancias, 438 |
| `pine(true)`: pino de ceniza | Cresta de ceniza | 177 | (el mismo pino en otro color) |
| `dead_tree(variante)` (2) | Ciénaga, bosque marchito | 462 | 5 instancias, 300 (ramas sueltas) |
| `crag(variante)` (2) | acantilados y bordes norte y oeste | 296 | 1 esfera estirada, 396 |
| `ground_patch()`: charcos y ceniza (`ground_patch.gdshader`) | Ciénaga, nido, Cresta | 2 | polígonos planos de 32 y 48 |
| `reeds()` | Ciénaga, orillas del río | 244 | hierba estirada |
| `stump()` | bosque | 300 | 2 instancias, 156 |
| `boulder(variante)` (v1.0.1): roca tallada | Cresta, poza, fogatas, lomas, río y vados (variantes 4–7) | ≤ 60 | `blob_lite`, 112 |
| `crown(variante)` (v1.0.1): copa de lóbulos | árboles redondos y matas | ≤ 200 | `blob_lite`, 112 |
| `VillageProps` (v1.0.1): cabañas, huerto, valla y banderines | Aldea de Rama | piezas sueltas fundidas por celda | 3 cajas con tejado |

### Piezas de la v0.54.0 (atajos, secretos y jefes de grupo)

```
PIECES=root godot --path . -s res://tools/preview/render_preview.gd -- node res://tools/preview/region_extras.gd
godot --path . -s res://tools/preview/render_preview.gd -- enemy ash_wolf --leader
```

`PIECES` de `region_extras.gd`: `root`, `root_open`, `log`, `log_open`, `ring`, `glowcap`.
`--leader` fotografía el enemigo como jefe de grupo (`EnemyData.as_leader`).

| Pieza | Qué es | Triángulos · mallas · materiales |
|---|---|---|
| Raíz seca (`ShortcutGate`, `root`) | tronco pálido con dos arcos y cinco brasas que laten | 420 · 6 · 2 |
| Tronco del río (`ShortcutGate`, `log`) | árbol muerto alto de la orilla; cae de orilla a orilla | 702 · 1 · 1 |
| `toadstool(color)`: corro de un destello (7 setas) | delata los destellos escondidos de cerca | 1 120 · 1 · 1 |
| `toadstool(color)`: seta de luz | lo que se recoge en «Luz para la Hondonada» | 160 · 1 · 1 |
| Corona de jefe de grupo (`BeastModel`) | aro y cinco púas de brasa dorada sobre la cabeza | +260 · +6 · +1 |
| Puerta del templo (`TempleDoor`): marco | dos pilares con capitel a los lados del hueco | 304 · 1 · 1 |
| … portón con candado (`lock`) | tres tablas, dos bandas de hierro y un candado dorado por cara | +180 · +1 |
| … puerta del jefe (`boss`) | losa oscura con marco dorado, astas de brasa y candado rojo | +324 · +1 |
| … sello de raíces (`seal`) | cinco raíces cruzadas y una runa verde | +324 · +1 |
| … barrotes (`bars`) | dos filas de barrotes de piedra que suben del suelo (salas de reto y de jefe) | +144 · +1 |

| Cántaro de savia (`SapJugModel`) | barro achatado con faja, asa, tapón con hoja y ventana con el núcleo de savia | 1 480 · 2 · 2 |
| Semillero (`Seedbed`) | tierra en un corro de piedras con un brote; regado, reverdece y su yema brilla | 606 · 2 · 1 (regado 654 · 3 · 2) |
| Sima (`TempleDoor`, `pit`) | hueco negro con borde de losas rotas | +1 160 · +2 · +1 |
| Muro derrumbado (`ledge`) | bloques caídos que tapan el hueco | +96 · +1 |
| Roca (`stone`) | roca redonda con musgo | +576 · +1 |
| Reja (`grate`) | reja de hierro con tres travesaños | +120 · +1 |
| Raíz crecida (sima, muro, roca, reja) | puente, arco para trepar, empujón o espirales por los pilares | +1 840, +1 490, +700, +1 840 · +1 |
| Raíces que atan (`RootBind`) | cuatro raíces que brotan alrededor del enemigo | ≈ 900 · 1 · 1 (compartida) |
| Manivela del tragaluz (v0.57.0) | poste de piedra, rueda de madera con radios de hierro y cadena al techo | 316 · 5 · 3 |
| Sumidero | aro de losa, agujero negro y tapón de madera con argolla (abierto: tumbado al lado) | 368 · 4 · 4 |
| Poza de savia | lámina de savia brillante sobre un borde de piedra (vaciada: sólo el borde) | 192 · 2 · 2 |
| Puente de raíces sobre el río (v0.59.0, con su semillero) | tres raíces vivas y diez travesaños, de orilla a orilla | 2 520 · 4 · 2 |
| Roca del bosque (cerrada / apartada, con semillero) | la roca del templo, más ancha, sin pilares | 1 184 · 4 · 2 / 1 932 · 5 · 2 |
| Derrumbe del bosque con raíz (con semillero) | bloques caídos y raíz en arco para trepar | 2 246 · 6 · 3 |
| Sima de la cueva (cerrada / con raíz) | corro de piedras, agujero y tocón seco; la raíz baja enroscada | 1 364 · 5 · 3 / 2 432 · 7 · 4 |
| Corazón de raíz (Raíces hondas) | siete raíces gruesas alrededor de un fruto de savia que brilla | 396 · 1 · 1 (más el lote) |
| Boca de la cueva (v0.61.0) | siete peñas en montículo, dintel con musgo, cuatro colmillos, raíces, cuatro setas de luz y la boca oscura (el velo del portal) | lote del bosque (unas 30 piezas) |
| Fachada del templo (v0.61.0) | hueco de la puerta, basas y capiteles, entablamento, alas, emblema, dos pebeteros, hiedra, columna rota y losas | lote del bosque (unas 60 piezas) |
| Río (v0.63.1) | cinta de agua continua sobre la curva del cauce (una malla por tramo, 2 vértices por metro) y lecho de barro con la misma forma, sólo bajo el agua honda | 11 mallas propias · unos 880 triángulos |
| Rocas del río (v0.63.0) | una roca que asoma cada dos tramos (con espuma) y cinco piedras del fondo por tramo junto a las orillas | lote del bosque (unas 45 piezas) |
| Vado (v0.62.1) | dos hileras de 8 piedras planas y juntas, con contorno, de orilla a orilla | lote del bosque (16 piezas por vado) |
| Compuerta del canal (v0.60.0) | dos pilares, losa que sube y palanca sobre una roca | 72 · 2 · 2 (más 676 en el lote del bosque) |
| Mirador de Sefi | losas, poste y banderín azul que gira al encontrarlo | 48 · 1 · 1 (más 936 en el lote) |
| Círculo de la Penumbra | suelo oscuro, seis piedras con runas, la piedra de la Prueba con su cristal, y barrotes | 1 712 · 5 · 3 |
| Altar de portales (v0.65.0, Plaza) | el arco del portal con velo dorado, losa, seis pilares con cuenco de oro y el cristal de cada región | 2 896 · 11 · 5 |
| Tamsa, la caravanera (v0.65.0, Dunas) | fénec con orejas grandes, pañuelo turquesa, abrigo de cuero y bastón con campanilla | 6 514 · 27 · 17 (como Sefi) |
| Dunas Doradas (v0.65.0) | mesas de arenisca, palmeras secas, dunas sin contorno, dos carros con toldo a rayas, cajas, barriles y el oasis seco | lote del mapa |

Las mallas de `TempleDoor` se hacen una vez por tipo y las comparten todas las puertas, con
un único material de color por vértice. Hojas: `PIECES=lock|boss|seal|open|bars
Godot --path . -s res://tools/preview/render_preview.gd -- node res://tools/preview/temple_pieces.gd`
y, para el cántaro, `PIECES=jug|seedbed|seedbed_grown|pit|pit_open|ledge|ledge_open|stone|stone_open|grate|grate_open`
con `tools/preview/sap_pieces.gd`; las de los puzzles encadenados, `PIECES=crank|drain|drain_open|pool`
con `tools/preview/chain_pieces.gd`; las de fuera del templo (v0.59.0),
`PIECES=river|stone|ledge|shaft` (y `_open`) `|heart` con `tools/preview/sap_outdoor_pieces.gd`. Las de las secundarias (v0.60.0), `PIECES=canal_gate|lookout|dusk` con
`tools/preview/side_pieces.gd`. Las raíces crecidas son una malla por paso (sólo hay
uno o dos por piso). El altar: `-- node res://scripts/world/portal_altar.gd`; Tamsa:
`-- npc tamsa`. Para ver un lugar entero como en el juego:
`Godot --path . -s res://tools/preview/capture_place.gd -- dunes` (o `plaza`, con `x,z` y un nombre).

Con corona y escala ×1,3, los jefes miden: lobo alfa 3 630 triángulos (1,54 m), escarabajo
coloso 4 066 (1,63 m), champiñón anciano 1 794 (1,85 m) y espectro mayor 3 294 (3,01 m).

La guía de estilo para diseñar armas, prendas, enemigos y PNJ está en
`.claude/skills/brilloria-art/SKILL.md`.

## Marca (icono y pantalla de carga)

- `assets/branding/source/app_icon.png` y `loading_art.png`: arte original del proyecto (propio).
  `app_icon.png` no se importa (`importer="skip"`): sólo lo lee el script de abajo.
- `godot --headless --path . -s res://tools/branding/render_icons.gd` regenera `icon_192.png`,
  `icon_512.png`, las capas adaptativas de 432 px y `splash.png`. Cambiarlos obliga a publicar un APK
  (forman parte de la huella nativa, ver `RELEASES.md`).
- v1.0: esos cinco tampoco se importan (`importer="skip"`). Godot los lee del PNG original
  (la imagen de arranque y el icono van tal cual en el paquete; las capas, al exportar), y
  la textura importada entraba además en el paquete sin que nada la usara: 2,3 MB de más.

## Sonido

- Código en `scripts/audio/`: `Sfx` reproduce los eventos, `SoundBank` y `SoundEvent` los describen.
  Los efectos salen por el bus `SFX` y la música por `Music` (volúmenes de Ajustes).
- La tabla de sonidos es `resources/audio/sound_bank.tres`: cada evento (`hit`, `dodge`, `ui_tap`,
  `music_field`…) tiene una lista de archivos (se elige uno al azar), volumen, variación de tono,
  separación mínima y voces simultáneas. Un evento sin archivos no suena y no da error.
- Para añadir un sonido: copiar el `.ogg` a `assets/audio/sfx/` (o `music/`) y añadirlo a la lista
  `streams` de su evento en el banco. No hace falta tocar código.
- **Sonidos por arma**: `Sfx.play_weapon(id, familia)` usa `id_familia` si existe (`swing_staff`,
  `hit_dagger`, `crit_greatsword`…) y si no el genérico; la espada usa los genéricos.
  `SoundEvent.pitch` es el tono base (dagas más agudas, mandoble más grave).
- **Mezcla**: los impactos (`hit*`, `crit*`) apagan la cola de los tajos (`duck_prefix = "swing"`,
  −30 dB en 50 ms) y suenan unos 4 dB por encima. Cada tajo llega a su máximo justo antes del
  golpe de su arma (espada a 0,16 s, dagas a 0,085 s) y cae enseguida, así no se pisan.
- **Sintetizados** (todos los sonidos de armas): `gen_<arma>_<swing|hit|crit>_*` (WAV) para espada,
  dagas, mandoble y bastón, los genera `tools/audio/gen_weapon_sfx.py`
  (`python3 tools/audio/gen_weapon_sfx.py`), sin descargas. Golpe de hoja en capas alineadas: clic
  del filo, corte corto, golpe sordo que cae de tono, un rebote húmedo (criaturas blandas) y un
  brillo de acero muy bajo, con cola corta para que el combo no se emborrone.
- **Sintetizados del templo y la región** (v0.75.0): `flame_light` (llama de guardián),
  `seal_open` (sello de raíces), `lock_open` (candado), `item_get` (objeto de cofre del
  templo, un motivo propio de cuatro notas) y `grotto_drip_1..3` (gotas hondas de la gruta
  y el templo), en `assets/audio/ambience/`. Los genera `tools/audio/gen_dungeon_sfx.py`
  (`python3 tools/audio/gen_dungeon_sfx.py`), con las piezas de `gen_ambience.py`.
- **El Draco** (v0.82.0): `dragon_roar` (rugido grave con chirrido de garganta),
  `wing_flap` (aleteo de lona) y `dragon_breath` (soplo de esporas), en
  `assets/audio/ambience/`. Los genera `tools/audio/gen_dragon_sfx.py`
  (`python3 tools/audio/gen_dragon_sfx.py`).
- **Música por lugar** (v0.76.0): `music_village`, `music_temple` y `music_boss` (WAV en
  `assets/audio/music/`, importados con compresión QOA y bucle). Composiciones propias que
  genera `tools/audio/gen_music.py` (`python3 tools/audio/gen_music.py`): cuerda punteada
  Karplus-Strong, colchones, campanas, bajo y percusión sintetizados, sin descargas.
- Formato: OGG Vorbis (los sintetizados, WAV cortos). La música en bucle (`is_music`), unos 96–128 kbps.
- Fuentes: Kenney *RPG Audio*, *Impact Sounds*, *Interface Sounds* (CC0); licencias en
  `assets/audio/sfx/LICENSE_kenney_*.txt`. Música: ver `assets/audio/music/CREDITS.md` (CC0).

| Evento | Sonido (Kenney) |
|---|---|
| `swing` / `hit` / `crit` (espada y genéricos) | tajo de hoja sintetizado ×3 / golpe de hoja ×3 / golpe de hoja con más peso ×3 |
| `swing_greatsword` / `hit_greatsword` / `crit_greatsword` | soplido grave sintetizado ×3 / golpe en capas sintetizado ×3 / golpe con retumbo y choque metálico ×3 |
| `swing_dagger` / `hit_dagger` / `crit_dagger` | silbido corto y agudo sintetizado ×3 / estocada ligera ×3 / estocada con más peso ×3 |
| `swing_staff` / `hit_staff` / `crit_staff` | lanzamiento mágico sintetizado ×3 / impacto con campanillas sintetizado ×3 (crítico a tono 0,8) |
| `block` | impactPlate medium ×5 |
| `dodge` | cloth ×4 |
| `hurt` | impactSoft heavy ×5 |
| `enemy_die` / `boss_die` | drop ×4 / impactBell heavy ×2 |
| `skill` / `skill_fail` | glass ×3 / error |
| `level_up` / `mastery_up` | confirmation 1 / 3 |
| `player_die` | impactPlate heavy |
| `ui_tap` / `ui_open` / `ui_close` | click ×3 / open / close |
| `music_title` / `music_field` | A New Town / A Midnight's Dream |
