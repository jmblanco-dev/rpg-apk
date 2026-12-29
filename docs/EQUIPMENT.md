# Equipamiento de BRILLORIA — diseño

Reglas acordadas para el equipo, las armas avanzadas, los conjuntos y la economía. Es la
referencia de todas las fases: si algo de aquí cambia, se cambia primero en este documento.

Estado: inventario (v0.13.0), paso 1 (bases, v0.14.0) y paso 2 (cartera y botín, v0.15.0) paso 3 (forja de Bram, v0.16.0) paso 4 (pasivas, v0.17.0) paso 5 (jefe y armas avanzadas, v0.18.0) paso 6 (conjuntos, v0.19.0) y paso 7 (gemas y cofres, v0.20.0) hechos; conjuntos avanzados del Bosque, dos conjuntos estándar más y el Arco de Hiedra, v1.0 (§7 y §7c). El resto, por fases (§11).

## 1. Principios

- **El azar está en qué objeto consigues, nunca en con qué números sale.** No hay estadísticas
  secundarias aleatorias: cada pieza tiene valores diseñados y el jugador elige su afinación.
- **Todo lo que mejora un objeto es determinista:** el jugador sabe qué necesita y qué obtendrá.
  Ninguna operación puede fallar ni estropear un objeto.
- **Sin farmeo interminable:** las regiones avanzadas y los jefes sueltan piezas ya Raras o
  Épicas; la fusión completa, no es la única vía.
- **Ninguna variante obligatoria** y ninguna calidad Mítica necesaria para la campaña.
- **Sin conexión y sin compras.** Las gemas se consiguen jugando; la monetización futura sería una
  capa aparte que no toque estas reglas.

## 2. Calidades

Una sola escala para todo (`WeaponQuality.Grade`): **Común, Poco común, Rara, Épica, Legendaria,
Mítica**.

| Calidad | Base (multiplicador) | Huecos de afinación | Pasiva (ranuras con pasiva) | Cuenta para conjuntos |
|---|---|---|---|---|
| Común | ×1,0 | 0 | — | No |
| Poco común | ×1,1 | 1 | — | No |
| Rara | ×1,2 | 2 | — | No |
| Épica | ×1,3 | 2 | Pasiva base | Sí |
| Legendaria | ×1,4 | 3 | Pasiva mejorada | Sí |
| Mítica | ×1,5 | 3 | Potencial máximo | Sí |

- **Calidad y nivel son independientes.** El nivel hace crecer las estadísticas base; la calidad
  da un poco más de base (+10 % por grado), huecos de afinación y, en algunas ranuras, la pasiva.
- **Fusión (v0.22.0):** tres objetos de la **misma ranura y la misma calidad**, del modelo que
  sea (antes tenían que ser idénticos: con tantos modelos era casi imposible reunirlos) → uno de
  la calidad siguiente. El jugador elige cuál es la **base**: el resultado conserva su modelo,
  conjunto y afinación, y el nivel más alto de los tres. Como material sólo sirven piezas de
  la mochila sin candado (lo puesto nunca; la base sí puede estar puesta). Es atómica: o sale
  el resultado o no se consume nada. Antes de confirmar se ven los tres objetos y el resultado.

## 2b. Calidad por región (v0.51.0)

Difícil al principio, como en otros ARPG: las Épicas son raras, las Legendarias de la región 1
sólo salen del jefe final y de un secreto escondido, y las Míticas no se consiguen en la región 1.
Un único tope, `GearForge.quality_cap(progreso)`, lo aplican la fusión, Ascender (armas
avanzadas), los cofres de gemas y `WeaponFusion`:

| Momento | Tope de la forja y los cofres |
|---|---|
| Región 1 en curso | Épica |
| Región 1 acabada (hito `chapter1_done`) | Legendaria |
| Región 2 acabada (`chapter2_done`, cuando exista) | Mítica |

Todas las fuentes de la región 1:

| Fuente | Qué da |
|---|---|
| Enemigos normales | 7-9 % pieza: Común 70 · Poco común 24 · Rara 5 · Épica 1 |
| Guardián de gel (jefe del prólogo) | Pieza Rara segura (rango de jefe) |
| Raíz Apagada (subjefe del bosque) | Pieza Rara segura (Poco común 80 · Rara 20, mínimo Rara) y, la primera vez, las **botas** del conjunto avanzado |
| Rey Limo (subjefe del templo) | Pieza Rara (1 % Épica) y, la primera vez, los **pantalones** del conjunto avanzado |
| Ciervo de Ceniza (jefe final) | Pieza Poco común 40 · Rara 45 · Épica 15, su cofre legendario (Colgante del Ciervo) y, la primera vez, el **arma avanzada** Épica y el **casco** del conjunto avanzado |
| Sylvaryn, el Draco de Musgo (semanal) | 10 Escamas, oro y una pieza Épica; la primera vez, el **anillo** del conjunto avanzado |
| Cofres comunes y raros | Oro, materiales; el raro, una pieza Común |
| Cofres épicos (puzzles, Rey Limo, cornisa) | Arma Rara (Épica el 10 %) y 1-2 fragmentos; el de la galería alta de la cueva, además, los **guantes** del conjunto avanzado, y el de la Prueba de la Penumbra, la **pechera** |
| Cofre de las 12 esquirlas | Anillo de las esquirlas, **Épico** |
| Gran secreto de la cueva | Semilla eterna, **Legendaria** (el cofre aparece al examinar el destello escondido) |
| Tienda: Aventurero / Mágico | Hasta Épica (nunca por encima del tope) |
| Tienda: Legendario | **Cerrado** hasta acabar la región 1 |
| Fusión | Hasta Épica |
| Ascender (armas y conjuntos avanzados) | Hasta Épica (ya salen en Épica: se ascienden al acabar la región) |
| Mejorar (nivel) | Hasta el nivel del héroe (sin cambio) |

## 3. Ranuras

Ocho: **Arma, Casco, Pechera, Guantes, Pantalones, Botas, Collar, Anillo** (`GearSlot`). Cada
pieza sólo entra en su ranura.

| Ranura | Estadísticas principales típicas | Afinación posible | Pasiva |
|---|---|---|---|
| Arma | Daño (por golpe) | Según el arma (v0.48, abajo) | Sí |
| Casco | Vida, defensa | Vida, defensa, Espíritu, energía | No |
| Pechera | Defensa, vida | Vida, defensa, reducción de daño, Vitalidad, regeneración de vida | No |
| Guantes | Daño físico, crítico | Crítico, daño crítico, velocidad de ataque, Fuerza | Sí |
| Pantalones | Vida, defensa | Vida, defensa, resistencia | No |
| Botas | Velocidad, resistencia | Velocidad, Agilidad, regeneración | No |
| Collar | Energía, daño mágico | Energía, daño mágico, potencia mágica, Intelecto, regeneración de maná | Sí |
| Anillo | Crítico o daño | Crítico, daño crítico, daño físico, Agilidad | Sí |

Sólo se usan estadísticas que ya tienen efecto en combate (`Stat`). Las nuevas (esquiva,
reducción de enfriamientos, resistencia a estados…) entran cuando exista lo que las usa.

## 4. Afinación (sustituye a las secundarias aleatorias)

**Armas (v0.48, prompt de combate):** cada estilo tiene seis opciones propias (`GearTuning.WEAPON_BY_STYLE`):

| Arma | Opciones |
|---|---|
| Espada y escudo | Daño físico, crítico, defensa, daño recibido, enfriamiento, daño rúnico |
| Mandoble | Daño físico, daño crítico, impacto, velocidad de ataque, vida, enfriamiento |
| Dagas | Daño físico, crítico, daño crítico, velocidad de ataque, coste de esquiva, velocidad |
| Bastón | Daño mágico, potencia mágica, maná, coste de maná, enfriamiento, crítico |
| Arco | Daño físico, crítico, daño crítico, velocidad de ataque, daño rúnico, velocidad |

Lo que un arma ya tuviera afinado con la lista común anterior se conserva, pero ya no se ofrece.

- Cada pieza tiene tantos **huecos** como marque su calidad (§2).
- En la **forja de Bram** el jugador elige qué estadística va en cada hueco, de la lista de su
  ranura (§3). Paga oro y materiales. El valor es **fijo** según la estadística y la calidad: no
  hay rangos ni tiradas.
- Se puede **volver a afinar** cuando se quiera, pagando de nuevo. No hay límite de intentos y lo
  que ya tiene la pieza no se pierde hasta que lo cambias.
- No se repite una estadística en dos huecos de la misma pieza.

## 5. Pasivas

- Sólo en **Arma, Guantes, Collar y Anillo**: como mucho cuatro efectos automáticos a la vez,
  legibles en combate.
- Épica desbloquea la pasiva base; Legendaria la mejora o le añade un efecto del mismo tema;
  Mítica, su potencial máximo. Nunca un efecto nuevo sin relación.
- Cada pasiva: id, nombre, descripción, condición (golpe, crítico, esquiva, derrota, daño
  recibido…), efecto, duración, probabilidad, enfriamiento y reglas de acumulación. Todo en datos.
- Prohibidos los bucles (energía que da energía, escudo que genera escudo…): cada pasiva tiene
  enfriamiento o tope, y una pasiva no dispara a otra.
