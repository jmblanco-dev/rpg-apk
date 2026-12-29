# Auditoría de lanzamiento · Región 1 (v1.0, diciembre de 2026)

Diagnóstico y pulido de la región 1 («Bosque sin color») antes del primer lanzamiento
público. Cada punto dice en qué estado está. Las etiquetas significan:

- **Implementado**: el código está escrito.
- **Probado**: lo cubre una prueba automática que pasa.
- **Inspeccionado**: se ha mirado en una captura del juego en escritorio.
- **Android**: verificado en un móvil. **Nada de esta auditoría lo está todavía.**

Pruebas al cerrar: `run_tests.gd` **406 correctas, 0 fallidas** (antes 403) y
`smoke_main.gd` **Smoke: OK, 637 ✓** (antes 632). Ninguna prueba se ha quitado ni
rebajado. Sin commits.

## 1. Rendimiento: las ~157 llamadas de dibujo en combate

**Medición** (`tools/preview/measure_combat.gd`, nuevo). Héroe invulnerable, cámara fija,
campamentos retirados e IA congelada; mediana de 15 fotogramas; escritorio, no Android.

**Causa.** El exceso venía sobre todo del decorado, no de los enemigos:

| Elemento | Coste |
| --- | --- |
| Escena sin enemigos (pelea de la higuera 3) | 110 visibles + 63 de sombras |
| Héroe | +13 llamadas y ~15 000 triángulos (el presupuesto de personaje es 3 000) |
| Cada enemigo | entre +9 y +17 llamadas |
| Grupo de 5 enemigos | 147–154 visibles |

- El decorado sólido de cada trozo (piedras, tocones, troncos) gastaba un MultiMesh por
  malla, más su contorno y su sombra.
- Cada zona de espinas eran 18 mallas sueltas: unas 45 llamadas.
- Cada fogata eran entre 11 y 15 piezas: unas 33–45 llamadas.

**Solución.** No se ha apagado ningún efecto:

- El decorado sólido de cada trozo es ahora una sola malla fundida, con el contorno por
  pieza guardado en TANGENT (`ForestDecor._merge_solid`).
- Espinas y fogatas usan `MergedParts` con `piece_outline`.
- Lo que se mece no se funde, porque el viento toma la fase de cada instancia.

**Resultado** en 8 sitios del bosque (visibles / de sombras):

| Sitio (x,z) | Antes, sin enemigos | Después, sin enemigos | Antes, con 5 | Después, con 5 |
| --- | --- | --- | --- | --- |
| −40,−30 (higuera 3) | 110 + 63 | 110 + 55 | 147 + 64 | 152–160 + 57 |
| 50,−70 (cascada)* | 80 + 37 | 104–105 + 51 | 105 + 37 | 141–145 + 51 |
| 28,36 | 101 + 66 | 87–88 + 41 | 139 + 67 | 126–127 + 42 |
| 86,−30 (cresta) | 117 + 61 | 106 + 44 | 154 + 62 | 144–148 + 45 |
| 84,68 (aldea) | 113 + 58 | 99 + 34 | 154 + 60 | 135 + 35 |
| −8,60 (hondonada) | 93 + 69 | 81–82 + 43 | 130 + 70 | 119–124 + 44 |
| −54,44 (claro) | 101 + 67 | 89–90 + 49 | 138 + 68 | 127 + 50 |
| 44,12 (espinas) | 106 + 72 | 85 + 44 | 142 + 73 | 119–121 + 44 |

Los rangos «después» son dos ejecuciones con el código final: el grupo de 5 varía unas
±8 llamadas según dónde caen los enemigos.

\* Medida inestable: repetida con el árbol de antes dio 120 + 72, y el de después 105 + 51.

En casi todos los sitios bajan entre 10 y 21 llamadas visibles y entre 17 y 26 de
sombras. Los triángulos suben entre 6 000 y 14 000: las mallas fundidas son más grandes y
el recorte por cámara descarta menos.

En el sitio 50,−70 la medida varía mucho entre ejecuciones (80 y 120 en el mismo árbol
de antes), según cuántos trozos hayan cargado a tiempo.

**Estado:** Implementado · Probado (smoke y unitarias) · Inspeccionado (fogata, rocas,
gris de Penumbra igual que antes) · **No verificado en Android.**

**Pendiente:**

- Los triángulos de la escena pasan de 100 000 en la pelea de la higuera 3 incluso sin
  enemigos (~140 000–150 000).
- El héroe, con ~15 000, es 5 veces su presupuesto. Rehacerlo es trabajo de arte y
  necesita aprobación.
- Otros nodos con muchas mallas (sello de raíces ~18 llamadas, higueras 7 mallas, llamas
  de guardián 7) admiten la misma fusión.
- El presupuesto de 150 incluye sombras y HUD; con ~45 de sombras y ~30 de HUD, una pelea
  de 5 sigue por encima. Hay que medirlo en un móvil real.

## 2. Combate

| Prioridad | Problema | Solución | Estado |
| --- | --- | --- | --- |
| P0 | El cántaro de savia encadenaba aturdimientos (cada 1,6 s, 2,4 s atado) | Enfriamiento 3 s; élites y jefes de grupo 1 s; 5 s de inmunidad tras soltarse | Implementado · Probado (smoke) |
| P0 | El Rey Limo era un limo escalado: su empujón no llegaba nunca (1,7 m < contacto 1,73 m) y se tambaleaba con cada golpe | Alcance desde el borde del cuerpo; los jefes no se tambalean | Implementado · Probado (smoke) |
| P1 | Los daños continuos (aliento, charcos) daban invulnerabilidad al héroe, sacudían y vibraban | `receive_hit(…, tick=true)`: sin invulnerabilidad, sin bloqueo ni sacudida | Implementado · Probado (smoke) |
| P1 | El aliento de Sylvaryn, sin invulnerabilidad, habría pegado demasiado | Tic de 0,22 → 0,15 × daño | Implementado |
| P1 | Las franjas de carga del ciervo y las bestias eran más estrechas que el golpe real | El ancho usa el radio real del cuerpo | Implementado · Inspección pendiente |
| P1 | Los jefes casi no amenazaban (5–6 % de vida por golpe) y caían en 15–30 s | Vida ×1,4 y daño ×1,4: Raíz, Rey Limo y Ciervo, incluidos los daños fijos de raíces, embestida y pisotón | Implementado · **Sin jugar** |
| P2 | Los círculos de la fase de jefe seguían cayendo con el jefe muerto; la fase genérica se activaba en Sylvaryn | Se limpian al morir; sin configuración, la fase se apaga | Implementado · Probado (smoke) |
| P2 | Lluvia de jefe tras la muerte | Igual que la fila anterior | Implementado |

**Riesgo:** el ajuste ×1,4 es moderado, pero cambia la dificultad. Hay que jugarlo en
móvil con un héroe de nivel 6–10 y equipo normal.

## 3. Progresión y recompensas

| Prioridad | Problema | Solución | Estado |
| --- | --- | --- | --- |
| P0 | El arma de jefe nacía a nivel 1 | Nace al nivel del héroe | Implementado · Probado (unitaria) |
| P1 | El arma de jefe ignoraba el arma que llevas (un arquero recibía un escudo) | Prefiere el estilo del arma equipada, luego la afinidad de clase | Implementado · Probado (unitaria) |
| P1 | El dragón semanal daba XP en cada muerte: granja de experiencia | XP sólo con la recompensa semanal | Implementado |

## 4. Robustez

| Prioridad | Problema | Solución | Estado |
| --- | --- | --- | --- |
| P1 | El arranque de un parche sólo se confirmaba al entrar al mundo: salir dos veces desde la carga descartaba un parche bueno | También se confirma al cargar la escena del juego en `LoadingScreen` | Implementado (el flujo ya lo cubría `test_update_store`) |
| P1 | `state.json` se escribía sin protección: un cierre a medias podía corromperlo | Archivo temporal y renombrado, en `UpdateStore` y en `Boot` | Implementado · Probado (unitaria). **El cambio en `boot.gd` sólo llega con un APK nuevo** |
| P2 | Los contadores del final de capítulo (tiempo, bajas, muertes) emitían `changed`: rehacían la región entera y guardaban en cada baja y cada 5 s | `StoryProgress.set_quiet_flag` (sin aviso; sólo marca para guardar); el tiempo se apunta cada 30 s | Implementado · Probado (smoke y unitarias) |

## 5. Narrativa

| Prioridad | Problema | Solución | Estado |
| --- | --- | --- | --- |
| P0 | `make_quests.gd` no tenía `r1_seal`: regenerar las misiones rompía la cadena del sello | Portado al generador; comprobado que regenera los mismos `.tres` | Implementado · Comprobado regenerando en un árbol aparte |
| P1 | Las higueras 2 y 3 se situaban «junto a la cascada» y «en el bosque marchito»; están en la Hondonada húmeda y en la Ciénaga de raíces | Textos corregidos en el generador y los `.tres`; el cartel de la Raíz dice «Subjefe de la Ciénaga de raíces» | Implementado |
| P1 | La revelación (docs/STORY.md §5) se contaba casi entera en la región 1: «Encerramos la mitad del día», «Quisimos un mundo sin noche», «había noches aquí» | Se insinúa sin decirla: «algo que no quisimos entender», «un bosque sin sombra», «las tardes eran más largas» | Implementado |
| P1 | Trato en masculino a heroínas («¡Bienvenido!», «¿Un viajero…?», «viajero») | Frases neutras («Te doy la bienvenida», «¿Alguien de fuera…?», «caminante») | Implementado; quedan casos sin revisar |
| P1 | «El canal del molino» podía empezar sin la compuerta resuelta, aunque su texto da el molino por girando | Rama sólo la ofrece con la compuerta resuelta | Implementado · Probado (smoke) |

## 6. Propuestas que esperan decisión

Están fuera de lo que se puede cambiar sin aprobación, según el brief.

1. **Tienda de cofres con gemas.** Existe (`GameMenu.SHOP`, `chest_screen.gd`), aunque
   docs/PENDING.md y el brief la dan por excluida.
   - Opciones: ocultarla en la versión pública o dejarla.
   - No se ha tocado porque supondría quitar contenido existente.
2. **Rey Limo con IA propia**: más vida, salto que conecte y patrón propio. Es un cambio
   de combate de calado.
3. **Talentos.** El primer nodo de habilidad pide 8 puntos y en la región 1 se llega a 5–6.
   Hay dos opciones: bajarlo a 5 o dar más puntos.
   - Los talentos de velocidad, crítico y enfriamiento son casi invisibles.
4. **Fragmentos salvajes demasiado frecuentes** (lobo 25 %, espectro 35 %): cubren el
   100 % de la esencia de forja. Propuesta: 8–12 %.
5. **Cofres raros que dan piezas comunes y cofres épicos de estilo al azar.**
6. **Equilibrio de armas.** A nivel 10 la espada hace 101 de DPS y el mandoble 137.
   Propuesta: mandoble con 4 cargas, espada con 1,75 ataques/s.
7. **Maná del bastón**: el parpadeo cuesta 15 y se regenera ~2/s.
8. **Enemigos comunes frágiles**: lobo 34 → 55, champiñón 26 → 42, espectro 58 → 75.
9. **Partida de una versión más nueva o corrupta.** Hoy se crea una partida nueva y la
   vieja queda en cuarentena: sus archivos se pueden recuperar, pero el jugador la pierde
   de vista. Propuesta: una pantalla de «Actualiza el juego».

## 7. Lista de pendientes

- Verificar en Android: llamadas de dibujo y triángulos en una pelea de 5, tiempo de
  fotograma, aspecto de los contornos fundidos y el gris de Penumbra.
- Jugar los tres jefes con el ajuste ×1,4.
- ~~Fundir el sello de raíces, las higueras y las llamas de guardián.~~ Hecho (§9).
- ~~Revisar el resto de textos en masculino y las incoherencias menores.~~ Hecho (§12, §25).
- ~~El final de capítulo marca su bandera antes de la secuencia.~~ Hecho (§9).
- ~~Excluir `tools/*` de la exportación.~~ Hecho (§9).
- ~~Escenas del bosque por encima de 100 000 triángulos o 150 llamadas.~~ Hecho (§26).
- ~~Héroe por encima de su presupuesto.~~ Hecho en el juego (§28).
- P2/P3 de combate: hechos en la fase C (§10).

## 8. Fase A (rendimiento, robustez y textos)

Decisiones del usuario en el formulario del plan: fase A primero, commit al acabar cada
fase con las pruebas en verde. Pruebas: **408 correctas** y **Smoke: OK, 637 ✓**.

**Triángulos medidos** con `measure_combat.gd` (escritorio):

| Sitio | Antes, sin enemigos | Después, sin enemigos | Después, con 5 |
| --- | --- | --- | --- |
| −40,−30 (higuera 3) | 152 243 | 115 782 | 136 086 |
| 84,68 (aldea) | 101 018 | 90 818 | 110 878 |
| −8,60 (hondonada) | 98 898 | 89 234 | 109 554 |
| Héroe | 15 082 | 8 646 | — |

**Cambios:**

- **Juncos:** de 244 a 117 triángulos por mata.
  - Hojas en cuña sin la base enterrada.
  - Tallos y espigas de una banda, sin las tapas que no se ven.
- **Cilindros sin deformar** (`PropFactory._cylinder`): una sola banda. Bajan los
  tocones (300 → 220), los árboles muertos (462 → 308), las raíces (108 → 72) y los
  peñascos (296 → 260).
- **Higuera:** raíces e higos con `blob_lite`; las tres cintas en una malla.
- **Una malla por pieza** (`MergedParts`): sello de raíces del templo, raíces de la
  guarida y pedestal y runas de las llamas de guardián.
- **Héroe:** `SkinMerger` regenera los niveles de detalle que se perdían al fundir las
  prendas, con `lod_bias` 0,3. Comparado en el juego, a tamaño real y ampliado 3×: sin
  diferencia visible.
- **Final de capítulo:** la marca de «visto» se pone al salir el resumen, y la secuencia se
  repite al volver al bosque si se cerró el juego a medias.
- **Exportación:** `tools/*` queda fuera.
- **Partida de una versión más nueva:** pantalla «Actualiza el juego» (`SaveTooNewNotice`).
  - Puede buscar la actualización desde ahí.
  - Crear otro héroe pide una segunda confirmación; la partida queda aparte, como antes.
- **Textos:**
  - «Cristal de Vida» en títulos, objetivos y resúmenes.
  - Títulos en femenino para heroínas (`GemRewards.title_text`).
  - Corregidas la línea del mapa antes de conocer a Sefi y la de Lumo «de pequeño».

**Pendiente:**

- **Escena:** la higuera 3 sigue en ~116 000 triángulos sin enemigos.
  - Suelo de los trozos: ~16 000.
  - Decorado sólido fundido: ~19 000.
- **Enemigos:** cada uno, ~2 000–3 500 triángulos (el doble con el contorno).
  - Sus mallas se funden al aparecer y no tienen caché: generarles niveles de detalle
    costaría CPU en plena partida.
  - Necesita una caché por modelo.
- **Android:** sin verificar.

## 9. Fase B (equilibrio y jefes)

Decisiones del formulario del plan. Pruebas: **414 correctas** y **Smoke: OK, 641 ✓**.
Nada de esto se ha jugado a mano todavía: las cifras salen de las pruebas automáticas.

**Progresión y botín**

- **Talentos:** el primer nodo de habilidad pide 5 puntos (antes 8). Los talentos
  pequeños se notan más:
  - movimiento: +2 % por rango (antes +0,01 fijo, casi nada);
  - crítico: +2 % (antes 1,5 %); el general, +1 % (antes 0,7 %);
  - enfriamiento: −3 % y −1,5 % (antes −2 % y −1 %);
  - «Impulso» del mandoble: +3 % de velocidad (antes +2 %).
- **Fragmentos comodín:** lobo 25 → 10 %, espectro 35 → 12 %, escarabajo 15 → 8 %.
- **Cofres de la región:** el raro da una armadura Rara (antes común); el épico, un arma
  del estilo que llevas (antes de cualquier estilo).
- **Cofres de gemas** (la región da ~300 gemas):

  | Cofre | Antes | Ahora |
  | --- | --- | --- |
  | Aventurero (10) | 70 % pieza; Rara garantizada a la 7.ª | 80 % pieza, más Raras; garantizada a la 4.ª |
  | Mágico (30) | 85 % pieza; Épica garantizada a la 9.ª | siempre pieza, 30 % Épica; garantizada a la 4.ª |
  | Legendario (80) | Legendaria a la 7.ª | a la 5.ª |

  Las armas que salen son del estilo que llevas. El aviso de la garantía contaba una
  apertura de menos: corregido.

**Combate**

- Espada y escudo: 1,75 ataques/s (antes 1,6). Mandoble: Impulso hasta 4 cargas (el
  Hachón de brasa mantiene 5). Parpadeo del bastón: 10 de maná (antes 15).
- Vida de comunes: lobo 34 → 55, champiñón 26 → 42, espectro 58 → 75.
- **Freno de ráfagas de los jefes** (`BossGuard`, en `Enemy.take_hit`):
  - Lo que pasa del 25 % de la vida en 1,5 s cuenta sólo una cuarta parte (15 % en el
    Draco). El daño normal de un héroe a su nivel no lo nota.
  - Un golpe no se salta el umbral de fase: el 50 % de la fase genérica, y el 60 % y 25 %
    del Draco.
  - Medido en las pruebas: la Tormenta arcana entera quita al Draco ~25 % (antes ~50 %)
    y no le salta el vuelo.
  - Sólo jefes de 1 000 de vida o más; la Guardia de gel (480) no lo lleva.
- **Rey Limo con IA propia** (`SlimeKingAI`):
  - Salto triple cada 3 ataques (cada 2 enfurecido), con 1,8 s expuesto al final.
  - Ola de lodo si el héroe se queda a distancia 2 s: un anillo que hay que atravesar
    rodando.
  - Un aturdimiento corta los dos.

**Pendiente:** jugar los cuatro jefes con estas cifras y ajustar, sobre todo la ola (radio
9 m, 70 % del daño del golpe).

## 10. Fase C (detalles de combate)

Pruebas: **414 correctas** y **Smoke: OK, 643 ✓**.

- **Anillo de los jefes de grupo:** aturdidos (escudo, savia, nova) no golpean; el aviso
  en curso se corta (`Enemy.is_stunned`).
- **Vampírico:** sólo se cura con sus propios golpes, no con cualquier daño a ~7 m.
- **Voltereta:** 0,30 s invulnerable en vez de 0,44 (cubría toda la voltereta). El
  talento de esquiva lo sigue alargando. El parpadeo del bastón no cambia.
- **Golpes parados** (escudo de élite, invulnerable): `Enemy.take_hit` devuelve si entró;
  si no, no hay cargas, robo de vida, efectos ni aturdimiento.
- **Cambiar de arma** (o de prenda) ya no reinicia los enfriamientos: antes se podía
  repetir la ulti cambiando dos veces de arma.

## 11. Fase C (triángulos)

Pruebas: **414 correctas** y **Smoke: OK, 643 ✓** (dos veces seguidas).

**Cambios:**

- **Enemigos** (`ModelMerger`):
  - Las cachés usan una clave por parámetros de la primitiva (`mesh_key`). Antes cada
    aparición creaba sus esferas y cápsulas, la caché no acertaba nunca y cada enemigo
    volvía a fundirse.
  - La malla con esqueleto se guarda y lleva niveles de detalle (`lod_bias` 0,3).
  - Un grupo de 5 pasa de ~20 000 a ~13 300 triángulos dibujados, sin más llamadas.
  - La primera aparición no tarda más de forma medible.
- **Decorado repetido** (`MeshLod`): rocas, matorrales, peñas y troncos del mapa y de
  los trozos llevan niveles de detalle.
  - Se calculan una vez por malla en el hilo principal; los trozos se generan en hilos.
  - Comparado en captura del juego: sin diferencia visible.
  - Probado y descartado: LOD sobre la malla fundida de cada trozo. Cuesta ~1 ms por
    trozo y Godot no la reduce (la malla abarca todo el trozo).
- **`measure_combat`**: `--shot <nombre>` guarda la pantalla con el grupo, y el desglose
  muestra el padre y el tamaño de cada malla.
- **Smoke:** no elige como blanco un hongo enterrado. Fallaba de vez en cuando: con más
  vida, el hongo vive lo bastante para enterrarse a mitad de la prueba.

**Medido** (llamadas visibles + de sombra · triángulos):

| Sitio | Sin enemigos | Con 5 |
| --- | --- | --- |
| −40,−30 (higuera 3) | 108 + 52 · 98 702 | 147 + 53 · 111 986 |
| 50,−70 | 104 + 51 · 69 145 | 142 + 52 · 82 405 |
| 28,36 | 87 + 41 · 68 030 | 126 + 42 · 81 314 |
| 86,−30 | 102 + 44 · 80 534 | 140 + 45 · 93 794 |
| 84,68 (aldea) | 99 + 34 · 84 226 | 134 + 35 · 97 480 |
| −8,60 | 81 + 40 · 77 754 | 119 + 41 · 91 014 |
| −54,44 | 89 + 46 · 77 972 | 127 + 47 · 91 232 |
| 44,12 | 85 + 44 · 59 075 | 121 + 44 · 71 663 |

Sin enemigos, todos por debajo de 100 000. Con un grupo de 5, sólo la higuera 3 lo pasa
(112 000).

**Pendiente:**

- Comprobarlo en Android.
- La higuera 3: el suelo de los trozos (~16 000) y el decorado fundido (~14 000).

## 12. Fase D (sombras de interiores y textos)

Pruebas: **414 correctas** y **Smoke: OK, 643 ✓**.

**Medido el resto de la región 1** (llamadas visibles + de sombra):

| Lugar | Antes | Después |
| --- | --- | --- |
| Plaza (0,0) | 119 + **118** | 119 + 26 |
| Plaza (8,8) | 128 + **132** | 129 + 22 |
| Cueva (0,0) | 100 + 54 | 98 + 39 |
| Cueva (8,8) | 83 + 65 | 83 + 40 |
| Guarida del Draco (0,0) | 60 + 28 | 60 + 5 |
| Guarida del Draco (8,8) | 44 + 23 | 45 + 4 |
| Templo | 52 + 9 | sin cambios |

**Causa:** en la plaza, la cueva y la guarida el decorado se parte en celdas de 10 m. Quedaban
cientos de lotes de 1–6 piezas, y cada uno dibujaba su sombra aparte. Ahora usan
`MeshBatcher.shadow_whole` como el templo: una sombra por pieza para toda la sala. El bosque no
cambia (su mapa es demasiado grande para esa sombra única).

**Comprobado:** captura de la plaza antes y después, idénticas.

