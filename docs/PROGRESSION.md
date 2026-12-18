# BRILLORIA — Diseño de progresión, orígenes y monetización

Estado: **propuesta de diseño** (diciembre 2026). Nada de esto está implementado todavía; el sistema
actual está en `CHARACTER.md` (héroe, atributos, talentos) y `WEAPONS.md` (armas y habilidades).

## 0. Principio rector

**Eres lo que llevas equipado.** Al final del juego, la mayor parte del poder viene del equipo y de
dominar el arma, no de la ficha del personaje. Cualquier héroe puede cambiar de rol en cualquier
momento cambiando de arma y equipo, al estilo de Monster Hunter. Las clases dan identidad, no
encierran en un estilo.

## 1. Referentes y qué tomamos de cada uno

| Juego | Tomamos | Evitamos |
|---|---|---|
| Monster Hunter (World/Wilds) | El arma define cómo juegas; el poder sale de cazar monstruos concretos y fabricar su equipo; habilidades de armadura combinables. | Cobrar por editar el personaje; avalancha de DLC (~354 $ en Wilds, acabó con rebaja de precio por malas reseñas). |
| Elden Ring / Souls | La clase inicial solo pesa al principio; notas de escalado del arma por atributo (S/A/B/C); rendimiento decreciente de los atributos. | — |
| Diablo IV | Progresión casi infinita de final de juego (Paragon); temporadas con una mecánica nueva; nodos que cambian reglas. | Rebalanceos constantes; sensación de empezar de cero cada temporada. |
| Last Epoch / Path of Exile | Las habilidades se especializan con el uso y desbloquean **variantes**; nodos clave que cambian reglas. | Complejidad excesiva para móvil. |
| Monster Hunter Now (móvil) | Gratuito con pase de temporada; eventos como motor de ingresos (un Carnaval subió ~151 %); tienda web. | Depender solo de eventos (el 2.º año ingresó un 31 % del 1.º). |
| Helldivers 2 | Pases que **no caducan**; moneda premium también ganable jugando. | — |

## 2. Reparto del poder (objetivo al final del juego)

| Fuente | Peso aprox. | Qué aporta |
|---|---|---|
| Equipo (arma + 7 ranuras de `GearSlot`) | ~50 % | Números grandes y habilidades de armadura combinables |
| Maestría de arma | ~20 % | Variantes de habilidades y pasivas por arma |
| Nivel + atributos | ~20 % | Base general |
| Talentos | ~10 % | Cambios de mecánica |
| Origen (clase) | ≤3 % | Sabor e identidad |

Estos pesos son la referencia para equilibrar: si una fuente se aleja mucho, hay que revisarla.

## 3. Orígenes (las clases)

> **Primera versión hecha (v0.12.0):** la clase es el aspecto elegido (`look`) y da +25 % de
> experiencia de maestría con su arma afín (`scripts/character/hero_origin.gd`). Se ve al elegir
> clase y como «AFÍN» en el Códice (sección Armas). El Explorador no tiene bonificación hasta que exista el
> arco. Falta: el campo `origin` separado del aspecto y los pequeños extras por clase.

Hoy los seis personajes KayKit (`HeroAppearance`) son solo aspecto, y un test lo garantiza. La
propuesta **separa dos datos** en el perfil:

- `look`: aspecto visual (sigue igual, no entra en fórmulas).
- `origin`: origen elegido al crear el héroe. Por defecto, el que corresponde al aspecto, pero se
  puede elegir otro.

Cada origen da una afinidad con un arma, sobre todo de **progresión**, no de poder:

- **+25 % de experiencia de maestría** con el arma afín. Todas se pueden dominar; la tuya, antes.
- Un pequeño extra con esa arma: +3–5 % de daño o una variante visual (estela con `slash_color`).

| Origen | Arma afín | Extra propuesto |
|---|---|---|
| Caballero | Espada y escudo | Guardia bloquea con algo más de probabilidad |
| Bárbaro | Mandoble | Impulso dura algo más |
| Pícara | Dagas dobles | Puñalada por la espalda algo más fuerte (la Sombra se unió a la Pícara en v0.37.0) |
| Arcanista | Bastón arcano | Sobrecarga algo más grande |
| Explorador | Arco (segunda tanda) | Por definir con el arco |

Cambios necesarios: campo `origin` en `CharacterProfile` con migración (las partidas antiguas toman
el origen de su `look`), una nueva fuente de modificadores `origin` en `CharacterStats`, y adaptar el
test que hoy comprueba que el aspecto no entra en fórmulas (debe seguir siendo cierto para `look`).