- **Implementado (v0.17.0):** `GearPassive` (datos, tres valores: Épica / Legendaria / Mítica),
  `GearPassiveCatalog` (generado con `tools/items/make_passives.gd`) y `GearPassiveRunner` en el
  jugador. Efectos: subida temporal de una estadística (fuente `gear_passives` de
  `CharacterStats`), curación (fracción de la vida máxima) o energía. Ninguna hace daño, así que
  no pueden encadenarse. Quitar y volver a poner la pieza no reinicia el enfriamiento.

| Pieza | Pasiva | Cuándo | Efecto (Épica → Mítica) | Enfr. |
|---|---|---|---|---|
| Espada y escudo | Bastión | Al recibir daño | +6 → +12 Defensa, 4-6 s | 10 → 8 s |
| Mandoble | Sed de sangre | Al derrotar | Cura 4 → 8 % de la vida | 3 → 2 s |
| Dagas | Filo veloz | Al hacer un crítico | +10 → +20 % vel. de ataque, 3-3,5 s | 6 → 4 s |
| Bastón | Eco arcano | Al golpear (15 → 25 %) | +6 → +12 de energía | 2 s |
| Arco | Paso atrás | Al esquivar | +6 → +12 % daño físico, 3-3,5 s | 6 → 5 s |
| Guantes de cuero | Puño firme | Al golpear (20 → 25 %) | +6 → +12 % daño físico, 4-5 s | 8 → 6 s |
| Guantes de duelista | Contraataque | Al esquivar | +15 → +30 % crítico, 2,5-3 s | 5 → 4 s |
| Amuleto de luz | Luz serena | Al recibir daño | Cura 5 → 10 % de la vida | 15 → 11 s |
| Amuleto solar | Llamarada | Al usar una habilidad | +8 → +16 % daño mágico, 5-6 s | 8 → 6 s |
| Anillo de cobre | Paso ligero | Al derrotar | +0,5 → +1 velocidad, 3-4 s | 4 → 3 s |
| Anillo de ascuas | Brasa | Al hacer un crítico | +10 → +20 % daño crítico, 4-5 s | 3 → 2,5 s |

## 6. Armas estándar y avanzadas

- **Estándar:** las habituales. Botín, misiones, cofres, fabricación. Cualquier calidad. Útiles
  toda la campaña gracias al nivel (se pueden subir con oro hasta el nivel del héroe).
- **Avanzadas:** nombre, aspecto, números y habilidad propios. Son **variantes de los tipos que ya
  existen** (espada y escudo, mandoble, dagas, bastón y arco): un tipo nuevo, como
  la lanza, sería un proyecto aparte (golpes, animaciones, maestría).
- Se consiguen **siempre en Épica**, con la habilidad ya activa, de una **fuente concreta**: la
  primera victoria contra un jefe, un cofre especial, una mazmorra o un secreto. El juego registra
  que ya se entregó y no se repite.
- **Mejora sin duplicados**, en la forja de Bram:
  - Cada victoria posterior contra su jefe da un material propio en cantidad fija (p. ej.
    «Ascua del Fénix», 3 por victoria).
  - Épica → Legendaria: ascuas + oro. Legendaria → Mítica: más ascuas + un núcleo de la versión
    difícil del jefe o de su mazmorra.
  - Con el material de una región, Bram puede fabricar otra arma avanzada **de esa región a
    elección**.
  - Los cofres pueden dar un **fragmento comodín** en poca cantidad, para acelerar; nunca son la
    única vía.
- **Implementado (v0.18.0; jefe y draco desde v0.82.0):**
  - Las armas avanzadas son de una región (`WeaponData.advanced`, `region`, `essence_id`). Las
    del Bosque: Égida de Asta, Hoja de Ceniza Viva, Colmillos de Corteza, Báculo de Savia y,
    desde v1.0, el Arco de Hiedra (las cinco clases tienen la suya).
    Daño base ×1,35 frente a su tipo y su propia pasiva fuerte (Coraza de asta, Furia de
    ceniza, Frenesí de corteza, Marea de savia, Latigazo de hiedra: al esquivar, +12 → +24 %
    de daño físico durante 3-3,5 s). No salen como botín ni se fusionan. En el
    Códice (maestría) cuentan como su tipo.
  - **Primera victoria contra el jefe del templo** (Ciervo de Ceniza): la avanzada Épica del
    estilo afín a la clase (si no tiene, la del arma que lleva), aunque la mochila esté llena
    (`BossRewards`, victorias en `profile.boss_kills`).
  - **La esencia sale del Draco semanal de la región** (`WeeklyBoss`): 10 **Escamas de
    Sylvaryn** por semana (6 hasta v0.99.9; subió al repartirse entre el arma y las piezas
    del conjunto avanzado), con 900 de oro y una pieza Épica (25 % Legendaria) de vida o
    regeneración. Se reinicia el lunes a las 00:00, hora local; las demás victorias son
    práctica sin botín. Se abre al vencer al jefe del templo.
  - Forja: **Ascender** Épica→Legendaria 12 esencias + 600 oro; Legendaria→Mítica 24 + 1500
    (el núcleo de la versión difícil llegará con las mazmorras). **Fabricar** otra de la región:
    20 esencias + 800 oro, Épica, sólo tras vencer a su jefe. Los fragmentos comodín sirven
    de esencia.
  - Generado con `tools/items/make_advanced.gd` (sólo crea las que faltan; `--all` las rehace
    y pisa los ajustes hechos a mano) y `make_passives.gd`. `make_loot.gd` no hace falta para
    un arma nueva y reescribe los cofres de la tienda: tras usarlo, revisar
    `resources/economy/`.
