# PROJECT AETHER — Armas y habilidades

Si las armas solo cambiaran números, se sentirían iguales. Cada arma se diferencia en **cinco ejes**,
y cualquier héroe puede usar cualquier arma (sin clases):

1. **Forma del ataque básico** (botón de ataque, mantener para encadenar): alcance, arco, cadencia y un combo de 3 golpes con un **remate** distinto.
2. **Movilidad al atacar**: plantarse (mandoble) o atacar en movimiento (dagas).
3. **Pasiva del arma**: una mecánica que premia un estilo de juego.
4. **Dos habilidades** en arco sobre el botón de ataque (de izquierda a derecha: rodar, secundaria, principal):
   - **Secundaria**: enfriamiento corto, de uso frecuente (teclado `E`, mando X).
   - **Principal**: la fuerte, con enfriamiento largo (botón dorado; teclado `Q`/`R`, mando RB).
5. **Atributo que la potencia**: el reparto de puntos decide qué armas te sientan mejor.

## Primera tanda (implementada)

| Arma | Atributo | Ataque básico | Remate (3.er golpe) | Pasiva | Secundaria |
|---|---|---|---|---|---|
| **Espada y escudo** | Fuerza + Agilidad | 2,3 m · 150° · 1,75/s · 50 % de movilidad | **Estocada**: +0,8 m, 55°, ×1,7 y avance | **Guardia**: 25 % de probabilidad de bloquear por completo un golpe frontal (único bloqueo del juego, siempre pasivo). Además, la defensa suma daño: +1 % por cada 4 puntos, hasta +50 % (v1.0) | **Embestida** (6 s): carga de 4,5 m que golpea (×2,5; ×1,2 hasta la v1.0) y **aturde 1 s**. Interrumpe la preparación del salto de los slimes. Frente de energía y emblema de escudo al chocar (`ShieldBashFX`). |
| **Mandoble** | Fuerza | 2,8 m · 200° · 0,9/s · 25 % de movilidad | **Torbellino**: giro de 360°, ×1,5 | **Impulso**: +8 % de daño por ataque que acierta (máx. 4; 5 en el Hachón de brasa). Se pierde al esquivar o tras 2,5 s sin acertar. | **Golpe sísmico** (8 s): se planta y golpea el suelo; cono de 6 m y 75°, ×2,2 y gran retroceso. Se ve como grietas incandescentes con picos de roca (`GroundFissureFX`). |
| **Dagas dobles** | Agilidad | 1,6 m · 100° · 3,2/s · **sin penalización al moverte** | **Tajo cruzado**: 120°, ×1,6 | **Puñalada**: +50 % de crítico golpeando por la espalda | **Danza de sombras** (7 s): 3 acometidas invulnerables que atraviesan al enemigo más cercano (×1,3 por enemigo cruzado) y te dejan a su espalda. Recorrido morado y cortes en cruz (`ShadowDanceFX`). |
| **Bastón arcano** | Espíritu | **Proyectil** de 7 m que explota (1,2 m) · daño **mágico** · 1,25/s | **Triple descarga** (v0.64.0): tres orbes más grandes en abanico de 30°, ×0,85 cada uno | **Sobrecarga**: cada 4.º ataque libera una nova elemental de 3,5 m (×1,2) | **Esfera de Éter** (3 s, **30 de energía**): orbe lento que atraviesa y daña cada 0,3 s a todo lo que toca. Orbe con contorno, dos anillos que giran y brillitos detrás (`EtherOrbFX`). |

Sinergias buscadas:
- Dagas: la Danza te deja **a la espalda** del enemigo → la Puñalada convierte esos golpes en críticos.
- Espada: la Embestida corta el salto del slime durante su preparación (círculo rojo) → habilidad defensiva.
- Mandoble: plantarse acumula Impulso; esquivar lo pierde → decisión entre arriesgar y huir.
- Bastón: mantener distancia; la nova de Sobrecarga es la respuesta cuando te alcanzan.

### Habilidades principales