Decisión abierta: si el origen se puede cambiar más adelante (y a qué coste).

## 4. Maestría de arma (primera versión hecha en TASK 005; detalle en `docs/WEAPONS.md`)

> **Prompt 5 (diciembre de 2026):** la maestría **mejora, no desbloquea**: +5 % de daño y −3 % de
> recarga por nivel a todas las habilidades de su arma. Las variantes de abajo las abre ahora un
> nodo de talento de su rama. Lo que sigue es la propuesta original.

- Cada **tipo de arma** tiene su propio nivel de maestría, que sube al golpear y matar con ella.
- Los niveles desbloquean **variantes**, no solo números. Ejemplos:
  - Espada: Embestida que encadena una segunda carga.
  - Mandoble: Golpe sísmico que deja el suelo dañando unos segundos.
  - Dagas: Danza de sombras con una acometida extra.
  - Bastón: Esfera de Éter que se divide al terminar.
- Se elige una variante por habilidad: es parte de la build, no una mejora fija.
- Se guarda en el perfil por tipo de arma (independiente de la calidad o la fusión de cada arma).

## 4b. Ritmo de niveles (v0.48, prompt de combate)

- **Nivel máximo 80.** La experiencia sale de enemigos, misiones y jefes. Desde la v0.81.0 la
  curva va **por tramos** (`ProgressionConfig.xp_tiers`, ver docs/CHARACTER.md §3): 1–11 suave
  para la región 1, 12–29 y 30–79 más empinados.
- **La región 1** (prólogo, bosque y santuario) deja al héroe en el **nivel ~10–12**. La cuenta va
  en `test_region_one_takes_the_hero_to_level_10_to_12`: todas las misiones, los cuatro jefes,
  cada campamento una vez y cuatro pasadas más por el bosque. Las misiones y los jefes dan algo
  más del doble que antes, y los enemigos del bosque, un 40–60 % más.
- **Talentos**: 42 puntos en niveles clave, no en todos (cada 2 niveles, más 40 y 80).
  **Atributos**: 3 por nivel. Ya cumplían el prompt.
- **Muerte**: se pierde el 30 % del oro y de los materiales de la incursión (lo ganado desde que se
  salió de la Plaza), nunca equipo. Se vuelve a la última hoguera o, si no hay, a la Plaza.

## 5. Atributos

> **Hecho en v0.46.0:** cuatro atributos (Fuerza, Agilidad, Intelecto, Vitalidad), daño 80/20 por
> arma y tramos de rendimiento decreciente (ver `CHARACTER.md` §3). Siguen pendientes las ramas de
> talentos por arma, las habilidades desbloqueables y los sets (versiones siguientes).

Propuesta original (Fuerza, Agilidad y Espíritu, con tres cambios):

1. **Rendimiento decreciente** en `AttributeRules`: a partir de ~30 en un atributo, cada punto
   rinde menos. Hoy se puede llegar a 62 en uno solo (daño físico ×2,24).
2. **Notas de escalado por arma** visibles en la ficha (p. ej. Mandoble FUE A; Dagas AGI A / FUE C;
   Bastón ESP S). Las armas ya declaran su atributo: se trata de hacerlo explícito y ajustable en
   `WeaponData`.
3. **Configuraciones guardadas**: cada una guarda arma, equipo, reparto de atributos y talentos.
   Se cambia entre ellas gratis fuera del combate. Es la pieza que permite "ser lo que quieras"
   sin que los atributos te encierren en un rol. Reiniciar puntos sigue siendo gratis.

## 6. Talentos

> Hecho en v0.46.0 (sistema de personaje): una rama por arma con habilidades desbloqueables, nodos
> generales y nodos con requisito de atributo; ver `docs/CHARACTER.md` §4. Lo de abajo queda como ideas
> para nodos que cambien reglas.

Los 9 de antes eran porcentajes que apenas se notaban al jugar. Propuesta:

- Mantener algunos porcentajes como relleno entre nodos.
- En cada camino, **nodos clave que cambian reglas**. Ejemplos:
  - Ofensivo: los críticos devuelven energía.
  - Defensivo: rodar a través de un enemigo le hace un corte.
  - Místico: con la energía llena, el siguiente golpe hace daño elemental extra.
