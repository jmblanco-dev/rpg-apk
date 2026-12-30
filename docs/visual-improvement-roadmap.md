# Hoja de ruta de la mejora visual

Seguimiento del programa de acabado visual de la región 1. La línea base, que no se toca, está en
[visual-baseline](visual-baseline/README.md); las parejas de antes y después, en `visual-progress/`
(en cada imagen, a la izquierda el antes).

Estados: Pendiente · En análisis · En implementación · Implementado · Validado visualmente ·
Validado técnicamente · Bloqueado. «Validado técnicamente» incluye la validación visual.

## Cómo continuar

1. Fase 2: cerrada en Mac.
2. Fase 3: cerrada en Mac. Fase 4: cerrada en Mac; la luz, las sombras y la niebla del exterior
   (4.7, 4.8) siguen con sus valores de antes: miradas en movimiento en la fase 7, sin motivo para tocarlas.
   La prueba del juego comparte carpeta de guardado: nunca dos a la vez.
3. Fase 5: cerrada en Mac. LVL-08: las nueve salas de cada piso del templo tienen su centro marcado en
   el suelo (novena parte de la fase 8) y, desde la v0.99.16, su luz: los tres focos cálidos de antes y una más floja en cada una de las otras seis (verde sobre un estanque, fría en el resto). Fase 6: hecha en Mac; queda el tacto en un móvil (6.17). Fase 7: hecha en Mac.
   Fase 8: hecha en Mac; 8.4, 8.7 y 8.12 esperan un teléfono.
5. Portal de viaje (v0.99.16): `PortalArch` rehecho (tarima, pilares con basa y capitel, dovelas
   a dos tonos, clave con gema, runas y velo con remolino, `portal_veil.gdshader`); vale para el
   altar de la Plaza, la llegada al Bosque y las Dunas. La fogata de la aldea se apartó del pie de
   la escalinata del balcón de llegada: de (85, 74.5) a (86.4, 70.4).
6. Detalles del templo (v0.99.16): el espejo que miraba de canto a la cámara se recuesta y enseña la
   cara; la leyenda del mapa tiene la fila «Savia: estanque y compuerta»; mapa grande de los tres
   pisos capturado con los estanques (con savia y en seco).
4. Fuente propia (6.18): hecha, Nunito (OFL) en `assets/fonts/nunito/`. Ya no depende del aparato.
5. Llamadas de dibujo: molino, pelea y cascada quedaron por debajo de 150 en la fase 8 (tabla 8.1).
6. Alturas (v1.0.2, posterior a la fase 5): la cornisa de la Cresta de 5.1–5.8 es ahora una meseta
   entera, los toboganes son escalas y sólo se pelea en el mismo nivel. Lo vigente está en
   «Alturas» de docs/REGION1.md; lo que sigue en la fase 5 es el registro de entonces.

Las fases 1 y 2 están en el commit `32ccd81`; 2.9, 2.10 y 3.6–3.8, en `f14a5a4`. El resto de la fase 3, en `7244146`. La primera parte de la fase 4, en `45c0266`; la segunda, en `e643981`. Antes de seguir: `git status`, pruebas unitarias y prueba del juego (AGENTS.md).

## Fase 1 · Correcciones P0

Pruebas comunes a las ocho: 503 unitarias y la prueba del juego entero en verde; pasada con el
driver Vulkan sin fallos (`check_idle_particles`, cascada y efectos). El duelo de bots contra la Raíz,
el Ciervo y Sylvaryn da resultados equivalentes antes y después, con una sola pelea por caso.

Coste medido en Mac con el mismo encuadre: cascada, de 81 456 a 80 820 triángulos y 133 llamadas
en ambos; cortina, de 77 625 a 75 945 y de 132 a 126. En la Cresta hay enemigos que se mueven y la
cifra oscila (89 168 antes; 89 168–99 566 después). **Nada se ha verificado en un Android.**

### 1.1 · Números de daño tapados y superpuestos

- **Estado**: Validado técnicamente
- **Problema** (VFX-01, VFX-09): Nacían detrás de la barra (que se pinta en el lienzo) y sólo los separaba un azar de ±0,35 m.
- **Solución**: Salen a los lados de la barra en carriles alternos, cada texto busca hueco libre y los golpes al mismo enemigo en 220 ms se suman. Estados centrados y más pequeños. Un rayo por número crítico.
- **Archivos**: combat_fx.gd, enemy.gd, shader_prewarm.gd
- **Skill**: brilloria-vfx, brilloria-ui-ux
- **Capturas**: [1-numeros.jpg](visual-progress/fase-1/1-numeros.jpg)

### 1.2 · Lomas verdes en el bosque gris

- **Estado**: Validado técnicamente
- **Problema** (ENV): Las lomas usan materiales compartidos que no pasaban por la Penumbra.
- **Solución**: `_dim_tree` da una copia apagable de cada material (lomas, zócalo del templo y las dos ruedas de agua).
- **Archivos**: clearing_builder.gd, forest_builder.gd, side_props.gd
- **Skill**: brilloria-environment-art
- **Capturas**: [2-lomas.jpg](visual-progress/fase-1/2-lomas.jpg)

### 1.3 · Bordes de camino en sierra

- **Estado**: Validado técnicamente
- **Problema** (ENV): Todas las celdas del suelo se partían por la misma diagonal.
- **Solución**: Cada celda se parte por la diagonal cuyas esquinas se parecen más. Mismos triángulos.
- **Archivos**: forest_decor.gd
- **Skill**: brilloria-environment-art
- **Capturas**: [3-caminos.jpg](visual-progress/fase-1/3-caminos.jpg)

### 1.4 · Hierba dentro de la poza

- **Estado**: Validado técnicamente
- **Problema** (ENV): El reparto de hierba no conocía la poza ni el arroyo.
- **Solución**: Zona sin hierba y lecho y orilla de arena pintados por el suelo.
- **Archivos**: forest_decor.gd
- **Skill**: brilloria-environment-art
- **Capturas**: [4-poza.jpg](visual-progress/fase-1/4-poza.jpg)

### 1.5 · Costuras del agua

- **Estado**: Validado técnicamente
- **Problema** (ENV): El canal viejo no recibía su eje (todo era espuma) y el arroyo acababa en cortes rectos sobre losas oscuras.
- **Solución**: Eje puesto; las dos bocas se funden por el alfa del vértice; losas del lecho retiradas.
- **Archivos**: side_props.gd, forest_builder.gd, water.gdshader
- **Skill**: brilloria-environment-art
- **Capturas**: [5a-canal.jpg](visual-progress/fase-1/5a-canal.jpg), [5b-arroyo.jpg](visual-progress/fase-1/5b-arroyo.jpg)

### 1.6 · El oscurecido del diálogo no cubría la pantalla

- **Estado**: Validado técnicamente
- **Problema** (UI): Colgaba del marco de la zona segura, que deja margen.
- **Solución**: Se calcula sobre la pantalla entera, también con cámara frontal y en 4:3.
- **Archivos**: dialogue_box.gd
- **Skill**: brilloria-ui-ux
- **Capturas**: [6-dialogo.jpg](visual-progress/fase-1/6-dialogo.jpg)

### 1.7 · Avisos confundibles con auras y objetivo

- **Estado**: Validado técnicamente
- **Problema** (VFX-03): Todo era el mismo aro con otro color.
- **Solución**: Una forma por significado: peligro (aro grueso, filo oscuro, muescas y relleno que crece), objetivo (cuatro arcos), élite (trazos finos junto al cuerpo), zonas del héroe (aro liso). El tamaño del daño no cambia.
- **Archivos**: ground_marker.gdshader, combat_fx.gd y las IA de enemigos
- **Skill**: brilloria-vfx, brilloria-ui-ux
- **Capturas**: [7-avisos.jpg](visual-progress/fase-1/7-avisos.jpg)

