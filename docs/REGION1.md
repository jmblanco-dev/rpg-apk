# Región 1 — Bosque sin color (prompt 4, v0.49.0)

Rehace desde cero el capítulo 1 (antes «Bosque Esmeralda»: tres hogueras grises, Pip, reto de
Lumo y santuario de tres salas). El prólogo, la Plaza del Corazón y Bram no cambian.

## Decisiones (respuestas del usuario, diciembre de 2026)

| Tema | Decisión |
|---|---|
| Capítulo 1 anterior | Se rehace desde cero. Las partidas que ya lo terminaron lo dan por completado; las que iban a medias empiezan la región nueva (conservan nivel, equipo y cartera). |
| Base | Aldea nueva dentro del bosque, junto a la Abuela Rama: fogata, cambio de sets, altar de portales y misiones. La Plaza sigue siendo el centro entre regiones. |
| Mapa | Exterior continuo (aldea, bosque marchito, cascada gris, claro de la higuera) + interiores con su propia carga (cueva de raíces y templo). En los interiores no hay waypoint. |
| Enemigos | Base: lobo de ceniza, escarabajo acorazado, champiñón saltarín y espectro de raíz. Subjefe: Rey Limo (suelta la llave del piso 3). Jefe: Ciervo de Ceniza, guardián del fragmento. El fragmento es el Cristal de Vida. |
| Personajes | Abuela Rama (principal e higueras) y Sefi (mapa y pistas de esquirlas). Pip y el reto de Lumo desaparecen; Lumo sigue comentando. v0.75.0: vecinos (Brezo, Tilo y el abuelo Cano, `RegionVillagers`) con frases según el avance, y Noctra asoma al encender la tercera llama. |
| Mejora de las esquirlas | v1.2 · El Espejo del Alba: +5 % de vida máxima al encajar 4 y otro +5 % al encajar 8; con las 12, la Cámara del Alba. |
| Bloques pesados | Se mueven rodando contra ellos (o con cualquier habilidad de desplazamiento): vale con cualquier arma. |
| Títulos | Algunos logros dan un título; se elige en el códice y se ve bajo el nombre en el panel del héroe. |

## Decisiones técnicas tomadas al implementar

- **Verticalidad sin alturas reales.** Héroe y enemigos se mueven siempre a y = 0 (toda la IA y
  la física lo suponen). La cueva tiene dos niveles en el mismo plano, separados por paredes:
  la galería alta está rodeada de una sima (suelo decorativo muy por debajo, sin colisión que
  pisar) y se sube y se baja trepando por raíces (fundido corto). Se lee como altura sin tocar
  la física.
- **El templo, un piso por carga.** Cada piso es una escena pequeña (`location = temple`,
  bandera `temple_floor`). Subir es una escalera con fundido. Así cada piso cabe en memoria
  de móvil y los puzzles no se estorban.
- **Puzzles: lógica pura y separada del dibujo.** `TorchPuzzle`, `BlockPuzzle`, `BeamPuzzle` y
  `SluicePuzzle` son `RefCounted` sin nodos, con tests. Los builders sólo los dibujan.
- **Fogatas de viaje.** Una por subzona. Se encienden solas al acercarse la primera vez
  (descubrir). Interactuar abre el panel: descansar (lo de siempre: cura y hace volver a los
  campamentos) o viajar a otra fogata descubierta. El altar de la aldea lleva además a la Plaza.
- **Misión seguida.** La elige el jugador con «Seguir» (bandera `tracked`). Si la seguida
  acaba, se pasa a la primera principal activa.
- **Waypoint.** Flecha en el borde del héroe con la distancia, hacia el paso de la misión
  seguida. Si el paso está en otro lugar, señala la puerta que lleva allí. Se oculta a menos
  de 4 m y en interiores.
- **Esquirlas.** Doce. Cada una da 5 gemas y su propio logro pequeño («Esquirla: …»). Se ven
  (y quedan marcadas en el mapa) al pasar a menos de 6 m. Desde la v1.2 son los trozos del
  Espejo del Alba: ver la sección del final.
- **Cofres.** Fijos y de una vez. Común: oro y materiales. Raro: una pieza de equipo de calidad
  común (literal del prompt) y oro. Épico (v0.51.0): un arma Rara (Épica el 10 %) y
  fragmentos de mejora. Legendario: una pieza única de calidad legendaria, que sólo sale de
  ese cofre. Hay dos: el del jefe final y el del gran secreto.
- **Piezas únicas**: Colgante del Ciervo (jefe, Legendaria), Anillo de las esquirlas (todas
  las esquirlas, **Épica** desde la v0.51.0, en un cofre épico) y Semilla eterna (Legendaria).
- **El gran secreto** (v0.51.0): al fondo de la grieta de la cámara honda de la cueva hay un
  destello sin marca en el mapa; al examinarlo (+10 gemas) aparece el cofre legendario.
- **Zonas de habilidad.** Franjas de espinas de Penumbra que hacen daño al andar; rodando no
  (la voltereta ya es invulnerable). Llevan a esquirlas y a cofres escondidos.
- **Color parcial.** Cada higuera restaurada abre un foco de color (el shader de Penumbra admite
  4); el cristal, al volver, restaura todo.

## Mapa

v0.52.0: el exterior pasa de 80 × 80 m a **240 × 200 m** y se carga por trozos (ver «Mapa
grande» y `docs/STREAMING.md`).

| Lugar | Carga | Fogata | Nivel | Qué hay |
|---|---|---|---|---|
| Aldea de Rama | exterior (esquina +X+Z) | altar (viaje a la Plaza) | — | Rama, Sefi, Brezo, Tilo, Cano, piedra de sets, base, portal; huerto y mástil de banderines (v1.0.1) |
| Bosque marchito | exterior (centro) | sí | 2–9 | corro de tocones, recinto de espinas, semilla |
| Cascada gris | exterior (norte) | sí | 2–9 | cascada, estanque, compuertas y molino, hueco tras la cascada |
| Claro de la higuera | exterior (oeste) | sí | 2–9 | 1.ª higuera, camino a la cueva |
| Hondonada húmeda | exterior (sur), nueva | sí | 2–9 | 2.ª higuera y el nido de alimañas; setas, niebla |
| Cresta de ceniza | exterior (este, al otro lado del río), nueva | sí | 2–9 | entre acantilados con tres subidas; lobos; cornisa sobre el río con el mirador de Sefi (v1.0.1) |
| Ciénaga de raíces | exterior (noroeste), nueva | sí | 2–9 | 3.ª higuera, los tres focos de Penumbra y la guarida de la Raíz Apagada; charcos y juncos |
| Cueva de raíces | interior | sí | 5–10 | galería alta (se trepa por raíces), cámara honda tras espinas, gran secreto |
| Templo del Bosque | interior, 3 pisos | piso 1 | 7–12 | puzzles, Rey Limo (piso 2), Ciervo de Ceniza (piso 3) |

