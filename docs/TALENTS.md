# Sendas de talentos y diseño de habilidades por clase (v1.0)

Estado: **fase 1 construida y probada** (estados, bifurcación, pantalla de elección, regla del
golpe básico y forma de la primera habilidad de las diez sendas). **Fase 2 diseñada, sin
construir** (formas de las otras cuatro habilidades de cada arma y cumbres): llega con la región 2.

El resto del sistema de personaje (puntos, atributos, maestría, sets) está en
[CHARACTER.md](CHARACTER.md) §4.

## 1. Por qué

El árbol anterior tenía 14 nodos por rama y 10 eran «+% a una estadística». No había ninguna
decisión dentro de una rama, y en la región 1 (nivel 12, seis puntos) el jugador sólo veía
pasivos y, con el último punto, una habilidad. La «magia elemental» del bastón no tenía
elementos: los enemigos sólo conocían el aturdimiento.

Ahora **cada rama se bifurca en dos sendas** y el jugador sigue una. Una senda no da números: da
una **regla** que cambia el golpe básico y **formas** que transforman las habilidades del arma.

| Arma | Senda de arriba | Senda de abajo |
|---|---|---|
| Espada y escudo | **Baluarte** · aguanta y devuelve | **Juicio** · castiga cada error |
| Mandoble | **Furia** · cuanto peor, más fuerte | **Coloso** · rompe la armadura |
| Dagas | **Veneno** · acumula y detona | **Sombra** · esquiva y remata |
| Bastón | **Ascua** · quema y arrasa | **Escarcha** · frena y remata |
| Arco | **Halcón** · un blanco, un disparo | **Zarza** · domina el terreno |

Reglas del sistema:

- **Una senda por rama.** Con un nodo de una senda, los de la otra no se pueden aprender
  (`TalentTree.check_invest`). Cada arma elige la suya por separado.
- **Se cambia gratis en la Plaza**, reiniciando los talentos (el reinicio que ya existía).
- **La economía de puntos no cambia**: 42 puntos por rama, uno cada nivel par. Llenar una rama es
  el tronco más **una** senda (`TalentCatalog.path_max_ranks`).
- La senda vale **sólo con su arma puesta** (`TalentTree.active_senda(style)`).
- Lo que **no** se hace: resistencias elementales en los enemigos, tres o más sendas por arma,
  nodos híbridos de dos atributos y puntos de atributo por tramo de nivel.

## 2. Estados de los enemigos

Cuatro estados, cada uno con una sola función (`scripts/enemies/enemy_status.gd`). El nodo se
crea la primera vez que hace falta: un enemigo sin estados no lleva nada.

| Estado | Lo da | Qué hace | Tope y duración |
|---|---|---|---|
| **Quemadura** | Ascua | Daño cada 0,5 s: 25 % del daño del arma por segundo (como daño elemental) | No acumula: se renueva. 4 s |
| **Escarcha** | Escarcha | Frena un 12 % por carga. Con la tercera, **congela** 1,5 s | 3 cargas, 4 s |
| **Veneno** | Veneno | Daño cada 0,5 s: 7 % del daño del arma por segundo y por carga | 5 cargas, 5 s (cada carga renueva) |
| **Brecha** | Coloso | Recibe un 8 % más de daño de cada golpe del héroe, por carga | 3 cargas, 5 s |

- **Congelar** es un aturdimiento con su corona de hielo (`StatusFX.freeze`). Al descongelarse,
  las cargas no le vuelven a congelar durante 5 s: no se le puede tener parado siempre a base de
  golpes. En esa pausa se le sigue frenando, hasta dos cargas.
- **Las habilidades que congelan** (Nova de escarcha, Flecha helada y sus formas) no miran esa
  pausa: congelan siempre, como antes aturdían siempre.
- **Los jefes resisten a medias**: mitad de daño en el tiempo, de freno y de Brecha, y el doble
  de pausa entre congelaciones por cargas (10 s). El hielo les dura lo que su IA deja durar un
  aturdimiento (el Ciervo, un 60 %; Sylvaryn, la mitad).