| Arma | Principal |
|---|---|
| Espada y escudo | **Salto del Juicio** (16 s): salta hasta 6 m hacia el objetivo (invulnerable) y cae con la espada: ×8 en 3,2 m (×3 hasta la v1.0) y aturde 1,5 s a todos. Marca dorada de caída y sello en el suelo (`JudgmentSealFX`). |
| Mandoble | **Tormenta de acero** (18 s): gira 2,4 s golpeando cada 0,25 s en 3 m (×0,7 por golpe, unos ×7 en total). Puedes moverte al 55 %. Se ve como un remolino continuo con viento en bucle (`WhirlwindFX`). |
| Dagas dobles | **Ejecución** (14 s): aparece a la espalda del objetivo (hasta 8 m) y le da 5 puñaladas ×1,1, invulnerable. Si a su espalda hay un muro o algo sólido, aparece a un lado (o delante) y nunca dentro ni al otro lado (`WorldQuery.can_stand`, v1.0). Doble daño si le queda menos del 35 % de vida. Necesita objetivo. Humo violeta al irse y al aparecer, marca de sombra bajo el objetivo que se cierra con la ráfaga, tajos sobre el objetivo y cruz final con onda; **en rojo** si está malherido. |
| Bastón arcano | **Tormenta arcana** (16 s, 55 de energía): 6 meteoros con aviso en el suelo caen sobre el grupo de enemigos más nutrido a menos de 11 m: uno sobre cada enemigo y el resto en espiral por esa zona (sin enemigos, delante del héroe) (×2,2 elemental en 1,7 m). El círculo de runas marca la zona; meteoros en forma de cometa (v0.66.0). |

### Series de golpes (v0.64.0)

Mantener el ataque encadena una serie de 3 golpes; cada uno tiene su animación y el tercero es
el remate (`WeaponData.finisher`, `AttackPattern`). Si pasan 1,3 s sin atacar, o si esquivas,
la serie vuelve a empezar.

| Arma | 1.º | 2.º | Remate |
|---|---|---|---|
| Espada y escudo | tajo diagonal | tajo horizontal | **Estocada** (clip de estocada a una mano) |
| Mandoble | tajo | hachazo | **Torbellino** |
| Dagas dobles | tajo con la **izquierda** | tajo con la **derecha** | **Tajo cruzado** con las dos (dos tajos que se cruzan) |
| Arco | disparo | disparo | **Flecha cargada**: tensa hasta atrás, flecha dorada que atraviesa, ×2 |
| Bastón | descarga | conjuro rápido | **Triple descarga**: lanza con todo el cuerpo tres orbes en abanico |

Los golpes de un brazo de las dagas (`HeroClips.DAGGER_LEFT` / `DAGGER_RIGHT`) salen del tajo
doble de KayKit: se muestrea el clip y el otro brazo se queda en guardia
(`HeroClips.ensure_variants`, al cargar la biblioteca). El tajo dibujado cambia de lado con la
mano (`CombatFX.slash(..., from_left)`). Los remates a distancia usan
`AttackPattern.projectiles`, `spread_degrees` y `projectile`.

### Rodar

Más lento y suave que la antigua esquiva: 3,6 m en 0,44 s, con arranque firme y frenada progresiva,
invulnerable durante todo el giro.

### Parpadeo del mago (v0.64.0)

Con el bastón la esquiva es un **parpadeo**: el mismo botón y la misma acción, pero el mago se
encoge en un destello violeta, desaparece y reaparece 4,4 m más allá en 0,16 s (invulnerable
todo el salto y un poco más). Cuesta **10 de maná** (v1.0; antes 15) (los talentos que abaratan la esquiva
también cuentan) y tarda **1,6 s** en volver (la voltereta, 0,3 s). Los muros lo frenan igual
que a la voltereta y acaba en seco. El mago no usa resistencia: su HUD sólo muestra la barra
de maná, más gruesa y con la marca del coste del parpadeo. El botón de esquivar se vuelve
violeta con un icono de salto (`PlayerDodge.uses_blink`, `PlayerAnimator._blink`).

### Arco (v0.46.0)