Los campamentos son fijos (`RegionOne.CAMPS`): no hay aparición constante. Vuelven al descansar
en una fogata o al morir.

### Alturas (v1.0.2): el valle es un cuenco

El valle central (Bosque marchito, Claro de la higuera, Ciénaga) queda llano y el mapa sube
hacia el norte y el oeste. Los datos están en `ForestLayout.PLATEAUS`; el suelo de los trozos
sube en ellas (`ForestDecor.ground_height`) y el talud y los accesos los hace `TerraceBuilder`.

| Pieza | Alto | Acceso | Qué hay arriba |
|---|---|---|---|
| Meseta de la Cresta (`crest`) | 2,4 m | tres escalinatas, una por camino | fogata, dos campamentos, mirador de Sefi y su cofre |
| Gradas del Templo (`temple`) | 1,2 m, y el zócalo 2,4 m | dos escalinatas al sur | campamento de la entrada; el templo, en lo más alto |
| Repisa de la cueva (`cave`) | 1,2 m | escalinata al este | la boca de la cueva |
| Cornisa del oeste (`west_ledge`, `west_ledge_end`) | 1,2 m | andando desde la repisa; escala de cuerda al final | ruta cueva → templo que salta los dos campamentos del camino del oeste |
| Rellano del molino (`mill`) | 1,2 m | escalinata tras la casa | el pie de la escala del molinero (lo alto de la cascada, 2,4 m) |
| Balcón de llegada (`arrival`) | 1,2 m | escalinata hacia la aldea | el portal |
| Ribazos de la Hondonada (`bank_north`, `bank_west`) | 0,8 m | no se suben | nada: hacen que la Hondonada se lea hundida |

Reglas (decididas con el usuario):

- **Sólo se pelea en el mismo nivel** (`Ground.same_level`, más de 1,15 m de diferencia): ni
  golpe, ni habilidad, ni proyectil, ni apuntado, para el héroe y para los enemigos.
- **Escalinata**: se sube andando, los enemigos también, y el combate sigue en ella.
- **Escala** (`Ladder`): se sube con el botón de acción y ningún enemigo la usa; quien te
  perseguía se rinde a los 3 s y, si es normal, se cura. Un golpe a media subida te deja al
  pie. Miradores, rellano del escarpe, lo alto de la cascada y cornisa de la cueva.
- **Escala de cuerda**: nace recogida arriba, se suelta desde ahí y queda puesta (bandera
  `r1_sc_ladder_<id>`). En el trazado cuenta como cerrada.
- Ya no hay toboganes en la región ni barrera de enemigos al pie de las rampas.

Descartadas (decisión de cierre de las alturas; se pueden retomar con otro trazado): el **Paso del escarpe** (su puente tenía que pasar por
encima de un camino y el suelo sólo tiene una altura por punto) y el **Camino alto del norte**
(cruzaba el camino del vado del norte por el mismo motivo y, al llegar a la Peña del Alba, se
saltaba el paso del cántaro `sd_falls` que la guarda). Sus variantes sin esos cruces no
acortaban ningún recorrido ni llevaban a nada: no se construye relleno.

Comprobación en el juego: `tools/region/heights_check.gd`.

### Mapa grande (v0.52.0)

- **Datos**: `RegionOne` guarda las posiciones (todas las de antes con sus mismos ids:
  fogatas, cofres, esquirlas, semillas, banderas; las partidas guardadas siguen valiendo) y
  `ForestLayout` el trazado: caminos (polilíneas), el río (5 m de ancho, de norte a sur entre
  el bosque y la aldea) con **un puente** (camino principal) y **dos vados** (centro y
  cascada), **acantilados** (la Cresta con tres subidas, el escarpe entre Ciénaga y Cascada y
  la pared de la cascada), **raíces gigantes** caídas y **zarzas** de Penumbra (hacen daño
  andando; rodando no) que cierran un atajo.
  v1.0.1: cada camino tiene su ancho (`PATH_WIDTHS`): la llegada, la más ancha; los rodeos, más
  estrechos; desvíos, atajos y sendas, medio borrados por la hierba.
  Desde la v0.61.0 cada cruce del río es una franja seca del ancho de lo que se pisa
  (`ForestLayout.CROSSING_HALF`: puente 1,2 m a cada lado, vados 3 m, tronco y puente de
  raíces 0,9 m). Las peñas de los acantilados (`ForestDecor.crags`) chocan con la forma de
  sus tres bloques, y `layout_check` también las cuenta.
  Desde la v0.62.1 los vados miden 1,4 m a cada lado: dos hileras de piedras planas, juntas,
  como un camino. La colisión del río son tramos que se cortan justo en cada cruce
  (`ForestLayout.river_collision_runs`) y sólo se alargan en las juntas entre tramos.
  En la v0.63.0 el agua ganó profundidad, brillos, espuma alrededor de piedras y postes,
  rocas en la corriente y ondas al vadear (`WaterFX`; `ForestLayout.wading` dice si se pisa
  agua: sólo en los vados).
  Desde la v0.63.1 el agua y su lecho siguen una curva suave por el cauce
  (`ForestLayout.river_samples`); la colisión sigue usando la polilínea `RIVER` (se separan
  como mucho 0,43 m).
- **Rutas**: aldea → puente → Bosque marchito; de ahí al norte (Cascada), al oeste (Claro →
  cueva), al noroeste (Ciénaga → Templo) y al sur (Hondonada, que vuelve al Claro). Al templo
  también se llega desde la cueva por el oeste. La Cresta, por el camino del este (sin cruzar
  el río) o por cualquiera de los dos vados.
- **Comprobación**: `tools/region/layout_check.gd` recorre el mapa en una rejilla de 1 m desde
  el portal y mira que se llegue a todo (fogatas, puertas, higueras, cofres, esquirlas,
  campamentos, focos…) y que ningún camino atraviese un obstáculo. Lo usa
  `tests/test_forest_layout.gd`. `tools/region/layout_map.gd` dibuja la planta en
  `.preview/region/layout.png`.
- **Campamentos**: 15 (los 10 de antes repartidos y 5 en las subzonas nuevas). Los jefes de
  grupo y el ajuste de experiencia llegan en la v0.54.0 (ver «Contenido y dificultad»).