### 1.8 · Columna del Juicio

- **Estado**: Validado técnicamente
- **Problema** (VFX-04): Dos cilindros aditivos superpuestos (`ground_slam` y el sello), sin desvanecer arriba.
- **Solución**: Una sola columna que se deshace hacia arriba, con núcleo claro y hebras; siluetas del salto más tenues. La comparten subir de nivel y los cofres raros.
- **Archivos**: light_pillar.gdshader (nuevo), combat_fx.gd, judgment_seal_fx.gd, judgment_leap_skill.gd, arcane_storm_skill.gd
- **Skill**: brilloria-vfx
- **Capturas**: [8-juicio-antes.jpg](visual-progress/fase-1/8-juicio-antes.jpg), [8-juicio-despues.jpg](visual-progress/fase-1/8-juicio-despues.jpg)

## Fase 2 · Combate y VFX

Skills: `brilloria-vfx`, `brilloria-ui-ux` (barras) y `brilloria-android-performance` (coste).

| # | Tarea | Estado | Qué se hizo | Capturas |
|---|---|---|---|---|
| 2.1 | Números de daño: presentación y reparto | Validado técnicamente | Hecho en 1.1. | [1](visual-progress/fase-1/1-numeros.jpg) |
| 2.2 | Impactos por familia de arma | Validado técnicamente | Todas compartían un aro. Ahora cada una deja su marca: corte (espada), media luna (mandoble), dos cortes (dagas), punta (arco) y runa (bastón). El enemigo se aclara sin volverse una silueta blanca. | [2](visual-progress/fase-2/2-impactos.jpg) |
| 2.3 | Estelas y movimiento de armas | Validado técnicamente | Tajo más saturado; estela de proyectiles con mezcla normal, que ya no se lava sobre la hierba. La estela pegada a la hoja no se ha tocado. | [3](visual-progress/fase-2/3-arco-despues.jpg) |
| 2.4 | Impactos físicos | Validado técnicamente | Marcas de 2.2 y polvo a los pies con el mandoble. | [2](visual-progress/fase-2/2-impactos.jpg) |
| 2.5 | Críticos | Validado técnicamente | La marca del arma en rojo y un 25 % mayor, con la estrella reservada para ellos. | [7](visual-progress/fase-2/7-polvo-despues.jpg) |
| 2.6 | Impactos mágicos | Validado técnicamente | Runa partida que gira. | [2](visual-progress/fase-2/2-impactos.jpg) |
| 2.7 | Proyectiles y explosiones | Validado técnicamente | El destello nace delante del arma, no sobre la capucha. El polvo son nubes de tres lóbulos en dos tonos, y menos (de 17 a 11 por golpe de jefe). | [antes](visual-progress/fase-2/7-polvo-antes.jpg), [después](visual-progress/fase-2/7-polvo-despues.jpg) |
| 2.8 | Habilidades | Validado visualmente | Muro de escudo: sólo el borde de la cúpula. Embestida: las siluetas ya no queman al héroe en blanco. Subir de nivel: aro de 2,3 m en vez de 4 ([captura](visual-progress/fase-7/nivel.jpg)). Revisadas sin cambios: grieta y Tormenta arcana. | [cúpula](visual-progress/fase-2/8-cupula.jpg), [embestida](visual-progress/fase-2/8-embestida-despues.jpg) |
| 2.9 | Reacciones de enemigos | Validado técnicamente | **Fallo de fondo**: las piezas fundidas (patas, cabeza, brazos, alas) no seguían a la animación porque la malla no tenía asignado su esqueleto (`ModelMerger`; en Godot 4.7 `MeshInstance3D.skeleton` viene vacío). Ahora se mueven. Las motas de las setas estaban dentro del sombrero: van en su superficie. | [setas](visual-progress/fase-2/9-setas-despues.jpg), [marcha y jefes](visual-progress/fase-2/9-marcha-y-jefes-despues.jpg) |
| 2.10 | Animaciones de muerte | Validado técnicamente | El escarabajo queda panza arriba sobre el suelo; el espectro se marchita y vuelve a la tierra (parecía un poste). El destello rojo de cambio de fase ya deja ver al jefe. | [escarabajo](visual-progress/fase-2/10-muertes-escarabajo.jpg), [espectro](visual-progress/fase-2/10-muertes-espectro.jpg) |
| 2.11 | Avisos de ataques enemigos | Validado técnicamente | Hecho en 1.7, más el aliento de Sylvaryn (2.13). | [1.7](visual-progress/fase-1/7-avisos.jpg) |
| 2.12 | Indicadores de jefes | Validado técnicamente | El encuadre sube con un jefe alto (VFX-07) y su barra pequeña ya no repite la grande. | [12](visual-progress/fase-2/12-encuadre-jefe.jpg) |
| 2.13 | Legibilidad de las zonas de peligro | Validado técnicamente | El aliento era un triángulo liso. Ahora carga en rojo con relleno y sopla lenguas de esporas en la misma zona. | [13](visual-progress/fase-2/13-aliento-despues.jpg) |
| 2.14 | Anticipación, impacto y recuperación | Validado visualmente | Revisado fotograma a fotograma con el mandoble y en código para el resto: carga lenta, parada de 0,05–0,1 s y recuperación. Sin cambios. | [14](visual-progress/fase-2/14-ritmo-mandoble.jpg) |

**Archivos**: `combat_fx.gd`, `burst_fx.gd`, `shield_bash_fx.gd`, `ribbon_trail.gd`,
`shader_prewarm.gd`, `player_combat.gd`, `enemy.gd`, `sylvaryn_ai.gd`, `iso_camera.gd`,
`enemy_bars_overlay.gd`, `hud.gd`, `slash.gdshader` y tres shaders nuevos (`impact_mark`,
`guard_dome`, `breath_cone`).

**Pruebas**: 505 unitarias y la prueba del juego entero en verde. Con Vulkan: `check_idle_particles`
sin fallos (antes de los últimos retoques de color) y capturas del aliento y de los golpes al final.

**Tras 2.9, 2.10 y 3.6–3.8** (`model_merger.gd`, `mushroom_model.gd`, `beast_model.gd`,
`beast_animator.gd`, `boss_phase.gd`): unitarias y prueba del juego en verde otra vez, con una
comprobación nueva de que la malla usa su esqueleto. El fallo y su arreglo, vistos en Metal y Vulkan.

**Coste** (`measure_combat`, grupo de 5 en el Bosque, en Mac, una medida): de 148 a 143 llamadas y de
84 900 a 83 720 triángulos. No recoge el pico de un golpe de jefe. **Sin verificar en un Android.**

## Fase 3 · Agua, terrenos y materiales