**Textos:** quedaban tres frases en masculino dirigidas al jugador:
- «¡Un Viajero!» (Bram) → «¡Alguien que viene de fuera!»
- «cuando estés listo» (talentos) → «cuando llegue el momento»
- «te veo flaco» (aldeana) → «te veo sin fuerzas»

**Herramienta:** `measure_combat` termina en lugares sin campamentos (la plaza) en vez de colgarse.

**Pendiente:** verificar en Android; jugar los jefes con las cifras de la fase B.

## 13. Fase E (silueta, gruta de la cascada y agua)

| Cambio | Antes | Ahora | Estado |
|---|---|---|---|
| Héroe bajo copas y tejados | Un círculo recortado con tramado en todo lo que estaba cerca del héroe | Silueta azul clara del cuerpo sólo donde algo lo tapa (`shaders/hero_silhouette.gdshader`, `material_overlay` con prueba de profundidad invertida); el decorado ya no se recorta | Implementado · Probado (unitarias y smoke) · Inspeccionado visualmente |
| Gruta de la cascada | Un hueco tras la cortina abierto hasta el río; la llama, el cofre del canal y la esquirla en la boca | Interior propio (`GrottoBuilder`, lugar `grotto`): poza con gotas, estela de Ondra que se examina, cristales y haces de luz; dentro, la llama, el cofre épico y la esquirla. La boca es una puerta tras la cortina; el hueco se cierra | Implementado · Probado (smoke: entrar, cofre, estela, salir) · Inspeccionado visualmente |
| Cascada | Una caja plana con rayas iguales (parecía una persiana) | Lámina curva que sale del borde y cae, con láminas y hilos de distinto ancho, bandas que bajan, labio de luz, bordes deshilachados y espuma en grumos abajo | Implementado · Inspeccionado visualmente |
| Río | Línea blanca seguida en las orillas (parecía hielo o grietas) | Espuma suave y rota en la orilla y hebras de corriente en el centro | Implementado · Inspeccionado visualmente |
| Nacimiento y final del río | El agua se cortaba en recto a 4 m del borde del mapa, tapada por el talud | El cauce sigue 22 m más allá del borde por un valle abierto en el talud: el río sale de la vista | Implementado · Inspeccionado visualmente |

Medidas (`measure_combat`, sin enemigos):

| Lugar | Llamadas (+ sombras) | Triángulos |
|---|---|---|
| Gruta (0, 0) | 84 + 10 | 30 168 |
| Bosque, cascada (40, −84) | 107 + 56 | 76 816 |
| Bosque, río (60, −40) | 94 + 49 | 74 978 |

La silueta no añade llamadas de dibujo al héroe (13) y dibuja su cuerpo otra vez
(8 646 → 12 616 triángulos); casi todos sus píxeles los descarta la prueba de profundidad.
Pruebas: 414 unitarias y 651 comprobaciones del smoke, sin fallos. «Embestida aturde»
falló una vez y pasó al repetir: es intermitente (el limo puede estar saltando).
Sin verificar en Android.

## 14. Fase F (el agua de la cascada con sentido)

| Cambio | Antes | Ahora | Estado |
|---|---|---|---|
| Recorrido del agua | La poza era un charco cerrado; el canal de las compuertas nacía de una fuente suelta al este; la rueda estaba sola en la hierba; el canal viejo llegaba a una reja y la alberca era un corro de piedras aparte | Cascada → poza → arroyo que desemboca en el río (`FALL_STREAM`, se vadea) → del arroyo toma el agua el caz con las tres compuertas → rueda contra la casa del molino → canal viejo → entra bajo la reja hasta el pilón de la alberca | Implementado · Probado (unitarias y smoke) · Inspeccionado visualmente |
| Molino | Una rueda suelta | Casa de piedra y tablas con tejado, eje que entra en la pared, sacos de grano y muela; al resolver las compuertas la rueda gira y sale polvo de harina por la puerta. Aviso: «El molino vuelve a moler: la poza baja y se llega a la cortina» | Implementado · Inspeccionado visualmente |
| Tras la cascada | Un rellano oscuro que se veía (y se pisaba) | Roca justo detrás de la lámina, con la boca de la gruta; sólo se pisa la franja bajo el agua | Implementado · Probado (smoke: entrar y salir de la gruta) · Inspeccionado visualmente |
| Orilla de la poza | Doce piedras iguales en círculo, también bajo la cortina | Cantos de varios tamaños, sin piedras donde cae el agua ni en la salida del arroyo, y juncos | Implementado · Inspeccionado visualmente |
| Vados | Al andar por las piedras salían ondas y salpicaduras, como si se pisara el agua | Sobre las piedras se va en seco; fuera de su franja, en el agua, sí hay ondas | Implementado · Probado (unitaria y smoke) |

Medida en la cascada (40, −84), sin enemigos: 127 llamadas (+68 de sombras) y 83 513
triángulos (antes 107 + 56 y 76 816): dentro del presupuesto de 150. Sin verificar en
Android.

## 15. Fase G (la región 1 con más que descubrir)

| Cambio | Antes | Ahora | Estado |
|---|---|---|---|
| Abuela Rama | Tronco de varias piezas, cara pequeña | Un tronco cónico con raíces, chal y barba de musgo, cejas y sonrisa, copa con flores y un farol colgado; 7 642 triángulos (antes 8 222) | Implementado · Inspeccionado visualmente |
| Lo alto de la cascada | Un saliente al que se trepaba (`ledge`) | Meseta a 2,4 m con escalera del molinero (sendero de losas desde detrás del molino), banco, mojón y cofre `r_millers_view` | Implementado · Probado (unitarias, smoke, flood fill) · Inspeccionado visualmente |
| Semillero que tumba un tronco (`fell`) | — | Regado con el cántaro, el semillero de lo alto tumba un árbol seco; su tronco es un puente sobre el barranco hasta la Peña del Alba (manantial, piedra del sol, cofre `e_falls_top`). Sin regar no se llega | Implementado · Probado (unitaria; smoke: se riega, cae y se cruza andando hasta y 2,40) · Inspeccionado visualmente |
| Valle oculto | — | Grieta en la escarpa norte tapada con matas; dentro, charca, setas que brillan, corro de piedras y cofre `r_hidden_vale` | Implementado · Probado (flood fill) · Inspeccionado visualmente |
| Miradores | En el llano | Cinco miradores sobre lomas con escalera | Implementado · Probado (unitaria) · Inspeccionado visualmente |
| Decorado | — | Trigal con espantapájaros, ceniza en la Cresta, campamento de leñadores, ruinas en el camino del Claro; el octógono oscuro de la Hondonada (nido de alimañas) es ahora una charca de barro con madrigueras | Implementado · Inspeccionado visualmente |
| Agua quieta | El arroyo de la poza iba en la lista del río (obstáculos por índice) | Lista aparte `_still_water` para el arroyo y el manantial (el manantial, en la del canal, lo ocultaba el puzle de las compuertas) | Implementado · Inspeccionado visualmente |

No se hizo: subir la Cresta entera a otra altura ni abrir una grieta a su cornisa. Ésta se
saltaría el semillero `sd_crest`, y lo primero tocaba el camino del jefe. En su lugar, el
mirador de la Cresta va en loma y hay ceniza alrededor.

Coste (sin enemigos, con el héroe, que suma unos 12 600 triángulos):

| Punto | Antes (0a32ed2) | Ahora |
|---|---|---|
| Lo alto (28, −94) | 99 llamadas · 96 462 tri | 122 · 107 051 |
| Cascada (40, −84) | 127 · 83 513 | 144 · 90 123 |
| Trigal (24, −80) | 109 · 101 789 | 115 · 106 971 |
| Ceniza (88, −40) | 84 · 67 216 | 97 · 90 225 |

Llamadas dentro de 150 en todos. Triángulos por encima de 100 000 en lo alto y en el
trigal (el trigal ya estaba en 101 789 antes de esta fase). Para bajar se quitaron las
piedras del talud de las mesetas altas (quedan tras las peñas), se aclararon las lomas de
los miradores y las piezas nuevas van en un lote por sitio y con una sola malla de piedra.
Sin verificar en Android.

## 16. Fase H (el Draco semanal: diseño y combate)

Sylvaryn es el combate que más se repite de la región (premio semanal), así que se le dio
más lectura y más que aprender en cada fase.

| Cambio | Antes | Ahora | Estado |
|---|---|---|---|
| Modelo | Verde claro de cuello largo y patas finas; las alas plegadas en abanico | Dragón robusto: piel verde azulada oscura con manto de musgo claro, vientre de corteza, cresta de placas, cuernos de hueso con hojas otoñales, cabeza grande, patas gruesas con garras claras, alas de hoja de tres dedos plegadas sobre el lomo y flores que brillan con el núcleo. 4 466 triángulos (antes 3 278; el Ciervo, 4 345) | Implementado · Probado (unitaria de coste) · Inspeccionado visualmente |
| Raíces que persiguen | Lejos del Draco no pasaba nada: se acercaba andando | Si el héroe pasa 1,6 s fuera de 7,5 m, pisa y brotan 4 raíces bajo sus pies, una cada 0,6 s (círculo que se llena en 0,8 s). Mientras, el Draco no se mueve | Implementado · Probado (smoke) · Inspeccionado visualmente |
| Picado | Al acabar de planear caía sobre el héroe | Marca una franja hasta el borde del claro que sigue al héroe y se fija al 70 %; baja por ella, golpea una vez al pasar y se queda aturdido 3,5 s. Planea 7,5 s (antes 9) y las semillas salen a veces en corro de tres | Implementado · Probado (smoke) · Inspeccionado visualmente |
| Combo | — | Desde la fase 2, si tras el mordisco el héroe está a un lado, encadena el coletazo | Implementado |
| Pulso de Penumbra | — | En la fase 3, cada 11 s, se agazapa 1,1 s y suelta dos anillos violetas (0,75 s entre ellos) que se esquivan rodando a través | Implementado · Probado (unitaria y smoke) · Inspeccionado visualmente |

Herramienta nueva: `tools/preview/capture_dragon.gd` (fotos del Draco en guardia, raíces,
franja del picado y pulso). Sin jugar a mano: falta ajustar el daño y los tiempos jugando,
y verificar en Android.

## 17. Fase I (las voces de Noctra y Rama)

Tras el resumen de la historia, lo más flojo era que Noctra sólo hablaba en los jefes y que
Rama casi sólo encargaba recados. Se añadieron unas 20 frases en diez momentos
(tabla en `docs/STORY.md` §8.4), sin tocar misiones, recompensas ni estructura.

| Cambio | Estado |
|---|---|
| Noctra en la 1.ª higuera, tras la Raíz Apagada, tras el Ciervo y tras la Prueba | Implementado · Probado (unitaria) |
| Rama: recuerdo de los guardianes, su nombre, su hermana (3.ª higuera), los guardianes de las llamas, «escúchala», frases tras el capítulo | Implementado · Probado (unitaria) |
| Lumo reacciona a la voz que ya ha oído antes (llamas) | Implementado |

Sin jugar a mano: falta leerlas en su momento en el móvil.

## 18. La franja de luz amarilla (o blanca)

En Android seguía saliendo una franja de luz recta y muy brillante, amarilla en unos sitios
y blanca en otros, sobre todo al salir de portales y cuevas o junto a una fogata (captura del
usuario, v0.99.8). La causa más probable: los dos efectos aditivos del Bosque calculaban
`pow(x, 2.0)` con `x` negativo. En el ordenador eso da x², pero en muchas GPU de móvil da
NaN, y el resplandor (glow) extiende ese píxel en franjas. El **destello** de los objetos
interactivos (amarillo; fogatas, puertas de cueva, palancas…) lo hacía en casi todo su
disco; los **rayos de luz** (blanco cálido), sólo en sus bordes.

| Cambio | Estado |
|---|---|
| Destello y rayos sin `pow` de base negativa (`x * x`) | Implementado · Inspeccionado visualmente (escritorio) |
| Mismo arreglo preventivo: remolino (`pow`, `atan(0, 0)`), sello (`atan`), toon (`pow` del color), agua (`normalize` de un vector nulo), brillo especular | Implementado |
| Prueba que impide `pow` sin acotar y `atan` sin desplazar en los sombreadores | Probado (unitaria) |

Pruebas: 422 unitarias y 659 del smoke. **No verificado en Android**: en el ordenador no
se reproduce; hay que confirmarlo en el móvil donde salía.

> **Corrección (§52):** no era esto. La franja siguió saliendo en v0.99.10 y la causa
> estaba en los emisores de partículas que nacen apagados. Los cambios de esta sección se
> quedan (son inocuos), pero no arreglaban la franja.

## 19. El héroe con su nivel de detalle

El .glb del héroe trae niveles de detalle y `SkinMerger` los rehace al fundir, pero a
~140 px de alto y con el margen normal de Godot (un píxel) el héroe usaba siempre la malla
entera. Ahora el del juego (`HeroModel.GAME_LOD_BIAS` = 0,25, sólo con la silueta puesta)
usa los reducidos. Las piezas que rehace `Wardrobe` (capucha, piernas, pies, máscara,
capa) también los generan (`Wardrobe.with_lods`). Retratos y vistas previas, igual que antes.

| Medida | Antes | Ahora | Estado |
|---|---|---|---|
| Héroe solo, con la cámara del juego (`tools/preview/measure_hero.gd`) | 28 371 tri | 15 663 tri | Probado (unitaria) · Inspeccionado visualmente (`.preview/hero_lod_*.png`: igual a tamaño real) |
| Lo alto (28, −94), región terminada | 117 317 · 123 llamadas | 102 839 · 123 | Medido (escritorio) |
| Cascada (40, −84) | 103 743 · 160 | 89 039 · 158 | Medido |
| Trigal (24, −80) | 121 747 · 134 | 107 305 · 135 | Medido |
| Higuera 3 (−40, −30) | 130 829 · 155 | 115 813 · 150 | Medido |

Las dos columnas se midieron con el mismo estado (región terminada, `capture_place`), que
tiene más decorado que las cifras de la fase G. Siguen por encima de 100 000 tres sitios, y
la cascada y la higuera 3 en el límite de 150 llamadas o por encima. Lo siguiente que más
pesa es el suelo: trozos de 16 × 16 m con rejilla de 0,5 m (2 048 triángulos cada uno) para
el borde de los caminos. Bajarlo cambiaría ese borde: queda pendiente de decidir.


## 20. Ronda de efectos: golpes, bajas y golpes de jefe

Antes y después en `.preview/fx_before.png` y `.preview/fx_after.png`
(`tools/preview/capture_fx.gd -- <prefijo>`: cada efecto en el bosque, a los fotogramas 3 y 10).

| Cambio | Detalle | Estado |
|---|---|---|
| Aro de impacto | `CombatFX.impact_ring`: un aro claro que se abre en 0,12 s alrededor de la estrella del golpe (rojizo en el crítico). Marca el instante del impacto | Implementado · Inspeccionado visualmente |
| Chispas con estela | `CombatFX.streaks`: astillas alineadas con su velocidad en espadas, mandobles, dagas y críticos. Antes eran motas cuadradas que apenas se veían | Implementado · Inspeccionado visualmente |
| Bajas | Un «puf» de nubecillas del color del cuerpo y un aro al morir; al hundirse, polvo en nube en lugar de motas | Implementado · Inspeccionado visualmente |
| Golpes de jefe | `CombatFX.boss_impact` para la caída y el pisotón del Draco, el pisotón y la embestida del Ciervo y la Raíz al brotar. Antes usaban `ground_slam`, el del Salto del Juicio del héroe, con su columna de luz dorada: en un jefe parecía magia del héroe y tapaba el aviso siguiente. Ahora: dos ondas, una corona de polvo que se abre, piedras, chispas de tierra y la marca en el suelo | Implementado · Probado (unitaria: ningún jefe usa `ground_slam`) · Inspeccionado visualmente |
| Coste | Las nubecillas van todas en una `MultiMesh` (una llamada por grupo) con el toon de Godot, que sí se dibuja instanciado (el de `ToonMaterials` no se veía en partículas). El aro, las chispas y las nubes entran en el precalentamiento de sombreadores | Probado (smoke: las nubes de un golpe de jefe son dos nodos y se borran solas) |

Sin verificar en Android. El Salto del Juicio del héroe no cambia.

## 21. Avisos del Draco más claros

Antes y después en `.preview/{before,after}_dragon_*.png` (`tools/preview/capture_dragon.gd -- <prefijo>`).

| Aviso | Antes | Ahora | Estado |
|---|---|---|---|
| Embestida en picado | Rectángulo rojo liso que cambiaba de opacidad | Sombreador propio (`shaders/dive_lane.gdshader`): bordes marcados, flechas que corren hacia donde va, relleno que avanza con la carga y parpadeo al fijarse; un círculo al final marca dónde cae (radio del aterrizaje) | Implementado · Probado (smoke) · Inspeccionado visualmente |
| Raíces | El mismo círculo naranja de las semillas del aliento | Además, tres puntas asoman por la tierra, tiemblan y sueltan polvo antes de brotar (`RootSpikes.warn`) | Implementado · Inspeccionado visualmente |
| Pulso de Penumbra (carga) | Disco de 2,6 m bajo el Draco: no decía hasta dónde llegaban los anillos (11 m) | Además, un aro fino en el borde del alcance | Implementado · Probado (smoke) · Inspeccionado visualmente |
| Pulso de Penumbra (anillos) | Onda normal que se borraba al crecer: lejos se veía poco y aún golpeaba | Anillo opaco mientras golpea, con el ancho de su franja de daño; se apaga al final | Implementado · Probado (smoke) · Inspeccionado visualmente |

Daños, tiempos y alcances, sin cambios. `_begin_roots` y `_begin_pulse` quitan antes los avisos
que quedaran. Sin verificar en Android.

## 22. Golpe en los enemigos y suelo más ligero

**Golpe en los enemigos normales.** Revisado: ya tenían todo lo que se pensaba añadir
(pausa de impacto según el peso del arma, retroceso, aplastado y balanceo en cada
animador, destello, número y acercamiento de cámara en los críticos fuertes). Sin cambios.

**Suelo del bosque por bloques.** `ForestDecor._ground` agrupa la rejilla de 0,5 m en bloques
de 2 m. Un bloque va con dos triángulos si su interpolación reproduce cada punto fino; si
no, se parte en cuartos (1 m) y, si hace falta, llega a la celda fina. La comparación es
sobre lo que pinta `shaders/ground.gdshader` (sus cortes: camino desde 0,3, manchas en
0,56–0,6, hierba clara suave) y la altura casi exacta, para que no haya grietas.

| Suelo visible (`measure_combat --census --detail`, sólo nodos Ground) | Antes | Ahora |
|---|---|---|
| Lo alto (28, −94) | 14 336 tri (7 trozos) | 7 512 (6) |
| Cascada (40, −84) | 12 288 (6) | 6 462 (6) |
| Trigal (24, −80) | 16 384 (8) | 7 574 (7) |
| Higuera 3 (−40, −30) | 16 384 (8) | 6 882 (6) |

Unos 2 048 → 1 100–1 250 triángulos por trozo: de 6 000 a 9 000 menos por escena (un 7 %
aprox.). Las cifras de la escena entera varían mucho entre tomas (enemigos, encuadre), por
eso se mide sólo el suelo. Inspeccionado visualmente (`.preview/place_g{b,a}_*.png`: mismo
borde de caminos y manchas). Probado (unitaria). Sin verificar en Android.

## 23. Enemigos con nivel de detalle

Sólo las mallas con esqueleto de los enemigos tenían niveles de detalle. Ahora también las
fundidas de un pivote (`ModelMerger._fuse`) y las primitivas sueltas (`_lod_primitive`,
en caché por parámetros), con `LOD_BIAS` 0,3 como el héroe. Sólo en enemigos
(`ModelMerger.in_enemy`): el decorado se ve más grande y se queda igual. El contorno y el
gris de Penumbra usan la misma malla, así que también bajan.

| `measure_combat` en la higuera 3 | Antes | Ahora |
|---|---|---|
| Espora | +4 186 tri | +1 836 |
| Limo | +6 082 | +3 202 |
| Escarabajo | +3 434 | +2 766 |
| Seta saltarina | +1 458 | +832 |
| Espectro de raíz | +1 750 | +1 570 |
| Lobo | +2 046 | +1 526 |
| Grupo de 5 | +13 262 (+39 llamadas) | +8 070 (+39) |

Las llamadas no cambian. Inspeccionado visualmente: viñeta isométrica de cada enemigo y
jefe a tamaño real, ampliada ×2, antes y después (`.preview/enemy_lod_*.png`): sin
diferencia visible. Probado (unitaria). Sin verificar en Android.

## 24. Armas del héroe fundidas por pivote

Las fusiones pendientes de la lista del §7 (sello de raíces, higueras, llamas de guardián)
ya estaban hechas (§9, `MergedParts`). Buscando lo que más gasta en la cascada
(`measure_combat --census --detail --only Player`, opción nueva), el héroe salía con 23
pasadas: las dagas eran 8 piezas sueltas (14 pasadas). Ahora `HeroModel._merge_weapon` funde
por pivote la hoja (comparte el material de la calidad y sigue en `_blade_parts`) y el resto
por color. Con dagas, 23 → 19 pasadas; las espadas y el mandoble funden también pomo y
guarda. El mango sin contorno no se junta con la guarda con contorno.

Inspeccionado visualmente: las cinco familias de arma antes y después
(`.preview/weapon_merge_before_after.png`), iguales. Probado (unitaria). Sin verificar en Android.

## 25. Repaso de textos

Búsqueda en todos los textos del juego (cadenas de `scripts/`, `resources/` y `scenes/`)
de trato en masculino al jugador y de las incoherencias del §7:

- «¡Buen nombre para un héroe!» (creación de personaje) → «¡Buen nombre!»: el aviso no
  cambiaba al elegir «Mujer» después de escribir el nombre.
- Colgante del Ciervo: «Una astilla… Lo soltó el guardián del fragmento» → «La soltó el
  guardián del Cristal de Vida».
- Ya resueltas antes: «Rama me lo contaba de pequeño» no está; la línea del mapa de Sefi
  sólo sale con el cántaro (tras conocerla); los títulos y sus avisos usan la forma
  femenina (`GemRewards.title_text`).
- Se quedan: «pequeño farol» (farol es masculino; Rama también dice «pequeña luz»), «Crea
  tu héroe» y «Túnica de viajero» (nombres genéricos).

Probado (unitaria y prueba del juego). Sin verificar en Android.

## 26. Decorado quieto fundido por celdas en el bosque

**Causa:** los lotes pequeños de decorado (≤ 12 piezas de una malla: rocas de la cascada,
losas, setas, peldaños) iban en un MultiMesh por malla para todo el mapa. Su caja abarcaba
medio bosque y se dibujaban aunque sólo asomara una pieza. En la cascada sumaban ~44
pasadas de las ~186 del encuadre (`measure_combat --census`).