- **Decorado**: por trozos de 16 m (`ForestDecor`), con estilo propio por subzona usando las
  piezas que ya había; las piezas nuevas llegan en la v0.53.0.

### Contenido y dificultad (v0.54.0)

- **Vida de los enemigos comunes (v1.0)**: lobo, seta, espectro y escarabajo multiplican
  su vida por 0,75 × su nivel (`EnemyData.level_health`, `EnemyScaling`): un lobo de nivel
  5 tiene 235 de vida (antes 63). El daño de campamento vuelve a ×1,0 (fue ×1,3). Un
  campamento dura 5–7 s con el primer equipo y 8–12 s si lleva jefe de grupo; antes, 1–2 s
  en toda la región. Las peleas por oleadas se alargan con ella: las salas de reto, de
  4–18 s a 11–51 s (pisos 1–2) y 34–86 s (piso 3); la Prueba del ocaso, de medio minuto
  a 1–2,5 min. Lo que invoca un jefe no la lleva. Medido con `tools/balance/camp_bot.gd`
  (docs/AUDIT_V1.md §48–49).
- **Campamentos**: 19 en el exterior (cuatro nuevos: camino del tronco, camino del oeste,
  camino del este y el vado del norte) y 4 en la cueva. Sólo los cuatro tipos base.
- **Jefes de grupo**: en 7 campamentos (6 del exterior y 1 de la cueva; 9 desde la v0.60.0) el primer miembro es
  un jefe (`EnemyData.as_leader`): mismo tipo y mismo id (cuenta para las misiones de bajas),
  ×2,6 de vida, ×1,4 de daño, ×3,5 de experiencia, ×1,3 de tamaño, sin retroceso, rango
  élite (barra arriba con su nombre, botín de subjefe) y una **corona de brasas dorada**
  (`BeastModel`) que se ve de lejos incluso en la Penumbra. Nombres: *Lobo alfa*,
  *Escarabajo coloso*, *Champiñón anciano* y *Espectro mayor*.
- **Atajos que se abren al volver** (`ForestLayout.SHORTCUTS`, `ShortcutGate`): cerrados,
  obligan a dar la vuelta; sólo se abren desde su lado bueno (desde el otro, Lumo avisa).
  Quedan abiertos en la partida (`r1_sc_<id>`).

  | Atajo | Barrera | Se abre desde | Ahorra |
  |---|---|---|---|
  | Tronco sobre el río | árbol muerto en la orilla: se empuja y cae sobre el río | la Hondonada (oeste) | 76 m → 10 m entre la Hondonada y la aldea |
  | Raíz seca del sur | raíz gris con brasas, entre dos murallas de raíces: se prende con el farol | la Ciénaga | 92 m → 4 m entre el camino de la cueva y la Ciénaga |
  | Raíz seca del oeste | igual, con muralla al norte y al sur | el camino del oeste | 53 m → 3 m entre el camino del oeste y la Ciénaga |

  `layout_check` cuenta los atajos como cerrados (todo se alcanza sin ellos) y mira que cada
  uno ahorre al menos 40 m y que abierto una sus dos lados.
- **Secretos fuera del camino**: tres destellos escondidos (`RegionOne.FOREST_SECRETS`, 5
  gemas cada uno: *La guarida del alfa*, *El tocón hueco*, *La hoguera vieja*), cada uno
  dentro de un corro de setas que sólo se ve de cerca, y tres cofres escondidos
  (`RegionOne.HIDDEN_CHESTS`: dos raros y uno épico) que el mapa no marca hasta pasar cerca.
- **Experiencia por tramos** (`XpBudget`, `tools/region/xp_budget.gd`): misiones, jefes,
  enemigos de la historia y cada campamento una vez y media (lo normal: volver a pasar por
  media región tras descansar). Curva por tramos desde la v0.81.0 (antes 60 · n^1,5); en la
  v0.54.0 bajaron las recompensas: lobo 26 → 13, escarabajo 55 → 28, champiñón 20 → 10, espectro 38 → 19, Raíz
  Apagada 450 → 350.

  | Tramo | XP | Acumulado | Nivel al acabar |
  |---|---|---|---|
  | Prólogo | 696 | 696 | 3 |
  | Bosque y cueva | 4 625 | 5 321 | 8 |
  | Templo y Rama | 3 458 | 8 779 | 10 |
  | Cántaro y Raíces hondas (v0.59.0) | 449 | 9 228 | 10 |
  | Secundarias y la Prueba (v0.60.0) | 1 474 | 10 702 | 11 |

  (Con la curva por tramos, v0.81.0. El 12 llega a los 12 715: repitiendo campamentos.)

  Desde la v0.60.0, cinco campamentos del exterior mezclan tipos y dos más tienen jefe (9
  en total). Una pasada por los 19 campamentos del exterior da 1 133 XP; la cueva, 168.
  v0.75.0: los tres encuentros hechos a mano (`RegionEncounters`: la emboscada del puente,
  los guardianes de la higuera del claro de los espectros y las sombras delante del sello)
  suman 301 XP al bosque, que deja al héroe en el 9 (antes, justo en el 8). El test del
  ritmo pide nivel 8–9 al salir del bosque y 10–12 al acabar la región.
- **Tiempo de juego** (v0.60.0, `TimeBudget`, `tools/region/time_budget.gd`): minutos por
  actividad (campamento 0,5, oleada 0,4, cofre 0,15, puzzle 2,5, jefe 3, mirador 1,5…) y lo
  que se tarda en caminar a 5,6 m/s. El test pedía 2–3 h para toda la región; con la savia
  del templo (v1.1: dos enigmas, tres estanques a 2 min y 4 min de idas y vueltas del examen)
  el tope sube a 3 h 20 min.

  | Tramo | Minutos | Acumulado |
  |---|---|---|
  | Prólogo | 5 | 0 h 05 |
  | Bosque y cueva | 64 | 1 h 09 |
  | Templo y Rama | 82 | 2 h 31 |
  | Cántaro y Raíces hondas | 15 | 2 h 47 |
  | Secundarias y la Prueba | 24 | 3 h 10 |

## Misiones

Principales: `forest_call` (llegar y hablar con Rama) → `r1_temple` → `r1_heart`.
Secundarias encadenadas, la historia de las higueras (abre el templo):