| # | Tarea | Skill | Estado |
|---|---|---|---|
| 3.1 | Coherencia entre río, canales, arroyos y charcos | brilloria-environment-art | Validado técnicamente |
| 3.2 | Shaders de agua | brilloria-environment-art | Validado técnicamente |
| 3.3 | Movimiento y ondulación | brilloria-environment-art | Validado visualmente (mirada en movimiento en la fase 7: corre y no necesita cambios) |
| 3.4 | Espuma y orillas | brilloria-environment-art | Validado técnicamente |
| 3.5 | Cascadas y corrientes | brilloria-environment-art | Validado técnicamente |
| 3.6 | Pisadas sobre el agua | brilloria-environment-art, brilloria-vfx | Validado técnicamente |
| 3.7 | Ondas del personaje | brilloria-environment-art | Validado técnicamente |
| 3.8 | Salpicaduras sincronizadas con la animación | brilloria-environment-art, brilloria-vfx | Validado técnicamente |
| 3.9 | Transiciones agua-terreno | brilloria-environment-art | Validado técnicamente |
| 3.10 | Texturas de tierra, piedra y vegetación | brilloria-environment-art | Validado técnicamente (suelo; la roca pasa a 4.3) |
| 3.11 | Variación de materiales | brilloria-environment-art | Validado técnicamente (mesetas y ceniza) |
| 3.12 | Costuras visibles | brilloria-environment-art | Validado técnicamente |
| 3.13 | Aspecto de las superficies | brilloria-environment-art | Validado técnicamente |
| 3.14 | Coherencia con distintas luces | brilloria-environment-art | Validado visualmente (color, gris, Baja y con el Ciervo y el Draco delante) |

### 3.6–3.8 · Pisadas, ondas y salpicaduras

- **Problema**: las ondas salían del centro del héroe con un reloj fijo de 0,32 s, las gotas no se
  veían y el polvo de carrera seguía saliendo sobre el agua.
- **Solución**: `PlayerAnimator.foot_down` avisa del pie que se apoya (sólo mira los huesos
  vadeando). De ahí salen la onda, unas gotas y una mancha de espuma de 0,28 s dentro del cálculo de
  ondas del agua. Sin polvo dentro del agua. En calidad Baja no hay ondas ni gotas, como antes.
- **Archivos**: `player_animator.gd`, `forest_builder.gd`, `water.gdshader`.
- **Capturas**: [antes arriba, después abajo](visual-progress/fase-3/6-pisadas.jpg) (Bosque gris; en
  color, sin capturar). Metal y Vulkan iguales.
- **Límite**: sólo el héroe; los enemigos no hacen ondas.

### 3.1–3.5 y 3.9 · El agua

- **Problema**: el lecho del río dejaba una línea recta bajo el agua; la orilla de la poza parecía
  hielo agrietado; el arroyo chocaba con la orilla blanca del río; los charcos eran polígonos
  oscuros con dos barras; el caz del molino era una cinta gris con muescas; una esquina de la
  cascada atravesaba la roca.
- **Solución**: fuera el lecho (la hondura la pinta el agua sobre la arena); espuma en manchas en la
  poza; en la boca del arroyo el río no tiene orilla y hace espuma; charcos con
  `ground_patch.gdshader` (dos triángulos, borde roto, reflejo que se mueve); caz con bordillo,
  como el canal viejo; la cortina sale más estrecha de entre las peñas.
- **Archivos**: `water.gdshader`, `ground_patch.gdshader` (nuevo), `forest_builder.gd`,
  `forest_decor.gd`, `forest_dressing.gd`, `clearing_builder.gd`, `toon_materials.gd`, `prop_factory.gd`.
- **Capturas**: [río y boca](visual-progress/fase-3/1-rio-boca.jpg), [poza](visual-progress/fase-3/2-poza.jpg),
  [charca del nido](visual-progress/fase-3/3-nido.jpg), [caz](visual-progress/fase-3/4-caz.jpg)
  (el caz, desde dos puntos distintos).

### 3.10–3.14 · Suelo y superficies

- **Problema**: el llano de las mesetas era un verde apagado con un abanico de sombreado; la ceniza
  de la Cresta, polígonos como pegatinas; un rayado de sombra ensuciaba rocas y copas.
- **Solución**: las lomas llevan arriba el mismo material que el suelo del valle
  (`TerraceBuilder.build(…, turf)`), con tierra pisada al llegar cada escalera; la ceniza usa
  `ground_patch.gdshader`; `shadow_normal_bias` del sol, de 2,5 a 7 (el `shadow_bias` no cambiaba
  nada). Queda algo de rayado en las caras casi paralelas al sol.
- **Archivos**: `terrace_builder.gd`, `forest_builder.gd`, `forest_dressing.gd`, `main.tscn`, `render_preview.gd`.
- **Capturas**: [mesetas](visual-progress/fase-3/5-mesetas.jpg), [ceniza, sólo después](visual-progress/fase-3/7-ceniza.jpg).
  El sesgo de sombra afecta a todo el juego: vistos también Plaza, cueva, templo y dunas.

**Pruebas de estas tareas**: 507 unitarias (dos nuevas) y la prueba del juego en verde; ciénaga, ceniza, boca y
mesetas iguales con Vulkan. **Coste** (Mac, mismo encuadre, una medida; los enemigos se mueven):
boca del arroyo, de 62 358 a 61 606 triángulos y de 87 a 85 llamadas; poza, 80 499 a 80 368 y 132 en
ambas; alto de la cascada, 94 798 a 94 225 y de 101 a 102. **Sin verificar en un Android.**

## Fase 4 · Environment art

| # | Tarea | Skill | Estado |
|---|---|---|---|
| 4.1 | Diversidad de vegetación | brilloria-environment-art | Validado técnicamente (copas; sin especies nuevas) |
| 4.2 | Árboles y arbustos | brilloria-environment-art | Validado técnicamente |
| 4.3 | Rocas | brilloria-environment-art | Validado técnicamente |
| 4.4 | Identidad de la aldea | brilloria-environment-art | Validado técnicamente |
| 4.5 | Composición | brilloria-environment-art | Validado técnicamente |
| 4.6 | Reparto del decorado | brilloria-environment-art | Validado técnicamente (árboles) |
| 4.7 | Iluminación y sombras | brilloria-environment-art | En análisis (revisado, sin cambios; el ajuste va con 7.4 y 7.5) |
| 4.8 | Profundidad atmosférica | brilloria-environment-art | Validado visualmente en los ocho lugares; la niebla se queda como estaba |
| 4.9 | Animaciones ambientales | brilloria-environment-art | Validado visualmente (racha sobre la pradera; el resto, en la fase 7) |
| 4.10 | Viento | brilloria-environment-art | Validado visualmente (seis fotogramas con `--motion`; falta verlo en un móvil) |
| 4.11 | Partículas | brilloria-environment-art | Validado técnicamente |
| 4.12 | Personalidad de cada paraje | brilloria-environment-art | Validado técnicamente |
| 4.13 | Coherencia entre piezas | brilloria-environment-art | Validado técnicamente (roca) |

### 4.1–4.6 y 4.11–4.13 · Roca, higueras, motas, aldea y arboledas

- **Roca (ENV-08)**: las peñas de la cascada eran esferas estiradas junto a riscos tallados. Ahora
  usan `crag`, y las rocas sueltas, la orilla de la poza y las fogatas, `boulder` (como mucho 60
  triángulos; la esfera, 112).
- **Higueras (ENV-13)**: tronco único de cordones trenzados, raíces que se abren, copa de catorce
  matas con tres tonos y charco de Penumbra de borde suave. Dormida y despierta.
- **Motas (ENV-11)**: `ToonMaterials.soft_particle`, un material para todas; eran esferas de cuatro
  lados. Afecta también a la Plaza, las cuevas y las Dunas.
- **Rayos (ENV-10)**: se deshacen antes del suelo y se apoyan en la altura real. Sobre hierba oscura
  todavía se veía alguna mancha pálida: corregido en la fase 7.
- **Aldea (ENV-06)**: cocina de Brezo (chimenea, humo, toldo y huerto), casa del aprendiz de guardián
  (escudo y leñera) y taller de telas; mástil con banderines; los pilares del altar ya no tapan el
  fuego. Fuera la corona de vallas en cruz. Cabañas y caminos, en su sitio; colisión nueva sólo en
  el huerto y el mástil.