- La habilidad evoluciona: Épica (base), Legendaria (mejora + efecto complementario), Mítica
  (potencial máximo + modificación exclusiva). Con probabilidades, duraciones, enfriamientos y
  acumulaciones controlados.

## 7. Conjuntos

- Bonificaciones con **2, 4 y 6 piezas** equipadas del conjunto.
- Sólo cuentan piezas **Épicas o superiores**; se pueden mezclar calidades.
- El de 6 piezas **sólo pide las 6 piezas** (no depende del arma). Hay 7 ranuras de armadura y
  accesorios, así que siempre queda una libre para combinar. El **efecto** de los conjuntos
  avanzados (§7c) es aparte: ése sí pide el arma de su clase.
- Se recalculan al equipar o quitar; nunca se suman dos veces. Variedad de estilos: defensa,
  magia, recuperación, velocidad, elementos, no sólo daño.

- **Implementado (v0.19.0):** `GearSet` / `GearSetCatalog` (generados con
  `tools/items/make_armor.gd`), sumados en `HeroInventory.build_modifiers` (`set_counts`,
  `set_modifiers`). Las piezas de conjunto caen como botín como cualquier otra y no tienen pasiva:
  en guantes, collar y anillo se elige entre pasiva y conjunto.

| Conjunto | Piezas (libre) | 2 piezas | 4 piezas | 6 piezas |
|---|---|---|---|---|
| Guardián de piedra | Casco, pechera, guantes, pantalones, botas, collar (anillo) | +25 Vida | +8 Defensa | −10 % daño recibido, +40 Vida |
| Filo del duelista | Casco, pechera, guantes, pantalones, botas, anillo (collar) | +4 % crítico | +20 % daño crítico | +10 % vel. de ataque, +6 % crítico |
| Manto del eterista | Casco, pechera, pantalones, botas, collar, anillo (guantes) | +20 Energía | +12 % daño mágico | +15 % potencia mágica, +12 % daño mágico |
| Furia del berserker (v1.0) | Casco, pechera, guantes, pantalones, collar, anillo (botas) | +6 % daño físico | +30 Vida | +10 % daño físico, +20 % impacto |
| Paso del montaraz (v1.0) | Pechera, guantes, pantalones, botas, collar, anillo (casco) | +0,3 velocidad | +20 Aguante | +12 % vel. de ataque, +10 % daño físico |

Un conjunto estándar por clase (caballero, pícaro, mago, bárbaro y explorador), aunque
cualquiera puede llevar cualquiera. `tools/balance/set_report.gd` los compara: con las seis
piezas Épicas a nivel 10, el conjunto de cada clase vale entre 30 y 34 (ataque y aguante
sumados, ×100), y los avanzados entre 30 y 32 más su efecto. La excepción son los dos del
caballero desde que la Guardia convierte su defensa en daño (v1.0, `docs/WEAPONS.md`):
el Guardián de piedra le da +13 % de ataque y vale 41,6, y la Guardia de Asta, +10 % y
37,0. No se rebajan: esa cuenta da al aguante más peso del que tiene en una pelea, y con
el bot el caballero sigue siendo el más lento contra Sylvaryn (`AUDIT_V1.md` §46).

**Aspecto (v1.0):** las prendas de conjunto van a **dos tonos**: el tinte de la pieza y un
**ribete** (`ArmorData.trim`) que toma el cuero, las correas y la capa. Las piezas nuevas se
tiñen con su color exacto (`true_dye`: antes el tinte guardaba la luminosidad de la textura y
los claros salían oscuros). Detalle en `docs/ASSETS.md`.