**Arco de cazador**: Agilidad 80 % · Intelecto 20 %, crítico por Agilidad. Flecha física de 10 m,
1,6/s, 75 % de movilidad al disparar. Pasiva **Lejanía**: hasta +35 % de daño según la distancia (normal
a 3 m o menos, máximo a 9 m). Estándar inicial **Disparo perforante** (6 s): flecha que atraviesa a
todos en línea (×2,2; al cargar marca la trayectoria en el suelo y deja una estela al soltar); variante de maestría 3 **Andanada perforante** (tres flechas en abanico). Ulti
inicial **Lluvia de flechas** (16 s): cae sobre el objetivo (×3,2 en 3,5 m) y aturde. Lo genera
`tools/items/make_bow.gd`; el modelo es procedural (`HeroModel._build_bow`).

Desde v1.0 el arco tiene, como las otras cuatro armas:

- **Pasiva de equipo, «Paso atrás»** (Épica o más): al esquivar, +6 → +12 % de daño físico
  durante 3-3,5 s (enfriamiento 6 → 5 s).
- **Arma avanzada del Bosque, el Arco de Hiedra**: daño base ×1,35, palas de madera clara con
  hojas y una cuerda que brilla. Pasiva **«Latigazo de hiedra»**: al esquivar, +12 → +24 % de
  daño físico durante 3-3,5 s (enfriamiento 6 → 5 s). La da el Ciervo de Ceniza al
  explorador (o a quien lleve arco), o se fabrica en la forja. Su modelo está hecho en
  Sculta (`tools/sculta/ivy_bow.sculta`): `_build_bow` cuelga el `.glb` cuando el arma trae
  modelo y deja el procedural para el Arco de cazador.

Pulido (v0.46.1): el arco va en la mano derecha (la que alza el clip de disparar), vertical y algo
inclinado hacia fuera para que se lea desde la cámara cenital. Las flechas
(`ProjectileData.arrow_model`) se dibujan con astil, punta y plumas, más una estela fina; también la
Flecha de escarcha. La Lluvia de flechas (`BurstSkill.falling_arrows`) marca la zona en el suelo
durante 0,8 s y deja caer 12 flechas justo al impacto. Sonidos sintetizados propios: tañido de cuerda
al disparar y golpe seco al impactar (`gen_bow_*`, eventos `swing_bow`/`hit_bow`/`crit_bow`).

La biblioteca de animaciones (KayKit) no trae clips de arco: se reutilizan los de disparar, alzar y
rodar. Clips propios de arco necesitarían descargar otro paquete (pedir permiso antes).

Las habilidades desbloqueables de cada arma (tres por arma) están en `docs/CHARACTER.md` §4.

## Maestría (TASK 005)

Cada **tipo** de arma (espada y escudo, mandoble, dagas dobles, bastón arcano) tiene su nivel de
maestría, de 1 a 5. Sube al usarla, sea cual sea el arma concreta de ese tipo:

- **Golpear**: como mucho una vez por cadencia del arma, `xp_per_attack_second / ataques por segundo`
  (2 por segundo de ataques acertados). Las dagas y el mandoble avanzan al mismo ritmo, y un golpe
  en área o un orbe que daña varias veces no da más que atacar.
- **Derrotar** a un enemigo con ella: 8.
- Para pasar de n a n+1: `60 · n^1,5` redondeado a 5 → 60, 170, 310, 480 (1.020 en total).

**La maestría mejora, no desbloquea (prompt 5).** Cada nivel por encima del 1 da a todas las
habilidades de ese tipo de arma **+5 % de daño y −3 % de recarga** (nivel 5: +20 % y −12 %;
`CharacterProgression.skill_power` / `skill_cooldown`). La recarga se multiplica con
`Stat.COOLDOWN` (Intelecto y talentos).

Cada arma tiene una **variante** de su habilidad secundaria. Desde el prompt 5 la abre un **nodo de
talento** de 1 punto en su rama (umbral 16, centro; antes la abría la maestría 3). Se elige en el
Códice (sección Armas): es parte de la build, no una mejora fija. Siempre se puede volver a la
original. Las partidas que ya tenían una variante elegida reciben su nodo aprendido y un punto de
talento extra (guardado formato 9).