- **Arboledas (ENV-05)**: copa de lóbulos (`PropFactory.crown`) en árboles redondos y matas; los
  árboles se juntan donde la hierba clarea y dejan libre la pradera, con el mismo tope por trozo.
- **Archivos**: `prop_factory.gd`, `village_props.gd` (nuevo), `forest_builder.gd`, `arena_builder.gd`,
  `forest_decor.gd`, `light_shafts.gd`, `fig_tree.gd`, `region_campfire.gd`, `toon_materials.gd`,
  `shader_prewarm.gd`, `capture_place.gd` (el desglose fallaba si una pieza se liberaba a mitad).
- **Capturas**: [peñas](visual-progress/fase-4/1-penas-cascada.jpg), [higuera y motas](visual-progress/fase-4/2-higuera-motas.jpg),
  [aldea](visual-progress/fase-4/3-aldea.jpg), [arboledas](visual-progress/fase-4/4-arboledas.jpg), [rocas](visual-progress/fase-4/5-rocas.jpg).
  Vistas además en gris (aldea, higuera, puente) y en Baja (aldea, puente).
- **Pruebas**: 510 unitarias (tres nuevas) y la prueba del juego en verde. Con Vulkan:
  `check_idle_particles` sin fallos (antes del cambio de arboledas) y capturas de aldea, Hondonada,
  cascada y arboleda.
- **Coste** (Mac, una medida): grupo de 5, de 82 736 a 72 808 triángulos y de 130+28 a 123+27
  llamadas; aldea, de 65 352 a unos 65 500 y de 99 a entre 100 y 112 (con Metal y Vulkan, según lo que se
  mueva); cascada, de 65 056 a 70 785 triángulos y de 114 a 124 llamadas: **sube** y se trata en la
  fase 8. **Sin verificar en un Android.**

### 4.3, 4.5, 4.8–4.10 y 4.12 · Parajes, viento y piedras (segunda parte)

- **Problema**: todos los parajes compartían el mismo verde; sólo cambiaban sus piezas.
- **Color por paraje**: `ground.gdshader` multiplica la hierba por el tono de su paraje
  (`ForestBuilder.ZONE_GRASS`), calculado por vértice: Cresta pajiza y casi sin flores, ciénaga
  oliva, Hondonada verde agua, claro dorado, cascada fría, marchito seco. La aldea no cambia.
- **Cresta**: brasas entre carbones (eran discos naranjas) y árboles pajizos en todo lo quemado
  (`ForestDecor._burnt`); antes había copas verdes sobre la ceniza.
- **Claro de la higuera**: macizos de flores, piedras y raíces alrededor de la arena, sin colisión.
- **Viento**: `gust.gdshaderinc`, rachas que cruzan el mapa; mecen la vegetación y aclaran un poco la
  pradera al pasar. Antes cada franja del mapa subía y bajaba en su sitio.
- **Roca**: piedras de las lomas, los vados y el río, talladas (`ToonMaterials.terrain_pieces` da a
  cada piedra fundida su contorno). También la copa del Gran árbol muerto usa `crown`.
- **Descartado**: troncos y charcos nuevos en la ciénaga. Sumaban unas 12 llamadas en combate y casi no se veían.
- **Aprendido**: un lote de más de 24 piezas (`MeshBatcher.split_min`) deja de fundirse. Las rocas del
  río y de los vados usan variantes propias por eso.
- **Capturas**: [parajes](visual-progress/fase-4/6-parajes.jpg), [claro y vado](visual-progress/fase-4/7-claro-vado.jpg).
  En gris: Cresta, ciénaga, claro y vado. En Baja: Hondonada y claro.
- **Pruebas**: 510 unitarias y la prueba del juego en verde. Vulkan: Hondonada, Cresta, una loma y el
  claro (antes de los árboles pajizos y de las variantes del río, que no cambian shaders).
- **Coste** (Mac, una medida): grupo de 5, 122+27 llamadas y 72 806 triángulos (antes 123+27 y 72 808);
  cascada, 124 llamadas y 70 113 (antes 125 y 70 797); claro, de 71+11 a 75+13 llamadas y de 65 139 a
  73 037 triángulos; Cresta (88, −52), de 79+18 a 86+18 y de 64 944 a 71 616, con un lobo más cerca;
  aldea, 117+15 y 70 324. **Sin verificar en un Android.**

## Fase 5 · Level design y verticalidad

| # | Tarea | Skill | Estado |
|---|---|---|---|
| 5.1 | Propuesta técnica y visual para la Cresta | brilloria-level-design | Validado técnicamente |
| 5.2 | Elevaciones, plataformas y mesetas | brilloria-level-design | Validado técnicamente (Cresta y lomas; el bosque sigue llano entre ellas) |
| 5.3 | Miradores | brilloria-level-design | Validado técnicamente |
| 5.4 | Acantilados que separen niveles | brilloria-level-design | Validado visualmente (Cresta, escarpe, miradores, zócalo del templo y cornisa de la cueva) |
| 5.5 | Escaleras integradas en el terreno | brilloria-level-design | Validado técnicamente |
| 5.6 | Conexiones entre alturas | brilloria-level-design | Validado técnicamente (sin conexiones nuevas: subir y bajar de cada altura, comprobado) |
| 5.7 | Pendientes de descenso naturales | brilloria-level-design | Validado técnicamente (derrame en arco en todas; canto rodado en la Cresta) |
| 5.8 | Deslizamientos de un solo sentido | brilloria-level-design | Validado técnicamente (cápsula simulada) |
| 5.9 | Rutas alternativas y exploración | brilloria-level-design | Validado técnicamente (sendas legibles; sin contenido nuevo) |
| 5.10 | Colisiones y navegación | brilloria-level-design | Validado técnicamente (cápsula simulada y trazado) |
| 5.11 | Composición de caminos | brilloria-level-design | Validado técnicamente |
| 5.12 | Extender a otras zonas | brilloria-level-design | Validado técnicamente (miradores, molinero y caminos) |

### 5.1 · Propuesta para la Cresta: la cornisa del río

- **Problema**: la pared oeste de la Cresta es una valla; el suelo está a y = 0 por los dos lados.
- **Propuesta**: una cornisa de 2,4 m apoyada en esa pared, `Rect2(73.6, -41, 5.4, 14)`. Escalera de
  troncos al sur, junto a la fogata; desprendimiento de tierra al este, cerca del extremo norte, a
  unos 14 m de la escalera y en otra cara, que cae al camino del vado del norte. Arriba, tranquilo:
  el combate sigue abajo.
- **Sustituye**: el mirador de Sefi de la Cresta y su cofre (mismos ids) suben a la cornisa desde
  (104, -36), y desaparece aquella loma cuadrada. Sin contenido nuevo.
- **Descartado**: subir la Cresta entera. Obliga a rehacer suelo por trozos, caminos, campamentos y navegación.
- **Prototipo** (en una copia, fuera del proyecto): [antes y prototipo](visual-progress/fase-5/1-propuesta-cresta.jpg).
  Trazado, 0 problemas; 510 unitarias en verde; con una cápsula simulada, la escalera sube, la
  pendiente sólo baja (tampoco se sube a 14 m/s), el talud y el borde paran y los enemigos no suben.
- **Coste del prototipo**: de 82 330 a 106 842 triángulos al pie, de 70 291 a 100 927 arriba y de 65 934
  a 98 728 en la pendiente; llamadas 107→106, 81→91 y 94→109. **Hay que bajar de 100 000** aligerando
  piedras y hierba del borde.
- **Para construirla**: borde irregular, desprendimiento con abanico de tierra y piedras (LVL-06), riscos
  más bajos en ese tramo para abrir la vista al río, y volver a poner árboles al pie.