1. `r1_figs_call` — *Las higueras dormidas*: ir al claro y ver la primera higuera.
2. `r1_seeds` — *Semillas perdidas*: tres semillas (bosque, cascada, cueva) → 1.ª higuera.
3. `r1_vermin` — *Alimañas en las raíces*: seis alimañas del nido → 2.ª higuera.
4. `r1_corruption` — *Savia corrupta*: quemar tres focos de Penumbra (cada uno suelta dos espectros) → **la Raíz Apagada**, subjefe del bosque (v0.51.0), brota en su guarida junto a la higuera (`RegionOne.ROOT_LAIR`) → 3.ª higuera.
5. `r1_clues` — *Pistas del fragmento*: Rama explica el templo, pero sus raíces aún lo guardan.
6. `r1_seal` — *El sello de raíces* (v0.73.0, pide también `r1_sefi`): encender las tres
   llamas de los guardianes (`RegionOne.GUARDIAN_FLAMES`: gruta de la cascada, tras el puzzle
   del canal; cresta de ceniza; galería de la cueva). Cada una cuenta un eco lumenari
   (`FLAME_ECHOES`). Después se abre el sello de la puerta y empieza `r1_temple`.

Aparte, `r1_sefi` (*El mapa de Sefi*): encender fogatas. Sefi da pistas de las esquirlas que faltan.
Sin su mapa no se abre el sello: dentro del templo no hay flecha.

Secundarias de la v0.54.0 (`ForestExtras`):

- `r1_leaders` — *Jefes de manada* (Sefi, al hablar con ella tras su mapa): derrotar cuatro
  jefes de grupo y volver con ella. 200 XP.
- `r1_glowcaps` — *Luz para la Hondonada* (Rama, tras las alimañas): cinco setas de luz que
  sólo crecen mientras se buscan, y llevárselas. 150 XP.
- `r1_shortcuts` — *Atajos del bosque* (Lumo, al ver el primer atajo): abrir los tres. 150 XP.

Secundarias del final (v0.60.0, `SideQuests`):

- `r1_canal` — *El canal del molino* (Rama, tras las semillas; pide el molino girando):
  abrir en orden las tres compuertas (`SideQuests.CANAL_GATES`, banderas `r1_canal_<i>`),
  entrar en la **Alberca vieja** (`SapSpots` `sd_canal`, una reja que sube la rueda, sin
  semillero) y volver con Rama. 220 XP, 160 de oro. Cofre épico `e_canal`.
- `r1_lookouts` — *Los miradores de Sefi* (Sefi, tras su mapa): seis miradores
  (`SideQuests.LOOKOUTS`, `r1_look_<zona>`), cada uno con un cofre común (`c_look_<zona>`) y
  que descubre los cofres escondidos a menos de 60 m (`r1_hseen_<id>`). 240 XP, 180 de oro.
  Desde la v0.76.1 la empieza también el primer mirador que se pisa. v1.0.1: al llegar, la
  cámara se asoma un momento (`IsoCamera.survey`); se corta si hay un enemigo delante.
- `r1_dusk` — *La Prueba de la Penumbra* (Lumo, tras `r1_heart`): llegar al círculo del
  noroeste (`DUSK_CENTER`) y, con nivel 10 o más, tocar la piedra. Salen cinco oleadas
  (`DUSK_WAVES`) a nivel 10–12 con jefes de grupo, y los barrotes no se abren hasta acabar.
  Si el héroe cae, se puede reintentar. Es el reto `f_dusk` y da el título *Vencedor de la
  Penumbra* y el cofre épico `e_dusk`. 300 XP, 220 de oro.

## Templo

| Piso | Puzzle | Después |
|---|---|---|
| 1 | **Antorchas**: encenderlas en el orden del mural (hoja, gota, sol, piedra). Fallar las apaga. El mural es un friso de la sala de los guardianes, no de la de las antorchas (v0.86.0): hay que recordarlo. | Sala sellada (esquirla y cofre épico) y escalera |
| 2 | **Placas**: cuatro bloques (dos pesados) sobre cuatro placas en una rejilla 6×6 con cinco pilares. Los pesados sólo se mueven rodando contra ellos, y las dos placas de hierro sólo se hunden con un pesado. Mínimo 13 empujones (v0.86.0; antes 7). Una palanca deshace el último empujón (v0.76.1) y cada placa pisada se cuenta («Placa 2/4»). | Sala del Rey Limo: suelta la llave de la escalera y abre su cofre épico |
| 3 | **Luz**: siete discos-espejo que se giran para llevar el rayo del tragaluz al receptor en zigzag. Dos están unidos por un eje de bronce a otro disco y lo giran con ellos. Sólo una orientación sirve. Las raíces del suelo marcan el principio y el final del camino (v0.86.0; antes, cuatro discos y el camino entero). | Sala del corazón: Ciervo de Ceniza → Cristal de Vida y cofre legendario |

Tomar el cristal devuelve a la aldea; entregarlo a Rama restaura el bosque y abre los portales.

### Mazmorra (v0.55.0)

Cada piso es una rejilla de 3 × 3 salas de 18 m (`TempleLayout`, `TempleBuilder`,
`TempleRooms`). Celdas (columna, fila); la (2, 2) es la llegada y la (0, 0) la escalera.

| Piso | Recorrido |
|---|---|
| 1 | Vestíbulo → **reto de los guardianes** (llave) → candado → antorchas. Galería → **mapa** → candado → **brújula** y segunda llave. El sello de las antorchas abre la sala sellada (esquirla, cofre épico) y la escalera. |
| 2 | **Reto de las vasijas** (llave) → candado → tesoro (llave) → paso de raíces → antesala. Los bloques abren la antesala desde el otro lado. Candado → sala del Rey Limo (llave de la escalera, cofre épico, esquirla). Sala de los ecos: jefe de grupo y botín. |
| 3 | **Reto de la prueba** (llave, tres oleadas) → sala de la luz. Su sello abre la cámara de la **llave grande** y la esquirla. **Puerta del jefe** → sala del corazón. El candado lleva al ala opcional (mirador y nido de cuervos, jefe de grupo y cofre raro). |

**Decorado y peleas (v1.0)**: los pisos 2 y 3 reparten columnas caídas macizas
(`TempleBuilder._build_ruins`). En las salas de reto y de jefe no caen a menos de 6,5 m del
centro (`TempleLayout.FIGHT_CLEAR`, `in_fight_zone`): ahí quedan como cascotes que se
pisan. Había una a medio metro del centro de la Sala de la prueba, donde salen las oleadas.
Los pilares de cada puerta son macizos (`TempleDoor.JAMB`): el paso mide 2,8 m y no queda
ranura entre el portón o los barrotes y el muro (docs/AUDIT_V1.md §50).

**Cántaro de savia (v0.56.0, `SapJug`)**: lo deja el Rey Limo en su pedestal. Los pasos
de savia son puertas de `TempleLayout.DOORS` de tipo `pit`, `ledge`, `stone` o `grate`;
su condición es el semillero (`TempleLayout.SEEDS`, bandera `r1_sd_<id>`).