## 7b. Equipo por región: estilos, no escalones (decidido en diciembre de 2026)

Referencia: Genshin Impact. Cada región nueva trae sus conjuntos, armas y materiales, pero un
conjunto nuevo no es más fuerte que uno viejo: es otro estilo, y los viejos siguen siendo buenos
si encajan con la build. La calidad máxima es la misma en todas partes; el poder lo marca el
nivel.

- **El poder lo dan el nivel y la calidad, nunca la región.** Las piezas ya salen al nivel del
  héroe y se suben con oro hasta él: un conjunto del Bosque a nivel 40 vale lo mismo que uno de
  fuego a nivel 40. Cualquier conjunto llega a Mítica.
- **Cada región aporta estilos** (sus conjuntos y su arma avanzada), con efectos que cambian la
  forma de jugar. Propuesta inicial: Bosque → vida y regeneración; Dunas → crítico; Picos →
  control (ralentizar, congelar); Tierras Ardientes → quemaduras y daño en área; Islas del Viento
  → velocidad y esquiva; Ocaso → equilibrio día/noche.
- **Volver a una región antigua** para completar su conjunto mítico es una elección de estilo, no
  un error: sus enemigos y su botín suben con el **nivel de mundo** (`docs/STORY.md` §6.2).
- **La sensación de progreso** viene de: nuevos estilos, el arma avanzada de cada jefe, la
  restauración visible de cada región, el nivel de mundo (enemigos más fuertes, más Épicas y
  Legendarias) y el núcleo mítico de la versión difícil de cada jefe.
- Los conjuntos estándar (Guardián de piedra, Filo del duelista, Manto del eterista, Furia del
  berserker, Paso del montaraz) se repartirán entre las primeras regiones cuando existan; hasta
  entonces caen como botín.

## 7c. Conjuntos avanzados (v1.0)

Un conjunto por clase y por región, como las armas avanzadas. Los del Bosque giran en torno a
**vida y regeneración** (§7b): no pegan más que un conjunto estándar, aguantan de otra manera.

| Conjunto | Arma | 2 piezas | 4 piezas | 6 piezas | Efecto con las 6 y su arma (Épica → Mítica) |
|---|---|---|---|---|---|
| Guardia de Asta | Espada y escudo | +30 Vida | +1 regen. de vida | −10 % daño recibido | **Savia de asta:** al bloquear cura 4 → 6 % de la vida (enfr. 8 → 6 s) |
| Ceniza Viva | Mandoble | +30 Vida | +12 % daño físico | +0,6 regen. de vida | **Brasa viva:** al golpear con menos del 50 % de vida cura 2 → 3 % (enfr. 2 s) |
| Acecho de Corteza | Dagas | +25 Vida | +6 % crítico | +24 % daño crítico | **Paso de corteza:** al esquivar cura 3 → 5 % (enfr. 6 → 5 s) |
| Manto de Savia | Bastón | +25 Vida | +12 % daño mágico | +0,6 regen. de maná, +8 % daño mágico | **Brote de savia:** al usar una habilidad cura 4 → 6 % (enfr. 8 → 6 s) |
| Senda del Musgo | Arco | +25 Vida | +10 % vel. de ataque | +8 % daño físico | **Rocío de musgo:** al golpear cura 1,5 → 2,5 % (enfr. 3 s) |

Las seis piezas son casco, pechera, guantes, pantalones, botas y anillo; el collar queda libre.

- **El efecto es lo que los distingue.** Las bonificaciones de 2, 4 y 6 piezas no dependen
  del arma; el efecto sí: sólo con las 6 piezas y un arma del tipo de su clase (la estándar
  vale). Su valor sigue a la calidad **más baja** de las seis piezas. Es una cura con
  enfriamiento, nunca daño: no se encadena con las pasivas (§5).
- **Se consiguen por zonas, una pieza por hito, siempre Épica y al nivel del héroe**
  (`SetRewards`). No caen como botín (`unique`) ni salen de cofres de gemas:

  | Pieza | Fuente (la primera vez) |
  |---|---|
  | Botas | Raíz Apagada (Ciénaga de raíces) |
  | Guantes | Cofre de la galería alta (Cueva de raíces) |
  | Pantalones | Rey Limo (Templo, piso 2) |
  | Casco | Ciervo de Ceniza (Templo, piso 3) |
  | Pechera | La Prueba de la Penumbra |
  | Anillo | Sylvaryn, el Draco de Musgo |

  Con la campaña de la región se llega a 4 piezas (la bonificación de 4); la quinta y la sexta
  son del contenido opcional, así que el efecto es el premio de completar el Bosque.