**Cambio:** `MeshBatcher.bake_cell` (20 m, sólo en el bosque: `ForestBuilder.BAKE_CELL`)
funde esos lotes en una malla por celda y material, con niveles de detalle. Sólo materiales
toon de color de vértice sin viento. El color de cada instancia pasa al vértice y la
dirección del contorno a CUSTOM0 (`outline.gdshader`, `use_custom`). Dos trampas:

- La tangente no sirve para guardar esa dirección: Godot la deja perpendicular a la normal
  (comprobado leyendo la malla) y el contorno salía en motas. Las primitivas además traen
  su propia tangente (`ModelMerger.append_outline_directions(..., use_given = false)`).
- La copia del material se apunta en la Penumbra (`ClearingBuilder._track_baked`, desde
  `_init`: `ForestBuilder.build` no llama al de la clase). Si no, se quedaba gris.

| Sitio (sin enemigos) | Antes | Ahora |
|---|---|---|
| Cascada | 82 067 tri · 156 llamadas | 86 281 · 136 |
| Higuera 3 | 105 213 · 149 | 95 616 · 141 |
| Campo de trigo | 98 003 · 132 | 91 470 · 108 |
| Alto del bosque | 96 641 · 121 | 98 934 · 107 |
| Árbol grande | 77 286 · 123 | 78 582 · 105 |
| Bosque gris (higuera 3) | 100 503 · 147 | 84 140 · 123 |

Todos los sitios medidos quedan bajo 100 000 triángulos y 150 llamadas. En la cueva se
probó y no compensaba (+25 000 triángulos por 4 llamadas menos): sólo el bosque.

Inspeccionado visualmente: cascada, higuera 3, trigo, alto, árbol y bosque gris, antes y
después (`.preview/bake_*.png`); mismos contornos y colores. Probado (unitaria y prueba
del juego). Sin verificar en Android.

**Observación:** los contornos por tangente que ya existían (enemigos con esqueleto,
`ModelMerger.rig`, y el decorado sólido por trozo, `ForestBuilder._merged_solid_material`)
tienen la misma limitación. En las capturas se ven bien; no se han tocado.

## 27. Repaso de pantallas a tamaño de móvil

Capturas de 15 pantallas a 1540 × 720 (`capture_place --wide`, héroe de nivel 12 con oro,
gemas y materiales): HUD, ficha (Héroe, Equipo, Talentos, Sets), Códice (Diario,
Enemigos, Logros), forja, botica, tienda, menú, mapa, misiones y ajustes.

Corregido:
- **Nombre de la región:** el mapa decía «Bosque sin color» (el capítulo) y el Diario
  «Bosque de Rama». Los dos dicen ahora «Bosque Esmeralda», como `STORY.md` y la carga.
- **Mapa:** los nombres de subzona se dibujaban debajo de las marcas; en la aldea, los
  personajes y la fogata tapaban «Aldea de Rama». Ahora van encima y más arriba.
- **Equipo:** el oro salía dos veces (cabecera y fila de la mochila). La cabecera muestra
  las gemas y la fila, el oro.
- **Detalle de pieza (Equipo y forja):** «Nv.» y su número se partían en dos líneas;
  espacio sin corte.

Bien: textos dentro de sus cajas, contraste y tamaño de botones correctos en todas.
La versión de Ajustes («v0.1.0») es la del editor: el APK pone la suya al arrancar.

Probado (unitaria y prueba del juego). Inspeccionado visualmente. Sin verificar en Android.

## 28. Héroe ligero en el juego

**Antes:** el héroe del juego dibujaba unos 15 700 triángulos (`measure_hero`). Cada
triángulo sale tres veces (malla, contorno y silueta). El nivel elegido con
`GAME_LOD_BIAS` sólo llegaba a la mitad, y la cabeza y el pelo no tenían niveles. Con la
malla entera, la pícara tiene ~15 000 triángulos (cuerpo fundido 12 866); presupuesto 3 000.

**Cambio:** con la silueta puesta (sólo el héroe del jugador), cada malla con piel se
cambia por una versión ligera (`HeroModel.lite_mesh`, `GAME_DETAIL` 0,22). Usa el nivel
reducido más cercano por encima de ese tanto, con los mismos vértices y pesos de hueso.
Si la malla no trae niveles, se generan. Al quitar la silueta (retratos, vistas previas)
vuelve la entera.

| | Antes | Ahora |
|---|---|---|
| `measure_hero` (dibujado, con contorno y silueta) | 15 663 | 8 631 |
| Pícara en la cascada (malla, `measure_combat --only Player`) | 15 082 | 5 106 |
| Cuerpo fundido de la pícara | 12 866 | 3 214 |

Inspeccionado visualmente: el héroe a tamaño real y ×4 (`.preview/hero_lite_before_after.png`)
y la pícara en la plaza ×3 (`.preview/hero_lite_game.png`). A tamaño real, igual; a ×4,
algo más de línea de contorno en la cara. Probado (unitaria y prueba del juego). Sin
verificar en Android.

La cabeza de la pícara (`Rogue_Head`, 982) no baja: no se le generan niveles. Queda así.

## 29. Pantallas en 4:3, 16:9 y 20:9

Las 15 pantallas en tableta 4:3 (960 × 720), móvil 16:9 (1280 × 720) y móvil alargado 20:9
(1600 × 720), con `capture_place --size`. En 20:9 todo bien. En 4:3 y 16:9:
- **Equipo:** los filtros por ranura bajaban a una segunda fila y la mochila se quedaba en
  tres columnas. La tarjeta del héroe se estrecha en pantallas estrechas (450 → hasta 300 px)
  y los filtros son algo más compactos: en 16:9, una fila; en 4:3, cuatro columnas de
  mochila (el anillo aún baja de fila).
- **Sets:** las habilidades del arma se cortaban («Danza de sombras / Ejec»). Si no caben,
  van una por línea.

Inspeccionado visualmente en los tres tamaños. Sin verificar en Android.

## 30. Duelo de jefes (bot) con el ajuste ×1,4

`tools/balance/boss_duel.gd`: un bot pelea contra cada jefe con el nivel de su zona,
equipo poco común de ese nivel y los atributos repartidos (sin talentos). Dos maneras:
esquivando cada aviso del suelo o sin esquivar nada. Dos peleas por caso.

| Jefe (nivel) | Sin esquivar | Esquivando | Golpe más fuerte |
|---|---|---|---|
| Raíz Apagada (7) | gana en 15–19 s, pierde 38–47 % | 29–34 s, 5–10 % | 10 % |
| Rey Limo (9) | 11–13 s, 15–30 % | 25–47 s, 13–19 % | 7 % |
| Ciervo de Ceniza (10) | 9–43 s, 19–75 % | 67–154 s, 20–30 % | 6 % |
| Sylvaryn (12) | 30–37 s, 27–44 % | 36–52 s, 4–10 % | 5 % |

Ningún jefe gana nunca, ni al bot que no esquiva. Es el mismo síntoma del §2 («5–6 % por
golpe, caen en 15–30 s»): el ×1,4 no lo ha cambiado. Ajuste aprobado en el §34.

Al montarlo salió que en la Plaza el héroe no puede golpear a un jefe al otro lado de un
murete aunque lo toque (línea de visión). Es correcto; el bot pelea en un claro.

## 31. Calidad gráfica: Baja y Media más ligeras

Antes, Baja sólo quitaba hierba y sombras: en la tercera higuera pasaba de 97 764 a 72 962
triángulos y apenas bajaban las llamadas. Ahora, además, Baja y Media cambian antes a las
versiones ligeras de los modelos (`GraphicsSettings.lod_threshold`: 4 px, 2 px y 1 px).

| Tercera higuera | Alta | Media | Baja |
|---|---|---|---|
| Triángulos | 95 892 | 82 014 | 66 755 |
| Llamadas (escena + sombras) | 144 + 46 | 142 + sombras | 131 + 0 |

Baja dibuja además la mitad de píxeles (620 px de alto frente a 900). La Plaza en Alta, con
la vista ancha, oscila entre 146 y 151 llamadas contando el HUD.

## 32. Tiempos de carga

`tools/region/load_times.gd` mide cuánto tarda en montarse cada lugar (Mac M1 Max).

| Lugar | Antes (frío · otra vez) | Ahora |
|---|---|---|
| Plaza | 2 121 · 548 ms | 633 · 585 ms |
| Bosque | 3 733 · 3 509 ms | 4 952 · 2 921 ms |
| Cueva, templo, guarida, gruta | 0,6–1,2 s | igual |

En el bosque, los campamentos eran 1,6 s de 3,7: cada enemigo montaba su modelo dos veces
(al entrar en escena con los colores por defecto y otra en `apply_data`). Ahora una:
lobo 8,1 → 4,2 ms, escarabajo 6,0 → 2,2, limo 2,1 → 0,9. El primer bosque en frío varía
mucho entre pasadas (lectura de disco). Quedan: construir el mapa (~0,9 s), los
campamentos (~1,0 s) y precalentar sombreadores (~0,5 s).

## 33. Cabeza de la pícara

El recuento de 982 triángulos sumaba dos pasadas (malla y contorno). El modelo del héroe
en el juego son unos 2 550 triángulos por pasada (cuerpo 1 607, cabeza 491): dentro del
presupuesto de 3 000. Sin cambios.

## 34. Jefes más duros (aprobado por el usuario)

| Jefe | Vida | Daño | Daños fijos |
|---|---|---|---|
| Raíz Apagada | 1 500 → 3 000 | 36 → 54 | raíces 25 → 38, salida 30 → 45 |
| Rey Limo | 1 250 → 2 500 | 34 → 51 | (la onda es un 70 % del daño) |
| Ciervo de Ceniza | 1 500 → 1 800 | 32 → 48 | embestida 42 → 63, pisotón 30 → 45 |
| Sylvaryn | 3 200 → 6 400 | 30 → 48 | (todo sale del daño) |

El Ciervo sólo sube ×1,2 de vida: con ×2 ganaba al bot que no esquiva y el que esquiva no
lo acababa en 4 min (sus brasas ya alargan la pelea). **Corregido en §45:** eso era del bot,
que no usaba la savia y peleaba contra la coraza del 85 % desde el segundo 7; tampoco
lanzaba la habilidad principal. Las duraciones de esta tabla, repetidas, están allí. El duelo usa ahora el escalado de la
zona (en la Plaza no había: los jefes salían hasta un 15 % más flojos que en su sitio).

Duelo del bot, dos peleas por caso (tiempo · vida perdida · pociones):

| Jefe (nivel) | Sin esquivar | Esquivando |
|---|---|---|
| Raíz Apagada (7) | 34–37 s · 135–170 % · 2–3 | 56–70 s · 17–33 % · 0 |
| Rey Limo (9) | 26–28 s · 60–155 % · 0–2 | 69–102 s · 51–94 % · 0–1 |
| Ciervo de Ceniza (10) | 20–64 s · 76–203 % · 1–3 | 125–217 s · 52–72 % · 0–1 |
| Sylvaryn (12) | 50–61 s · 75–122 % · 1–2 | 67–100 s · 4–12 % · 0 |

Ahora quien no esquiva gasta sus pociones y el golpe más fuerte quita un 8–16 %. El bot
que esquiva rueda de más y pega poco: un jugador que esquive bien acabará antes. Probado
(unitaria y prueba del juego). **Sin jugar en Android.**

## 35. Procesador en combate

`tools/balance/measure_cpu.gd` mide el tiempo de cada fotograma en el bosque en calma, en
una pelea contra el campamento más grande y contra cada jefe (con `--split`, reparte el
tiempo por script; con `--spikes`, avisa de los fotogramas lentos y de qué pasaba).

Sin dibujar (`--headless`, Mac M1 Max): Plaza 1,1 ms, bosque en calma 3,0 ms, pelea contra
un campamento 4,0–4,4 ms, jefes 1,5–1,6 ms. Nada pasa de 1 ms por sí solo: los enemigos
(45 nodos) ~0,8 ms y sus animadores ~0,5 ms. Sin `--headless` los trozos del mapa se
generan en el hilo principal, y salen tirones de 5–8 ms que en el juego no existen.

**El tirón de verdad salía al crear enemigos.** Con el renderizador real cada lobo costaba
21 ms, cada espectro 28 y cada escarabajo 12 (sin renderizador, 4). Las emboscadas del
bosque congelaban el juego 44–118 ms en el Mac (varias veces más en un móvil) y en la
pelea contra un campamento había fotogramas de 31–90 ms. Causa: la caché de `ModelMerger`
guardaba las piezas fundidas con WeakRef; al montar la piel con esqueleto morían, y el
siguiente enemigo volvía a fundirlas y a montar su piel. Ahora la malla con esqueleto
guarda sus piezas de origen.

| Con el renderizador real | Antes | Ahora |
|---|---|---|
| Lobo / espectro / escarabajo (a partir del segundo) | 21 / 28 / 12 ms | 1,8 / 1,9 / 1,6 ms |
| Emboscadas del puente, la higuera y el sello | 42 / 66 / 100 ms | 6 / 8 / 9 ms |
| Pelea contra un campamento: fotograma medio (el peor) | 8,5–17 (31–90) ms | 6,9–7,4 (18) ms |
| Cargar el bosque (otra vez) | 2,9 s | 2,3 s |

Subir de nivel, el botín y el aviso de equipo mejor no dan tirones (≤ 17 ms con el
renderizador, lo que tarda un fotograma a 60 por segundo). Sin probar en Android.

## 36. Carga, segunda vuelta

El precalentado de sombreadores montaba cada modelo de enemigo fuera de su enemigo: dos
veces y sin la caché de `ModelMerger` (sin niveles de detalle, otra malla). En el bosque
eran 14 modelos y 440 ms. Ahora se monta dentro de su enemigo, como en el juego, y
reaprovecha la caché: ~200 ms (lo que queda es la primera vez de los tipos que no salen en
los campamentos, como los jefes).

| Lugar (Mac, otra vez) | Esta mañana | §32 | Ahora |
|---|---|---|---|
| Bosque | 3,5 s | 2,9 s | 2,1 s |
| Bosque en frío | 3,7 s | — | 2,4 s |
| Cueva / templo / guarida / gruta | 1,1 / 0,94 / 0,90 / 0,59 s | igual | 0,69 / 0,70 / 0,76 / 0,41 s |
| Plaza | 0,55 s | 0,59 s | 0,54 s |

Probado y descartado: generar los 25 trozos de alrededor a la vez en hilos al entrar (unos
0,3 s). Esperarlos desde el hilo principal bloquea el juego: los trozos necesitan el hilo
principal para crear sus mallas. Tampoco se retrasan los campamentos lejanos: tras el
§35 todos juntos cuestan 0,28 s, y retrasarlos cambiaría dónde están los enemigos al
llegar. Queda construir el mapa (~1 s); sin tocar.

## 37. Bot contra campamentos y élites

`tools/balance/camp_bot.gd`: el bot de §30 contra cada campamento, uno a uno, con el nivel
del medio de su zona (bosque y gruta 5, cueva 7, templo 9), equipo poco común o común
(`--common`) y sin esquivar. No puede morir: cuenta las «caídas». Con `--elites`, el
mismo enemigo normal, de jefe de grupo y con cada rasgo de élite, tres veces cada uno.

**Fallo encontrado y arreglado.** El campamento de (31, −80) caía dentro de la casa del
molino (añadida en la fase F, v0.99.6, sobre un campamento que ya estaba). Dos espectros y
una seta salían dentro de su caja sólida: pegaban a través de la pared y el héroe no podía
golpearlos. El bot perdía el 135–199 % de la vida en 90 s sin acabarlo. Ahora:
- El campamento está 8 m al norte, en (31, −72).
- `ForestBuilder.is_free` también tiene en cuenta las cajas sólidas de `_collider`
  (casas, muros). Antes sólo los obstáculos redondos, así que ningún enemigo puede volver
  a salir dentro de una.
- La prueba del juego comprueba que ningún campamento del bosque cae dentro de algo sólido.

**Campamentos (después del arreglo).** Todos caen en 1–10 s. El bot pierde un 0–35 % de
la vida y nunca gasta una poción, ni con equipo común:

| Zona (nivel) | Campamentos | Tiempo | Vida perdida |
|---|---|---|---|
| Bosque (5) | 19 | 1–10 s | 0–35 % |
| Cueva (7) | 4 | 1–4 s | 0–10 % |
| Templo, piso 1 (9) | 2 | 1–2 s | 0–3 % |

La gruta no tiene campamentos. No hay muros: el más duro (3 enemigos con un jefe de grupo)
cuesta un 20–35 %. Tampoco hay curva: el último campamento del bosque es igual de fácil
que el primero, porque los enemigos escalan con el nivel del héroe.

**Élites (bosque, nivel 5, equipo común).** Tardan entre 1,5 y 2 veces más en caer (su
vida es ×1,7), pero apenas pegan más:

| Enemigo | Normal | Jefe de grupo | Con rasgo |
|---|---|---|---|
| Lobo | 1,3–1,5 s · 0–2 % | 3,4–5,5 s · 7–14 % | 2,1–9,2 s · 1–12 % |
| Espectro | 1,0–1,2 s · 1 % | 2,4–2,7 s · 4–7 % | 0,8–3,8 s · 0–7 % |
| Escarabajo | 2,7–3,3 s · 4–5 % | 5,7–6,2 s · 13–26 % | 4,2–6,7 s · 4–11 % |

Sólo se notan los jefes de grupo y la coraza (con dagas, el lobo acorazado tarda 9 s).
Veloz, venenoso y vampírico apenas cambian la pelea. **Sin aplicar:** subir el daño de los
campamentos o dar más peso a los rasgos es un cambio de equilibrio y lo decide el usuario.

## 38. Tamaño del paquete y memoria

Contenido del paquete de datos (`--export-pack Android`, con `pck_list` en la carpeta de
pruebas): 14,2 MB, de los que 4,2 MB eran la imagen de arranque dos veces (el PNG
original, que Godot lee al arrancar, y su textura importada, que nada usaba). Lo mismo
con el icono de 512 px y las capas del icono adaptativo. Ahora esos cinco archivos no se
importan (`importer="skip"`): el paquete pasa de **14,2 a 11,8 MB** (−17 %). Con
`importer="keep"` la imagen entraba dos veces con la misma ruta y el paquete crecía.
Probado: el juego arranca sin errores; la exportación del APK no se ha hecho.

El resto del paquete: música 2,7 MB (dos pistas en OGG/MP3 y tres en WAV pequeños),
sonidos 1,9 MB, scripts 1,9 MB, personajes KayKit 1,3 MB. Una WebP con pérdida al 92 %
dejaría la imagen de arranque en 0,2 MB sin diferencia visible, pero no se cambia: no se
puede comprobar aquí que Android la cargue como imagen de arranque.

Memoria (`load_times.gd`, columnas nuevas; Mac M1 Max):

| Lugar | Motor | Gráfica | Nodos |
|---|---|---|---|
| Plaza | 176 MB | 216 MB | 683 |
| Bosque | 203 MB | 229 MB | 3 776 |
| Cueva / templo | 188–189 MB | 219 MB | 1 145–1 167 |
| Guarida / gruta | 186 MB | 219 MB | 569–652 |

Las texturas del escenario y los personajes suman unos 11 MB (las dos de KayKit de
1024 × 1024 son casi todo). El resto de la memoria gráfica es del renderizador (pantalla,
sombras) y depende del dispositivo. No se ha encontrado nada que sobre. Sin medir en Android.

## 39. Sylvaryn, más difícil de esquivar (sin tocar vida ni daño)

Antes, el bot que esquiva cada aviso en el mismo fotograma perdía un 0–12 % de la vida, y
con 0,4 s de reacción (una persona atenta) un 17–20 %: el Draco no castigaba a quien
esquivaba bien. Ahora, desde el vuelo:

| | Fase 1 | Fase 2 (vuelo) | Fase 3 (Penumbra) |
|---|---|---|---|
| Duración de los avisos (`TEMPO`) | ×1 | ×0,85 | ×0,72 |
| Alcance de cada golpe (`REACH`) | ×1 | ×1,12 | ×1,25 |

- Todos los avisos (mordisco, coletazo, aliento, picado, raíces, pulso) y el animador usan
  `windup()`; radios y cono del aliento usan `area()`. La marca del suelo crece igual que
  el golpe: lo que se ve sigue siendo lo que golpea. Ningún aviso baja de medio segundo
  (el más corto, el de las raíces en la Penumbra: 0,58 s).
- Penumbra: 6 raíces en vez de 4, y el pulso suelta **3 anillos** en vez de 2.

`boss_duel.gd -- sylvaryn --runs 2` (nivel 12, nueva opción `--reaction S`):

| Bot | Antes | Ahora |
|---|---|---|
| Esquiva con 0,4 s de reacción | 17–20 % de vida perdida | 6–55 % (media 31 %) |
| Esquiva al instante | 0–12 % | 0–13 % |
| No esquiva | 83–107 %, 1–2 pociones | igual |

Un jugador perfecto sigue pudiendo salir limpio; uno atento ya tiene que vigilar.
Smoke: el test del pulso cuenta cada anillo distinto dibujado (con tres, el primero se va
antes de que salga el último). Implementado · Probado (unitarias 432, smoke 665, duelos) ·
sin inspección visual ni prueba en Android.

## 40. Campamentos y élites pegan más (propuesta de §37, aprobada)

- `EnemySpawner.CAMP_DAMAGE = 1,3`: los enemigos de campamento (también sus jefes de grupo
  y élites) pegan un 30 % más. Va sobre los datos, antes del escalado por nivel.
  Emboscadas, enemigos de misión y jefes no cambian.
- Élites con rasgo (`EliteAffix`):
  - pegan ×1,3 (`DAMAGE`; antes sólo tenían más vida);
  - salen en un 15 % de los enemigos normales (antes un 10 %);
  - Venenoso: el charco quita un 28 % del golpe por tic (antes un 18 %);
  - Vampírico: se cura todo lo que te quita (antes el 60 %).
  Una élite de campamento pega, en total, ×1,69.
- `camp_bot.gd`: si algo fino tapa al enemigo (un poste de 0,4 m junto al campamento 6), el
  bot lo rodea de lado en vez de empujar contra él, como haría una persona. Antes se quedaba
  atascado 90 s y daba «tiempo».

Bot sin esquivar, equipo común, dagas:

| | Antes (§37) | Ahora |
|---|---|---|
| Campamentos del bosque (nivel 5) | 0–35 % | 0–44 %; los de jefe de grupo, 21–39 % |
| Cueva (7) / templo (9) | 0–10 % / 0–3 % | 0–9 % / 0–2 % |
| Escarabajo con rasgo, suelto | 4–11 % | 11–17 % |
| Lobo con rasgo, suelto | 1–12 % | 6–10 % |