### 5.2–5.5, 5.7 y 5.8 · La cornisa de la Cresta, construida

- **Qué hay**: `ForestLayout.crest()`, con las medidas de la propuesta. El mirador de Sefi y su cofre
  están arriba, con los mismos ids; la loma antigua ya no existe. Sin cambios de experiencia, oro ni misiones.
- **Forma** (`TerraceBuilder.CREST`): borde a ondas (`wave`), tierra quemada, filo pajizo y colisión que
  llega a media cara del talud (`skirt`). El derrame de todos los toboganes acaba en arco (`_spill_reach`).
- **Riscos**: los del tramo son un 38 % más bajos y dejan ver el río. Los árboles rodean la cornisa
  por tramos, no con un círculo que pelaba media Cresta.
- **Archivos**: `forest_layout.gd`, `region_one.gd`, `side_quests.gd`, `terrace_builder.gd`,
  `forest_decor.gd`, `test_ground.gd`.
- **Capturas**: [antes y después](visual-progress/fase-5/2-cornisa-cresta.jpg), [planta](visual-progress/fase-5/3-planta.jpg).
  También en gris, en Baja, desde el río y con Vulkan.
- **Pruebas**: 511 unitarias (una nueva), prueba del juego y trazado (0 problemas) en verde; cápsula
  simulada con las colisiones reales: mismos resultados que el prototipo.
- **Coste** (Mac, una medida; antes → ahora): pie, 82 330 → 87 878 triángulos y 107+17 → 105+18
  llamadas; arriba, 70 291 → 83 063 y 81+18 → 89+18; pendiente, 65 934 → 81 504 y 94+20 → 108+21; grupo de
  5 junto a la cornisa, 87 870 → 96 670 y 135+20 → 128+22 (150–151 sin el HUD: con sus unas 30, cerca de 180;
  antes, 185). El sitio del
  mirador antiguo ya pasaba de 100 000 (106 701) y queda en 104 002: fase 8.
- **Sin verificar**: jugarlo a mano y en un Android.

### 5.3, 5.5, 5.6 y 5.9–5.12 · Miradores, escalera del molinero y caminos

- **Miradores (LVL-02, LVL-07)**: eran cuatro tartas cuadradas con la misma base de losas grises. Cada una
  tiene ahora su planta (`LOOKOUT_HILLS`), borde a ondas y pieza propia (`SideProps._lookout_mark`). Al
  descubrirlo, la cámara sube 4 m y se abre un 10 % durante 1,8 s (`IsoCamera.survey`); no quita el
  control y se corta con un enemigo delante. Mismos puntos, cofres e ids.
- **Escalera del molinero (LVL-03)**: la peña que tapaba el tramo alto es más pequeña y se aparta. Los
  peldaños ya eran los de las lomas.
- **Caminos (LVL-04)**: ancho por camino (`PATH_WIDTHS`), también en el minimapa y el mapa. Las sendas
  dejan ver la hierba. El camino del molino acaba en un cargadero con carretilla y sacos.
- **Copas (LVL-05)**: 5,5 m sin árboles por delante de cada campamento.
- **Archivos**: `forest_layout.gd`, `side_quests.gd`, `terrace_builder.gd`, `forest_decor.gd`,
  `forest_builder.gd`, `side_props.gd`, `iso_camera.gd`, `world_map.gd` y tres archivos de prueba.
- **Capturas**: [miradores](visual-progress/fase-5/4-miradores.jpg), [molinero y sendas](visual-progress/fase-5/5-molinero-y-sendas.jpg),
  [planta](visual-progress/fase-5/6-planta-caminos.jpg). También en gris, en Baja y con Vulkan.
- **Pruebas**: 513 unitarias (dos nuevas), prueba del juego y trazado (0 problemas) en verde. Cápsula simulada
  en las cuatro lomas: la escalera sube, los bordes paran por dentro y por fuera, el enemigo no sube.
- **Coste** (Mac, una medida; antes → ahora, triángulos y llamadas visibles + sombras): Marchito 61 289 → 61 710
  y 93+15 → 93+13; Cascada 52 484 → 58 444 y 93+24 → 98+24; Claro 66 533 → 73 787 y 90+18 → 99+20;
  Hondonada 72 693 → 86 458 y 88+17 → 114+17 (la cámara asomada enseña las setas); molinero 95 443 → 94 301 y
  122+33 → 117+33. Con las unas 30 del HUD (las herramientas no lo cuentan), pasan de 150 el
  molinero (180; antes 185), la Hondonada (161; antes 135), la Cascada (152; antes 147) y, en la Cresta, la
  pendiente (159; antes 144) y su pie (153; antes 154): fase 8.
- **Sin verificar**: el movimiento de la cámara jugando, y todo en un Android.

## Fase 6 · UI/UX

| # | Tarea | Skill | Estado |
|---|---|---|---|
| 6.1 | HUD | brilloria-ui-ux | Validado técnicamente |
| 6.2 | Menú principal | brilloria-ui-ux | Validado visualmente (sin rehacer; letra a 13) |
| 6.3 | Inventario | brilloria-ui-ux | Validado técnicamente |
| 6.4 | Equipamiento | brilloria-ui-ux | Validado técnicamente |
| 6.5 | Comparación de objetos | brilloria-ui-ux | Validado técnicamente |
| 6.6 | Atributos | brilloria-ui-ux | Validado técnicamente |
| 6.7 | Habilidades | brilloria-ui-ux | Validado visualmente (sin cambios) |
| 6.8 | Árbol de talentos | brilloria-ui-ux | Validado técnicamente |
| 6.9 | Misiones | brilloria-ui-ux | Validado visualmente (sin cambios) |
| 6.10 | Mapa | brilloria-ui-ux | Validado técnicamente |
| 6.11 | Ventanas de información | brilloria-ui-ux | Validado técnicamente |
| 6.12 | Diálogos (controles detrás de la caja en 4:3) | brilloria-ui-ux | Validado técnicamente |
| 6.13 | Botones e iconos | brilloria-ui-ux | Validado visualmente (sin cambios) |
| 6.14 | Jerarquía tipográfica | brilloria-ui-ux | Validado técnicamente |
| 6.15 | Transiciones | brilloria-ui-ux | Implementado (ya estaba): las once pantallas entran con un fundido de 0,12–0,15 s y se cierran al momento. Leído en el código, no visto en movimiento |
| 6.16 | Respuesta visual al toque | brilloria-ui-ux | Implementado (ya estaba): los seis botones del HUD se hunden y sueltan un aro. Leído en el código; falta tocarlo en un móvil |
| 6.17 | Navegación táctil | brilloria-ui-ux | Pendiente: hay que tocarlo en un móvil |
| 6.18 | Tipografía igual en Mac y Android: fuente propia, Nunito (OFL), elegida por el usuario | brilloria-ui-ux | Implementado (v0.99.16): todas las pantallas repasadas en seis tamaños en el Mac; falta verla en un móvil |

Doce pantallas miradas en 16:9, 20:9 y 4:3. Los menús ya tenían buen acabado: se corrige lo que
fallaba y no se rehace ninguno.

- **HUD (UI-03, UI-11, UI-12)**: el aviso lateral se montaba sobre el objetivo cuando éste pasaba a dos
  líneas. Ahora mide lo mismo y lo sigue. (Al cerrar la fase 6 seguía montándose en cueva y templo;
  corregido en la fase 7.) «Brilla una esquirla» va a ese hueco y no al centro. La
  flecha se desvanece en combate.