| Piso | Semillero | Paso | Detrás |
|---|---|---|---|
| 1 | `sd_columns` (sala de los guardianes) | sima → columnas caídas | cofre común y cofre raro nuevo |
| 1 | `sd_gallery` (galería) | reja → sala de las antorchas | atajo |
| 2 | `sd_echoes` (sala de los bloques) | muro derrumbado → sala de los ecos | jefe de grupo y cofre |
| 3 | `sd_boulder` (sala de la prueba) | roca → sala de la luz | el camino principal |
| 3 | `sd_nest` (mirador) | sima → nido de cuervos | jefe de grupo y cofre raro |

En combate, el chorro (cono de 4,6 m) ata a los enemigos 2,4 s y rompe 8 s la coraza de los
escarabajos del piso 3 (paran el 50 % del daño).

**Puzzles encadenados (v0.57.0)**:

| Qué | Dónde se actúa | Dónde cambia | Guardado |
|---|---|---|---|
| Tragaluz | manivela del mirador (piso 3, `SKYLIGHT_CRANK`) | sala de la luz: sin él los espejos no llevan luz | `r1_skylight` (o `r1_puzzle_beam`) |
| Sumidero | tapón en la sala del tesoro (piso 2, `DRAIN`) | la poza de la sala del mapa (piso 1) se vacía: cofre épico `e_pool` | `r1_drain` (condición `drain`) |
| Raíz del techo | semillero `sd_gallery`, ahora en el piso 2 | levanta la reja de la galería del piso 1 | `r1_sd_sd_gallery` |

`TempleLayout.cross_floor` marca los semilleros de otro piso: el solver no los cuenta en el
piso de la puerta, y la raíz se dibuja desde el techo. Un puzzle de `solve` puede pedir varias
salas (la luz pide también la de la manivela).

**Retos nuevos (v0.57.0)**: `t1_map` (sala del mapa), `t2_roots` (tesoro, con Escarabajo
coloso) y `t3_guard` (guardia, con Lobo alfa). El cuarto dato de `CHALLENGES` dice qué oleada
trae un jefe de grupo.

**Ciervo de Ceniza (v0.57.0)**: a los 7 s de pelea, y después cada 15 s (10 s en furia)
desde que se le apagan, se cubre de brasas (`Enemy.armor` 0,85). El chorro las apaga
(`break_armor`) y `StagAI` lo deja aturdido 3 s. Vida: 3 600 (v1.0; antes 1 800): con la
savia caía en 9–19 s sin gastar una poción, menos que los jefes anteriores
(`AUDIT_V1.md` §45).

Guardado: `r1_tkeys` (llaves en mano), `r1_tdoor_<id>`, `r1_tbig`, `r1_tmap`,
`r1_tcompass`, `r1_troom_<piso>_<c>_<f>`, `r1_tch_<reto>`, `r1_jug`, `r1_sd_<semillero>`,
`r1_skylight` y `r1_drain`. Los cofres de reto usan la
condición `ch_<reto>`. Un candado cuya condición ya se cumple (Rey o Ciervo vencidos en una
partida anterior) se abre solo.

### La savia del templo (v1.1)

El templo tiene un mecanismo que une los tres pisos: **el nivel de la savia** (0–3, empieza
en 3: lleno). Datos y reglas en `TempleSap`; lo que se ve y se pisa, en `TempleWorks`; lo
que hace el jugador, en `TempleSapPlay`. Lo recorre andando `tools/region/temple_check.gd`.

- **Compuertas**, una por piso (rueda de bronce). Girarla seca su piso y los de arriba, o
  lo anega hasta el suyo (`TempleSap.toggled`). La 2 está libre; la 1 la traba savia vieja
  hasta llevar la llama; la 3 queda tras la reja de los espejos y una sima.
- **Estanques** con dos galerías a 1,2 m (`Terrace`, escalas fijas) y una **balsa**. Con
  savia la balsa flota a la altura de las galerías y se cruza por arriba; en seco baja al
  lecho, las trampillas del vaso se abren y se cruza por abajo. El nivel nunca deja una sala
  sin salida: cambia por dónde se pasa.
- **Raíz viva**: los brotes `sp_*` (aparte de los semilleros `sd_*`, que son para siempre)
  se riegan con el cántaro, pero el cántaro sólo sostiene **una** a la vez. Hay dos puentes
  sobre simas y un amarre que sujeta la balsa del piso 3 aunque baje la savia.

| Piso | Sala | Qué pasa |
|---|---|---|
| 1 | Galería | Estanque que parte la sala: con savia, por la balsa; en seco, por el lecho, donde espera el cofre `r_tank1`. |
| 1 | Columnas caídas | **La llama**: el pebetero encendido da 5 s de fuego (rodar la apaga). Rodeando la sima no llega; por el puente de raíz `sp_columns`, sí. Encender el otro suelta la compuerta 1. |
| 2 | Antesala | Se llega anegado: escala, balsa y galería de la compuerta 2. El **cerrojo del Rey** (`TempleLayout.FLOAT_LOCK`) tiene un flotador: sólo se abre en seco, y sin gastar la llave si no. En el lecho, el cofre `r_tank2`. |
| 3 | Sala de los reflejos | **Bloques con espejo** (`RegionPuzzles.MirrorPuzzle`, rejilla 4×4, tres bloques, un pilar, 9 empujones, palanca para deshacer): el rayo del cristal tiene que entrar por la boca de bronce. Abre la reja de la alcoba, donde están el brote `sp_store`, la sima y la compuerta 3. |
| 3 | Cámara de la llave | **El examen**: la llave grande está en la galería del fondo, tras una reja. Solución (`TempleSap.exam_solution`, 7 pasos): regar el puente, compuerta 3 (la balsa sube), regar el amarre (el puente se seca: la compuerta 3 queda fuera de alcance), bajar al piso 2 y secar con su compuerta, empujar el cajón al lecho y a la placa (con savia flota y no pesa), cruzar la balsa amarrada. |

**Pistas**: Lumo comenta cada pieza la primera vez (`r1_told_*`). `TempleHints.sap_hint`
da el paso siguiente del examen calculado desde la partida, y la tercera pista de los
espejos hace temblar el bloque que toca mover. **HUD**: la bolsa del templo lleva un medidor
de tres barras (una por piso) y el mapa pinta los estanques (verde con savia, oscuro en seco)
y la compuerta.

Cambios de sitio: `t_bigkey` a la galería del examen, `shard_light` y `c_temple3` a un lado,
los campamentos del piso 1 y el del piso 3 fuera de estanques, sima y rejilla, y la sala
(0, 2) del piso 3 pasa de «Almacén» a «Sala de los reflejos».

