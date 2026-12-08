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
| **Espada y escudo** | Fuerza + Agilidad | 2,3 m · 150° · 1,6/s · 50 % de movilidad | **Estocada**: +0,8 m, 55°, ×1,7 y avance | **Guardia**: −25 % daño frontal mientras no atacas | **Embestida** (6 s): carga de 4,5 m que golpea (×1,2) y **aturde 1 s**. Interrumpe la preparación del salto de los slimes. |
| **Mandoble** | Fuerza | 2,8 m · 200° · 0,9/s · 25 % de movilidad | **Torbellino**: giro de 360°, ×1,5 | **Impulso**: +8 % de daño por ataque que acierta (máx. 5). Se pierde al esquivar o tras 2,5 s sin acertar. | **Golpe sísmico** (8 s): se planta y golpea el suelo; cono de 6 m y 75°, ×2,2 y gran retroceso. |
| **Dagas dobles** | Agilidad | 1,6 m · 100° · 3,2/s · **sin penalización al moverte** | **Tajo cruzado**: 120°, ×1,6 | **Puñalada**: +50 % de crítico golpeando por la espalda | **Danza de sombras** (7 s): 3 acometidas invulnerables que atraviesan al enemigo más cercano (×1,3 por enemigo cruzado) y te dejan a su espalda. |
| **Bastón arcano** | Espíritu | **Proyectil** de 7 m que explota (1,2 m) · daño **mágico** · 1,25/s | — (sin combo) | **Sobrecarga**: cada 4.º ataque libera una nova elemental de 3,5 m (×1,2) | **Esfera de Éter** (3 s, **30 de energía**): orbe lento que atraviesa y daña cada 0,3 s a todo lo que toca. |

Sinergias buscadas:
- Dagas: la Danza te deja **a la espalda** del enemigo → la Puñalada convierte esos golpes en críticos.
- Espada: la Embestida corta el salto del slime durante su preparación (círculo rojo) → habilidad defensiva.
- Mandoble: plantarse acumula Impulso; esquivar lo pierde → decisión entre arriesgar y huir.
- Bastón: mantener distancia; la nova de Sobrecarga es la respuesta cuando te alcanzan.

### Habilidades principales

| Arma | Principal |
|---|---|
| Espada y escudo | **Salto del Juicio** (16 s): salta hasta 6 m hacia el objetivo (invulnerable) y cae con la espada: ×3 en 3,2 m y aturde 1,5 s a todos. |
| Mandoble | **Tormenta de acero** (18 s): gira 2,4 s golpeando cada 0,25 s en 3 m (×0,7 por golpe, unos ×7 en total). Puedes moverte al 55 %. |
| Dagas dobles | **Ejecución** (14 s): aparece a la espalda del objetivo (hasta 8 m) y le da 5 puñaladas ×1,1, invulnerable. Doble daño si le queda menos del 35 % de vida. Necesita objetivo. |
| Bastón arcano | **Tormenta arcana** (16 s, 55 de energía): 6 meteoros con aviso en el suelo caen sobre los enemigos cercanos (×2,2 elemental en 1,7 m). |

### Rodar

Más lento y suave que la antigua esquiva: 3,6 m en 0,44 s, con arranque firme y frenada progresiva,
invulnerable durante todo el giro.

El **arco** queda para la segunda tanda: reutiliza `MagicProjectile`/`ProjectileData` y añade apuntado
a distancia y bonificación por lejanía.

## Fórmula de daño

Todo golpe del héroe pasa por `PlayerCombat.deal_damage()` y termina en
`CharacterStats.outgoing_damage(daño del arma × multiplicador, crítico, tipo)`:

| Tipo | Fórmula | Quién lo usa |
|---|---|---|
| `PHYSICAL` | arma × daño físico (FUE) × crítico + daño rúnico | Espada, mandoble, dagas y sus habilidades |
| `MAGIC` | arma × daño mágico (ESP) × crítico | Proyectil del bastón |
| `ELEMENTAL` | arma × daño mágico × potencia mágica (ESP) × crítico | Nova de Sobrecarga, Esfera de Éter |

- El multiplicador lo ponen el remate (`AttackPattern.damage_multiplier`), la habilidad
  (`WeaponSkill.damage_multiplier`) y la pasiva (`WeaponPassive.damage_multiplier`, p. ej. Impulso).
- La pasiva puede sumar probabilidad de crítico (`crit_bonus`, p. ej. Puñalada) y reducir el daño
  recibido (`incoming_multiplier`, p. ej. Guardia).
- **Energía**: máximo = 50 + 4 × ESP; se regenera 6/s (`StatBlock.energy_regen`). El coste de una
  habilidad se multiplica por *Coste de hechizos*.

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
- Animación: cada arma tiene su biblioteca de clips (`HeroAnimations`): pose de reposo, dos golpes
  que se alternan, remate y una animación por habilidad. El clip de ataque tiene carga → impacto →
  inercia y su fotograma de impacto coincide con el instante en que `PlayerCombat` aplica el daño.
  `WeaponData.hit_weight` (peso del golpe) escala la pausa al impactar, la sacudida de cámara y el
  aplastamiento del cuerpo: mandoble 1,7 · espada 1 · bastón 0,8 · dagas 0,55. Encima, estelas
  (`WeaponTrail`) del color `slash_color`.
- `WeaponCatalog` (`resources/weapons/catalog.tres`) lista las armas elegibles. Mientras no haya
  inventario ni botín, el arsenal completo se elige en la ficha, pestaña **Armas**.
- El arma equipada se guarda en el perfil (`equipped_weapon`, campo tolerante: las partidas
  antiguas cargan con la espada).

### Añadir un arma

1. Crear un `.tres` de `WeaponData` con su `style` (o uno nuevo en `KnightModel` y `HeroAnimations`:
   pose de reposo en `REST_ARMS` y golpes en `_add_attacks`; cada habilidad nueva, su clip en `_skill`).
2. Elegir o escribir su pasiva (heredar de `WeaponPassive`) y sus dos habilidades (heredar de
   `WeaponSkill` + su `SkillAction`).
3. Añadirla a `resources/weapons/catalog.tres`.

La fusión (3 idénticas → siguiente calidad) y la mejora por nivel no cambian.