- **Diálogos (UI-02, UI-04)**: los controles se apartan mientras se conversa y vuelven al acabar. Los ocho
  vecinos con modelo hablan con su cara.
- **Marco (UI-10)**: los títulos y paneles pisaban las esquinas doradas. Margen propio en `UiCard.ornate`,
  que vale para la ficha, el códice, la forja, la botica, la tienda y el fin de capítulo.
- **4:3 (UI-09)**: la cámara del héroe se aleja en huecos estrechos (`HeroPreview.fit_narrow`), en Equipo y
  en Héroe.
- **Comparación (6.5)**: al elegir una pieza de la mochila, sus tres botones ensanchaban el panel y lo
  sacaban del marco. Botones más ajustados.
- **Mapa (UI-05)**: bruma azulada en vez de casi negro con marco verde, caminos que se intuyen, «?» donde
  queda un paraje por descubrir y marcas amontonadas que se separan (`WorldMap.spread`).
- **Letra (UI-06)**: mínimo 13 en ficha, sets, menú, medallas y pasiva. En el árbol, los nombres largos
  van en dos líneas; sólo una palabra que no cabe baja de 13.
- **Códice (UI-07)**: retrato de los nueve enemigos. No hay silueta para los no conocidos: el códice ya daba
  sus nombres y datos.
- **Botica (UI-08)**: tan alta como su contenido. Equipo se queda igual: su hueco se llena con la mochila.
- **Archivos**: `scripts/ui/` (hud, dialogue_box, hud_notice, objective_arrow, world_map, map_fog, ui_card,
  codex_screen, apothecary_screen, ficha), `region_director.gd`, `render_portraits.gd`, `capture_place.gd`
  (`--talk`, `--notice`) y 17 imágenes en `assets/icons/portraits/`.
- **Capturas**: [diálogo](visual-progress/fase-6/1-dialogo-y-aviso.jpg), [mapa](visual-progress/fase-6/2-mapa.jpg),
  [códice](visual-progress/fase-6/3-codice.jpg), [héroe y botica](visual-progress/fase-6/4-heroe-y-botica.jpg),
  [equipo en 4:3](visual-progress/fase-6/5-equipo-4x3.jpg).
- **Pruebas**: 516 unitarias (tres nuevas) y prueba del juego (cinco comprobaciones nuevas) en verde.
- **Coste**: sin medir. No añade nodos 3D; los retratos se cargan al mostrarse.
- **Sin verificar**: los fundidos en movimiento, el tacto y todo en un Android, que además usa otra letra.

## Fase 7 · Animación y presentación

| # | Tarea | Skill | Estado |
|---|---|---|---|
| 7.1 | Vegetación | brilloria-environment-art | Validado visualmente, sin cambios |
| 7.2 | Agua | brilloria-environment-art | Validado visualmente, sin cambios |
| 7.3 | Viento | brilloria-environment-art | Validado visualmente, sin cambios |
| 7.4 | Luz ambiental | brilloria-environment-art | Validado técnicamente (rayos de luz) |
| 7.5 | Sombras | brilloria-environment-art | Validado visualmente, sin cambios |
| 7.6 | Partículas | brilloria-vfx | Validado técnicamente, sin cambios |
| 7.7 | Antorchas y luces | brilloria-environment-art | Validado técnicamente; centro de sala en las 27 salas del templo |
| 7.8 | Ritmo de combate | brilloria-vfx | Validado visualmente, sin cambios (espada, dagas, mandoble, arco y bastón) |
| 7.9 | Transiciones entre efectos | brilloria-vfx | Validado técnicamente (silueta del héroe) |
| 7.10 | Senda Baluarte: inspeccionar y mejorar | brilloria-vfx | Validado técnicamente |
| 7.11 | Senda Furia: inspeccionar y mejorar | brilloria-vfx | Validado técnicamente |

Primero se miró en movimiento (`capture_place --motion`: seis fotos cada 0,25 s). Lo que ya funcionaba
no se tocó.

- **Rayos de luz (7.4, ENV-10)**: anchos y cortos, parecían manchas pálidas sobre la tierra. Ahora son más
  finos (0,9–1,7 m), más largos y con hebras.
- **Interiores (7.7)**: la fogata de la cueva y las luces del templo no se notaban en el suelo. La fogata
  alumbra más sólo bajo techo; las tres luces de cada piso se concentran en la llegada, la sala central y
  la escalera (en el piso 3, la sala del corazón). Las mismas luces que antes. **Límite**: las otras salas
  del templo y el fondo de la cueva siguen sin foco propio.
- **Baluarte (7.10)**: el golpe devuelto no se veía. Sale un tajo azul del escudo hacia el que pegó.
- **Furia (7.11)**: no se veía nada. Por debajo de media vida (cuando la regla cura) avisa una vez, el
  mandoble late en rojo y la vida robada suelta chispas. Ninguna cifra de las sendas ha cambiado.
- **Capucha (7.9)**: las manchas blancas eran la silueta del héroe pintándose a través de su propia cabeza
  al inclinarse. Margen de 1,3 a 2,2 m; detrás de copa, tejado y arbolito la silueta sigue saliendo.
- **Aviso lateral (UI-03)**: el objetivo aparecía después sin cambiar de tamaño y el aviso no se recolocaba.
- **Archivos**: `senda_rules.gd`, `region_campfire.gd`, `interior_builder.gd`, `temple_builder.gd`,
  `light_shafts.gd`, `hero_silhouette.gdshader`, `hud.gd`, `smoke_main.gd`, `capture_place.gd`
  (`--motion`, `--level-up`).
- **Capturas**: [interiores](visual-progress/fase-7/interiores.jpg), [sendas](visual-progress/fase-7/sendas.jpg),
  [rayos](visual-progress/fase-7/rayos.jpg), [capucha](visual-progress/fase-7/capucha.jpg),
  [silueta](visual-progress/fase-7/silueta.jpg), [subir de nivel](visual-progress/fase-7/nivel.jpg).
- **Pruebas**: 516 unitarias y prueba del juego en verde (dos comprobaciones nuevas: aviso y Furia).
  Con Vulkan: aldea, templo, cueva y las dos sendas, y ningún emisor apagado se dibuja.
- **Coste (medido en Mac)**: mismas llamadas antes y después en cueva (67 + 16 de sombras), templo (51 + 9 y
  55 + 31) y aldea (117 + 15). Grupo de cinco enemigos: 131 + 27 antes, 131 + 28 ahora; con el HUD ya pasaba
  de 150 y pasa a la fase 8. No mide el coste por píxel de la luz de la fogata, que ahora alcanza más.
- **Sin verificar**: las sendas en el bosque gris, la luz de los jefes sobre agua y suelo, los duelos de
  bots y todo en un Android.

## Fase 8 · Optimización y calidad final