Guardado: `r1_sap` (nivel), `r1_live_root`, `r1_root_held`, `r1_flame_carried`, `r1_crate`,
`r1_puzzle_mirrors`.

**El cántaro fuera del templo (v0.59.0, `SapSpots`)**: siete semilleros más, guardados
igual (`r1_sd_<id>`). Los pasos son `TempleDoor` con `outdoor` (sin pilares, hueco de 4,4 m):

| Semillero | Sitio | Paso | Guarda |
|---|---|---|---|
| `sd_bend` | Recodo del río (orilla este, cercada de raíces) | `river`: puente de raíces | `r_river_bend` (raro) |
| `sd_marsh` | Cámara sellada de la Ciénaga (raíces) | `stone` | `e_marsh_seal` (épico) |
| `sd_crest` | Cornisa de la Cresta (tras su cara sur) | `ledge` | `r_crest_ledge` (raro) |
| `sd_falls` | Lo alto de la cascada (meseta a 2,4 m; se sube por la escalera del molinero) | `fell`: tumba un árbol seco cuyo tronco cruza el barranco hasta la Peña del Alba | `e_falls_top` (épico) |
| `sd_sink` | Sima de la cámara honda (cueva) | `shaft`: baja a las Raíces hondas | — |
| `sd_deep_pit` | Raíces hondas, llegada → sala de las raíces | `pit` | `r_depths` (reto `c_depths`) |
| `sd_deep_root` | Raíces hondas, sala de las raíces → reja de la llegada | `grate` (dos pasos) | `e_root_heart` (épico) |

**Rincones de v1.0 (`ForestDressing`, `ForestLayout`)**: lo alto de la cascada
(`FALLS_TOP`) con un banco y un mojón y el cofre `r_millers_view` (raro); la Peña del Alba
(`DAWN_ROCK`), con el manantial que alimenta la cascada, a la que sólo se llega por el tronco
de `sd_falls`; el valle oculto tras una grieta de la escarpa norte (`VALE_CRACK`, tapada con
matas) con `r_hidden_vale` (raro); cuatro miradores en loma (`LOOKOUT_HILLS`, cada uno
con su planta y su pieza desde la v1.0.1: tocón, roca partida, piedra con flores y setas) y el de la
Cresta en el balcón de su meseta (`CREST`, v1.0.2: toda la Cresta a 2,4 m); a los cuatro
de loma se sube por una escala; y decorado
sin mecánica: trigal con espantapájaros junto al molino, ceniza y tocones quemados en la
Cresta, campamento de leñadores, ruinas en el camino del Claro y el nido de alimañas
convertido en charca de barro.

Los recintos del bosque los cierran raíces gigantes y acantilados de `ForestLayout`; el paso
cerrado corta como los atajos (`ForestLayout.sap_blocked`). Las **Raíces hondas** son el piso
1 de la cueva (`r1_cave_floor`), niveles 9–12: sala de reto `c_depths` (`CaveDepths`, tres
oleadas con Escarabajo coloso y Lobo alfa), guardianes del corazón (`cave_1`) y el destello
`r1_root_heart` (10 gemas).

## Logros y títulos

| Logro | Gemas | Título |
|---|---|---|
| Derrota al Rey Limo | 20 | — |
| Derrota al Ciervo de Ceniza | 30 | Guardián del Bosque |
| Restaura las tres higueras | 30 | Amigo de las higueras |
| Encaja 4 esquirlas en el Espejo del Alba | 20 (y +5 % de vida) | — |
| Encaja 8 esquirlas | 30 (y +5 % de vida; cofre épico con el Anillo de las esquirlas) | — |
| Recompón el Espejo con las 12 | 60 (y la Cámara del Alba: escena y collar legendario «Espejo del Alba») | Quien recompuso el alba |
| Resuelve los tres enigmas del templo | 25 | Descifrador |
| Haz girar el molino de la cascada | 10 | — |
| Enciende todas las fogatas | 15 | Caminante del bosque |
| Cada esquirla | 5 | — |
| Cada destello escondido del bosque (v0.54.0, tres) | 5 | — |
| Supera la Prueba de la Penumbra (v0.60.0) | — | Vencedor de la Penumbra |
| Diario del bosque al 50 / 75 / 100 % (v0.77.0) | — (oro, equipo y mapa de cofres) | Corazón del bosque (al 100 %) |

## Código

- `scripts/region/region_one.gd`: todas las posiciones y tablas (zonas, fogatas, esquirlas, cofres, campamentos, niveles).
- `scripts/region/region_state.gd`: lo guardado (banderas `r1_*` en `story.flags`).
- `scripts/region/puzzles.gd`: lógica pura de los cuatro puzzles (con tests).
- `scripts/region/region_director.gd`: une mundo, historia y HUD (lo crea `main.gd` en los tres lugares).
- Builders: `scripts/world/forest_builder.gd` (exterior), `scripts/region/cave_builder.gd`, `scripts/region/temple_builder.gd` (sobre `interior_builder.gd`).
- Secundarias del final (v0.60.0): `scripts/region/side_quests.gd` (lógica) y `scripts/world/side_props.gd` (canal, miradores y círculo).
- Piezas: `region_campfire.gd`, `fig_tree.gd`, `region_pickup.gd`, `region_chest.gd`, `corruption_node.gd`.
- HUD: `objective_arrow.gd` (waypoint), `travel_panel.gd` (fogatas), pestañas y «Seguir» en `quest_log.gd`, leyenda en `world_map.gd`, logros y títulos en `codex_screen.gd`.
- Tests: `tests/test_region.gd`, capítulo 1 en `tests/test_story.gd`, recorrido completo en `tests/smoke_main.gd`.

## El Espejo del Alba (v1.2)

Las doce esquirlas son los trozos de un espejo que los Lumenari rompieron al cerrar el
templo. Es contenido opcional: la historia principal se acaba igual sin ellas. Datos en
`DawnMirror`; pruebas en `ShardTrials`; marco y bajada en `MirrorFrame`; la sala, en
`DawnBuilder` (lugar `RegionOne.DAWN`).

- **Encontrarlas.** Ya no se marcan con la pista de Sefi: Sefi recita un acertijo por
  esquirla (`DawnMirror.RIDDLES`) que describe el sitio sin nombrarlo. Brillan a 6 m (antes 9).
  Una vez vista, sí queda en el mapa.
- **Eco.** Al recoger cada una habla un «Eco lumenari» (`ECHOES`): doce frases que cuentan
  cómo se rompió el espejo, sin adelantar la revelación de docs/STORY.md §5.