| Arma | Variante | Qué cambia |
|---|---|---|
| Espada y escudo | **Doble embestida** | Segunda carga que vuelve a apuntar. Aturde 0,6 s; recarga 7,5 s. |
| Mandoble | **Tierra quebrada** | Onda más corta (5 m) y con menos empuje; el suelo daña 2,5 s (35 % cada 0,5 s). |
| Dagas dobles | **Danza eterna** | 4 acometidas en vez de 3, al 110 %; recarga 8,5 s. |
| Bastón arcano | **Éter fragmentado** | Al terminar, el orbe estalla en 3 fragmentos en abanico (55 %). Cuesta 36 de energía. |

En el HUD, subir de maestría muestra una cinta («¡Maestría 3 · Mandoble!» · «Habilidades: +10 % daño ·
−6 % recarga») y el botón de una habilidad con variante lleva un rombo dorado.

**Código.** `MasteryConfig` (`resources/progression/mastery.tres`) guarda la curva, la experiencia y
las variantes. Cada `SkillVariant` indica tipo de arma, ranura y `overrides`
(propiedad → valor): `apply()` **copia** la habilidad del arma y cambia esas propiedades, así la
original nunca se toca y la copia se reutiliza. `WeaponMastery` (dentro de `CharacterProgression`)
lleva niveles, experiencia y elección; si una variante está abierta lo dice el árbol
(`TalentTree.has_variant`, nodo con `TalentData.unlocks_variant`); `PlayerSkill.get_skill()` devuelve ya la variante elegida.
`Player` da la experiencia al recibir `PlayerCombat.enemy_hit`. Las variantes sólo añaden
parámetros que por defecto no hacen nada (`charges`, `aftershock_*`, `split_*`; Danza eterna usa
`dashes`), y las réplicas son un `LingeringField`.

`WeaponMastery.xp_multipliers[estilo]` es el **único** punto para bonificar la experiencia de
maestría (lo usarán los orígenes: +25 % con su arma afín).

**Añadir una variante:** exponer en la habilidad el parámetro que cambia (con un valor por defecto
que no altere la original) y añadir un `SkillVariant` a `mastery.tres`.

## Fórmula de daño

Todo golpe del héroe pasa por `PlayerCombat.deal_damage()` y termina en
`CharacterStats.outgoing_damage(daño del arma × multiplicador, crítico, tipo)`:

| Tipo | Fórmula | Quién lo usa |
|---|---|---|
| `PHYSICAL` | arma × daño físico (80/20 del arma, `WeaponScaling`) × crítico + daño rúnico | Espada, mandoble, dagas y sus habilidades |
| `MAGIC` | arma × daño mágico (bastón: 80 % INT + 20 % VIT) × crítico | Proyectil del bastón |
| `ELEMENTAL` | arma × daño mágico × efectos (INT, según el arma) × crítico | Nova de Sobrecarga, Esfera de Éter |

- El multiplicador lo ponen el remate (`AttackPattern.damage_multiplier`), la habilidad
  (`WeaponSkill.damage_multiplier`) y la pasiva (`WeaponPassive.damage_multiplier`, p. ej. Impulso).
- La pasiva puede sumar probabilidad de crítico (`crit_bonus`, p. ej. Puñalada) y
  bloquear golpes por probabilidad (`block_chance_against`, sólo la Guardia del escudo).
- **La Guardia convierte defensa en daño (v1.0).** `GuardPassive.damage_per_defense`
  (0,0025: +1 % por cada 4 puntos de defensa) con tope `max_damage_bonus` (+50 %). Las
  otras pasivas suman daño y los conjuntos de las demás clases dan ataque; los del
  caballero sólo dan aguante, y tardaba un 35–50 % más que nadie contra los jefes
  (`AUDIT_V1.md` §46). Con el equipo de la región 1 da entre +16 % (nivel 7) y +27 %
  (nivel 12, Épico). La parte de una pasiva que sale sólo de las estadísticas va en
  `WeaponPassive.stat_damage_multiplier(stats)`: la ficha del héroe la enseña junto al
  daño físico («Guardia +20 %») y `GearAdvisor` la cuenta como ataque al recomendar una
  pieza (a quien lleva espada y escudo, una pieza de defensa también le sube el ataque).