| # | Tarea | Skill | Estado |
|---|---|---|---|
| 8.1 | Llamadas de dibujo | brilloria-android-performance | Implementado: molino, ciénaga, pelea, lo alto de la cascada, Hondonada (161 → 138) y Cresta (159 → 128 y 153 → 120), por debajo de 150; el pie de la cascada, de 150–156 a 146–148, medido en cinco puntos |
| 8.2 | Triángulos | brilloria-android-performance | Validado técnicamente (Mac): todo lo medido por debajo de 100 000 (el máximo, lo alto de la cascada: 92 847) |
| 8.3 | Memoria | brilloria-android-performance | Validado técnicamente en Mac: +5 MB de memoria gráfica en la Plaza y +4 en el bosque |
| 8.4 | Shaders | brilloria-android-performance | Revisado en el código; coste por píxel sin medir: en el Mac el ruido (0,4 ms) tapa las diferencias. Hace falta el teléfono |
| 8.5 | Partículas | brilloria-android-performance | Validado técnicamente (fase 7): ningún emisor apagado se dibuja con Vulkan |
| 8.6 | Texturas | brilloria-android-performance | Validado técnicamente (Mac): 21 MB menos de memoria gráfica |
| 8.7 | Iluminación | brilloria-android-performance | Implementado: las fogatas y llamas sin encender ya no cuentan como luz; pendiente medir en móvil la fogata de la cueva, que alcanza más |
| 8.8 | Sombras | brilloria-android-performance | Implementado: Plaza de 26 a 12 llamadas, cascada de 37 a 27 |
| 8.9 | Escenas exigentes | brilloria-android-performance | Implementado; ver la tabla |
| 8.10 | Estabilidad | brilloria-android-performance | Validado técnicamente (Mac): sesión larga con `tools/region/soak.gd`; una fuga corregida |
| 8.11 | Resoluciones y proporciones | brilloria-android-performance | Validado visualmente en la Plaza (20:9, 4:3 y calidad Baja) y en los menús (fase 6) |
| 8.12 | Android (sin medir en teléfono) | brilloria-android-performance | Pendiente: hace falta un teléfono |

Llamadas = visibles + sombras + unas 30 del HUD. Tope: 150. Medido en Mac, mismo encuadre.

| Encuadre | Antes | Ahora | Triángulos antes → ahora |
|---|---|---|---|
| Plaza | 179 | **147** | 69 530 → 75 498 |
| Aldea | 160 | **150** | 71 580 → 72 110 |
| Cascada | 192 | 147–153 | 74 044 → 79 189–81 493 |
| Molino | 181 | **148** | 84 639 → 84 494 |
| Ciénaga (con enemigos) | 160 | **144** | 71 790 → 73 440 |
| Pelea con cinco enemigos | 188 | **146** | 76 116 → 76 259 |

- **Cómo se buscó**: `--breakdown` engañaba (esconde una rama y mide, pero la escena cambia mientras tanto).
  `capture_place --census` cuenta lo que hay dentro de la cámara sin esconder nada.
- **Plaza**: lo quieto no se fundía nunca (sólo en el bosque). `MeshBatcher.bake_split` funde también los
  trozos pequeños de lotes partidos. Celdas de 6 m: con 12 m bajaban 13 llamadas más y subían 16 000 triángulos.
- **Cascada y canal**: compuertas y palancas, en cuatro lotes que siguen a sus nodos (una sola malla desde la séptima parte).
- **Sitios de `ForestDressing`**: fundidos por celdas, con una malla de sombra por sitio.
- **Cambio visible**: la sombra de las farolas de la Plaza tiene ahora la forma de la farola. Antes salía
  engordada porque el contorno de tinta también proyectaba sombra.
- **Carga**: fundir sumaba medio segundo en la Plaza porque pedía cada malla a la gráfica una vez por pieza.
  Con los datos guardados durante la tanda queda en unos 60 ms más (2,42 → 2,48 s en frío); el bosque, igual.
- **Descartado**: fundir las plantas con viento (en el bosque son 8–15 lotes) y los cofres (uno en pantalla).
- **Sin explicar del todo**: una captura de la cascada con Vulkan salió con un triángulo de suelo vacío, con seis
  procesos a la vez. No se repitió en cuatro intentos; por los triángulos que faltaban, parece un trozo sin cargar.
  En la cuarta parte se repitió en el molino, siempre en capturas que se quedaban colgadas: la pila de hilos
  de dos cuelgues muestra a Godot esperando al compilador de shaders de macOS, saturado por seis Vulkan a la
  vez. Lanzado con menos carga sale entero. Es la explicación más probable, no una prueba.
- **Enemigos (segunda parte)**: cada uno eran 5–8 mallas porque borde de luz, brillo, emisión y contorno
  cambian de pieza a pieza. `ModelMerger.whole` guarda esos valores en el vértice (`toon_pieces.gdshader`):
  una malla, su contorno y la mancha de sombra. Montar un enemigo repetido tarda lo mismo (≤ 1,1 ms); el
  primero de cada clase, hasta 2 ms más.
- **Cambio visible en los enemigos**: patas, hojas y piezas fundidas tienen contorno; antes casi no se veía,
  porque se tomaba por dirección del contorno la tangente que traen las esferas y cápsulas de Godot.
- **Jefes y armas (tercera parte)**: mismo defecto de contorno. Los tres jefes van también por `whole`; lo que
  cambia de brillo en la pelea (brasas, ojo, núcleo, pétalos, coraza) conserva su material (`live`). En las
  mallas que ya juntan varias piezas, el contorno sale por la media de las normales de cada punto: al Draco se
  le van las rayas negras sueltas de las hojas. `merge` por color (armas, adornos, terrazas) guarda la
  dirección en CUSTOM0. `ModelMerger.rig` ya no lo usaba nadie y se quitó.
  Una malla menos por jefe, mismos triángulos; montar el Ciervo o el Draco tarda unos 3 ms menos y la Raíz, igual.
  [Jefes, antes y después](visual-progress/fase-8/jefes.jpg).
- **Molino, cascada y armas (cuarta parte)**: cada arma, una malla por mano (`ModelMerger.whole` con `rigid`;
  el color de la emisión va en CUSTOM1): el héroe pasa de 16 a 13 llamadas en todo el juego. Las lomas juntan
  talud, peldaños y piedras; las dos peñas que tapan la gruta van en un lote, y lo alto de la cascada se funde
  entero y no por celdas. La hoja recta con su punta es ahora una pieza (`HeroModel._blade`): pegadas, las
  caras de dentro asomaban en el contorno.
  **Cambio visible**: hojas y bastones llevan contorno completo.
  En las capturas repetidas, las llamadas varían en 2–5 porque los enemigos pasean.
  [Molino y armas, antes y después](visual-progress/fase-8/molino-y-armas.jpg).
- **Lo alto de la cascada y la pelea (quinta parte)**: las esferas y conos de Godot traen triángulos de área
  nula en los polos y las puntas (60 de los 198 de una copa). `PropFactory.faces` los quita de todas las piezas:
  lo alto baja de 102 747 a 92 847. Las peñas pierden además la tapa enterrada. Cada trozo usa una sola variante
  de copa (dos llamadas menos por trozo que tenía las dos), y cada foco de Penumbra es una malla.
  Descartado: el musgo de media esfera; ahorraba unos 5 700 más, pero se veía distinto.
  `capture_place --census` da ahora los triángulos por malla y material.
  [Lo alto y la pelea, antes y después](visual-progress/fase-8/alto-y-pelea.jpg).
- **Texturas, luz y estabilidad (sexta parte)**:
  - Las seis texturas de los personajes KayKit entran a 512 px (eran 1024 sin comprimir) y sin mipmaps, que su
    shader (`filter_nearest`) no lee: Plaza de 271 a 250 MB de memoria gráfica, bosque de 292 a 270. La espuma
    del agua gana mipmaps, que su shader sí pedía.
  - `RegionCampfire` y `GuardianFlame` apagan su luz hasta encenderse: con energía 0 se calculaba igual.
  - `tools/region/soak.gd` (nueva) da vueltas por los seis lugares, pelea y compara cada lugar vuelta a vuelta.
    Encontró una malla sin liberar por cada entrada al bosque (`ForestDecor.warm_up_node`), corregida, y varias
    listas que engordaban en cada viaje (`HeroModel._lite_cache`, `MeshBatcher._baked_materials`,
    `ToonMaterials._cut`, `UiStyle._boxes`), ahora con limpieza o tope.