- El daño de un estado entra sin coraza, sin empuje y sin interrumpir, con un número pequeño del
  color del estado. Los jefes lo limitan igual que un golpe (`BossGuard`, suelo de fase).
- Una baja por Quemadura o Veneno da su experiencia y su botín, pero **no** dispara los efectos
  «al matar» del equipo (no es un golpe del héroe).
- **Se ven** bajo la barra de vida del enemigo: un punto del color del estado por carga
  (`EnemyBarsOverlay._draw_status`). Naranja, azul claro, verde y dorado.
- «Nova de escarcha» y «Flecha helada», que ya decían que congelaban, ahora congelan de verdad
  (antes era un aturdimiento con otro nombre).

## 3. Forma del árbol

Siete columnas (umbral = puntos en la rama). La fila de arriba y la de abajo son los carriles de
las dos sendas; el tronco va por el centro. Lo genera `tools/progression/make_talents.gd`.

| Umbral | Arriba | Centro | Abajo |
|---|---|---|---|
| 0 | general (3) | pasivo (5) | general (3) |
| **3** | **regla de la senda A** (1) | primera **habilidad** (1) | **regla de la senda B** (1) |
| **5** | **forma** de esa habilidad en A (1) | pasivo (5) | **forma** en B (1) |
| 16 | pasivo, pide 30 del atributo principal (5) | variante de la inicial (1) | pasivo (2) |
| 22 | pasivo (3) | **ulti** (1) | general (2) |
| 28 | pasivo (3) | tercera **habilidad** (1) | |
| 34 | | pasivo cumbre, pide 60 del atributo (5) | |

Con una senda: 11 + 2 + 6 + 8 + 6 + 4 + 5 = **42**.

**El primer umbral baja de 5 a 3** (antes había bajado de 8 a 5). En la región 1 hay seis puntos
y tienen que dar para esto:

| Nivel | Punto | Lo normal |
|---|---|---|
| 2, 4, 6 | 1.º–3.º | Tres pasivos del tronco |
| 8 | 4.º | La primera habilidad del árbol, o la regla de una senda |
| 10 | 5.º | Lo otro: antes del Ciervo ya hay senda |
| 12 | 6.º | La forma de la habilidad: antes de Sylvaryn |

La forma pide la regla de su senda **y** la habilidad que transforma.

## 4. Las diez sendas

Leyenda: ✔ construido · ○ diseñado para la fase 2 (no existe en el juego).

Los números de las reglas son constantes de `scripts/player/senda_rules.gd`; las formas son
`SkillVariant` con `senda` y `base_skill` en `resources/progression/forms/`.

### Espada y escudo

Pasiva del arma: **Guardia** (25 % de bloquear un golpe de frente; además, +1 % de daño por
cada 4 puntos de defensa, hasta +50 %).

| | **Baluarte** — aguanta y devuelve | **Juicio** — castiga cada error |
|---|---|---|
| Regla ✔ | **Escudo espinoso.** +10 % de bloqueo. Cada bloqueo cura un 4 % de la vida y devuelve un golpe (×1,0 del arma) al atacante | **Sentencia.** Cada bloqueo carga el siguiente golpe básico (5 s): hace el doble. +25 % de daño a enemigos aturdidos |
| Muro de escudo ✔ | **Muro de espinas.** Dura 7 s (antes 5) y cada golpe recibido cuerpo a cuerpo vuelve contra quien lo dio (×0,8) | **Veredicto.** Golpe de escudo: ×1,3 (antes ×0,6), aturde 1,8 s (antes 0,9) y deja la Sentencia cargada. La guardia dura 3 s |
| Embestida ○ | **Embestida de púas.** Al chocar ganas un escudo que para el siguiente golpe | **Embestida del juez.** Aturde 1 s más y carga la Sentencia |
| Salto del Juicio ○ | **Caída del bastión.** Al caer provocas a los enemigos y recibes un 40 % menos de daño 4 s | **Martillo del juicio.** Aturde 2 s y hace un 50 % más a los ya aturdidos |
| Bastión ○ | **Bastión de espinas.** Lo que te golpea mientras dura recibe el doble de vuelta | **Tribunal.** Mientras dura, cada golpe de frente se bloquea y carga la Sentencia |
| Tajo giratorio ○ | **Giro del guardián.** Cada enemigo alcanzado te cura un 3 % de la vida | **Tajo de sentencia.** Gasta la Sentencia y la reparte entre todos los que alcanza |
| Cumbre ○ | **Inquebrantable.** Cada 60 s, un golpe mortal te deja con 1 de vida y bloqueas todo 2 s | **Última palabra.** La Sentencia guarda dos cargas y el golpe cargado aturde |