Ningún campamento pide aún una poción por sí solo; encadenados sin descansar sí se notan.
Los números de las élites son sin el ×1,3 de campamento (el bot las saca sueltas).
Pruebas: la unitaria de élites comprueba que pegan más y que salen en torno a `CHANCE`; el
smoke comprueba el daño de un enemigo de campamento. Sin probar a mano ni en Android.

## 41. Ritmo de la región con la dificultad nueva y avisos del Draco en pantalla

**Ritmo y economía (sin cambios).** `time_budget` y `xp_budget` siguen igual: la
experiencia de los enemigos no ha cambiado (sólo hay algo más de élites). La región dura
unas 2 h 49 min y se llega a los jefes a los niveles 7, 9, 10 y 12, como en los duelos de
§29–33. El daño extra no obliga a comprar más:
- Un campamento de tres da unos 15 de oro más el botín. Ahora quita hasta un 44 % de la
  vida, pero entre campamentos se recupera sola y las hogueras curan gratis.
- Una poción cuesta 20 de oro y cura un 35 %.
- Un jefe sin esquivar gasta 1–3 pociones (20–60 de oro); el jefe da 20–60 de oro por su
  bonificación de jefe.

**Avisos del Draco** (`capture_dragon.gd`, ahora con los tiempos de `windup()` y tres tomas
nuevas: tercer anillo del pulso, raíces y coletazo en la Penumbra):
- la franja del picado, el pulso de tres anillos y el coletazo de 5,75 m se leen bien;
- las marcas crecen con el golpe;
- nada queda tapado por el HUD.

Inspeccionado visualmente; sin probar en Android.

## 42. Tercera higuera: sombras del decorado en una malla

**Triángulos, ya dentro.** `measure_combat.gd` en la pelea de la tercera higuera
(−40, −30):
- sin enemigos, 79 992 triángulos;
- con un grupo de cinco, 88 128;
- el tope es 100 000.

El suelo por bloques (§20) y el héroe ligero (§26) lo dejaron bajo el presupuesto. Lo que
se pasaba eran las **llamadas**: 129 + 46 de sombras con el grupo. Nueva opción
`--shadow-split`: apaga la sombra de cada grupo de objetos y mide cuántas se van.

| De dónde | Antes | Ahora |
|---|---|---|
| Trozos del bosque (`ForestDecor`): sólido fundido + pino, pino seco y dos copas, cada uno su sombra | 25 | 11 (una por trozo) |
| Decorado colocado (`MeshBatcher`): una por malla y celda | 8 | 5 (una por celda de 40 m) |
| Higuera, nudos de corrupción, atajos | 12 | 11 |
| **Total de sombras** | **45** | **27** |

La pelea con cinco enemigos pasa de 175 a unas 160 llamadas (~132 + 28).

**Cómo:**
- Las piezas visibles ya no proyectan sombra. La proyecta una malla «sólo sombra»
  (`SHADOWS_ONLY`) con los triángulos de todas, quietas y con viento:
  - en el bosque, una por trozo (`ForestDecor._shadow_proxy`);
  - en el decorado colocado, una por celda (`MeshBatcher.shadow_cell`, sólo en el bosque).
- La sombra de las copas no se mece; el vaivén es de centímetros. En las capturas de
  antes y después (higuera 3 y el bosque en (10, 40)) se ve igual.
- Las mallas salen de `MeshBatcher.triangle_soup`: los triángulos de cada malla sin
  índices, calculados una vez por malla. Cada pieza se transforma con una sola operación
  nativa (`Transform3D * PackedVector3Array`).
- Primeros intentos descartados:
  - vértice a vértice en GDScript costaba ~0,4 s al cargar el bosque;
  - con `SurfaceTool.append_from`, lo mismo.
- Ahora la carga queda en 2,23–2,25 s en la segunda pasada (antes 2,10–2,20, dentro del
  ruido).
- En frío, el bosque tarda hoy 4,2–4,6 s también sin el cambio: los 2,1–2,4 s de §36 eran
  con el equipo en otro estado.
- `ForestDecor` precalcula sus mallas en `prepare` (en el hilo principal), y los hilos de
  los trozos sólo las leen.
- Descartado: quitar la sombra de las piedrecitas de `ForestChunks`. Es el generador de
  prueba de la fase 2 y el bosque no lo usa.

Pruebas: dos unitarias nuevas (una malla de sombra por celda y por trozo; las piezas
visibles sin sombra; cada pieza en su sitio). Sin medir en un móvil.

## 43. Conjuntos avanzados del Bosque, dos estándar nuevos y el Arco de Hiedra (pedido del usuario)

El usuario pidió un conjunto avanzado por clase (hasta ahora sólo había armas avanzadas),
con un diseño más llamativo, conseguido por zonas; conjuntos estándar para las clases que no
tenían y el arma avanzada que faltaba; y equilibrar todo. Reglas, fuentes y costes en
`docs/EQUIPMENT.md` §7 y §7c; arte en `docs/ASSETS.md`.

**Qué hay ahora:**
- Cinco conjuntos avanzados del Bosque, uno por clase (Guardia de Asta, Ceniza Viva, Acecho
  de Corteza, Manto de Savia, Senda del Musgo). Una pieza por hito de la región: tres jefes,
  dos cofres y el Draco. Con las seis y el arma de la clase, un efecto de curación propio.
- Dos conjuntos estándar nuevos (Furia del berserker, Paso del montaraz): cada clase tiene
  el suyo.
- El Arco de Hiedra (arma avanzada del explorador, modelo en Sculta) y la pasiva de equipo
  del arco. Las cinco clases tienen arma avanzada y pasiva.
- Forja: ascender y fabricar piezas con Escamas de Sylvaryn, que pasan de 6 a 10 por semana.
- Aspecto: dos tonos en todos los conjuntos; en los avanzados, ribete que brilla, adornos
  de Sculta en casco y pechera y un aura con las seis piezas.

**Equilibrio en números** (`tools/balance/set_report.gd`, seis piezas Épicas a nivel 10,
ataque + aguante ×100, en la clase del conjunto): estándar 30,8–34,3; avanzados 29,7–32,4
más su efecto (0,5 %/s de vida; Ceniza Viva, 1 %/s por debajo de media vida). Ajustes de
esta ronda: Manto del eterista +2 % de daño mágico en 4 y 6 piezas; Guardia de Asta −10 %
de daño recibido con 6; Acecho de Corteza +6 % crítico y +24 % daño crítico; Manto de
Savia +12 % daño mágico con 4; Ceniza Viva +12 % daño físico con 4.

> **Corregido en §45.** El bot de esta tabla no lanzaba la habilidad principal de ninguna
> clase. La tabla repetida está allí; las conclusiones de abajo se mantienen.

**Equilibrio en pelea** (`boss_duel.gd --sets`: el bot con cada conjunto entero, Épico, y
el arma avanzada de su clase; mismo arma para los dos conjuntos de cada clase). Contra
Sylvaryn a nivel 12, con esquiva / sin esquiva:

| Clase | Conjunto | Tiempo | Vida perdida | Pociones |
|---|---|---|---|---|
| Caballero | Guardián de piedra | 67 s / 42 s | 7 % / 35 % | 0 / 0 |
| | Guardia de Asta | 65 s / 39 s | 2 % / 43 % | 0 / 0 |
| Bárbaro | Furia del berserker | 30 s / 32 s | 26 % / 62 % | 0 / 1 |
| | Ceniza Viva | 33 s / 32 s | 29 % / 57 % | 0 / 0 |
| Pícaro | Filo del duelista | 29 s / 26 s | 0 % / 65 % | 0 / 1 |
| | Acecho de Corteza | 47 s / 27 s | 10 % / 44 % | 0 / 0 |
| Mago | Manto del eterista | 23 s / 21 s | 16 % / 74 % | 0 / 1 |
| | Manto de Savia | 20 s / 21 s | 8 % / 58 % | 0 / 0 |
| Explorador (3 duelos) | Paso del montaraz | 34 s / 35 s | 52 % / 106 % | 0,3 / 2 |
| | Senda del Musgo | 40 s / 36 s | 34 % / 100 % | 0 / 1,3 |

«Vida perdida» es el daño recibido sobre la vida máxima, sin restar lo curado: lo que cura
el efecto se ve en las pociones. Un duelo por fila salvo el explorador, así que diferencias
de pocos segundos son ruido.

- **Dentro de cada clase**, el avanzado mata al mismo ritmo que el estándar y, sin esquivar,
  ahorra más o menos una poción. Es lo buscado: otro estilo (aguantar), no más daño.
- **Entre clases**, el caballero tarda el doble y casi no pierde vida; sus dos conjuntos son
  sólo de aguante. Quien quiera pegar más con escudo puede llevar Furia del berserker: los
  conjuntos no son de clase, sólo el efecto pide el arma. No se ha tocado.
- **El explorador** es el que más daño recibe sin esquivar (el bot dispara quieto entre las
  nubes de esporas). Es del bot, que no se aparta, más que del conjunto. No se ha tocado.
- Contra el **Ciervo** a nivel 10 con este equipo las peleas duran 6–28 s sin esquivar. No
  es una pelea que se dé así la primera vez (el arma avanzada sale de él y el conjunto se
  completa después); sólo dice que repetirlo con el equipo final es un paseo. Pasa igual
  con los conjuntos antiguos (duelista, 6 s; eterista, 6 s).

**Coste del aspecto** (`render_preview`, héroe entero con arma): con adornos y aura,
6 400–9 700 triángulos y 16–24 mallas; los conjuntos estándar, 6 350–9 900 y 12–15. Los
adornos suman como mucho 600 triángulos y cuatro mallas por conjunto, y el aura dos
llamadas. El héroe ya estaba por encima de su presupuesto de 3 000 por los personajes
KayKit; esto no lo cambia de forma apreciable.

**Fallos encontrados por el camino:**
- `make_advanced.gd` rehacía las armas avanzadas existentes y pisaba ajustes hechos a mano.
  Ahora sólo crea las que faltan (`--all` para rehacer).
- `make_loot.gd` reescribe los cofres de la tienda con valores viejos. Lleva un aviso; no
  hace falta para un arma nueva.
- El tinte guardaba la luminosidad de la textura: los tintes claros salían oscuros. Las
  piezas nuevas usan el tinte exacto (`true_dye`).
- Dos operaciones del sombreador podían dar NaN en algunos móviles (`pow` y `atan` sin
  acotar); las cazó la prueba de sombreadores.
- La prueba de humo fallaba una de cada tres veces en «junto al yunque se puede usar la
  forja»: un cofre de jefe quedaba junto al yunque. La comprobación lo retira antes.

**Estado:** implementado y compilado. Probado automáticamente: 452 pruebas unitarias y 667
comprobaciones de humo, todas en verde (18 pruebas en `test_advanced_sets.gd`).
Validado funcionalmente con el bot contra Sylvaryn y el Ciervo. Inspeccionado visualmente:
los diez conjuntos en `render_preview` y las pantallas de equipo, Códice y forja
(`capture_place --set / --slot / --craft / --scroll`). Sin verificar en Android.

## 44. Sendas de talentos, fase 1 (pedido del usuario)

El usuario preguntó cómo dar más sentido y protagonismo al árbol de talentos y, vista la
propuesta, pidió construirla y dejar escrito el diseño de las habilidades por clase. Diseño
completo, números y lo que queda para la fase 2 en `docs/TALENTS.md`.

**Qué hay ahora:**
- **Dos sendas por rama** y se sigue una: Baluarte o Juicio, Furia o Coloso, Veneno o Sombra,
  Ascua o Escarcha, Halcón o Zarza. Cambiar es el reinicio de talentos de la Plaza.
- Cada senda da una **regla** que cambia el golpe básico (1 punto) y una **forma** que
  transforma la primera habilidad del árbol (1 punto). Diez reglas y diez formas.
- **Estados en los enemigos** (Quemadura, Escarcha con congelación, Veneno y Brecha), con sus
  marcas bajo la barra de vida y resistencia a medias en los jefes.
- **Pantalla de elección** con las dos sendas enfrentadas, carriles de color en el árbol y la
  senda y sus cargas bajo las barras del héroe.
- El primer umbral de la rama baja **de 5 a 3 puntos**: a nivel 12 se llega a la habilidad, a
  la regla y a la forma. El árbol pasa de 14 a 18 nodos por rama y sigue costando 42 puntos.

**Decisiones tomadas por el camino** (ninguna toca vida ni daño de enemigos):
- El pasivo p6 pasa de 5 a 3 rangos, el general g3 sube al umbral 22 y la tercera habilidad
  va por el centro, para que tronco más una senda sigan sumando 42.
- «Nova de escarcha» y «Flecha helada» congelan con el sistema de estados en vez de aturdir
  con otro nombre. Duran lo mismo y siguen congelando siempre.
- Una baja por Quemadura o Veneno da experiencia y botín, pero no dispara los efectos «al
  matar» del equipo.

> **Corregido en §45.** El bot de estas dos tablas no lanzaba la habilidad principal de
> ninguna clase y, contra el Ciervo, no usaba la savia: desde el segundo 7 (no el 15) peleaba
> contra la coraza del 85 %. Los tiempos del Ciervo de abajo no valen; las dos tablas,
> repetidas, están allí.

**Equilibrio con el bot.** Mismo equipo en las tres filas de cada clase y los mismos puntos
de talento: sin senda van a pasivos; con senda, a la regla y a la forma. La habilidad del
árbol va puesta en los tres casos.

Sylvaryn, nivel 12, conjunto estándar Épico y arma avanzada (seis puntos: habilidad, regla y
forma). `boss_duel.gd -- sylvaryn --sendas --runs 2`:

| Equipo | Esquivando: gana · tiempo · vida perdida | Sin esquivar: gana · tiempo · vida perdida · pociones |
|---|---|---|
| Caballero, sin senda | 2/2 · 66–67 s · 11–13 % | 2/2 · 40–41 s · 32–39 % · 0 |
| · Baluarte | 2/2 · 49–67 s · 7–8 % | 2/2 · 40–41 s · 23–29 % · 0 |
| · Juicio | 2/2 · 54–55 s · 7–18 % | 2/2 · 39–40 s · 34–37 % · 0 |
| Bárbaro, sin senda | 2/2 · 29–30 s · 17–25 % | 2/2 · 26–29 s · 47–52 % · 0 |
| · Furia | 2/2 · 29–30 s · 20–21 % | 2/2 · 25–29 s · 37–52 % · 0 |
| · Coloso | 2/2 · 26–27 s · 10–20 % | 2/2 · 28–30 s · 41–54 % · 0 |
| Pícaro, sin senda | 2/2 · 30–32 s · 0–6 % | 2/2 · 26 s · 58–65 % · 1 |
| · Veneno | 2/2 · 28–30 s · 0–6 % | 2/2 · 24–26 s · 58–66 % · 1 |
| · Sombra | 2/2 · 25–30 s · 0–6 % | 2/2 · 25–26 s · 65–66 % · 1 |
| Mago, sin senda | 2/2 · 25–28 s · 22–37 % | 2/2 · 25–26 s · 66–88 % · 1 |
| · Ascua | 2/2 · 22–25 s · 22–26 % | 2/2 · 22–24 s · 80–81 % · 1 |
| · Escarcha | 2/2 · 22–25 s · 16–18 % | 2/2 · 21–22 s · 65–72 % · 1 |
| Explorador, sin senda | 2/2 · 41–47 s · 43–49 % | 2/2 · 33–35 s · 84–102 % · 1–2 |
| · Halcón | 2/2 · 28–32 s · 17–39 % | 2/2 · 25–31 s · 79–86 % · 1 |
| · Zarza | 2/2 · 30–94 s · 23–60 % | 2/2 · 26–28 s · 70–79 % · 1 |

Ciervo de Ceniza, nivel 10, como la primera vez: conjunto Poco común y arma básica (cinco
puntos: habilidad y regla, sin la forma). Sólo el bot que no esquiva; el que esquiva se pasa
la pelea rodando (115–206 s con el caballero) y no separa nada.
`boss_duel.gd -- ash_stag --sendas --first --stand --runs 2` (el caballero, cuatro peleas):

| Equipo | Gana | Tiempo | Vida perdida | Pociones |
|---|---|---|---|---|
| Caballero, sin senda | 4/4 | 55–60 s | 102–111 % | 1–2 |
| · Baluarte | 4/4 | 39–56 s | 71–111 % | 0–1 |
| · Juicio | 4/4 | 42–61 s | 62–108 % | 0–2 |
| Bárbaro, sin senda | 4/4 | 8–10 s | 17–26 % | 0 |
| · Furia | 2/2 | 9–10 s | 17–24 % | 0 |
| · Coloso | 2/2 | 9–10 s | 24 % | 0 |
| Pícaro, sin senda | 2/2 | 29–33 s | 129–138 % | 2–3 |
| · Veneno | 2/2 | 21–26 s | 96–117 % | 1–2 |
| · Sombra | 2/2 | 37–39 s | 173–180 % | 3 |
| Mago, sin senda | 2/2 | 13–14 s | 48–62 % | 0–1 |
| · Ascua | 2/2 | 9–18 s | 26–62 % | 0–1 |
| · Escarcha | 2/2 | 19–27 s | 70–91 % | 1 |
| Explorador, sin senda | 1/2 | 51–53 s | 197–212 % | 3 |
| · Halcón | 2/2 | 27–29 s | 107–110 % | 2 |
| · Zarza | 2/2 | 54–58 s | 167–193 % | 3 |

Enemigos normales. Los dos campamentos del templo caen en 1–3 s con los quince equipos
(`camp_bot.gd -- temple --sendas`). Un grupo de ocho enemigos del nivel del héroe, uno de
ellos jefe de grupo (`camp_bot.gd -- --sendas --horde`, nivel 12, tres peleas por equipo),
cae en 3–12 s perdiendo entre un 0 y un 30 % de la vida, sin pociones, con senda y sin ella.

Lectura:
- **Sylvaryn.** Las 60 peleas ganadas. Ninguna senda acorta la pelea más de un 20 % ni la
  empeora. Sin esquivar: caballero 40–41 s → 40–41 con Baluarte (pierde un 23–29 % de vida
  en vez de un 32–39 %) y 39–40 con Juicio; bárbaro 26–29 → 25–29 y 28–30; pícaro 26 → 24–26
  y 25–26; mago 25–26 → 22–24 y 21–22; explorador 33–35 → 25–31 y 26–28.
- **Ciervo** (sólo la regla). El Ciervo levanta a los 15 s una coraza de brasas (85 %) que el
  bot nunca apaga, porque no usa la savia: una pelea que pasa de 15 s se alarga el doble y la
  tabla exagera diferencias pequeñas. Con eso en cuenta:
  - Caballero: las dos sendas acortan (55–60 s → 39–61 s) y se parecen entre sí.
  - Bárbaro: la pelea dura 8–10 s y no da tiempo a que la senda cuente.
  - Pícaro: Veneno acorta (29–33 → 21–26 s). Sombra sale peor (37–39 s) porque este bot no
    rueda nunca: su regla no hace nada y lleva un rango de pasivo menos.
  - Mago: Ascua como sin senda (9–18 s frente a 13–14). Escarcha tarda más (19–27 s): frena
    al Ciervo lejos del mago, la Nova y la Sobrecarga del bot (que las lanza en cuanto puede,
    aunque no alcancen) fallan, y la pelea cruza los 15 s de la coraza.
  - Explorador: Halcón la reduce a la mitad (51–53 s y una muerte → 27–29 s). Zarza, como
    sin senda contra un solo jefe.
- **Halcón** es, con diferencia, la mejor contra un jefe solo. Es justo lo que promete («un
  blanco, un disparo») y se pierde al cambiar de enemigo: no se ha tocado. A vigilar en la
  región 2.
- **Zarza, Sombra y Escarcha** dan área, control o piden esquivar: un bot quieto contra un
  jefe solo no lo mide. Contra grupos tampoco se ha podido medir, porque los enemigos
  normales de la región 1 caen antes de que los estados actúen.

**Ajustes hechos tras medir:**
- **Veneno.** El Abanico ponzoñoso detonaba con cada cuchilla las cargas que acababa de dejar
  la anterior (hasta 16 cargas detonadas en un lanzamiento a quemarropa). Ahora hay como
  mucho una detonación por segundo y enemigo (`SendaRules.DETONATION_INTERVAL`).
- **Hielo.** La pausa tras descongelarse (5 s; 10 s un jefe) bloqueaba también a las
  habilidades: contra un jefe, la Nova (9 s de recarga) congelaba una vez sí y otra no. La
  pausa sólo frena ya la congelación por cargas; las habilidades congelan siempre.
- **Escarcha.** Contra los dos jefes no aportaba nada (un jefe casi no se congela). Ahora las
  cargas siguen frenando durante la pausa (hasta dos) y la regla da un 10 % más de daño a
  enemigos enfriados, además del 30 % a congelados.

**Fallos encontrados por el camino:**
- La prueba de la rama esperaba el umbral antiguo de 5 puntos; se actualizó al nuevo.
- El icono de escarcha con barbas finas era una mancha al tamaño de un nodo; ahora son tres
  trazos gruesos.
- Con un arma que ya enseña su pasiva (Sobrecarga, Impulso), el nombre de la senda caía
  fuera de la placa del héroe. Va en la misma fila, a la derecha.
- El HUD pregunta por la habilidad de cada ranura en cada fotograma y la forma recorría los
  90 talentos cada vez. Los nodos de forma de cada rama se guardan (`TalentCatalog.form_nodes`).

**Visto de paso, sin tocar** (no es de las sendas):
- Contra el Ciervo con equipo de primera vez, el bárbaro acaba en 8–10 s y el caballero en
  55–60 s, los dos sin esquivar. La diferencia entre clases ya estaba (§37: dagas 20 s,
  espada 64 s); el mandoble no se había medido.
- Los enemigos normales no aguantan a un héroe de su nivel con el conjunto entero: los
  estados y el control casi no llegan a actuar contra ellos en la región 1.

**Estado:** implementado y compilado. Probado automáticamente: 462 pruebas unitarias
(10 nuevas en `test_sendas.gd`) y 778 comprobaciones de humo, todas en verde (111 nuevas
en `_check_sendas`: los cuatro estados, las diez reglas con golpes reales y las diez formas
lanzadas). Validado funcionalmente con el bot contra Sylvaryn, el Ciervo y grupos de enemigos
normales. Inspeccionado visualmente: resumen, árbol con y sin senda elegida, pantalla de
elección (bastón y dagas) y, en combate, el HUD, las marcas de estado, la corona de hielo y
cinco formas (Nova ígnea, Nova glacial, Tajo del coloso, Flecha de zarza y Abanico ponzoñoso)
con `capture_place --senda`. Las otras cinco formas sólo están comprobadas por la prueba de
humo, no vistas. Sin jugar a mano. Sin verificar en Android.