- **Pie de la cascada (séptima parte)**: compuertas y palancas de los dos canales pasan de cuatro lotes a una
  malla con un hueso por pieza (`ForestBuilder.add_moving` y `ModelMerger.whole`): de 12 llamadas a 3. `MovingLot`
  se quita. El suelo de cada boca de cueva, de tres llamadas a una. `RigDriver` sólo toca el hueso que se mueve.
  Corregido de paso: un material duplicado antes por otro devolvía un tinte transparente y `ModelMerger` dejaba
  su pieza sin fundir. Vista también con las compuertas a medio subir (`capture_place --sluices`) y con Vulkan.
- **Capturas de enemigos**: [antes y después](visual-progress/fase-8/enemigos.jpg).
- **Archivos**: `mesh_batcher.gd`, `moving_lot.gd` (nuevo), `arena_builder.gd`, `forest_builder.gd`,
  `forest_dressing.gd`, `side_props.gd`, `capture_place.gd` (`--census`, `--sluices`), `test_performance.gd`,
  `smoke_main.gd`.
- **Capturas**: [pie de la cascada](visual-progress/fase-8/pie-de-la-cascada.jpg), [Plaza y cascada, antes y después](visual-progress/fase-8/plaza-y-cascada.jpg).
- **Interfaz en otras pantallas (octava parte, 8.13)**. Skill: brilloria-ui-ux.
  - *Problema*: sólo el HUD respetaba la zona segura. En un móvil 21:9 con cámara, la ficha, la forja, la
    botica, la tienda, el Códice, el registro y la creación de héroe dejaban el nombre, el botón de cerrar y
    columnas enteras bajo la cámara. Además se cortaban textos en cualquier pantalla: los avisos largos
    («Las doce esquirlas: +10 % de vida máxima. Un cofre épico…» se salía por los dos lados y pisaba el
    botín y el objetivo), los nombres largos del botín y de «Equipar», el objetivo de más de dos líneas, la
    segunda línea de la cinta de maestría, los botones de habilidad del Códice («Golpe sís», «Tajo asce») y
    el letrero de los huecos de set.
  - *Solución*: `SafeAreaFrame.pad()` da a cada menú a pantalla completa su margen de siempre o el que pida
    la cámara (el fondo sigue llegando al borde), y `centered_room()` hace lo mismo con mapa, viaje y altar.
    `HudBanner` parte el aviso en dos líneas dentro del hueco que hay entre el botín y el objetivo;
    `UiStyle.text_fit()` encoge y, si no basta, acaba en «…»; el objetivo admite una tercera línea; los
    botones del Códice pasan a la línea siguiente (y suben de 32 a 40 de alto). En 16:9 sin cámara los menús
    no se mueven.
  - *Herramienta nueva*: `tools/preview/ui_sizes.gd` recorre 34 pantallas en seis tamaños (16:9, 20:9 y 21:9
    con cámara, 16:10, 4:3 y plegable), guarda una imagen de cada una y comprueba sola zona segura, textos
    cortados, solapes y botones bajos. Antes: 136 problemas en nueve pantallas y dos tamaños; ahora, 0 en
    las 34 y los seis (también con Vulkan en 21:9).
  - *Archivos*: `safe_area_frame.gd`, `ui_style.gd`, `hud.gd`, `hud_banner.gd`, `quest_tracker.gd`,
    `loot_feed.gd`, `quick_equip.gd`, `character_sheet.gd`, `sets_tab.gd`, `weapons_tab.gd`,
    `character_creation.gd`, `codex_screen.gd`, `forge_screen.gd`, `apothecary_screen.gd`, `chest_screen.gd`,
    `settings_screen.gd`, `world_map.gd`, `travel_panel.gd`, `world_travel_panel.gd`, `test_hud.gd`.
  - *Capturas*: [antes y después](visual-progress/fase-8/interfaz-antes-despues.jpg), [plegable](visual-progress/fase-8/interfaz-plegable.jpg).
- **Todo el mapa (novena parte)**. Skills: brilloria-android-performance, brilloria-environment-art,
  brilloria-level-design. Repaso de los ocho lugares que existen (Plaza, claro del prólogo, Bosque, cueva,
  templo, guarida, gruta y Dunas) con la misma herramienta y el mismo encuadre de llegada.
  - *Sombras de las Dunas y del claro del prólogo*. Problema: como la Plaza antes de la v1.0, cada lote de
    decorado daba su sombra por celda: 78 llamadas de sombra en las Dunas y 77 en el claro, casi tantas
    como las visibles. Solución: `shadow_cell = PLAZA_SHADOW` en `dunes_builder.gd` y `clearing_builder.gd`
    (una malla «sólo sombra»). Medido en Mac: Dunas 92 + 78 → 92 + 6; claro 86 + 77 → 86 + 4; mismos
    triángulos (35 738 y 43 532) y misma imagen.
  - *Sombras de la cueva y del templo*. Además de `shadow_whole`, el decorado toon va a una malla de
    sombra (`shadow_cell = 200`): cueva, cornisa, 38 → 29 llamadas de sombra; templo, piso 2, 31 → 20.
    Misma imagen.
  - *Salas del templo (LVL-08)*. Problema: el suelo era el mismo gris de pared a pared en las nueve salas
    de cada piso y sólo las tres con foco tenían un punto al que mirar. Solución:
    `TempleBuilder._path_amount()` pinta la losa clara y pisada en el centro de cada sala y deja el musgo y
    lo oscuro hacia los muros; es la máscara del suelo, sin mallas ni luces nuevas (llamadas y triángulos,
    los mismos ±1). [Antes y después](visual-progress/fase-8/templo-salas-antes-despues.jpg).
  - *Nombre de élite repetido*. Un escarabajo de élite con el rasgo de coraza se llamaba «Escarabajo
    acorazado acorazado» (visto en la captura del zócalo del templo). `EliteAffix.make_data()` pone «de
    élite» cuando el nombre ya acaba en el rasgo. Prueba en `test_elite_affixes`.
  - *Mirado sin cambios*: lomas y riscos (5.4: escarpe, miradores del Marchito y de la Ciénaga, lo alto de
    la cascada, Cresta, zócalo del templo y cornisa de la cueva tienen pared, talud o escalera); arco y
    bastón fotograma a fotograma (7.8); Ciervo y Draco con sus avisos sobre hierba y camino (3.14); senda
    en el bosque gris; río y hojas en seis fotogramas (4.10); niebla y fondo de cada lugar (4.8).
  - *Duelos de bots* (`boss_duel.gd`, antes del programa y ahora, una pasada cada uno): Raíz y Rey Limo
    ganan en todos los casos (sólo pasados ahora); Ciervo y Draco dan el mismo resultado antes y ahora (el Ciervo con dagas y
    esquiva agota los 240 s con el jefe al 1–3 % en los dos: es de antes del programa y no se ha tocado).
  - *Observado y sin tocar*: las Dunas tienen poco decorado (es el valle de llegada de la región 2).
  - *Pruebas*: 532 unitarias, 0 fallos; `Smoke: OK`; Dunas, claro, cueva y templo con Vulkan, sin fallos
    de dibujo. Nada verificado en Android.
  - *Rendimiento*: sin nodos nuevos en el HUD; los avisos calculan sus líneas al mostrarse, no al dibujar.
  - *Sin hacer*: tocarlo en un móvil (6.17) y ver los textos con Roboto, la fuente de Android.
- **Pruebas**: 532 unitarias (cuatro nuevas de interfaz) y prueba del juego en verde.
| 8.13 | HUD y menús en distintos móviles | brilloria-ui-ux | Validado técnicamente (Mac); falta tocarlo en un móvil |