### Mandoble

Pasiva del arma: **Impulso** (+8 % de daño por golpe que acierta, hasta 4).

| | **Furia** — cuanto peor, más fuerte | **Coloso** — rompe la armadura |
|---|---|---|
| Regla ✔ | **Sed de sangre.** Más daño cuanta menos vida tienes: +6 % por cada 10 % que falta, hasta +30 % con la mitad. Bajo la mitad, los básicos curan un 5 % del daño que hacen | **Rompecorazas.** Cada golpe básico abre una Brecha (hasta 3, 5 s): +8 % de daño recibido por cada una |
| Tajo ascendente ✔ | **Tajo sangriento.** Ya no aturde: ×2,6 (antes ×2,0) y cura un 5 % de la vida por enemigo alcanzado (hasta 3) | **Tajo del coloso.** Franja de 6,5 × 3,4 m (antes 5 × 2,4), deja 3 Brechas de golpe. Preparación de 0,5 s (antes 0,35) |
| Golpe sísmico ○ | **Golpe sangriento.** Cuesta un 8 % de tu vida y pega un 40 % más | **Terremoto.** Cono más ancho y abre 2 Brechas |
| Tormenta de acero ○ | **Tormenta carmesí.** Cada golpe del giro te cura | **Molino de hierro.** Más radio y cada golpe renueva las Brechas |
| Hendidura del titán ○ | **Hendidura de ira.** +1 % de daño por cada 1 % de vida que te falta | **Hendidura del mundo.** Gasta las Brechas: +20 % de daño por cada una |
| Grito de guerra ○ | **Grito de sangre.** Ya no aturde; mientras dura, todos tus golpes roban vida | **Grito del coloso.** Abre 3 Brechas a todos y no te pueden interrumpir 4 s |
| Cumbre ○ | **Sin dolor.** Bajo el 30 % de vida recibes un 25 % menos de daño | **Demoledor.** Un enemigo con 3 Brechas pierde su coraza |

### Dagas

Pasiva del arma: **Puñalada** (+50 % de crítico por la espalda).

| | **Veneno** — acumula y detona | **Sombra** — esquiva y remata |
|---|---|---|
| Regla ✔ | **Hoja envenenada.** Cada golpe básico da una carga de Veneno (hasta 5). Una habilidad **detona** las cargas: un golpe aparte de ×0,4 del arma por carga (como mucho una detonación por segundo y enemigo) | **Golpe desde la sombra.** Tras rodar, el siguiente golpe básico (3 s) es crítico seguro y hace un 50 % más |
| Abanico de cuchillas ✔ | **Abanico ponzoñoso.** Detona y deja cargas nuevas en cada enemigo que atraviesa: 3 por cuchilla que le acierta, hasta el tope de 5 | **Abanico de sombras.** 3 cuchillas juntas (antes 5 abiertas), ×1,1 (antes ×0,7) y deja listo el golpe desde la sombra sin rodar |
| Danza de sombras ○ | **Danza ponzoñosa.** Cada tajo da una carga en vez de detonar | **Danza del acecho.** Acaba a la espalda del enemigo con el golpe listo |
| Ejecución ○ | **Golpe de gracia.** Detona y hace un 15 % más por carga gastada | **Ejecución furtiva.** Si empieza por la espalda, todas las puñaladas son críticas |
| Tormenta de cuchillas ○ | **Nube tóxica.** Deja una nube que envenena a quien la pisa | **Tormenta de sombras.** Invulnerable el primer segundo |
| Paso sombrío ○ | **Paso del áspid.** Deja un charco de veneno donde estabas | **Paso doble.** Dos usos seguidos |
| Cumbre ○ | **Epidemia.** Al morir un enemigo envenenado, sus cargas saltan al más cercano | **Sin rastro.** Un golpe desde la sombra que mata devuelve la esquiva |