- **Qué conjunto toca:** el del arma que lleva el héroe al recibir la primera pieza (si no, el
  de su clase). Queda fijado para la región (`set_<región>` en la historia): las seis piezas
  son del mismo conjunto.
- **Forja de Bram**, con Escamas de Sylvaryn (10 por semana) y tras vencer al jefe del templo:
  - **Ascender** una pieza: Épica → Legendaria, 4 escamas + 200 de oro; Legendaria → Mítica,
    8 + 500 (el conjunto entero a Legendaria: 24 escamas; el arma, 12).
  - **Fabricar** una pieza de cualquier conjunto avanzado de la región (otra clase, o una
    propia que se vendió): 6 escamas + 300 de oro, Épica.
  - Los fragmentos comodín sirven de esencia, como en las armas.
- **Dónde se ve:** el aviso al recibir la pieza («Guardia de Asta · 3/6») ofrece equiparla; la
  pestaña de equipo y el Códice muestran el efecto (encendido sólo si está activo) y de dónde
  sale cada pieza, con las ya conseguidas marcadas.
- **Aspecto:** además de los dos tonos, el ribete **brilla** (`ArmorData.glow`), el casco y la
  pechera llevan un **adorno** hecho en Sculta (`ArmorData.ornament`: cornamenta, cuernos de
  brasa, cresta de hojas, corona de ámbar, plumas) y con las seis piezas el héroe pisa un
  **aura** del color del conjunto. Detalle en `docs/ASSETS.md`.
- **Implementado:** `GearSet` (`advanced`, `region`, `essence_id`, `style`, `effect`),
  `SetRewards`, `GearPassive` (disparador BLOCK y `below_health`), `GearPassiveRunner`
  (efectos de conjunto), `GearForge` (`SET_ASCEND_COST`, `SET_CRAFT_COST`, `craft_piece`).
  Datos en `tools/items/make_armor.gd` (`ADVANCED_SETS`, `WEAR`). Pruebas en
  `tests/test_advanced_sets.gd`.

## 8. Economía

- **Oro:** moneda habitual (subir nivel, afinar, fabricar). Cuánto da la región 1 y en qué
  se va, medido: `tools/region/gold_budget.gd` y `docs/AUDIT_V1.md` §55 (unos 8.150 de oro
  en mano al acabar, 11.250 con las metas del Diario).
- **Materiales:** de monstruos y regiones; las ascuas y núcleos de las armas avanzadas.
- **Gemas:** escasas. Sólo jugando (logros, exploración y secretos, eventos). Se gastan en
  cofres. Todo cobro y pago pasa por un único punto (la cartera), separado de cualquier pago real.
- No hay compras, anuncios, SDK de pago, pantallas de compra ni botones que lo aparenten.
- **Botín (v0.15.0):** cada enemigo tiene su tabla: oro, sus materiales (Gel de limo, Polvo de
  esporas) y, a veces, Mineral de hierro; un 7-9 % de las veces una pieza al nivel del héroe
  (Común 70 %, Poco común 24 %, Rara 5 %, Épica 1 %). Subjefes: ×3 oro, 45 % de pieza Poco común
  o mejor. Jefes: ×10 oro, pieza Rara o mejor segura. Se recoge al momento y siempre entra en
  la mochila (no tiene límite).
- **Mochila sin límite (v0.24.0):** filtros por ranura, orden y venta rápida a mano (hasta
  Comunes / Poco comunes / Raras). **v1.0:** vende lo que «sobra» con la misma regla que la
  forja (`GearSpares`, §10b): no toca lo puesto, lo afinado, lo avanzado, lo que tiene
  candado, lo que usa un Set guardado ni la mejor copia de cada arma, pieza de conjunto o
  pieza con pasiva; las copias repetidas sí las vende, y el panel dice cuántas piezas se
  quedan y por qué. Antes no vendía ninguna pieza de conjunto (sus repetidas se acumulaban)
  y sí cualquier arma o pieza con pasiva, aunque fuera la única. Antes había un tope de 30 y
  lo que no cabía se vendía. **v0.51.0:** se quitó la
  venta al recoger (vendía sin avisar y salía como «Mochila llena»); el formato 10 del
  guardado borra la preferencia y Lumo avisa una vez a quien la tenía puesta.
- **Vender:** sólo desde la mochila (lo puesto no). Valor = (5 + 3 × (nivel − 1)) × 1/2/4/8/16/32
  según la calidad. Las Épicas o mejores piden confirmación; también las que usa un Set
  guardado, diciendo cuál.
- **Candado (v1.0):** un botón junto a «Vender» guarda la pieza elegida (puesta o de la
  mochila): no se vende ni se gasta como material hasta quitárselo. Se puede seguir
  llevando, mejorando y usando de base. Se ve en la casilla y se guarda con la pieza
  (`GearItem.locked`, clave `lk`).