- Los talentos siguen siendo datos (`.tres`); los nodos que cambian reglas necesitarán ganchos en
  `PlayerCombat` / `PlayerDodge`, igual que las pasivas de arma.

## 7. Final del juego

- **Nivel de dominio** tras el nivel máximo, al estilo Paragon: cada nivel da un punto pequeño
  (+0,5 % en algo), para que siempre haya un avance aunque no cambie el equilibrio.
- El objetivo principal del final del juego es **cazar monstruos concretos para su equipo**.

## 8. Monetización (cuando el juego se abra al público)

**Nunca se vende:** poder, puntos de atributo o talento, experiencia de maestría, materiales de
fabricación ni ventajas en combate.

**Lo que gana quien paga:** identidad, colección y comodidad.

- **Pase de temporada** con dos pistas:
  - Gratuita: todo lo jugable (monstruos, armas, mecánica de la temporada).
  - Premium: cosméticos (aspectos de armas, estelas, imágenes residuales, efectos al rodar y al
    rematar, poses, marcos).
  - Incluye moneda premium **ganable** dentro del propio pase.
  - **No caduca**. Si alguna parte caduca, que sea solo la premium.
- **Temporadas** de 2–3 meses: un monstruo protagonista con su equipo, una mecánica nueva y eventos
  de tiempo limitado.
- **Comodidad moderada:** más configuraciones guardadas o más inventario, sin que sea obligatorio.
- **Siempre gratis:** cambiar el aspecto del personaje.

Contexto: en móvil, los jugadores de RPG valoran la progresión más que la media (43 % frente a
32 %), pero el mercado de RPG móvil está más duro que el de PC y consola.

## 9. Orden de implementación propuesto

1. Separar origen y aspecto, y añadir la afinidad.
2. Maestría de arma. ✅ Primera versión (TASK 005).
3. Configuraciones guardadas y rendimiento decreciente de los atributos.
4. Rehacer los talentos con nodos que cambian reglas.
5. Equipo con habilidades de armadura, cuando haya botín.
6. Nivel de dominio para el final del juego.
7. Monetización, al final y cuando haya jugadores.

## Fuentes

- GameRefinery, *Mobile game market review April 2026*: https://www.gamerefinery.com/mobile-game-market-review-april-2026/
- Mistplay, *RPG mobile game trends*: https://business.mistplay.com/resources/rpg-mobile-game-trends
- Sensor Tower, *Gaming deep dive: Action and Strategy*: https://sensortower.com/blog/gaming-deep-dive-action-and-strategy
- GamesRadar, DLC de Wilds solo cosmético: https://gamesradar.com/games/monster-hunter/monster-hunter-wilds-dlc-wont-include-any-pay-to-win-items-but-will-remain-cosmetic-only-as-always-in-the-action-rpg-series
- GamesRadar, 354 $ en DLC: https://www.gamesradar.com/games/action-rpg/adding-to-usd354-of-dlc-capcom-presses-emergency-bikini-button-again-and-lets-players-pay-to-have-a-sexy-shot-of-monster-hunter-wilds-smith-gemma-as-a-quest-complete-animation
- Push Square, ediciones de personaje de pago: https://www.pushsquare.com/news/2025/02/capcoms-crappy-microtransactions-are-back-in-monster-hunter-wilds-including-paid-character-edits
- Multiplayer.it, rebaja de precio de Wilds: https://multiplayer.it/notizie/capcom-riduce-il-prezzo-di-monster-hunter-wilds-per-contrastare-le-recensioni-negative.html
- PocketGamer.biz, MH Now en su 2.º aniversario: https://www.pocketgamer.biz/monster-hunter-now-celebrates-second-anniversary-and-271m-in-lifetime-player-spending
- PocketGamer.biz, MH Now en tres años: https://www.pocketgamer.biz/monster-hunter-now-makes-3369m-in-three-years-on-mobile/
- Icy Veins, Diablo IV Season 12 Paragon: https://www.icy-veins.com/d4/news/diablo-4-season-12-comes-with-major-paragon-buffs-and-qol-changes/
- DLCompare, Season of Reckoning: https://www.dlcompare.com/gaming-news/diablo-iv-lord-of-hatred-season-of-reckoning-elevates-the-experience-75539
- PC Gamer, los pases no deberían caducar: https://pcgamer.com/games/third-person-shooter/helldivers-2-and-marvel-rivals-convinced-me-battle-passes-should-never-expire
- Helldivers wiki, Warbonds: https://helldivers.wiki.gg/wiki/Warbonds