### Bastón

Pasiva del arma: **Sobrecarga** (cada cuarto ataque, una nova).

| | **Ascua** — quema y arrasa | **Escarcha** — frena y remata |
|---|---|---|
| Regla ✔ | **Ascua viva.** Todos los golpes del bastón, básicos y de habilidad, dejan Quemadura | **Toque gélido.** Los golpes del bastón dan una carga de Escarcha (una cada 0,5 s por enemigo). +10 % de daño a enemigos enfriados y +30 % a congelados |
| Nova de escarcha ✔ | **Nova ígnea.** No congela: ×1,4 (antes ×1,0) y deja brasas 4 s (×0,25 cada 0,5 s) | **Nova glacial.** Radio de 5,5 m (antes 4,5) y congela 2,5 s (antes 1,5) |
| Esfera de Éter ○ | **Esfera de ascuas.** Estalla al final y prende el suelo | **Esfera de hielo.** Da 2 cargas a lo que toca |
| Tormenta arcana ○ | **Lluvia de fuego.** La zona sigue ardiendo 6 s | **Ventisca.** Al acabar, congela a todo lo que queda dentro |
| Rayo arcano ○ | **Rayo solar.** Cada golpe sube un 10 % la Quemadura | **Rayo gélido.** Contra un congelado, cada golpe es crítico |
| Destello ○ | **Estela de fuego.** Deja un rastro ardiendo | **Paso helado.** Congela 1 s a los que atraviesas |
| Cumbre ○ | **Combustión.** Un enemigo que muere ardiendo estalla y prende a los de al lado | **Cero absoluto.** Un congelado que muere se rompe: daño en área y una carga a los de alrededor |

### Arco

Pasiva del arma: **Lejanía** (más daño cuanto más lejos, hasta +35 % a 9 m).

| | **Halcón** — un blanco, un disparo | **Zarza** — domina el terreno |
|---|---|---|
| Regla ✔ | **Ojo de halcón.** Cada flecha básica seguida al mismo enemigo sube un 8 % todo tu daño contra él (hasta +40 % con 5). Otro enemigo, o 4 s sin disparar, lo reinicia | **Flechas de zarza.** Cada cuarta flecha básica estalla en espinas: ×0,6 del arma en 2,4 m y enraíza 0,8 s al que alcanzó |
| Flecha helada ✔ | **Flecha de halcón.** Ni estalla ni congela: atraviesa 16 m en línea, ×2,4 (antes ×1,4, físico en vez de elemental) y llena el Ojo sobre tu objetivo | **Flecha de zarza.** No congela: enraíza 1,2 s y deja un zarzal 4 s (2,6 m, ×0,3 cada 0,5 s) |
| Disparo perforante ○ | **Disparo certero.** No atraviesa: +60 % al primero, crítico seguro con el Ojo lleno | **Flecha rastrera.** Deja espinas en toda la línea |
| Lluvia de flechas ○ | **Andanada fija.** Todas las flechas caen sobre tu objetivo | **Lluvia de espinas.** La zona enraíza al caer y dura más |
| Flecha estelar ○ | **Flecha del cénit.** Más daño cuanto más lejos está el objetivo | **Flecha de raíces.** Enraíza a todo lo que atraviesa |
| Retirada ○ | **Paso de cazador.** No pierdes el Ojo y la siguiente flecha pega el doble | **Trampa de zarza.** La trampa es más grande y enraíza |
| Cumbre ○ | **Presa marcada.** Con el Ojo lleno, tus críticos al objetivo hacen un 30 % más | **Bosque vivo.** Los enemigos enraizados reciben un 25 % más de daño |

«Enraizar» es un aturdimiento corto con su propio texto: los jefes lo acortan como cualquier otro.

### Sinergias con los conjuntos avanzados del Bosque