## 45. Diferencia entre clases contra los jefes (pedido del usuario)

Pregunta de partida (§44): contra el Ciervo con equipo de primera vez, el bárbaro acababa en
8–10 s y el caballero en 55–60 s.

**Casi toda esa diferencia era del bot, no del juego.** Dos defectos:

1. **No usaba el Cántaro de savia.** El Ciervo se cubre de brasas (para el 85 % del daño) a
   los 7 s de pelea y sólo la savia las apaga. El bot no la vertía nunca: quien no mataba
   antes del segundo 7 peleaba el resto contra la coraza. `boss_duel.gd --sap`: el bot la
   vierte 0,6 s después de ver la coraza, con el enfriamiento del cántaro.
2. **No lanzaba nunca la habilidad principal** de ninguna clase. Pedía las dos habilidades
   en el mismo fotograma, `Player.request_skill` se queda con la última y la secundaria
   pisaba siempre a la principal. Corregido en `boss_duel.gd`, `camp_bot.gd` y
   `measure_cpu.gd`: piden la principal si se puede lanzar y, si no, la secundaria.

Alcance: todas las duraciones medidas con el bot (§30, §34, §37, §39–41, §43 y §44) son de
peleas sin la habilidad principal, y las del Ciervo, además, sin savia. Un jugador que usa
su habilidad fuerte acaba antes de lo que dicen esas tablas. Abajo están repetidas las de
jefes, conjuntos y sendas; las de campamentos (§37, §40, §41) no se han repetido. El coste
de procesador (§35) sí: con la habilidad principal no cambia (campamento 4,1 ms; Ciervo
1,3 ms; Sylvaryn 1,6 ms por fotograma, sin dibujar).

**Un fallo del juego: el remate del arco no daba.** La «Flecha cargada» (tercer disparo de
la serie, ×2 y atraviesa) es un proyectil que atraviesa con «un golpe por enemigo», pero
seguía mirando si tocaba algo cada `tick_interval`, que por defecto es 0,3 s: a 30 m/s,
cada 9 m. Sólo daba a quien estuviera pegado al héroe o a unos 10 m; a media distancia
pasaba por encima sin dañar. Contra un muñeco a 6 m, 17 remates de 17 fallados: el
explorador perdía la mitad del daño de sus golpes básicos. Afectaba a los dos arcos. Ahora
los proyectiles de un golpe por enemigo miran en cada fotograma
(`MagicProjectile._physics_process`). La prueba de humo ponía al enemigo a 1,6 m, donde sí
daba: ahora dispara el remate de los dos arcos a 3, 6 y 8,5 m y comprueba que daña y que
atraviesa (12 comprobaciones; sin el arreglo fallan 10).

**Medida corregida.** Cada clase «tal cual»: sin talentos, con las dos habilidades con las
que viene su arma, el conjunto estándar Poco común y el arma básica (contra Sylvaryn, el
conjunto Épico y el arma avanzada). Bot que no esquiva, con savia. Tiempo · vida perdida ·
pociones. `boss_duel.gd -- <jefe> --sendas --plain --kit [--first] --stand --sap`:

| Clase | Raíz Apagada (7) | Rey Limo (9) | Ciervo de Ceniza (10) | Sylvaryn (12) |
|---|---|---|---|---|
| Caballero | 39–40 s · 110–129 % · 2 | 25 s · 46–50 % · 0 | 18–19 s · 29–35 % · 0 | 40–43 s · 31–33 % · 0 |
| Bárbaro | 21–24 s · 72–78 % · 1 | 15 s · 46–48 % · 0 | 11–12 s · 33 % · 0 | 21–22 s · 30–41 % · 0 |
| Pícaro | 31 s · 121–137 % · 2 | 21–24 s · 90–121 % · 1–2 | 13–14 s · 43–44 % · 0 | 24 s · 22–57 % · 0–1 |
| Mago | 16–19 s · 74–86 % · 1 | 8–9 s · 48–62 % · 0–1 | 9–10 s · 35–48 % · 0 | 23 s · 64–72 % · 1 |
| Explorador | 29–31 s · 133–138 % · 2 | 19–20 s · 94–106 % · 1–2 | 12–13 s · 34 % · 0 | 25–27 s · 68–80 % · 1 |

Daño por segundo contra un muñeco que no se mueve ni se defiende, 30 s, mismo equipo de
primera vez (`boss_duel.gd -- training_dummy … --window 30 [--basic]`):

| Clase | Sólo golpes básicos | Con sus dos habilidades | Lo que suman las habilidades |
|---|---|---|---|
| Caballero | 100/s | 103/s | +3 % |
| Bárbaro | 150/s | 215/s | +43 % |
| Pícaro | 121/s | 154/s | +27 % |
| Mago | 104/s | 166/s | +60 % |
| Explorador | 164/s | 189/s | +15 % |

Lectura:
- **Bárbaro contra caballero ante el Ciervo: 11–12 s frente a 18–19 s**, no 8–10 frente a
  55–60.
- **El caballero es el lento contra los cuatro jefes**: tarda entre un 45 y un 75 % más que
  la mediana de las otras cuatro clases (Raíz 39–40 s frente a 26; Rey Limo 25 frente a 17;
  Ciervo 18–19 frente a 12; Sylvaryn 40–43 frente a 24). Y frente al bárbaro, aguantar no
  lo compensa: como la pelea dura más, pierde tanta vida como él (Rey Limo, Ciervo y
  Sylvaryn) o más (Raíz, 110–129 % frente a 72–78 %).
- **La causa son sus habilidades, no sus golpes.** Sus básicos van a la par de los del mago
  (100 y 104 por segundo contra el muñeco). Lo que no suma son la Embestida (×1,2) y el
  Salto del Juicio (×3): con un arma rápida que pega poco por golpe (46), un multiplicador
  pequeño es muy poco daño. Las habilidades le suman un 3 %; a los demás, entre un 15 y un
  60 %. Un lanzamiento de la habilidad principal contra el muñeco (`--trace`):

  | Clase | Habilidad principal | Daño de un lanzamiento | En segundos de sus golpes básicos |
  |---|---|---|---|
  | Caballero | Salto del Juicio | 139 | 1,4 s |
  | Bárbaro | Tormenta de acero | 870 (diez golpes, uno crítico) | 5,8 s |
  | Pícaro | Ejecución | 255 (cinco puñaladas) | 2,1 s |
  | Mago | Tormenta arcana | 1 545 (seis meteoros, uno crítico) | 14,9 s |
  | Explorador | Lluvia de flechas | 182 | 1,1 s |

  El Salto tarda 0,9 s en lanzarse: casi lo mismo que vale. La Lluvia de flechas y la
  Ejecución también son pequeñas, pero al explorador y al pícaro les compensan sus golpes
  básicos; al caballero, no. Contra un jefe, el freno de ráfagas (`BossGuard`) recorta la
  Tormenta arcana más o menos a la mitad.
- **El mago es el más rápido con el equipo de primera vez** (Rey Limo en 8–9 s): contra un
  cuerpo grande le dan los seis meteoros de la Tormenta arcana y los tres orbes del remate.
  Con el equipo final se iguala con el bárbaro y es el que más vida pierde. No se ha tocado.
- **El explorador**, con el remate arreglado, queda en el medio (antes del arreglo, 18–21 s
  contra el Ciervo; ahora 12–13 s).
- **El Ciervo es el jefe más fácil de los cuatro y es el último de la historia**: 9–19 s y
  ninguna poción sin esquivar, frente a 16–40 s y 1–2 pociones de la Raíz. En §34 se quedó
  con ×1,2 de vida (los demás, ×2) por el defecto 1 del bot.

**Ajustes probados con el bot** (aprobados por el usuario y aplicados: ver «Aplicado» al final).

1. *Caballero:* Embestida ×1,2 → ×2,5 y Salto del Juicio ×3 → ×8 (en la espada de
   caballero y en la Égida de asta). Sin esquivar:

| Pelea | Ahora | Con el ajuste |
|---|---|---|
| Muñeco, 30 s | 103/s | 131–145/s |
| Raíz Apagada | 39–40 s · 110–129 % · 2 | 27–31 s · 82–98 % · 1 |
| Rey Limo | 25 s · 46–50 % · 0 | 21 s · 34–37 % · 0 |
| Ciervo de Ceniza | 18–19 s · 29–35 % · 0 | 14–16 s · 18–35 % · 0 |
| Sylvaryn, sin talentos | 40–43 s · 31–33 % · 0 | 35 s · 19 % · 0 |
| Sylvaryn, con talentos y sin senda | 39–40 s · 25–28 % · 0 | 34–35 s · 20–25 % · 0 |
| Sylvaryn, Baluarte | 37 s · 20–25 % · 0 | 35 s · 14–19 % · 0 |
| Sylvaryn, Juicio | 35–37 s · 21–25 % · 0 | 35 s · 19–32 % · 0 |

   Con el equipo de primera vez queda a un 10–25 % de la mediana de los demás y es el que
   menos vida pierde contra el Rey Limo y el Ciervo (contra la Raíz, como el mago). Contra
   Sylvaryn sigue tardando un 50 % más: ahí la diferencia es de su pasiva (bloquea, no suma
   daño) y de su conjunto (aguante), y es el que menos vida pierde con diferencia. Las
   habilidades pasan de sumarle un 3 % a un 30–45 %; el Salto, de 139 a unos 370 de daño.
2. *Ciervo de Ceniza:* vida 1 800 → 3 000 o 3 600 (el caballero, con el ajuste 1 puesto;
   el bot que esquiva, con 0,4 s de reflejos):

| Clase | 1 800 (ahora), sin esquivar | 3 000, sin esquivar | 3 000, esquivando | 3 600, sin esquivar | 3 600, esquivando |
|---|---|---|---|---|---|
| Caballero | 18–19 s · 29–35 % · 0 | 21–24 s · 36 % · 0 | 27–34 s · 9 % · 0 | 29–33 s · 48–53 % · 0 | 36–39 s · 4 % · 0 |
| Bárbaro | 11–12 s · 33 % · 0 | 19 s · 51 % · 0 | 22–24 s · 6 % · 0 | 18–22 s · 42–60 % · 0–1 | 28–29 s · 13 % · 0 |
| Pícaro | 13–14 s · 43–44 % · 0 | 17–20 s · 43 % · 0 | 30–31 s · 0–8 % · 0 | 25 s · 58–67 % · 1 | 31–32 s · 17 % · 0 |
| Mago | 9–10 s · 35–48 % · 0 | 15–16 s · 62 % · 1 | 15–20 s · 35–48 % · 0 | 17–19 s · 48–62 % · 0–1 | 19–21 s · 62–70 % · 1 |
| Explorador | 12–13 s · 34 % · 0 | 21–23 s · 86–94 % · 1–2 | 25 s · 84 % · 1 | 24–25 s · 86–94 % · 1–2 | 31–35 s · 63–71 % · 1 |

   Todas las peleas ganadas. Con 3 600 dura como la Raíz y Sylvaryn (17–39 s), el que no
   esquiva gasta alguna poción y la coraza de brasas sale una o dos veces. Se recomienda
   3 600.

**Tablas repetidas con el bot corregido** (valores actuales del juego, sin los ajustes).

Jefes con los dos equipos de referencia de §34 (sin talentos, cinco piezas Poco comunes),
`boss_duel.gd --sap --runs 2`:

| Jefe (nivel) | Dagas, sin esquivar | Dagas, esquivando | Espada, sin esquivar | Espada, esquivando |
|---|---|---|---|---|
| Raíz Apagada (7) | 32 s · 111–120 % · 2 | 51–53 s · 25 % · 0 | 36–38 s · 124–147 % · 2 | 58–63 s · 17–26 % · 0 |
| Rey Limo (9) | 23–25 s · 89–116 % · 1–2 | 78–79 s · 42–53 % · 0 | 24–27 s · 51–72 % · 0–1 | 59–62 s · 30–38 % · 0 |
| Ciervo de Ceniza (10) | 14 s · 43 % · 0 | 22 s · 11–20 % · 0 | 16–18 s · 37–44 % · 0 | 34–36 s · 5 % · 0 |
| Sylvaryn (12) | 40–47 s · 54–118 % · 0–2 | 56–63 s · 13–14 % · 0 | 53–54 s · 73–84 % · 1 | 92–94 s · 12 % · 0 |

Conjuntos (§43), contra Sylvaryn sin esquivar, `boss_duel.gd -- sylvaryn --sets --stand`:

| Clase | Conjunto | Tiempo · vida perdida · pociones |
|---|---|---|
| Caballero | Guardián de piedra | 41–43 s · 26–33 % · 0 |
|  | Guardia de Asta | 39–42 s · 26–34 % · 0 |
| Bárbaro | Furia del berserker | 21–22 s · 25–36 % · 0 |
|  | Ceniza Viva | 22–23 s · 39–58 % · 0 |
| Pícaro | Filo del duelista | 23–24 s · 50–57 % · 0–1 |
|  | Acecho de Corteza | 27–28 s · 34–46 % · 0 |
| Mago | Manto del eterista | 22–23 s · 64–70 % · 1 |
|  | Manto de Savia | 21 s · 55 % · 0 |
| Explorador | Paso del montaraz | 26 s · 69–78 % · 1 |
|  | Senda del Musgo | 26 s · 67–76 % · 1 |

Las conclusiones de §43 se mantienen: dentro de cada clase el conjunto avanzado mata al
mismo ritmo que el estándar (Acecho de Corteza, 4 s más lento que el Filo del duelista) y el
caballero tarda casi el doble con cualquiera de los suyos.

Sendas (§44): Sylvaryn con el conjunto Épico y el arma avanzada, seis puntos; el Ciervo como
la primera vez, cinco puntos (sin la forma) y con savia. Dos peleas por celda:

| Equipo | Sylvaryn, esquivando | Sylvaryn, sin esquivar | Ciervo, sin esquivar |
|---|---|---|---|
| Caballero, sin senda | 51–62 s · 7–11 % | 39–40 s · 25–28 % · 0 | 17–18 s · 28 % · 0 |
| · Baluarte | 51–53 s · 9 % | 37 s · 20–25 % · 0 | 18 s · 20–28 % · 0 |
| · Juicio | 44–46 s · 12 % | 35–37 s · 21–25 % · 0 | 18–19 s · 28 % · 0 |
| Bárbaro, sin senda | 24–25 s · 6–13 % | 21–22 s · 30–36 % · 0 | 9–11 s · 24–33 % · 0 |
| · Furia | 21–118 s · 4–88 % | 21 s · 25–36 % · 0 | 8–11 s · 24–33 % · 0 |
| · Coloso | 22–24 s · 4–17 % | 21–22 s · 31–36 % · 0 | 9–11 s · 24–33 % · 0 |
| Pícaro, sin senda | 24–25 s · 0–7 % | 23–34 s · 22–89 % · 0–1 | 10 s · 32–41 % · 0 |
| · Veneno | 25–26 s · 6–7 % | 34 s · 74–75 % · 1 | 9–10 s · 32–41 % · 0 |
| · Sombra | 23–25 s · 0 % | 1/2 · 23–58 s · 37–203 % · 0–3 | 10 s · 32–41 % · 0 |
| Mago, sin senda | 23–24 s · 13–24 % | 21–22 s · 64 % · 1 | 8 s · 22–26 % · 0 |
| · Ascua | 23–30 s · 13–34 % | 20–21 s · 71–72 % · 1 | 7–8 s · 22–26 % · 0 |
| · Escarcha | 23–26 s · 13–20 % | 21–22 s · 49–64 % · 0–1 | 7 s · 22 % · 0 |
| Explorador, sin senda | 26–30 s · 13–17 % | 25–27 s · 63–83 % · 1 | 12 s · 34 % · 0 |
| · Halcón | 26–33 s · 9–10 % | 21–22 s · 63–67 % · 1 | 9–10 s · 34 % · 0 |
| · Zarza | 22–23 s · 7 % | 23–24 s · 54–63 % · 0–1 | 10–17 s · 34 % · 0 |

- Sigue valiendo lo de §44: ninguna senda acorta la pelea contra Sylvaryn más de un 20 %.
  Halcón es la de un solo blanco (25–27 → 21–22 s sin esquivar; 12 → 9–10 s contra el
  Ciervo). Las dos del caballero recortan algo (39–40 → 35–37 s) y Baluarte pierde menos vida.
- Lo que §44 decía del Ciervo no valía: Escarcha no es más lenta que el mago sin senda
  (7 s frente a 8) ni Sombra peor que el pícaro (10 s los dos). Eran peleas que cruzaban el
  segundo 7 contra la coraza.
- El pícaro sin esquivar sale en dos tiempos contra Sylvaryn (23–24 s o 34 s), con senda y
  sin ella: dos peleas no separan Veneno. Con Sombra, una de las dos se perdió (58 s, tres
  pociones, 57 de daño por segundo: el bot dejó de alcanzar al Draco). Furia, esquivando,
  tiene una pelea de 118 s por lo mismo. Son del bot.

**Estado.** Arreglo del remate del arco y bots corregidos: implementado y compilado.
Probado automáticamente: 462 pruebas unitarias y 790 comprobaciones de humo, todas en verde
(12 nuevas, del remate del arco). Validado funcionalmente con el bot contra los cuatro
jefes y un muñeco. Sin jugar a mano. Sin verificar en Android.

**Aplicado (aprobado por el usuario).** Embestida ×2,5 y Salto del Juicio ×8 en
`knight_sword.tres` y `antler_aegis.tres`; Ciervo de Ceniza con 3 600 de vida
(`ash_stag.tres`). La «Doble embestida» de maestría usa el daño de la Embestida, así que
sube en la misma proporción. Al comprobarlo salió un tercer sesgo del bot: los héroes a
distancia no se acercaban a verter la savia y peleaban varios segundos contra la coraza;
ahora, con la coraza puesta, se acercan.

Comprobación con los valores definitivos (sin talentos, equipo de primera vez; contra
Sylvaryn, el final). Tres peleas por celda contra el Ciervo y dos contra los demás;
todas ganadas:

| Clase | Raíz Apagada (7) | Rey Limo (9) | Ciervo (10), sin esquivar | Ciervo (10), esquivando | Sylvaryn (12) |
|---|---|---|---|---|---|
| Caballero | 28–32 s · 72–101 % · 1–2 | 21–23 s · 13–46 % · 0 | 29–31 s · 42–53 % · 0 | 35–40 s · 4 % · 0 | 35–37 s · 18–23 % · 0 |
| Bárbaro | 20–23 s · 68–72 % · 1 | 15–16 s · 62 % · 1 | 19–21 s · 51–60 % · 0–1 | 24–31 s · 6 % · 0 | 21–22 s · 41 % · 0 |
| Pícaro | 30–31 s · 122–137 % · 2 | 22–24 s · 107–108 % · 1–2 | 23–25 s · 58–67 % · 1 | 31–33 s · 8–17 % · 0 | 24–28 s · 52–57 % · 0–1 |
| Mago | 16–19 s · 74–86 % · 1 | 8–10 s · 48–62 % · 0–1 | 19 s · 62 % · 1 | 18–19 s · 48–70 % · 0–1 | 21–23 s · 64–72 % · 1 |
| Explorador | 32 s · 149 % · 3 | 19–21 s · 90–111 % · 1–2 | 25–28 s · 73–86 % · 1 | 25–30 s · 63–119 % · 1–2 | 26–27 s · 71–77 % · 1 |

Con los dos equipos de referencia de §34, el Ciervo queda en: dagas 28 s · 87–95 % · 1 sin esquivar y 38–43 s · 8–17 % · 0 esquivando; espada 23–29 s · 57–66 % · 0–1 y 38–46 s · 5 % · 0.

Con talentos (cinco puntos; la primera habilidad del árbol va en la ranura de la
secundaria) y cada senda, contra el Ciervo, tres peleas por fila:

| Equipo | Ciervo, sin esquivar |
|---|---|
| Caballero, sin senda | 30–33 s · 41–57 % · 0 |
| · Baluarte | 27–32 s · 41–50 % · 0 |
| · Juicio | 28–31 s · 48–52 % · 0 |
| Bárbaro, sin senda | 21–22 s · 51 % · 0 |
| · Furia | 19–21 s · 42–51 % · 0 |
| · Coloso | 19–21 s · 42–51 % · 0 |
| Pícaro, sin senda | 17–19 s · 55 % · 0 |
| · Veneno | 17–18 s · 55 % · 0 |
| · Sombra | 17–18 s · 55 % · 0 |
| Mago, sin senda | 16–19 s · 44–70 % · 0–1 |
| · Ascua | 15–16 s · 48–57 % · 0 |
| · Escarcha | 11–15 s · 22–35 % · 0 |
| Explorador, sin senda | 21–23 s · 60–73 % · 1 |
| · Halcón | 17–19 s · 47–65 % · 0–1 |
| · Zarza | 19–23 s · 47–60 % · 0–1 |

- **El Ciervo** dura ahora 19–31 s sin esquivar y 18–40 s esquivando, como la Raíz y
  Sylvaryn; quien no esquiva gasta a lo sumo una poción (el caballero, ninguna).
- **El caballero** baja contra los cuatro jefes (Raíz 39–40 → 28–32 s; Rey Limo 25 → 21–23;
  Sylvaryn 40–43 → 35–37) y es el que menos vida pierde contra el Rey Limo, el Ciervo y
  Sylvaryn. Sigue siendo el más lento: contra el Ciervo de 3 600, un 35 % más que la
  mediana de los demás con sus dos habilidades, y casi un 60 % más si cambia la Embestida
  por el Muro de escudos del árbol, que es de aguante. Contra Sylvaryn, un 50 % más.
- **Escarcha** acaba con el Ciervo un 25–40 % antes que el mago sin senda (11–15 s frente a
  16–19 s) y pierde la mitad de vida. Contra Sylvaryn no saca ventaja. Lo más probable es
  que frenar y congelar al Ciervo le ahorre golpes e interrupciones; no está aislado. A
  vigilar.
- El explorador que esquiva pierde mucha vida (63–119 %): el bot rueda a lo largo de la
  franja de la embestida en vez de salirse de lado. Es del bot.

Probado automáticamente con los valores definitivos: 462 pruebas unitarias y 790
comprobaciones de humo, en verde. Sin jugar a mano. Sin verificar en Android.

## 46. Lo que le faltaba al caballero: la Guardia convierte defensa en daño (aprobado por el usuario)

Tras §45 el caballero sigue tardando más que nadie contra el Ciervo (+35 %) y Sylvaryn
(+50 %). Medido de dónde sale, con el bot corregido de §45 y dos añadidos a `boss_duel.gd`:
`--set S` (el héroe lleva otro conjunto) y, con `--trace`, la vida, la defensa y la
mitigación del héroe.