## 9. Cofres

- Aventurero, Mágico y Legendario: coste en gemas, tabla de recompensas, probabilidades,
  calidades mínima y máxima, categorías y reglas de duplicados. Todo en datos.
- Las probabilidades se ven antes de abrir. **Garantía:** tras varias aperturas sin una
  recompensa alta, la siguiente la asegura.
- Transaccional: no se cobra si falla, el resultado se guarda antes de mostrarse y reiniciar la
  app no cambia el resultado (la semilla siguiente está guardada). Un guardado editado a mano no
  se puede impedir en un juego sin conexión.
- Las armas avanzadas no salen en cualquier cofre: sólo en los asignados como su fuente.

- **Implementado (v0.20.0):** la sección **Tienda** del menú del juego abre los cofres (sólo con
  gemas; nada se compra con dinero real). `ChestData` / `ChestCatalog` (generados con `tools/items/make_loot.gd`),
  `ChestOpening` (transaccional: comprueba gemas y sitio antes de cobrar; semilla guardada en
  `profile.chests`, que avanza tras cada apertura; garantía por cofre) y `ChestScreen`.

| Cofre | Gemas | Contenido | Garantía |
|---|---|---|---|
| Aventurero | 10 | 70 % pieza (Poco común 70 · Rara 28 · Épica 2), si no oro y materiales | Rara o mejor en 6 |
| Mágico | 30 | 85 % pieza (Rara 75 · Épica 25); 10 % +1 fragmento comodín | Épica o mejor en 8 |
| Legendario | 80 | Siempre pieza (Épica 85 · Legendaria 15); 30 % +2 fragmentos. **Cerrado hasta acabar la región 1** (v0.51.0) | Legendaria o mejor en 6 |

- **Gemas (por ahora):** sólo de **logros** (de momento, vencer por primera vez a cada jefe: +20)
  y de **secretos** descubiertos (tres destellos escondidos en la arena, +10 cada uno). Cada uno
  se cobra una sola vez (`profile.gem_awards`). Más logros y fuentes se definirán después
  (`GemRewards.ACHIEVEMENTS` / `SECRETS`). `SecretSpot`.
- **Cofre del tesoro:** el jefe deja uno al caer (botón de interacción): oro, materiales y a veces
  un fragmento comodín. No da gemas. `TreasureChest`.
- La garantía de cada cofre (calidad y número de aperturas) es un dato del cofre
  (`pity_quality`, `pity_after`).
- **Fragmento comodín:** cubre la esencia que falte al Ascender o Fabricar armas avanzadas (nunca
  sustituye al jefe: la primera arma sólo sale de su victoria). Ningún cofre da armas avanzadas.
- Guardado: `chests` y `gem_awards` en el perfil.

- **Iconos (v0.23.0):** `ItemIcon` dibuja cada pieza con su forma (`ArmorData.icon_shape`) y su
  material (`icon_material`); la calidad, en el marco. `icon` (imagen) tiene prioridad.

## 10. Arquitectura

Se amplía lo que ya existe en lugar de crear una capa de servicios paralela:

| Pieza | Responsable |
|---|---|
| Definiciones | `WeaponData` (armas) y `ArmorData` (armadura y accesorios), en `resources/` |
| Objeto concreto | `GearItem` (id, calidad, nivel, afinación, uid) |
| Mochila y equipo puesto | `HeroInventory`, dentro de `CharacterProgression` |
| Estadísticas | `CharacterStats`, fuente `equipment` (no se calculan en otro sitio) |
| Reglas de calidad | `WeaponQuality` (multiplicador, huecos) y `GearTuning` (qué se puede afinar) |
| Forja (nivel, fusión, afinación) | `GearForge` (reglas, cobra por `Wallet`) y `ForgeScreen`; el yunque es un `Interactable` de la arena. `WeaponUpgrade`/`WeaponFusion` quedan sólo para `WeaponInstance` sueltas |
| Qué piezas sobran | `GearSpares`: la única definición; la usan la fusión rápida, «subir de un toque», el material que la forja propone a mano y la venta rápida |
| Fusión en bloque | `QuickFusion` (planes: no cambian nada hasta `run`) y `QuickFusionPanel` (enseña el plan y lo confirma) |
| Cartera (oro, materiales, gemas) | `Wallet` (en `CharacterProgression`); `Wallet.Cost` + `pay()` cobra todo o nada |
| Botín | `LootTable` por enemigo (`EnemyData.loot`) y `LootRoll`; se entrega con `collect_loot()` |
| Pasivas | `GearPassive`, `GearPassiveCatalog`, `GearPassiveRunner` (en `Player`) |
| Conjuntos, cofres | Pasos 6 y 7 |
| Cómo se ve puesto | `Wardrobe` (aspecto de cada prenda: piezas KayKit por zona, tinte propio) y `HeroModel.apply_outfit`. La calidad no cambia el color |