Furia con Ceniza Viva (cura por debajo de media vida), Baluarte con Guardia de Asta y Sombra con
Acecho de Corteza. No están forzadas: cada conjunto funciona con las dos sendas de su clase.

## 5. Cómo se ve

- **Ficha › Talentos › resumen**: cada rama enseña sus dos sendas en su color, o la que sigues.
- **Árbol**: cada carril lleva una banda del color de su senda con su nombre. Al elegir una, la
  otra se apaga. Los nodos de senda llevan el rombo dorado de «desbloquea algo».
- **Elección de senda**: se abre con el botón «Elegir senda» de la cabecera o al tocar la regla
  de una senda sin haber elegido. Las dos sendas, una al lado de otra: lema, cómo se juega, su
  regla, su forma y lo que vendrá. Es la decisión de la rama y no se toma leyendo una sola.
- **En combate**: bajo las barras del héroe, el nombre de la senda en su color y las cargas de su
  regla si las tiene (Sentencia lista, golpe desde la sombra listo, flechas del Ojo de halcón,
  flechas que faltan para la de zarza). El botón de una habilidad transformada toma el color de
  su senda. Los estados, en puntos bajo la barra de cada enemigo.

## 6. Cómo está hecho

| Pieza | Dónde |
|---|---|
| Ficha de una senda | `SendaData` (`resources/progression/sendas/`), en `TalentCatalog.sendas` |
| Nodo de senda | `TalentData.senda` y `TalentData.unlocks_form` |
| Una senda por rama | `TalentTree.check_invest`, `chosen_senda`, `active_senda`, `active_form`, `sanitize` |
| Reglas | `SendaRules` (`Player.sendas`): las diez en un archivo, con sus constantes |
| Punto de entrada del daño | `PlayerCombat.deal_damage` pregunta `damage_multiplier` y `crit_bonus` y avisa con `on_hit` |
| Bloqueo, golpe recibido, esquiva, habilidad | `Player.receive_hit`, `_on_damaged` y las señales de `dodge` y `skills` |
| Formas | `SkillVariant` (`senda`, `base_skill`, claves `recurso:propiedad`); `PlayerSkill.get_skill` las aplica solas |
| Estados | `EnemyStatus` (hijo `Status` del enemigo), `Enemy.take_status_damage`, `PlayerCombat.apply_status` / `afflict` |
| Campos nuevos de habilidad | `WeaponSkill.status`, `status_stacks`, `freeze_time`, `rule_charge`; `BurstSkill.field_*`; `LineSkill.heal_per_hit`; `ProjectileData.status`, `freeze_time`, `stun_text`, `field_*` |
| Pantallas | `TalentsTab` (resumen, árbol, elección), `TalentTreeView` (carriles), `VitalsPanel._draw_senda` |

Para añadir una forma en la fase 2: una entrada en la senda del generador con las propiedades
que cambia, y su nodo en el carril. Si necesita un comportamiento nuevo, un campo en el tipo de
habilidad y un test.

## 7. Pruebas

- `tests/test_sendas.gd` (10 tests): forma del árbol, mismo coste de las dos sendas, una senda
  por rama, la región 1 llega a la forma, las formas no tocan la habilidad original, reparación
  de una partida con dos sendas.
- `tests/smoke_main.gd` › `_check_sendas`: en el juego de verdad, los cuatro estados sobre un
  muñeco (incluida la resistencia de un jefe), la regla de cada senda con golpes reales y la
  forma de cada una lanzada.
- `tools/balance/boss_duel.gd --sendas [--first] [--sap]`: cada clase contra un jefe sin senda
  y con cada una de las dos, con el mismo equipo y los mismos puntos. Contra el Ciervo, siempre
  con `--sap` (sin la savia el bot pelea contra la coraza de brasas). Con `--plain --kit`, las
  cinco clases sin talentos; con `training_dummy` como jefe, su daño por segundo. Resultados
  en `AUDIT_V1.md` §45 (los de §44 se midieron con un bot que no lanzaba la habilidad principal).
- `tools/preview/capture_place.gd -- plaza --level 12 --senda ID [--still]`: el héroe con esa
  senda contra dos muñecos, con la forma recién lanzada (o sólo los estados y el HUD).