**La causa: ni su pasiva ni sus conjuntos dan ataque.**

- `set_report.gd` (Épico, nivel 10), ataque / aguante que da a su clase cada conjunto:

  | Clase | Estándar | Avanzado |
  |---|---|---|
  | Caballero | +0 % / +136 % | +0 % / +120 % |
  | Bárbaro | +36 % / +45 % | +26 % / +59 % |
  | Pícaro | +56 % / +16 % | +37 % / +36 % |
  | Mago | +52 % / +15 % | +36 % / +32 % |
  | Explorador | +51 % / +19 % | +38 % / +37 % |

- La Guardia bloquea; las otras cuatro pasivas suman daño (el Impulso del bárbaro, hasta
  un 32 %).
- Muñeco, nivel 12, equipo final, sin talentos, 30 s: caballero con su conjunto 264–269 de
  daño por segundo y con el del bárbaro 367; bárbaro con el suyo 519 y con el del
  caballero 351.
- Por eso la diferencia crece con el equipo: +15–25 % sobre la mediana de los demás en la
  Raíz y el Rey Limo (niveles 7 y 9), +35 % en el Ciervo (10) y +50 % en Sylvaryn (12,
  Épico). Las piezas de los demás
  suben su ataque con el nivel y la calidad; las suyas suben su defensa.
- Lo que recibe a cambio: 62 de defensa en el nivel 7, 79 en el 10 y 106 en el 12 (38, 44
  y 51 % de mitigación), contra los 36–43 del bárbaro (27–30 %). Pierde vida un 40 % más
  despacio, pero la pelea dura más: sin esquivar acaba con algo más de vida que los demás,
  y esquivando, como el bárbaro y el pícaro (4 % perdido contra 6–17 % en el Ciervo).
- El mismo caballero contra Sylvaryn según el conjunto (sin esquivar): Guardián de piedra
  34–35 s y 19–21 % de vida; Guardia de Asta 35–36 s y 29–33 %; Furia del berserker
  29–32 s y 33–36 %; Ceniza Viva 33–34 s y 42–57 %. Al bárbaro, el Guardián de piedra le
  alarga la pelea de 22–23 a 33–35 s y pierde la misma vida (35–42 % contra 36–46 %).

**Candidatos, medidos con valores temporales y deshechos.** Caballero sin talentos; equipo
de primera vez contra los tres jefes de la historia y final contra Sylvaryn; tres peleas
por celda; tiempo · vida perdida:

| | Raíz | Rey Limo | Ciervo, sin esquivar | Ciervo, esquivando | Sylvaryn, sin esquivar | Sylvaryn, esquivando | Muñeco (nivel 10 / 12) |
|---|---|---|---|---|---|---|---|
| Ahora | 28–29 s · 72–89 % | 19–21 s · 18–46 % | 28 s · 46–52 % | 35–36 s · 4 % | 35 s · 18–24 % | 41–44 s · 5–18 % | 134 / 269 |
| **A.** Guardia: +1 % de daño por cada 4 de defensa | 28 s · 72–82 % | 18 s · 27–30 % | 21–24 s · 36–41 % | 31–35 s · 4–9 % | 29–33 s · 19–22 % | 34–37 s · 5–10 % | 170 / 319 |
| **A′.** Guardia: +1 % por cada 2,5 de defensa por encima de 40 | 28–30 s · 79–82 % | 18 s · 30–33 % | 21–28 s · 36–47 % | 31–35 s · 4–9 % | 28–31 s · 17–28 % | 31–37 s · 2–12 % | 151 / 341 |
| **B.** Estocada ×1,7 → ×2,3 (sin mecánica nueva) | 26–28 s · 75–82 % | 18–19 s · 31–42 % | 27–28 s · 42–57 % | 35 s · 4–9 % | 31–34 s · 27–31 % | 36–47 s · 4–7 % | 152 / 285 |

- **A** da al caballero +16 % de daño en el nivel 7, +20 % en el 10 y +26 % en el 12 (con
  la Guardia de Asta, +23 %): crece con el equipo, como el ataque de los conjuntos ajenos.
  Sin esquivar queda tercero de cinco contra los tres jefes de la historia (Ciervo 21–24 s;
  bárbaro 19–21, mago 19, pícaro 23–25, explorador 25–28) y es el que menos vida pierde
  contra el Rey Limo y el Ciervo. Esquivando sigue el último, con el pícaro. Contra
  Sylvaryn queda a un 25–30 % de la mediana de los demás, no a un 50 %.
- Con talentos y sendas (A, dos peleas): Sylvaryn sin senda 29–35 s (antes 34–35),
  Baluarte 32–33 (35), Juicio 30 (35); Ciervo 22–24 (30–33), 24–26 (27–32) y 24 (28–31).
  Con la Guardia de Asta contra Sylvaryn, 33–34 s (35–36).
- Contra Sylvaryn rinde menos de lo que da en el muñeco porque el Salto del Juicio ya toca
  su límite de ráfaga: hace 748–860 (traza de una pelea) y el Draco sólo deja entrar
  entero el 15 % de su vida (960) cada 1,5 s. Lo que suba el Salto por encima se cuenta al
  25 %.
- Contra la Raíz casi no cambia con ninguno: se entierra (invulnerable) cada tres ataques
  y esa parte de la pelea no depende del daño.
- Un punto de Vitalidad da 0,5 de defensa, es decir +0,125 % de daño con A: la Fuerza
  sigue siendo el atributo de daño.
- **B** se queda corto y no sigue al equipo. **A′** se ajusta algo mejor a la curva (menos
  al principio, más al final), pero es más difícil de explicar y con el bot no se distingue
  de A.
- Dar ataque a sus conjuntos (lo que mide la fila del berserker) borra el único conjunto de
  puro aguante y cambia también a quien lo lleve con otra arma.

**Recomendado: A**, con tope del +50 % (con el equipo medido no pasa del +27 %).

**Aplicado (aprobado por el usuario): la opción A.**

- `GuardPassive`: `damage_per_defense = 0,0025` y `max_damage_bonus = 0,5`. Vale para los
  golpes básicos y las habilidades (va por `WeaponPassive.damage_multiplier`, como el
  Impulso).
- Gancho nuevo `WeaponPassive.stat_damage_multiplier(stats)`: la parte del daño de una
  pasiva que sale sólo de las estadísticas. Lo usan la ficha del héroe (junto al daño
  físico: «Guardia +16 %», y sigue a la vista previa al repartir puntos) y `GearAdvisor`
  (a quien lleva espada y escudo, una pieza de defensa también le sube el ataque).
- Texto de la Guardia en las dos espadas: «… Además, tu defensa suma daño: +1 % por cada
  4 puntos (hasta +50 %).» Una prueba comprueba que el texto dice los números de la regla.
- `set_report.gd` cuenta lo mismo: el Guardián de piedra da ahora al caballero +13 % de
  ataque (valor 41,6; antes 34,3) y la Guardia de Asta +10 % (37,0; antes 31,5). Quedan por
  encima de la banda de 30–34 de los demás; no se rebajan (`docs/EQUIPMENT.md`).

Comprobación con la regla ya en el juego (caballero sin talentos; equipo de primera vez y,
contra Sylvaryn, el final; tres peleas por celda, todas ganadas):

| | Raíz | Rey Limo | Ciervo, sin esquivar | Ciervo, esquivando | Sylvaryn, sin esquivar | Sylvaryn, esquivando | Muñeco (nivel 10 / 12) |
|---|---|---|---|---|---|---|---|
| Antes | 28–29 s · 72–89 % | 19–21 s · 18–46 % | 28 s · 46–52 % | 35–36 s · 4 % | 35 s · 18–24 % | 41–44 s · 5–18 % | 134 / 269 |
| Ahora | 23–28 s · 75–82 % | 16–18 s · 32–40 % | 21–25 s · 36–46 % | 28–32 s · 9 % | 30–34 s · 8–22 % | 35–36 s · 8–13 % | 164 / 326 |

- Con talentos (dos peleas): Sylvaryn sin senda 27–32 s, Baluarte 30–32, Juicio 33–34
  (antes 34–35, 35 y 35); Ciervo 23 s, 26–27 y 21–22 (antes 30–33, 27–32 y 28–31). Con la
  Guardia de Asta contra Sylvaryn, 31 s (antes 35–36).
- Campamentos del bosque (nivel 5, equipo Poco común, `camp_bot.gd --build espada`), los
  19 limpios con la regla y sin ella: 58 s en total frente a 68 s; vida perdida media
  4,6 % frente a 5,1 %; el peor, 22 % frente a 20 %. Élites sueltas: 2,3 s de media frente
  a 2,8 s. Ninguna poción ni caída. A ese nivel la defensa es poca y la regla da un 12 %.
- Ficha del héroe y Códice vistos en captura (`capture_place.gd --set antler_guard --bag
  hero` y `--codex WEAPONS`): «Daño físico ×1,1 · Guardia +16 %» cabe en su casilla y el
  texto de la pasiva se parte en seis líneas sin cortarse.

Pruebas: 464 unitarias (dos nuevas: la regla con su tope y su texto, y `GearAdvisor`; las
dos fallan con `damage_per_defense = 0`) y 797 comprobaciones de humo (siete nuevas: el
multiplicador en el juego y golpes de verdad con 80 de defensa más, ×1,187 y ×1,189 frente
al ×1,190 de la regla).

Nota de la prueba de humo: con sólo nombrar la clase `GuardPassive` en `smoke_main.gd`, la
carga en hilos del arranque de esa prueba no termina en 30 s. Pasa igual en el commit
anterior, sin estos cambios; la pantalla de carga del juego, que no la nombra, carga en
1,9 s con ellos. El bloque nuevo lee la pasiva sin nombrar su clase. La causa no está
buscada.

Sin jugar a mano. Sin verificar en Android.

## 47. Versión v0.99.10 publicada y campamentos con el bot corregido

**Publicada la v0.99.10** (pedida por el usuario para probarla): `main` y la etiqueta en
GitHub, y el flujo `android-release.yml` terminado bien, con APK (39,1 MB), parche
(12,1 MB) y `update.json`. La huella nativa es la misma que la de la v0.99.9
(`2086adb8ea9da0c9`): a quien tenga esa versión le llega como parche. Antes de subir, en el
mismo commit: 464 pruebas unitarias y 797 comprobaciones de humo en verde.

**Campamentos del bosque con el bot corregido** (`camp_bot.gd forest`, nivel 5, sin
esquivar, 19 campamentos, todos limpios, ninguna poción ni caída):

| Equipo | Duración de cada pelea | Tiempo total | Vida perdida por campamento | Con jefe de grupo |
|---|---|---|---|---|
| Dagas, equipo común | 2–10 s (mediana 4) | 90 s | 0–30 % (mediana 11 %) | 6–30 % |
| Espada, equipo común | 1–7 s (mediana 3) | 68 s | 0–14 % (mediana 0 %) | 0–14 % |
| Espada, equipo Poco común | 1–6 s (mediana 3) | 58 s | 0–22 % (mediana 4 %) | 0–22 % |

- En §40, con el bot que no lanzaba la habilidad principal, las dagas con equipo común
  perdían 0–44 % (21–39 % en los campamentos con jefe de grupo). El ritmo de la región de
  §37, §40 y §41 se decidió con esas cifras.
- Élites sueltas (espada, Poco común): un enemigo normal cae en 1,3 s de media y una élite
  en 2,3 s (la que más, 4,6 s), quitando un 3,6 % de vida de media (la que más, un 7 %).
- Lectura: entre jefe y jefe el mundo abierto casi no opone resistencia (peleas de 3–4 s),
  mientras que los jefes tienen el doble de vida desde §34. Propuesto al usuario como
  siguiente mejora (estructura de flujo); sin decidir ni aplicar nada.

Sin jugar a mano. Sin verificar en Android.

## 48. Campamentos con las cinco clases: medida y propuesta (sin aplicar)

Pedido por el usuario tras §47. `camp_bot.gd --classes`: las cinco clases como la primera
vez que pasan por cada zona (arma básica, su conjunto estándar Poco común o común, nivel
de la zona, sin talentos, sin esquivar). 4 535 peleas con el bot ya corregido, 4 530
terminadas.

**Tres fallos del bot, corregidos** (las cifras de §37, §40, §44 y §47 los llevaban):
- Empezaba cada campamento con las habilidades aún en enfriamiento de la pelea anterior
  (acababa medio segundo antes). Ahora llega descansado, como quien viene andando:
  habilidades listas, energía y resistencia llenas. **Las duraciones de §47 (2–10 s,
  mediana 3–4) eran casi el doble de las reales.**
- El espectro espera enterrado hasta que el héroe se acerca, y enterrado no es objetivo.
  El que pelea de lejos se quedaba quieto 90 s. Ahora va hacia el montículo.
- Con el enemigo a tiro por distancia pero con un tronco en medio, el bot pegaba al
  tronco. Ahora lo rodea también en ese caso.

Opciones nuevas del bot: `--classes`, `--floors` (pisos 2 y 3 del templo y Raíces hondas),
`--level N`, `--slot N` (varias medidas a la vez) y, para probar un ajuste sin tocar el
juego, `--health X`, `--rule A B` (vida × (A + B × nivel del enemigo)), `--leader X`,
`--damage X` y `--extra N`.

**Lo que hay publicado (v0.99.10).** Tiempo mediano de un campamento y vida perdida:

| Zona (nivel del héroe) | Caballero | Bárbaro | Pícaro | Mago | Arquero | Todas | Vida perdida (mediana · peor) |
|---|---|---|---|---|---|---|---|
| Bosque (2, equipo común) | 1,2 s | 1,9 s | 4,6 s | 1,9 s | 2,5 s | 1,9 s | 0 % · 63 % |
| Bosque (5) | 1,2 s | 1,6 s | 2,8 s | 1,6 s | 1,8 s | 1,6 s | 0 % · 27 % |
| Bosque (8) | 1,2 s | 1,6 s | 2,3 s | 1,5 s | 1,7 s | 1,6 s | 0 % · 14 % |
| Cueva y Raíces hondas (7 y 11) | 1,0 s | 1,3 s | 1,9 s | 1,1 s | 1,5 s | 1,2 s | 0 % · 5 % |
| Templo, tres pisos (9–10) | 1,0 s | 1,1 s | 1,9 s | 1,2 s | 1,6 s | 1,2 s | 0 % · 11 % |

Ninguna poción en ninguna zona, salvo una del pícaro a nivel 2.

**Por qué.** A nivel 5 un lobo tiene 63 de vida, una seta 48, un espectro 80 y un
escarabajo 128 (los jefes de grupo, ×2,6). El héroe con su primer equipo hace 84–132 de
daño por segundo a un solo blanco (muñeco, 15 s: caballero 84, bárbaro 115, pícaro 87,
mago 132, arquero 89) y 570–1 500 en los primeros 7 s, buena parte en área. El campamento
entero cabe en la primera habilidad. Y va a más: del nivel 5 al 9 el héroe gana un 35–90 %
de daño y los enemigos un 28 % de vida (`EnemyScaling.HEALTH_PER_LEVEL` 0,07). Sus ataques
con aviso (0,7–1,0 s de preparación, 4–6,5 s de enfriamiento) casi nunca llegan a salir.

**Lo medido con vida fija** (bosque, nivel 5, con el daño de hoy; tiempo mediano · vida
perdida mediana): ×2 → 2,8 s · 0 %; ×3 → 4,7 s · 9 %; ×4 → 6,1 s · 12 %; ×5 → 7,5 s ·
23 %. La misma duración pide más vida en cada zona: ×4 en el bosque a nivel 5, ×5–6 en la cueva, ×7–8 en el templo; y dentro del
bosque, ×2 a nivel 2 y ×6 a nivel 8. Por eso la propuesta es una regla por nivel y no un
número por zona. Un miembro más por campamento añade 1 s (cueva 4,0 → 4,7 s; templo 3,2 →
4,3 s) y más llamadas de dibujo: descartado.

**Tres reglas medidas**, todas con el daño de campamento de vuelta en ×1,0 (hoy ×1,3,
§40). Tiempo mediano · con jefe de grupo · vida perdida mediana · pociones en la tanda:

| Zona (nivel) | Suave: 0,5 + 0,5 × nivel | **Media: 0,75 × nivel** | Firme: 0,6 + 0,7 × nivel |
|---|---|---|---|
| Bosque (2, común) | 4,3 s · 7,7 s · 5 % · 7 | **4,7 s · 8,2 s · 8 % · 9** | 6,5 s · 9,6 s · 15 % · 15 |
| Bosque (3, común) | — | **6,1 s · 9,1 s · 10 % · 9** | 6,9 s · 10,9 s · 17 % · 12 |
| Bosque (5) | 4,5 s · 6,3 s · 7 % · 3 | **6,1 s · 7,7 s · 9 % · 3** | 6,6 s · 8,3 s · 13 % · 4 |
| Bosque (8) | 4,9 s · 7,5 s · 7 % · 1 | **7,4 s · 11,1 s · 11 % · 4** | 7,5 s · 9,7 s · 13 % · 3 |
| Cueva y Raíces hondas | 4,8 s · 8,9 s · 4 % · 1 | **7,0 s · 12,3 s · 8 % · 0** | 7,8 s · 12,5 s · 14 % · 0 |
| Templo, tres pisos | 5,3 s · 6,7 s · 6 % · 0 | **7,1 s · 9,8 s · 14 % · 0** | 7,5 s · 9,1 s · 12 % · 1 |

Cada tanda del bosque son 95 peleas (19 campamentos × 5 clases); la de la cueva, 25; la del
templo, 30. La regla media multiplica la vida por 1,5 a nivel 2, 3,75 a nivel 5, 6 a nivel
8 y 9 a nivel 12 (un lobo de nivel 5 pasa de 63 a 236). Con el daño de campamento en ×1,3
(regla firme, bosque 5): 15 % de mediana y 7 pociones, en vez de 13 % y 4.

**Por clase, con la regla media** (bosque, nivel 5; hoy → propuesta, vida perdida mediana):
caballero 1,2 → 3,9 s (2 %), bárbaro 1,6 → 3,3 s (3 %), pícaro 2,8 → 9,9 s (22 %), mago
1,6 → 4,0 s (7 %), arquero 1,8 → 7,5 s (19 %). El pícaro y el arquero tardan el doble o el
triple y pierden diez veces más vida: con su primer equipo no tienen daño en área. La
diferencia ya existe hoy (2,8 s frente a 1,2 s) pero no se nota porque nada dura. A nivel
2–3 con equipo común el pícaro pierde un 35–38 % de mediana por campamento sin esquivar
(el bot pelea a ese nivel contra los 19 campamentos, también los del fondo, que a ese
nivel no se pisan).

**Repetibilidad.** La misma medida dos veces (bosque 5, ×4, daño ×1,0): 6,2 y 6,3 s de
mediana, 12 % y 9 % de vida. Por clase baila ±1,5 s. Los peores casos (una pelea) bailan
mucho: no decidir con ellos.

**Propuesta (sin aplicar; la decide el usuario):** la regla media. La vida de los cuatro
enemigos comunes (lobo, seta, espectro, escarabajo) × 0,75 × su nivel, allá donde salgan
en la región (campamentos, emboscadas, salas de reto del templo, oleadas de misión), y
`CAMP_DAMAGE` de 1,3 a 1,0. No toca jefes, lo que los jefes invocan ni el prólogo. La
experiencia no cambia y `time_budget` ya cuenta 30 s por campamento. Mi objetivo de §47
(8–12 s por pelea) era demasiado: sólo lo alcanzan los campamentos con jefe de grupo;
llevarlos todos ahí deja al pícaro por encima del 50 % de vida por campamento.

**Encontrado de paso, sin tocar:**
- En 4 de 4 535 peleas un enemigo se queda quieto 80 s a 2–3 m del héroe con algo fino en
  medio (un tronco; en el piso 3 del templo, algo bajo que no tapa la vista). `BeastAI`
  persigue en línea recta y a esa distancia no tiene ataque: el lobo muerde hasta 1,9 m y
  salta desde 3,2 m; el escarabajo embiste desde 3,5 m. Si el jugador se mueve, se
  deshace. Arreglo posible: que rodee de lado si lleva medio segundo sin avanzar.
- Al cambiar de escena desde el templo, el registro apunta errores del motor («Condition
  !is_inside_tree()»): `Main._notification(EXIT_TREE)` guarda la vida, eso refresca el
  mapa del templo y `TempleRooms.refresh_map` pide la posición de cofres que ya no están
  en el árbol. No afecta al jugador. Ya pasaba antes.
- En el piso 3 del templo el bot (pícaro) entró en una sala vecina durante la pelea y
  quedó peleando con otra cosa: los dos enemigos del campamento pasaron a no ser objetivo.
  Una pelea; no investigado.

Sin jugar a mano. Sin verificar en Android. El bot no esquiva: la vida perdida es un techo.

## 49. Vida por nivel de los enemigos comunes: aplicada y medida

El usuario aprobó la regla media de §48. Aplicada tal cual:

- `EnemyData.level_health` (nuevo, 0 = no la lleva) y `EnemyScaling.health_at`: la vida se
  multiplica además por `level_health` × nivel, nunca por menos de 1 y sin crecer por
  encima del nivel 12 (`LEVEL_HEALTH_CAP`: el nivel de mundo sube las zonas hasta 60 y
  eso no está medido). Lobo, seta, espectro y escarabajo llevan 0,75.
- `EnemySpawner.CAMP_DAMAGE` de 1,3 a 1,0.
- Lo que invoca un jefe sale sin la regla (`spawn_special(…, summon = true)`): los dos
  espectros de Sylvaryn. Los ayudantes del Rey Limo son limos, que no la llevan.
- El Códice enseña la vida al nivel para el que está hecho cada enemigo.

**Campamentos, ya con el juego cambiado** (cinco clases, primer equipo, sin esquivar; 530
peleas, todas terminadas, ninguna caída). Sale lo que predijo el ensayo de §48:

| medida | mediana | sin jefe | con jefe | vida perdida (mediana) | pociones |
|---|---|---|---|---|---|
| bosque nivel 2, equipo Común | 5,2 s | 3,3 s | 8,5 s | 10 % | 10 |
| bosque nivel 3, equipo Común | 5,6 s | 4,1 s | 7,7 s | 12 % | 7 |
| bosque nivel 5, equipo Común | 6,3 s | 4,8 s | 9,5 s | 12 % | 8 |
| bosque nivel 5 | 5,5 s | 4,2 s | 8,1 s | 8 % | 7 |
| bosque nivel 8 | 7,4 s | 6,4 s | 10,3 s | 13 % | 5 |
| cueva y Raíces hondas | 7,1 s | 5,0 s | 11,7 s | 12 % | 2 |
| templo, pisos 1–3 | 7,0 s | 6,3 s | 11,1 s | 13 % | 0 |