- **Maná** (en el código, `energy`): máximo = 50 + 4 × T(INT); se regenera 1,2 + 0,04 × T(INT) por segundo, siempre igual (`Stat.MANA_REGEN`, v0.62.0; antes 6/s). Pociones de maná en la botica de la Plaza.
  El coste de una habilidad se multiplica por *Coste de maná* (utilidad) y su enfriamiento por
  *Enfriamiento* (Intelecto). Fórmulas completas en `docs/CHARACTER.md` §3.

## Código

```
WeaponData (.tres)
  style, damage_type, attack_move_multiplier, combo_length
  finisher: AttackPattern      ← remate del combo (forma, alcance, daño, animación)
  projectile: ProjectileData   ← si existe, el ataque básico dispara en lugar de un tajo
  passive: WeaponPassive       ← GuardPassive, MomentumPassive, BackstabPassive, OverloadPassive
  skill: WeaponSkill           ← secundaria: ShieldBashSkill, SeismicSlamSkill, ShadowDanceSkill, EtherOrbSkill
  ultimate: WeaponSkill        ← principal: JudgmentLeapSkill, SteelStormSkill, ExecutionSkill, ArcaneStormSkill
```

- Pasivas y habilidades son `Resource` **compartidos** (datos). El estado de la partida vive en
  los nodos: cargas/contadores en `PlayerCombat` (`passive_stacks`, `attack_count`) y cada uso de
  una habilidad en un `SkillAction` que crea `WeaponSkill.start()` y avanza `PlayerSkill`.
- `PlayerSkill` (nodo `Skill` del jugador) tiene dos ranuras (`Slot.SECONDARY`, `Slot.MAIN`) con
  enfriamientos independientes; sólo una habilidad a la vez. Comprueba enfriamiento, energía,
  resistencia y `WeaponSkill.can_start()` (p. ej. Ejecución necesita objetivo). Mientras
  una habilidad está activa el ataque básico y la esquiva esperan, y el movimiento lo decide la
  habilidad (`SkillAction.velocity`).
- `Enemy.stun(segundos)` → `EnemyBrain.stun()`. `SlimeAI` pasa a `STUNNED` salvo en el aire.
- `DelayedBlast`: impacto en área con aviso en el suelo (meteoros de la Tormenta arcana).
- `MagicProjectile` busca enemigos por distancia (barato en móvil) y lanza un rayo contra el mundo
  (capa 1) en cada paso: los obstáculos lo detienen. Las explosiones sólo dañan a quien tenga línea
  de visión con el centro (`WorldQuery`). Lo mismo vale para las esporas enemigas (`EnemyProjectile`).
- Animación: `HeroClips` asigna a cada estilo clips de KayKit: espera, dos golpes que se alternan,
  remate y uno por habilidad. Cada golpe sabe en qué segundo impacta y `PlayerAnimator` lo encaja
  para que coincida con el instante en que `PlayerCombat` aplica el daño.
  `WeaponData.hit_weight` (peso del golpe) escala la pausa al impactar, la sacudida de cámara y el
  aplastamiento del cuerpo: mandoble 1,7 · espada 1 · bastón 0,8 · dagas 0,55. Encima, estelas
  (`WeaponTrail`) del color `slash_color`.
- `WeaponCatalog` (`resources/weapons/catalog.tres`) lista las armas que existen. Los ejemplares
  que tiene el héroe están en su inventario (`HeroInventory`) y se cambian en la ficha, pestaña
  **Equipo**. El **Códice** muestra maestría y variantes de todas.
- El arma puesta se guarda en `inventory.equipped.weapon` (y, por compatibilidad, en
  `equipped_weapon`). La maestría, en `mastery` (ver «Maestría»).

### Añadir un arma

1. Crear un `.tres` de `WeaponData` con su `style` (o uno nuevo: sus piezas en `HeroModel._build_weapon`
   y sus clips en `HeroClips.idle/attacks/finisher`; cada habilidad nueva, su clip en `HeroClips.skill`).
2. Elegir o escribir su pasiva (heredar de `WeaponPassive`) y sus dos habilidades (heredar de
   `WeaponSkill` + su `SkillAction`).
3. Añadirla a `resources/weapons/catalog.tres`.

La fusión (3 idénticas → siguiente calidad) y la mejora por nivel no cambian.