## 10b. Forja de Bram (v0.16.0)

Junto al yunque de la arena (plaza, lado norte) aparece el botón «Forja de Bram». Se elige
cualquier pieza, puesta o de la mochila:

- **Mejorar:** +1 nivel, como mucho hasta el nivel del héroe (y 30). Armas: el coste de cada arma
  (`base_upgrade_gold` × `gold_growth`^(nivel−1) y su material). Armadura y accesorios:
  30 × 1,2^(nivel−1) de oro y 1 + (nivel−1)/2 de Mineral de hierro.
- **Fusionar:** la pieza elegida es la base; las otras dos, de la misma ranura y calidad, salen
  de la mochila. Por defecto se proponen las que menos se pierden (menor nivel, menos afinadas,
  fuera de conjunto); las que sirven se marcan en naranja y se cambian tocándolas («USAR»). La base sube de calidad, conserva su afinación,
  gana los huecos nuevos y se queda con el nivel más alto. Oro: 40 / 120 / 360 / 1000 / 3000
  según la calidad de partida. Si la base está puesta, sigue puesta.
- **Afinar:** se elige el hueco y la estadística (sólo las de su ranura, sin repetir). Oro =
  20 × calidad; material = calidad (1-5): Polvo de esporas para lo mágico (daño mágico, potencia
  mágica, Espíritu, energía) y Gel de limo para lo demás. Volver a afinar cuesta lo mismo; no hay
  límite.

Todo cobra con `Wallet.pay` (todo o nada) y, si algo falla, no se toca nada.

### Fusión rápida y «subir de un toque» (v1.0)

Reunir material para una Épica son hasta 13 fusiones por pieza (26 Comunes). Dos botones
las hacen de un toque, al mismo precio que a mano y enseñando antes qué se gasta:

- **Fusión rápida** (bajo la lista de piezas; dice cuántas fusiones hay): funde de tres en
  tres lo que sobra de cada ranura, de Común a Poco común y de ahí a Rara (o sólo las
  Comunes). **No hace Épicas**: en Épica el modelo decide el conjunto y la pasiva, y eso lo
  elige el jugador. La base de cada trío es una pieza sin nombre, para que el resultado
  siga sirviendo de material. Si no llega el oro, hace las que pueda y lo dice.
- **Subir hasta Épica de un toque** (en «Fusionar», con la pieza elegida, cuando hace
  falta más de una fusión): sube esa pieza con lo que sobra de su ranura y fabrica por el
  camino el material intermedio. Si no alcanza para Épica, llega hasta donde pueda y lo
  dice. Con el oro es todo o nada.

**Qué sobra** (`GearSpares`). La fusión admite cualquier pieza de la misma ranura y
calidad, así que un automatismo se comería lo que el jugador guarda. No sobra, y por
tanto ninguno de los dos botones lo gasta:

| No se toca | Por qué |
|---|---|
| Lo puesto | Nunca es material |
| Lo que tiene candado | Lo decide el jugador (§8) |
| Lo que usa un Set guardado | Ese set se quedaría sin la pieza |
| Lo afinado | Lleva oro y material invertidos |
| La mejor copia de cada arma, pieza de conjunto o pieza con pasiva | Es la base que luego se sube. Lo puesto cuenta: si ya lleva ese casco en Épica, el Común de la mochila sí sobra |

Al subir una pieza, las demás copias de su mismo modelo sí sobran (la base queda por
encima de todas). El panel dice cuántas piezas no se tocan y por qué.

**A mano** todo sigue igual, con dos cambios: el material que se propone sale primero de
lo que sobra, y una pieza de un Set guardado no se propone nunca (se puede elegir
tocándola: va marcada «SET» y avisa de qué set es). Las que tienen candado no se pueden
elegir.

## 11. Orden de trabajo

0. Este documento.
1. **Bases:** 8 ranuras, calidad Mítica, multiplicador +10 % por grado, nivel de objeto, huecos de
   afinación (aún vacíos). → v0.14.0
2. Cartera (oro y materiales) y botín de enemigos (sustituye al suministro de prueba).
3. Forja de Bram: subir nivel, fusión, afinación.
4. Pasivas conectadas al combate.
5. Primera arma avanzada con su jefe, ascuas y evolución.
6. Conjuntos.
7. Gemas y cofres.