Antes: 1,2–1,9 s y 0 % en todas. Por clase (bosque nivel 5): caballero 4,2 s y 2 %,
bárbaro 3,3 s y 4 %, mago 3,5 s y 7 %, arquero 7,8 s y 28 %, pícaro 10,8 s y 28 %.

**Peleas por oleadas.** La regla va con el enemigo, así que también las alarga, y ahí no
había ×1,3 de daño que quitar: duran 3–4 veces más y el héroe recibe en proporción. El
bot las lanza ahora como el juego (`camp_bot.gd --waves`; `--no-rule` para comparar).
Cinco clases, primer equipo, sin esquivar; rango de la más rápida a la más lenta:

| pelea (nivel) | antes | ahora | pociones ahora |
|---|---|---|---|
| Alimañas de la higuera (4 y 6), historia | 1–8 s · 0–14 % | 4–24 s · 5–74 % | 0–1 |
| Templo 1 · guardia (9), llave | 5–7 s · 0–3 % | 12–22 s · 11–41 % | 0 |
| Templo 1 · mapa (9) | 5–10 s · 0–6 % | 11–23 s · 11–43 % | 0 |
| Templo 2 · tinajas (9), llave | 4–11 s · 0–9 % | 13–24 s · 15–57 % | 0 |
| Templo 2 · raíces (9) | 9–15 s · 4–24 % | 31–51 s · 49–142 % | 0–3 |
| Templo 3 · prueba (10), llave | 10–18 s · 2–20 % | 34–63 s · 39–190 % | 0–3 |
| Templo 3 · guardia (10) | 10–18 s · 8–37 % | 43–86 s · 66–221 % | 0–3 |
| Raíces hondas (11) | 9–18 s · 4–43 % | 30–76 s · 52–187 % | 0–3 |
| Prueba del ocaso (10 y 12) | 22–39 s · 17–96 % | 70–149 s · 137–530 % | 2–3 |

El porcentaje es la vida perdida en toda la pelea (más de 100 % = hicieron falta
pociones). Lectura:

- Lo que pide la historia (alimañas y las tres salas con llave) se pasa con las cinco
  clases sin caer. La del piso 3 es la más dura: pícaro y arquero gastan 2–3 pociones si
  no esquivan.
- Las salas opcionales del piso 3 y las Raíces hondas son parecidas; en la guardia del
  piso 3 el arquero cae una vez.
- **La Prueba del ocaso es lo que más cambia**: de medio minuto a 1–2,5 min (nueve jefes
  de grupo en cinco oleadas, unos 34 000 de vida en total a nivel 12). El caballero la
  pasa con 2 pociones y el bárbaro con 3 (a nivel 10 cae una vez); pícaro y arquero caen
  2–3 veces sin esquivar y el mago una (en el juego, caer corta la prueba). Con el mismo
  equipo en calidad Rara (`--rare`): 62–133 s, caen pícaro, arquero y mago. En Épica
  (`--epic`): 53–106 s; a nivel 12 caen pícaro (1) y arquero (2). Con talentos
  (`--sendas`), casi igual. Es opcional y de final
  de región; antes no pedía nada. Si jugada resulta larga, lo que hay que tocar es cuántos
  jefes de grupo lleva (9 de 18 enemigos), no la regla. Sin decidir.

**Sylvaryn.** Sus espectros salen con la vida de antes (lo comprueba la prueba de humo).
Caballero, bárbaro, mago y arquero la ganan en 21–33 s, tres duelos cada uno
(`boss_duel.gd sylvaryn --sendas --plain --stand`).

**Pruebas.** Unitarias 465 correctas, 0 fallidas (una nueva: la regla, su tope, sin zona
no cambia, jefe de grupo y élite la conservan, qué fichas la llevan y `CAMP_DAMAGE`).
Humo 799 ✓, 0 ✗ (dos nuevas: la vida de un enemigo de campamento y la del mismo enemigo
invocado por un jefe).

**Encontrado de paso, sin tocar (ya pasaba antes del cambio).** Los dos casos están
investigados y resueltos en §50: el primero era de la herramienta y el segundo, del juego.
- El pícaro sin esquivar pierde parte de sus duelos con Sylvaryn (8 de 36 con el código
  anterior, 6 de 47 con el nuevo) y gana otros en 34 s en vez de 22 s. Se decide en la
  fase de vuelo, con ella al 44–49 % de vida: el pícaro pasa 12–25 s, o el resto de la
  pelea, lanzando golpes a 3,2–3,5 m que no entran. Los espectros no salen hasta el 25 %,
  así que la regla no interviene. Puede ser del bot (da por alcanzable lo que no lo es) o
  del juego; sin investigar.
- El pícaro de la senda Sombra no termina «Templo 3 · prueba» en 3 de 5 intentos (230 s,
  cinco caídas), uno de ellos sin la regla. Puede ser el caso de §48 (el héroe acaba
  fuera de la sala). Sin investigar; es una sala con llave.

Sin jugar a mano. Sin verificar en Android. El bot no esquiva: la vida perdida es un techo.

## 50. Los dos casos del pícaro, investigados (pedido del usuario)

Los dos casos que §49 dejó sin investigar. Uno era de la herramienta de medir; el otro,
del juego. Al repetir las medidas con ambos corregidos salieron dos fallos más del juego,
de los que dejan al héroe sin poder moverse; también están corregidos.

### Caso 1: el pícaro contra Sylvaryn — defecto de la herramienta, no del juego

`boss_duel.gd` monta el duelo en un claro de la Plaza, pero Sylvaryn vuela alrededor de
su guarida, que para ella es el origen del mundo (`SylvarynAI._center`). En el duelo
planeaba sobre el centro de la Plaza, a 27 m del héroe, y su picado lo tiraba contra los
muros y el altar. El pícaro quedaba detrás de algo sólido, sin línea de visión, y el bot
empujaba contra ello hasta morir (traza del duelo perdido: sin objetivo desde el segundo
19 al 57, el héroe clavado en el mismo punto). Las clases a distancia lo notaban menos.

Corregido en la herramienta: el duelo con Sylvaryn busca un claro del tamaño de su
guarida (15 m) y le pone ahí el centro. `--trace` enseña ahora, segundo a segundo, estado
del jefe, si es invulnerable, distancia, si está a tiro y qué objetivo lleva el héroe.

| pícaro sin esquivar contra Sylvaryn | duelos | gana | tiempo |
|---|---|---|---|
| herramienta anterior, juego de §48 | 36 | 28 | 22 s (o 34 s) |
| herramienta anterior, juego de §49 | 47 | 41 | igual |
| herramienta corregida | 24 | 24 | 23–24 s, 8–23 % de vida |

Referencia nueva, tres duelos por caso (`sylvaryn --sendas --plain --runs 3`, quieto y
esquivando); las de §45–49 contra Sylvaryn con clases cuerpo a cuerpo salían torcidas por
este defecto:

| clase | quieto | esquivando |
|---|---|---|
| caballero | 3/3 · 30–33 s · 4–8 % | 3/3 · 37–56 s · 0–8 % |
| bárbaro | 3/3 · 25–26 s · 18–25 % | 3/3 · 21–24 s · 5–12 % |
| pícaro | 3/3 · 23–24 s · 8 % | 3/3 · 24–28 s · 0–7 % |
| mago | 3/3 · 24–27 s · 65–76 %, 1 poción | 3/3 · 24–31 s · 13–25 % |
| arquero | 3/3 · 26–27 s · 69–77 %, 1 poción | 3/3 · 25–28 s · 7–17 % |

### Caso 2: la senda Sombra en la Sala de la prueba — una columna en mitad de la sala

`TempleBuilder._build_ruins` reparte por los pisos 2 y 3 hasta diez columnas caídas por
piso: un cilindro macizo de 0,7 m de radio y 0,8 de alto, que no tapa la vista. El
reparto no miraba qué sala era. De las 20 que salían, cinco caían en la zona donde se
pelea:

| sala | a qué distancia del centro |
|---|---|
| Piso 3 · Sala de la prueba (reto con llave) | **0,5 m** |
| Piso 3 · sala del Ciervo de Ceniza | 3,5 m |
| Piso 2 · reto de las vasijas (llave) | 4,4 m y 6,1 m |
| Piso 2 · sala del Rey Limo | 5,1 m |

Las oleadas salen a 4,5 m del centro. La traza del pícaro atascado lo enseña a 2,3 m de un
espectro a la vista, a toda velocidad y sin avanzar, chocando con ese cilindro. Es también
el «algo bajo» de §48 contra lo que se quedaban parados los enemigos. Los jefes se han
medido siempre en un claro vacío, así que esas columnas nunca entraron en sus medidas.

Corregido en el juego: en las salas de reto y de jefe no cae ninguna columna maciza a
menos de 6,5 m del centro (`TempleLayout.FIGHT_CLEAR`, `is_fight_room`, `in_fight_zone`);
ahí queda un montón de cascotes que se pisa. Se hacen los mismos sorteos en el mismo
orden, así que el resto del decorado no se mueve: quedan 7 columnas en el piso 2 y 8 en el
3, en el mismo sitio que antes.

### Encontrado al repetir las medidas: una ranura junto a las puertas

Un bárbaro acabó la Sala de la prueba sin terminarla, parado en (−1,7, 9,1): dentro del
muro, al lado de la puerta. El portón y los barrotes miden 2,8 m y el hueco del muro casi
4; a cada lado quedaba una ranura de 0,58 m, justo donde se dibuja el pilar del marco, que
no era macizo. El héroe mide 0,76 m de ancho: andando no entra (se queda a 0,65 m del eje
del muro), pero empujado sí. Medido en el juego:

| | antes | ahora |
|---|---|---|
| andando contra la ranura | a 0,65–0,78 m del eje, sale | igual |
| 40 s con tres escarabajos embistiendo | a 0,44 m del eje | a 0,75 m |
| colocado a 0,3 m del eje o menos | **no sale andando** | no se llega |

Corregido en el juego: los pilares de las puertas con marco son macizos
(`TempleDoor.JAMB`, 0,6 m a cada lado). El paso de una puerta abierta mide ahora los 2,8 m
que se ven, en vez de dejar atravesar los pilares. Las puertas del exterior (`outdoor`)
no llevan marco y no cambian.

### Encontrado al repetir las medidas: la Ejecución atravesaba muros

La Ejecución del pícaro lo colocaba a la espalda del objetivo sin mirar qué había allí.
Con un escarabajo de espaldas al muro de la Sala de la prueba (probado en el juego):

| el objetivo, a… del muro | antes | ahora |
|---|---|---|
| 0,6 m | al otro lado del muro, en la sala vecina | a su lado, dentro de la sala |
| 0,9 m | al otro lado del muro | a su lado |
| 1,2 m | **dentro del muro; no sale andando** | a su lado |
| 1,6 m | a su espalda, pegado al muro | a su espalda, en diagonal |

Con las puertas cerradas por los barrotes de un reto, quedar al otro lado es quedarse
fuera de la pelea sin poder volver. Pasaba igual con rocas, árboles y las barandas de lo
alto del bosque.

Corregido en el juego: `WorldQuery.can_stand` dice si un cuerpo cabe de pie en un punto y
si no hay un muro por medio; la Ejecución prueba a la espalda y, si no cabe, alrededor del
objetivo (a los lados y, por último, delante). Si no cabe en ningún sitio, no se mueve y
apuñala desde donde está. Comprobado que acepta el suelo donde ya hay alguien de pie en
los siete lugares de la región (79 de 80 puntos; el que falla está pegado a una roca) y en
lo alto de las terrazas del bosque (rechaza sólo junto a las barandas).

### El bot

`camp_bot.gd`: si el héroe lleva medio segundo queriendo andar sin moverse del sitio,
rodea el estorbo, cada vez por un lado, como haría una persona; vale camino de un enemigo
a la vista o de un espectro enterrado. `--trace` enseña posición, objetivo, velocidad, y
contra qué pieza sólida choca (dueño, forma, posición y tamaño): así se encontró la
columna. Al acabarse el tiempo dice qué queda vivo y dónde.

### Medidas con todo corregido

284 peleas, todas terminadas (antes quedaban sin acabar la senda Sombra en la Sala de la
prueba, 5 de 11 intentos, y dos sueltas más). Los tiempos no se mueven: las correcciones
quitan atascos, no cambian el equilibrio.

| medida | antes | ahora |
|---|---|---|
| Templo 1 · guardia, primer equipo | 12–22 s | 12–26 s |
| Templo 1 · mapa | 11–23 s | 12–22 s |
| Templo 2 · tinajas | 13–24 s | 12–28 s |
| Templo 2 · raíces | 31–51 s | 29–60 s |
| Templo 3 · prueba | 34–63 s | 31–64 s |
| Templo 3 · guardia | 43–86 s, cae el arquero 1 vez | 36–87 s, cae el arquero 1 vez |
| Templo 3 · prueba, las 15 sendas | 26–229 s, Sombra sin acabar | 27–56 s, ninguna cae |
| Templo 3 · prueba, senda Sombra | 5 de 11 sin acabar | 6 de 6: 52–61 s, 2–3 pociones |
| Templo 3 · prueba, senda Veneno | — | 6 de 6: 50–54 s, 1–2 pociones |
| Raíces hondas | 30–76 s | 30–62 s |
| Alimañas de la higuera | 4–24 s | 4–23 s |
| Prueba del ocaso | 70–149 s | 72–161 s, mismas caídas |
| Campamentos del templo (30) | mediana 7,0 s · 13 % | 8,1 s · 13 % |
| Campamentos de la cueva (25) | mediana 7,1 s · 12 % | 6,6 s · 10 % |

«Ahora» del primer equipo en el templo son tres pasadas por clase (90 peleas); «antes»,
una. La guardia del piso 3 con talentos: la senda Sombra cae una vez en 7 intentos.

### Pruebas

- Unitarias: 467 correctas, 0 fallidas (dos nuevas: las salas de pelea guardan su centro
  libre; los pilares llegan hasta el muro).
- Humo: 806 ✓, 0 ✗ (siete nuevas: columnas fuera de la zona de pelea en los pisos 2 y 3,
  puertas sin ranura en los pisos 2 y 3, y la Ejecución en campo abierto y con un muro a
  0,6, 0,3 y 0,1 m de la espalda del objetivo). Comprobado que fallan sin las
  correcciones: sin los pilares, las 16 puertas dan ranura; sin `can_stand`, el pícaro
  acaba 1,18 m detrás de la cara del muro.
- La comprobación de la forja de la prueba de humo fallaba a veces (1 de 4 pasadas hoy):
  según el botín de las pruebas anteriores, el arma puesta venía ya al nivel del héroe y
  la forja no podía subirla. Ahora se le deja un nivel de margen antes de probar.

### Lo que queda

- Los enemigos siguen persiguiendo en línea recta (`BeastAI`, propuesto en §48): fuera
  de las salas de pelea aún pueden quedarse contra una columna o un tronco hasta que el
  jugador se mueve. Hecho en §51.
- Las medidas de Sylvaryn de §45–49 con clases cuerpo a cuerpo y sin esquivar valen menos
  de lo que parecía; la referencia es la tabla de arriba.
- Sin jugar a mano. Sin verificar en Android. El bot no esquiva: la vida perdida es un
  techo.

## 51. Los enemigos rodean lo que les estorba (aprobado por el usuario)

Lo que quedaba abierto en §48 y §50. Todas las IA andaban hacia el héroe en línea recta
(`to_player.normalized() * move_speed`). Chocando de frente con algo sólido el cuerpo no
resbala, así que con un tronco, una roca o una columna en medio el enemigo se quedaba
andando en el sitio hasta que el jugador se movía.

### Qué hace ahora

- Al chocar de frente con el decorado lo bordea, siempre con el mismo giro mientras dura
  el rodeo, y suelta en cuanto el camino queda libre (`Detour`, `EnemyBrain.steer`,
  `Enemy.world_contacts`).
- Elige el lado al empezar: donde haya paso más cerca, mirando hasta 6 m a cada lado (el
  final de una roca, la puerta de un muro). De frente y a igual distancia, cada enemigo
  tiene su lado: una manada se abre por los dos.
- Si en 3 s no lo libra, o bordeando sólo se aleja, prueba el otro lado; si tampoco,
  descansa 2,5 s empujando de frente, como antes, y vuelve a intentarlo.
- Lo llevan todos los que andan hacia el héroe: lobo, escarabajo, seta y espectro
  (`BeastAI`), limos, lanzaesporas, raíz marchita, Ciervo de Ceniza y Sylvaryn en tierra.
- No cambia lo que va en línea recta a propósito: la embestida del escarabajo (que sigue
  estrellándose contra lo que haya, con su ventana de castigo), los saltos y los viajes
  bajo tierra. Tampoco qué ataque elige cada uno.
- Con el héroe en lo alto de una loma no rodean nada: las lomas siguen siendo sitios
  tranquilos (v0.85.0).
- Un enemigo no rodea a otro enemigo ni al héroe, sólo el decorado.

Coste: nada por paso (usa los choques que el motor ya calcula) y hasta 16 rayos al empezar
cada rodeo.

### Medido en el juego

El héroe quieto, el enemigo al otro lado del estorbo y en línea recta con él, a 7–10 m;
14 s de límite. «Parado» son los segundos queriendo andar sin moverse.

| estorbo | enemigo | antes | ahora |
|---|---|---|---|
| tronco o roca del bosque (6, de 0,3 a 1,6 m de radio) | lobo | 0 de 12 · parado 9,1 s | 12 de 12 · 2,1 s |
| | escarabajo | 0 de 12 · parado 6,4 s | 12 de 12 · 5,8 s |
| | seta | 12 de 12 · 7,0 s (salta) | 12 de 12 · 4,0 s |
| | limo | 0 de 12 · parado 8,5 s | 12 de 12 · 4,0 s |
| columna caída del templo | lobo | 0 de 4 | 4 de 4 · 1,9 s |
| | escarabajo | 0 de 4 | 4 de 4 · 9,5 s |
| | limo | 0 de 4 | 4 de 4 · 3,8 s |
| muro del templo con la puerta a 3,4 m | lobo | 0 de 4 | 4 de 4 · 2,6 s |
| | escarabajo | 0 de 4 | 2–3 de 4 · 5,6–8,5 s |
| | limo | 0 de 4 | 4 de 4 · 4,9 s |
| héroe en lo alto de una loma (3 lomas) | lobo | se queda al pie | igual |

El escarabajo tarda más porque anda despacio y porque embiste contra el estorbo antes de
rodearlo. El espectro no entra en la tabla: espera enterrado a que el héroe se acerque.

Un muro sin paso (dos salas del templo sin puerta entre ellas, 25 s): el enemigo recorre
el muro unos 5 m a cada lado buscando paso y vuelve; antes se quedaba andando en el sitio
contra él.

### El equilibrio no se mueve

Las mismas medidas de §49–50, cinco clases, primer equipo, sin esquivar. 530 campamentos
y 55 peleas por oleadas, todas terminadas, ninguna caída en campamentos.

| medida | antes | ahora |
|---|---|---|
| bosque nivel 2, equipo Común | 5,2 s · 10 % | 4,7 s · 8 % |
| bosque nivel 3, equipo Común | 5,6 s · 12 % | 5,7 s · 9 % |
| bosque nivel 5, equipo Común | 6,3 s · 12 % | 6,6 s · 12 % |
| bosque nivel 5 | 5,5 s · 8 % | 5,7 s · 8 % |
| bosque nivel 8 | 7,4 s · 13 % | 7,4 s · 14 % |
| cueva y Raíces hondas | 6,6 s · 10 % | 7,5 s · 9 % |
| templo, pisos 1–3 | 8,1 s · 13 % | 6,8 s · 12 % |
| salas de reto del templo | 12–87 s | 11–87 s |
| Raíces hondas | 30–62 s | 30–68 s |
| Alimañas de la higuera | 4–23 s | 2–31 s |
| Prueba del ocaso | 72–161 s | 70–156 s, mismas caídas |

(Mediana de tiempo y de vida perdida por campamento; en las oleadas, de la clase más
rápida a la más lenta.)

Jefes, un duelo por clase con el código final (sin esquivar): Rey Limo 6–12 s, Ciervo de
Ceniza 7–17 s y Sylvaryn 23–32 s, quince victorias de quince. Sylvaryn sale como en §50
(21–33 s). El claro de los duelos no tiene estorbos: sólo confirma que pasar por `steer`
no les cambia nada cuando no hay nada que rodear.

### Pruebas

- `tests/test_detour.gd` (10 casos): camino libre sin tocar, bordear de frente, la manada
  se abre, lado según a dónde iba, el lado con paso gana, mismo giro en un rincón, soltar
  al librarlo, probar el otro lado y descansar, dar la vuelta si sólo se aleja, `reset`.
- Humo: con un pilar de 0,7 m entre ambos, un lobo y un limo lo bordean y llegan al héroe
  (2,2 s y 4,0 s). Con `steer` apagado los dos fallan a los 10 s: la prueba mide el cambio.
- Unitarias 477 de 477, humo 809 de 809.

### Lo que queda

- El escarabajo ante un muro con la puerta lejos llega 2–3 veces de 4 en 14 s: anda a
  1,7 m/s y gasta parte del tiempo embistiendo contra el muro. No se queda parado (0,1 s).
- Esto no es búsqueda de caminos: bordea lo que toca. Un recinto en U más hondo que 6 m o
  un rodeo de más de 3 s por lado lo hace rendirse y volver a empezar. En la región 1 no
  hay ninguno entre un campamento y por donde anda el héroe; si una región futura los
  trae, tocará una malla de navegación.
- Sin jugar a mano y sin verificar en Android.

## 52. La franja de luz: causa encontrada y reproducida (pedido del usuario)

La franja de §18 seguía saliendo en v0.99.10 (captura del usuario: media pantalla lavada
en blanco azulado, con el borde recto, nada más salir de una cueva). Esta vez se ha
reproducido en el ordenador y se ha medido antes y después.

### Qué era

Un `CPUParticles3D` reserva al crearse el búfer de sus instancias (posición, tamaño y
color de cada partícula) **sin escribirlo** y lo deja con «todas las instancias visibles».
El motor sólo lo arregla cuando el emisor ha emitido alguna vez: al apagarse esconde las
instancias, pero el que **nace apagado** (`emitting = false`) nunca pasa por ahí, porque
para el motor «ya estaba sin dibujar». Resultado: se dibuja en cada fotograma con lo que
hubiera en esa memoria.

- En Metal (Mac) y en OpenGL la memoria nueva llega a cero: tamaño cero, no se ve nada.
  Por eso nunca salió en el ordenador.