- **Marco.** En la aldea (`RegionOne.MIRROR_FRAME`). Al tocarlo se encajan las que se llevan
  (bandera `r1_mirror`); los premios son del marco, no de llevarlas encima.
- **Cámara del Alba.** Con las doce se abre una bajada junto al marco (`DAWN_DOOR`): una
  rotonda con doce estelas, el espejo entero (escena, bandera `r1_dawn_scene`) y el cofre
  legendario `l_dawn`. Sin enemigos.

| Esquirla (id) | Sitio | Qué pide |
|---|---|---|
| `shard_village` | Balcón del oeste (cornisa alta) | Altura: subir por la escala |
| `shard_pool` | Sobre la cascada | Altura: el sendero del molinero |
| `shard_fig` | Recodo del río | Cántaro: regar `sd_bend` |
| `shard_deep` | Raíces hondas (cueva, piso 1) | Cántaro: bajar por la raíz de la sima |
| `shard_alcove` | Pebetero de la Cresta | Llama: llevarla 6 s sin rodar |
| `shard_thorns` | Entre espinas | Tiempo: la piedra que canta la suelta 7 s |
| `shard_stumps` | Corro de tocones | Combate: dos oleadas (la segunda, con jefe de grupo) |
| `shard_ledge` | Nicho del Túmulo de ceniza | Tras las espinas: se entra rodando, y por tanto a oscuras |
| `shard_fall` | Alcoba del Molino hundido | Con el agua segunda en el brazo del oeste (rueda b) |
| `shard_torches` | Templo 1, lecho de la galería | Savia: sólo con el estanque seco |
| `shard_blocks` | Templo 2, balsa de la antesala | Savia: sólo anegado |
| `shard_light` | Templo 3, alcoba de la compuerta | Tras la reja de los espejos |

Las presas (llama, tiempo, combate) se ven dentro de una jaula de espinas; superada la
prueba (`r1_trial_<id>`), la jaula no vuelve. Gemas de la región: 295 → 365 (el tope de la
prueba pasa de diez a trece cofres mágicos). Duración estimada: 191 → 209 min (220 con los santuarios).

## Santuarios de reto (v1.2)

Tres retos opcionales en claros que estaban vacíos (`Shrines`): se tocan en el altar, se
pueden repetir y guardan la mejor marca (`r1_shrine_best_<id>`). La primera vez dan 5 gemas
(logro), un cofre raro junto al altar (`r_shrine_<id>`) y, los tres, el título «Peregrino de
los santuarios». Alejarse del altar o caer deshace el reto.

| Santuario | Dónde | Reto |
|---|---|---|
| del tiempo (`time`) | (22, −24), entre el Bosque marchito y la cascada | Tres oleadas (nivel 6–8) en 80 s |
| del temple (`poise`) | (−26, 18), al oeste del centro | Dos oleadas (nivel 7–9) recibiendo como mucho tres golpes |
| de la senda (`path`) | (84, −72), esquina noreste | Siete luces en orden en 24 s; cuatro matas de espinas en las rectas |

El decorado deja sin árboles el círculo de los dos de combate (9 m) y cada luz de la senda.
El reloj se enseña en el aviso lateral (`HudNotice.hold`). Gemas de la región: 380.

## El Molino hundido (v1.2)

Mazmorra pequeña y opcional, de antes del templo (`RegionOne.MILL`, `MillBuilder`,
`MillPlay`). Se baja por la puerta del molino de la cascada (`MILL_DOOR`, de cara a la
poza). Niveles 5–9; unos 12 minutos.

Un caz en cruz parte la planta (44 × 44 m) en cuatro cámaras alrededor de la gran rueda. En
cada brazo hay una balsa: con agua flota y se cruza; sin agua queda varada, con la cadena
echada. Hay dos aguas y tres ruedas de compuerta:

| Rueda | Dónde | Qué mueve |
|---|---|---|
| a | Cámara de la entrada (sureste) | El agua primera, entre el brazo del sur y el del este |
| b | Cámara suroeste | El agua segunda, entre el brazo del norte y el del oeste |
| c | Cámara de la alberca (noreste) | El agua segunda, entre el brazo del norte y la alberca |

Las ruedas b y c giran en vacío si el agua segunda está en el sitio de la otra. Lo que pide
cada cosa:

| Meta | Agua |
|---|---|
| Esquirla `shard_fall` (alcoba del noroeste) | segunda al oeste |
| Cofre raro `r_mill_pond` (islote de la alberca) | primera al este y segunda en la alberca |
| Sala de la muela (tres oleadas, nivel 7–9) → cofre épico `e_mill`, logro `r1_mill` y título «Molinero del agua honda» | primera al este y segunda al norte |

Nadie se queda encerrado: las cámaras sin rueda no cambian mientras se está dentro (lo
recorre `tests/test_region.gd`). Campamentos: cámara suroeste y cámara de la alberca. El
logro no da gemas (la región sigue en 380). La gruta de la cascada conserva la llama de
Ondra, el cofre épico del canal y la estela.

## El Túmulo de ceniza (v1.2)

Mazmorra pequeña y opcional, de antes del templo (`RegionOne.BARROW`, `BarrowBuilder`,
`BarrowPlay`). Se baja por un dolmen al fondo de la meseta de la Cresta (`BARROW_DOOR`).
Niveles 7–10; unos 15 minutos.

La cripta (44 × 44 m) está a oscuras: sol y luz ambiente casi a cero (`ZoneAtmosphere`).
La luz la pone la llama que se lleva en la mano:

- Sin llama, sólo el resplandor de Lumo (5 m).
- La llama se toma en un pebetero encendido (10 m de luz) y enciende los apagados, que
  quedan encendidos para siempre (`r1_barrow_lit`, máscara de bits) y alumbran su sala.
- Rodar la apaga. Las espinas sólo se cruzan rodando.

Tres muros hacen un recorrido en zigzag: antesala (pebetero 0, siempre encendido) → galería
de las espinas (pebeteros 1 y 2) → sala de los dos fuegos (3 y 4) → cripta. Los pebeteros 2
y 4 despiertan una emboscada al encenderse. Con los cuatro, se alza la reja de la cripta:
dentro espera el Centinela de ceniza (nivel 10) con su escolta. Tiene modelo propio
(`BeastModel.Shape.SENTINEL`, `scenes/enemies/ash_sentinel.tscn`): una urna funeraria con un
pebetero encendido por cabeza y dos cadenas con incensario.

Repertorio propio (`BeastAI.Kit.SENTINEL`); se mueve hundiéndose en su tumba, como el espectro:

| Ataque | Aviso | Qué hace |
|---|---|---|
| Cadenazo | no | barrido de 180° por delante, a 3 m |
| Molinete de incensarios | círculo | golpea todo a 3,2 m alrededor |
| Lluvia de brasas | círculo ×3 | tres marcas seguidas bajo el héroe (la 2.ª y la 3.ª, con aviso más corto) |
| Soplo de ceniza | franja | poco daño; a quien alcanza le apaga la llama (`BeastAI.snuffed` → `BarrowPlay`) |

A media vida se enfurece: la llama del pebetero se dobla y los avisos duran un 20 % menos.
En la cripta hay un pebetero siempre encendido (`BARROW_CRYPT_FLAME`) para recuperar la llama;
no cuenta para la reja.

En la cueva, el fondo de la galería alta, donde estuvo esta esquirla, guarda desde la v1.2 el
cofre raro `r_sima`.

| Meta | Cómo |
|---|---|
| Esquirla `shard_ledge` (nicho de la antesala) | Cruzar rodando las espinas que lo cierran: dentro no hay luz |
| Cofre común `c_barrow` | Sala de los dos fuegos |
| Cofre épico `e_barrow`, logro `r1_barrow` y título «Portador de la llama» | Vencer al Centinela |

`BarrowBuilder.blocked` da los muros y las espinas a las pruebas, que recorren la planta
(`tests/test_region.gd`). Las espinas van en el lote (una llamada de dibujo). El logro no da
gemas. Duración estimada de la región: 4 h 12 min.

## Escenas (v1.3)

Escenas cortas dentro del juego, sobre `Cutscene` (`scripts/story/cutscene.gd`): el héroe
espera y no recibe daño, los enemigos esperan (`Enemy.held`), el HUD se aparta salvo la caja
de diálogo, entran dos bandas negras y la cámara viaja (`IsoCamera.scene_point`,
`scene_zoom`). Botón «Saltar»: las esperas acaban y lo que tenía que pasar pasa igual. Cada
una se ve una vez por partida (marca `scene:<id>` de la historia). Están en `RegionScenes`.

| Escena | Cuándo | Qué se ve |
|---|---|---|
| `r1_stag` | el Ciervo de ceniza aparece en el templo | la cámara va a él, ruge y sale su nombre |
| `r1_fig` | despierta la primera higuera | la cámara se aleja y se ve entera la onda de color |
| `r1_barrow_gate` | se enciende el último pebetero del Túmulo | la cámara va a la reja, que se hunde, con una luz propia |
| `r1_sentinel` | se entra en la cripta | el Centinela sale de su tumba y sale su nombre |

Para fotografiarlas: `capture_place.gd -- <lugar> x,z nombre --scene gate|fig|stag|sentinel --at S`.


## Torre de la Marea (v1.4 fase 1, v1.5 fase 2, v1.6 fase 3)

Modo de reto para después del capítulo, fuera de la economía de la región: aquí los enemigos
no dan experiencia ni botín y caer no cuesta nada. Se entra por un portal de la Plaza
(`Main.TIDE_GATE`), encendido cuando el Bosque está restaurado. Es un lugar más
(`RegionOne.TIDE`): sala en `TideBuilder`, subida en `TidePlay`, reglas en `TideTower`.

- Se empieza en el pedestal, siempre desde el piso 1. Bloques de cinco pisos: cuatro de
  oleadas (2; 3 desde el piso 11; de 3 a 6 enemigos) y el quinto con un jefe, en este orden:
  Raíz Apagada, Rey Limo, Guardián de gel, Ciervo de ceniza, Centinela de ceniza; luego se
  repiten. El cuarto piso de cada bloque acaba con un jefe de grupo «de la Marea».
- Nivel de los enemigos: `7 + ⌈piso × 0,6⌉` (máx. 80), sea cual sea el del héroe.
- Respiro de 4 s entre pisos; vencer a un jefe devuelve el 30 % de la vida.
- Caer o retirarse por la puerta acaba la subida y sale la tarjeta (`TideResult`): pisos
  superados, tiempo, arma y mejor marca, con «Subir otra vez» y «Volver a la Plaza».
- Marca: pisos superados y, a igualdad, el tiempo en que se superó el último (marcas
  `tide_best_floor`, `tide_best_time`, `tide_runs`).
- **Semana** (fase 2): los pisos salen de una semilla, que es la semana (lunes a domingo,
  como el Draco). Todos suben la misma torre, con la misma regla y las mismas bendiciones.
- **Regla de la semana**, por turno: Marea brava (un élite por oleada), Marea fría (recibes
  un 25 % más de daño), Marea alta (una oleada más por piso), Marea viva (enemigos un 25 %
  más rápidos). La dice el cartel de la sala y el aviso del piso.
- **Bendiciones:** al vencer a cada jefe se elige una de tres (el reloj espera); duran la
  subida y se pueden repetir. Filo de la Marea (+12 % daño), Concha (−10 % daño recibido),
  Pleamar (+15 % vida), Brisa (+8 % velocidad), Resaca (+10 % velocidad de ataque), Aliento
  (+30 % resistencia recuperada), Calma (habilidades un 10 % antes).
- **Marca de la semana** aparte de la mejor de siempre (`tide_week*`); vuelve a cero el lunes.
- **Premios de la semana:** uno por cada jefe vencido por primera vez esa semana, hasta el
  quinto. Sólo oro, gemas y materiales, nunca equipo:

  | Jefe del piso | Oro | Gemas | Material |
  |---|---|---|---|
  | 5 | 200 | 5 | 3 gel de limo |
  | 10 | 300 | 5 | 3 polvo de esporas |
  | 15 | 400 | 5 | 3 mineral de hierro |
  | 20 | 500 | 5 | 2 fragmentos comodín |
  | 25 | 600 | 5 | 3 fragmentos comodín |

  Tope semanal: 2 000 de oro y 25 gemas. Se cobran al acabar la subida.
- **Compartir** (fase 3): no hay servidor. En la sala hay un tablón de marcas
  (`RegionOne.TIDE_BOARD`, `TideBoard`): tu marca de la semana sale como un código
  («MAREA-…», con semana, pisos, tiempo y nombre) que se copia al portapapeles; al pegar el
  de otro, su marca entra en tu tablón de esa semana (hasta 20; un nombre, una marca; los
  de otra semana se rechazan). El código lleva una comprobación contra errores de copia, no
  contra trampas: sin servidor no se puede impedir que alguien se invente una marca.
- **Títulos** (sólo título, sin gemas), por pisos superados en una subida: 10 «Rompeolas»,
  25 «Quien remonta la Marea», 50 «Señor/Señora de la Marea».