- En Vulkan (Android) la memoria de un búfer liberado se reutiliza tal cual. Leídos como
  transformación, esos restos son mallas de decenas de metros, con el color del emisor.

En el Bosque nacen apagados 14 emisores, y explican lo que se veía:

| Emisor | Color | Cuándo está a la vista |
|---|---|---|
| Luciérnagas (dos emisores que van con el héroe; esperan a que vuelva el color) | amarillo | siempre, mientras el Bosque está gris |
| Brasas de cada fogata sin encender (7) | amarillo anaranjado | cerca de una fogata |
| Polvo de correr del héroe | claro | siempre, hasta la primera carrera (en todos los sitios) |
| Chispas de la puerta del templo y tres emisores de la cascada | claro | cerca de ellos |

- **«Al salir de portales y cuevas»**: al cambiar de escena se liberan cientos de búferes y
  los nuevos caen sobre esa memoria. Además, el precalentado del Bosque quita el recorte a
  todo durante tres fotogramas: en cada llegada se dibujaban los 14, estuvieran donde
  estuvieran.
- **«Cerca de una fogata»**: sus brasas, hasta que se enciende.
- **Amarilla en unos sitios y blanca en otros**: según qué emisor tocaba.
- La captura del usuario cuadra con una malla aplastada en un plano (una fila de la
  transformación a cero): el borde mide 53,35° y el de un plano vertical cortado por el
  plano cercano de la cámara es 53,38°. Qué emisor fue en esa captura no se puede saber.

Es un fallo del motor (Godot 4.7.2, `CPUParticles3D`), no de un sombreador: por eso los
arreglos anteriores (v0.61, v0.63–0.73, v0.83, v0.97.1 y §18) no lo quitaban.

### Reproducido y medido

Con el driver de Android en el Mac (`--rendering-driver vulkan --rendering-method mobile`),
entrando y saliendo de la cueva tres veces (`tools/preview/check_idle_particles.gd --shots`):

| | antes | ahora |
|---|---|---|
| Emisores apagados que el motor dibuja (Bosque) | 14 de 14 | 0 de 14 |
| Con datos sin escribir, primera carga | 2 | 0 |
| Con datos sin escribir, al volver de la cueva | todos (12 de 12 y 14 de 14) | 0 |
| Emisor apagado dibujándose dentro de la cueva | 1 (polvo de correr) | 0 |
| Capturas con la franja | la aldea en la primera carga, las 3 veces que se probó (54–62 % de la pantalla); en otras pasadas, una fogata lavada entera, rayos amarillos desde el héroe y una barra amarilla | 0 de 15 (menos del 1 % de la pantalla clara en todas, con la cámara comprobada en cada una) |

Con Metal, antes: los mismos 14 se dibujan, pero con todo a cero.
Capturas: `.preview/franja/` (`antes_despues_aldea.png`).

### Cambios

| Cambio | Estado |
|---|---|
| `ParticleGuard`: vigila cada emisor que entra en el árbol y, si sigue apagado al acabar el fotograma, le escribe el búfer a cero y lo deja sin instancias visibles (lo mismo que hace el motor al terminar un emisor). Instalado en la pantalla de carga, la creación de personaje y la escena de juego | Implementado · Probado (unitaria y humo) · Medido con Vulkan en el Mac |
| Precalentado del Bosque (`ForestDecor.warm_up_node`): sus ~200 `MultiMesh` de una pieza tenían la instancia sin escribir (mismo fallo, tres fotogramas por llegada). Ahora llevan transformación y color | Implementado · Probado (unitaria) |
| `tools/preview/check_idle_particles.gd`: comprueba con el renderizador de verdad que ningún emisor apagado se dibuja | Implementado · Usado para la tabla de arriba |

No cambia nada que se vea: los emisores se encienden igual (al encenderse, el motor vuelve
a mostrar sus instancias con datos ya escritos) y el que se está apagando no se toca.

### Pruebas

- `tests/test_particle_guard.gd` (5 casos): se aplica al que nace apagado, no al que emite,
  ignora lo que no es un emisor, instalarlo dos veces no lo duplica y el precalentado
  escribe sus instancias.
- Humo: en el Bosque, `ParticleGuard` ha mirado todos los emisores, los 14 apagados quedan
  guardados y uno que se está apagando no se toca.
- Sin ventana no hay búferes que leer: el efecto real sólo lo mide la herramienta, con
  Vulkan. Con el guardián quitado la herramienta falla (14 de 14): mide el cambio.
- Unitarias 482 de 482, humo 812 de 812.

### Lo que queda

- **No verificado en Android.** La causa está reproducida con el mismo driver, pero en otra
  GPU; que la franja no vuelva a salir en el móvil sólo se confirma jugando ahí.
- Si a un emisor apagado se le cambia `amount` más tarde, reserva otro búfer sin escribir:
  hay que llamar a `ParticleGuard.quiet`. Hoy nadie lo hace (todos fijan `amount` al crear).
- Para lo que sólo falla en el móvil, probar con Vulkan en el Mac antes de publicar: Metal
  esconde todo lo que dependa de memoria sin inicializar.
- El fallo es del motor y se puede avisar a Godot; no se ha hecho.

Sale en la **v0.99.11**, junto con §49–§51, como parche de contenido (no cambia nada de la
parte nativa: se aplica al volver a abrir el juego, sin reinstalar).

## 53. Fusión rápida en la forja, candado y Sets guardados protegidos (pedido del usuario)

Pedido: una fusión rápida para lo que está por debajo de Épica, sin perjudicar las piezas
que hacen falta para otros sets, sabiendo que se puede mezclar cualquier pieza de la misma
ranura y calidad.

### Lo que se encontró antes de construir

- **Un Set guardado podía perder piezas (comprobado).** Una pieza guardada en un set y que
  no se lleva puesta está en la mochila como cualquier otra: la venta rápida la vendía y
  la forja la proponía como material. Tras fusionar con lo propuesto, cargar el set daba
  «Falta una pieza de Casco».
- **Fundir «cualquier trío» destruye conjuntos.** 30 de los 73 modelos que caen como botín
  son de conjunto (41 %), y un conjunto sólo cuenta en Épica: una pieza Común de conjunto
  es la base que luego se sube. Simulación con las probabilidades del botín (70/24/5/1 %),
  200 mochilas de 120 piezas, sin nada puesto ni afinado:

| Regla | Fusiones | Qué pasa |
|---|---|---|
| Cualquier trío | 41 | Destruye la única o la mejor copia de unas 12 piezas de conjunto |
| No tocar ninguna pieza de conjunto | 22 | Seguro, pero deja casi la mitad sin fundir |
| Guardar la mejor copia de cada arma, conjunto o pasiva (la elegida) | 29 | No pierde ninguna; la mochila baja de 120 a 62 y cuesta unos 1.900 de oro |

### Lo que se hizo

| Cambio | Estado |
|---|---|
| `GearSpares`: una sola definición de «qué sobra» (candado, Sets guardados, afinadas y la mejor copia de lo que tiene nombre) | Implementado · Probado (unitaria) |
| Fusión rápida (`QuickFusion.plan_spares`, `QuickFusionPanel`): funde lo que sobra hasta Rara, con resumen por ranura, las piezas que se gastan a la vista y lo que no se toca | Implementado · Probado (unitaria y humo) · Inspeccionado (captura) |
| «Subir hasta Épica de un toque» (`QuickFusion.plan_raise`): sube la pieza elegida y fabrica el material intermedio | Implementado · Probado (unitaria y humo) · Inspeccionado (captura) |
| Candado por pieza (`GearItem.locked`): botón en la ficha, marca en la casilla; no se vende ni se gasta | Implementado · Probado (unitaria y humo) · Inspeccionado (captura) |
| Sets guardados: la venta rápida no los vende, la forja no los propone, vender uno a mano pide confirmación y, elegido a mano como material, va marcado «SET» con su aviso | Implementado · Probado (unitaria y humo) |
| El material que propone la forja a mano sale primero de lo que sobra | Implementado · Probado (unitaria) |

La regla de mezclar cualquier modelo de la misma ranura y calidad no cambia, ni los
precios (40 / 120 / 360 de oro por fusión).

### Pruebas

- `tests/test_quick_fusion.gd` (12 casos): el candado se guarda y bloquea venta y gasto;
  la pieza de un set ni se vende ni se propone; qué copia se guarda; la fusión rápida funde
  9 Comunes en 1 Rara, no toca nada protegido, usa de base la pieza sin nombre, se para
  donde no llega el oro; «subir» fabrica lo que falta (8 Comunes → Rara, 26 → Épica), usa
  antes lo que ya hay, es todo o nada con el oro y respeta lo guardado.
- Humo: en la forja, la fusión rápida (4 fusiones, 8 piezas, sin tocar la del set ni lo que
  tiene candado), la marca «SET» y su aviso, y subir un casco de conjunto a Rara; en la
  ficha, el candado apaga «Vender».
- Unitarias 494 de 494, humo 822 de 822. Capturas con `capture_place --loot 120 --hud
  open_forge --fuse 1 [--quick|--raise]` y `--bag equipment --pick-bag 1 --lock`.

### Lo que queda

- **No jugado a mano ni verificado en Android.** Los paneles se han visto en capturas a
  1280 × 720; falta tocarlos en el móvil.
- La venta rápida sigue sin vender ninguna pieza de conjunto: sus duplicados se acumulan.
  Podría usar la misma regla de «mejor copia» (no pedido).
- `WeaponFusion` (la regla antigua de tres iguales) ya no la usa nada: se puede retirar.
- El oro no se ha medido: una mochila de 120 piezas pide unos 1.900 para fundirla entera.
  Si resulta caro o barato, se ajusta `GearForge.FUSION_GOLD`.

Sale en la **v0.99.12** como parche de contenido (no cambia nada de la parte nativa: se
aplica al volver a abrir el juego, sin reinstalar).

## 54. Remate de la fusión rápida y dos errores fuera del registro (aprobado por el usuario)

### Venta rápida con la misma regla que la forja

La venta rápida y la forja decidían por separado qué sobraba, y no coincidían: la venta no
vendía **ninguna** pieza de conjunto (sus copias repetidas se quedaban para siempre) y en
cambio vendía cualquier arma o pieza con pasiva, aunque fuera la única copia. Ahora las dos
usan `GearSpares`: se queda lo puesto, lo afinado, lo avanzado, lo que tiene candado, lo de
un Set guardado y la mejor copia de cada arma, pieza de conjunto o pieza con pasiva; todo lo
demás hasta la calidad elegida se vende. El panel dice cuántas piezas se quedan y por qué.

En la mochila de prueba de 126 piezas (captura `capture_place --loot 120 --bag equipment
--quick-sell`): «Hasta Poco comunes» vende 82 piezas por 1.127 de oro y deja 33 sin tocar.

### Guía de fusión

Decía «Toca «Fusión»» y la pestaña se llama «Fusionar». Corregido, y con un cuarto paso que
señala el botón de fusión rápida. La guía de la forja nombra también «fabricar».

### Los dos errores que salían en cada pasada de humo

| Error | Veces | Causa | Arreglo |
|---|---|---|---|
| `!is_inside_tree()` en `TempleRooms.refresh_map` | 14 | Al cerrarse una escena, `main` guarda la vida del héroe en la historia; eso avisa de un cambio y la región se refrescaba entera sobre una escena que ya se iba. El mapa del templo preguntaba la posición de cofres fuera de escena. | `RegionDirector.refresh` no hace nada si ya no está en escena. |
| «Playback can only happen when a node is inside the scene tree» en `Sfx.play_music` | 10 | Con dos músicas pedidas en el mismo instante (al llegar a un sitio), el primer reproductor, al entrar en escena, arrancaba «la música actual», que ya era el segundo y aún no estaba en escena. Si la segunda petición era «ninguna», habría sido un fallo de script. | Cada reproductor se arranca a sí mismo, y sólo si sigue siendo el actual. |

Tras el cambio: 0 y 0 en tres pasadas seguidas. En el registro sólo quedan los avisos de
cierre del motor en modo sin pantalla.

### Lo que no se ha hecho: retirar `WeaponFusion`

En §53 se dijo que no lo usaba nada. El juego no lo usa, pero tiene su propia batería de
16 pruebas (`tests/test_weapon_fusion.gd`), y con él van `WeaponInventory` y
`WeaponUpgrade`. Retirarlo bajaría el número de pruebas, así que se deja a decisión del
usuario.

### Una comprobación de humo inestable

«Muro de escudo hace daño» falló en 1 de 3 pasadas (el limo, a 3,25 m): el estallido
golpea un círculo delante del héroe al cuarto de segundo y un limo que saltaba justo
entonces quedaba fuera. Es el mismo caso que ya se había resuelto para el Salto del Juicio
y la Tormenta arcana: el enemigo se queda quieto hasta el golpe. Ahora también con los
estallidos (`BurstSkill`). La comprobación sigue exigiendo que la habilidad haga daño.
Después del cambio, 3 pasadas de 3 limpias.

### Pruebas

- Unitarias 497 de 497 (3 nuevas de la venta rápida; una antigua actualizada: el anillo
  con pasiva, única copia, ya no se vende).
- Humo 825 de 825 (3 nuevas: la venta rápida y su nota, la guía de fusión con sus cuatro
  huecos y las dos músicas pedidas a la vez).
- Inspeccionado: el panel de venta rápida, en captura. Sin jugar a mano ni en Android.

## 55. El oro de la región 1, medido (aprobado por el usuario)

No había ninguna cifra de cuánto oro da la región ni de en qué se va. `tools/region/
gold_budget.gd` recorre los mismos enemigos que `XpBudget` (comprueba que su experiencia
coincide: diferencia 0), tira el botín con las reglas del juego (`LootRoll`,
`RegionChest`) en 400 partidas y da la media. No se ha cambiado ningún precio.

### Lo que entra

| Tramo | Nivel | Enemigos | Oro de enemigos | Oro de misiones | Piezas (C / PC / R / É) |
|---|---|---|---|---|---|
| Prólogo | 2 | 12 | 142 | 80 | 0,6 / 0,2 / 1,0 / 0 |
| Bosque y cueva | 6 | 108 | 1.085 | 1.150 | 4,9 / 8,7 / 1,7 / 0,1 |
| Templo y Rama | 9 | 62 | 1.007 | 500 | 3,0 / 3,2 / 2,2 / 0,2 |
| Cántaro y Raíces hondas | 10 | 14 | 142 | 0 | 0,6 / 1,7 / 0,1 / 0 |
| Secundarias y la Prueba | 10 | 20 | 224 | 560 | 0,6 / 4,1 / 0,3 / 0 |
| **Total** | 11 al acabar | 216 | 2.600 | 2.290 | 9,7 / 17,9 / 5,3 / 0,4 |

- **Cofres** (45 con botín: 14 comunes, 17 raros, 12 épicos, 2 legendarios; abriéndolos
  todos): 3.265 de oro y 31 piezas (26,8 Raras, 2,2 Épicas, 2 Legendarias).
- **Oro en mano al acabar: 8.155** (enemigos 2.600 + misiones 2.290 + cofres 3.265). Con
  las tres metas del Diario (600 + 1.000 + 1.500): **11.255**.
- **Mochila al acabar** (sin equipar ni vender nada): 64 piezas. Lo que sobra hasta Raras
  son 38 piezas, que la venta rápida paga a 2.854 de oro.
- **Lo que se repite**: una pasada por los campamentos del bosque (48 enemigos) da 377 de
  oro y 6,8 piezas; el Draco semanal, 900 de oro y una Épica.
- Fuera de la cuenta: las misiones `arena_bram` (150) y `r2_arrival` (90), las pociones
  compradas y lo que se pierde al morir (30 % de lo ganado en la incursión).

### En qué se va

| Gasto | Oro |
|---|---|
| Subir una pieza de armadura del nivel 1 al 10 (al 12) | 624 (965) |
| Subir un arma del nivel 1 al 10 (al 12) | 1.291 (2.130) |
| Subir las 8 ranuras del 1 al 10 (al 12) | 5.659 (8.885) |
| Fusión, por paso: Común / Poco común / Rara | 40 / 120 / 360 |
| Común → Épica (13 fusiones y 26 Comunes más) | 1.080 |
| Afinar un hueco de una Rara / Épica | 40 / 60 |
| Poción | 20 |
| Arma avanzada: fabricar / ascender a Épica | 800 / 600 |
| Pieza de conjunto avanzado: fabricar / ascender a Épica | 300 / 200 |

### Lo que dicen los números

1. **A la fusión no le falta oro: le faltan piezas.** Todo lo que el botín de una partida
   permite fundir cuesta unos 3.100 de oro (8 Épicas fundiendo Raras de tres en tres,
   2.880; y la fusión rápida, 261), contra 8.155 en mano. Los precios de fusión no hace
   falta tocarlos.
2. **El gasto grande es subir de nivel en la forja**: las 8 ranuras del 1 al 10 son 5.659.
   Pero el botín y los cofres salen ya al nivel del héroe, así que es opcional.
3. **Una partida da pocas Comunes y Poco comunes**: unas 10 y 18 (1,2 y 2,2 por ranura).
   Los enemigos normales sueltan pieza un 8 % de las veces; casi todo lo que cae viene de
   jefes de grupo (mínimo Poco común) y de cofres (Raras).
4. **Por eso la fusión rápida hace poco en una primera partida: 2,6 fusiones de media** al
   acabar la región. Y «subir de un toque» desde Común pide 26 Comunes de una ranura,
   cuando la región da entre 1 y 2. La cifra de §53 (29 fusiones) era con una mochila de 120
   piezas y el reparto base del botín (70/24/5/1 %): vale para quien repite campamentos
   (unas 18 pasadas por el bosque), no para lo que se lleva al acabar la historia.
5. **La calidad sube sobre todo por las Raras de los cofres**: 32 Raras en 8 ranuras dan
   8 Épicas a mano (360 de oro cada una). Eso ya lo hace la fusión normal.

### Lo que queda

- Es un modelo, no una partida: supone que se abren los 45 cofres y media pasada de más
  por los campamentos de cada tramo (lo mismo que `XpBudget`). Sin jugar a mano.
- No mide cuántas pociones se compran ni cuánto se pierde al morir.
- Si se quiere que la fusión rápida pese antes, la palanca es cuántas piezas Comunes y
  Poco comunes caen, no el precio. Es un cambio de equilibrio: no se toca sin decidirlo.


## 56. Lo que dice el juego al acabar el capítulo (textos elegidos por el usuario)

Al acabar el capítulo 1 el juego manda a las Dunas, donde de momento sólo está la llegada.
Tras hablar con Tamsa no quedaba nada que hacer allí y el objetivo de pantalla decía
«Explora las Dunas Doradas»; en la Plaza, «Prueba tus golpes en los muñecos»; y en el
Bosque, «Explora el bosque». Ninguno decía qué hacer. Se propusieron opciones y el usuario
eligió las recomendadas. No se toca la revelación (STORY.md §5) ni se promete una fecha.

### La última frase de Lumo en las Dunas

Al cerrar «El sol que se enfría» (`r2_arrival`), después de «Volveremos en cuanto el viento
lo permita. ¡Aguanta, Tamsa!», Lumo añade una frase: sólo lo que falte, por este orden
(`ChapterFinale.forest_reminder`, que `main.outro_of` añade a las frases de la misión).

| Falta | Frase |
|---|---|
| Calmar al Draco (`r1_dragon`) | «Mientras, en el Bosque aún nos necesitan: algo late bajo el templo.» |
| La Prueba de la Penumbra (`r1_dusk`) | «Mientras, en el Bosque aún queda Penumbra escondida, al suroeste del Claro.» |
| El Diario por debajo del 100 % | «Mientras, al Diario del Bosque aún le quedan páginas en blanco.» |
| Nada | No añade frase. |

### El objetivo de pantalla sin misión en curso

Sólo cambia con el capítulo 1 acabado; antes sigue como estaba (`main.idle_objective`).

| Lugar | Antes | Ahora |
|---|---|---|
| Dunas | «Explora las Dunas Doradas» | «Vuelve a la Plaza por el portal» |
| Plaza | «Prueba tus golpes en los muñecos» | «Elige destino en el altar de portales» |
| Bosque | «Explora el bosque» | «Diario del Bosque: 62 %» y debajo «premio al 75 %» |

- **Dunas**: mientras la región sea sólo la llegada (`WorldRegions.is_preview`, la misma
  condición que la nota del altar «De momento sólo se llega hasta la caravana»). Cuando se
  construya el capítulo 2 y se quite esa marca, vuelve sola a «Explora las Dunas Doradas».
- **Bosque**: la cifra es la del Diario (`RegionCompletion.percent_now`) y la meta, la
  siguiente de 50, 75 y 100 %. Con un premio alcanzado y sin recoger dice «premio por
  recoger»; al 100 % y todo recogido, «Diario del Bosque: completo». Se pone al día al
  abrir un cofre o encender una fogata, que no son pasos de misión: el objetivo se rehace
  al cambiar la historia, una vez por fotograma como mucho y sólo mientras enseña el Diario.
- En el recuadro va en dos líneas (cifra arriba, premio debajo). Para eso el recuadro del
  objetivo respeta ahora un salto de línea del texto; con el «·» de la propuesta, el punto
  quedaba colgando al final de la primera línea.
- Cueva y templo siguen con «Explora…».

Cuándo se ve: sólo sin ninguna misión en curso. Al acabar el capítulo empiezan solas la
llegada a las Dunas, «El latido bajo el templo» (en la aldea) y la Prueba de la Penumbra (al
salir de ella), y mientras haya una, el recuadro enseña su paso. El Diario aparece en el
Bosque cuando ya no queda ninguna.

### Lo que se deja como estaba

El cartel «Nuevo destino: las Dunas Doradas (altar de portales de la aldea)», la frase de
espera de Tamsa y la nota del altar sobre las Dunas.

### Pruebas

- Unitarias 499 de 499 (2 nuevas: las frases de Lumo según lo que falta; el texto del
  Diario, su cifra y sus dos líneas en el recuadro).
- Humo 835 de 835 (10 nuevas: la Plaza antes y después del capítulo; el Diario en el
  recuadro del Bosque, que se pone al día y cede ante una misión en curso; la frase de Lumo
  dentro de la conversación con Tamsa; el objetivo de las Dunas y el de la Plaza al volver).
  Sin errores de escena en el registro.
- Inspeccionado en captura: el recuadro del objetivo en la Plaza, el Bosque y las Dunas
  (`capture_place <lugar> --idle`, y `--dragon` en el Bosque). La frase de Lumo dentro de la
  caja de diálogo no se ha mirado en captura: es más corta que las de Tamsa, que ya caben.
- Sin jugar a mano ni en Android.

Sale en la **v0.99.13** como parche de contenido, junto con lo de §54 y §55 (no cambia nada
de la parte nativa: se aplica al volver a abrir el juego, sin reinstalar).
