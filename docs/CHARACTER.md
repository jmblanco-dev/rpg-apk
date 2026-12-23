# BRILLORIA — Héroe y progresión (TASK 002)

Sin clases. El jugador crea un único héroe y su estilo sale de **atributos, talentos, armas y equipo**.
El personaje elegido (y el sexo que se guarda con él) es solo visual: no entra en ninguna fórmula (lo comprueba un test).
Propuesta de evolución (orígenes con afinidad de arma, maestría, configuraciones): ver `PROGRESSION.md`.

## 1. Flujo

```
boot → loading.tscn → main.tscn ──¿hay héroe? (GameSession.ensure_loaded)──┐
          ▲                                                no│
          └──── CharacterCreation (personaje + nombre) ◄───────────┘
```

`main.gd` carga el héroe en `_enter_tree`, antes del `_ready` del jugador. Si no hay ninguno,
cambia a `scenes/ui/character_creation.tscn`. Al confirmar, se guarda el perfil y se vuelve al juego.
La ruta que abre `boot.gd` no cambia, así que todo esto se puede distribuir como parche `.pck`.

## 2. Componentes

| Archivo | Responsabilidad |
|---|---|
| `character/character_profile.gd` | Datos persistentes: id, nombre, sexo, personaje (`look`), fecha, nivel, XP, talentos, puntos extra. `to_dict`/`from_dict` tolerante. |
| `character/name_validator.gd` | Recorta y colapsa espacios. Admite de 3 a 16 caracteres: letras de cualquier idioma, números, espacio, `-` y `'`, empezando por letra. |
| `character/progression_config.gd` + `.tres` | Curva de XP, nivel máximo, puntos de talento por nivel y desbloqueos por nivel. |
| `character/experience_system.gd` | Suma XP, sube varios niveles de una vez y emite `leveled_up`. |
| `character/attribute_allocation.gd` | Puntos de atributo: ganados por nivel, reparto atómico (`apply`), `reset`, saneado. |
| `character/level_rewards.gd` | Lo que concede cada subida (puntos de atributo y talento, desbloqueos). |
| `character/attribute_rules.gd` + `.tres` | **Único** sitio con fórmulas atributo → estadística, sus coeficientes y sus límites. |
| `character/stat.gd`, `stat_modifier.gd` | Identificadores de estadísticas y modificadores `FLAT`/`PERCENT`. |
| `character/character_stats.gd` | **Único** cálculo de estadísticas finales, además del daño saliente y entrante. Agrega fuentes de modificadores (`talents`, `equipment`…). |
| `character/talent_data.gd`, `talent_catalog.gd`, `talent_tree.gd` | Talentos como datos e inversión, validación, reinicio y modificadores. |
| `character/character_progression.gd` | Une perfil, XP, talentos, maestría y estadísticas. Es la puerta para modificar la progresión. |
| `character/weapon_mastery.gd`, `mastery_config.gd` + `mastery.tres` | Maestría por tipo de arma: experiencia, niveles y variante de habilidad elegida (ver `docs/WEAPONS.md`). |
| `character/hero_appearance.gd` + `resources/appearance/*.tres` | Clases KayKit (nombre en su género, descripción) y estilo: peinado, barba y sus colores (`compose`, `sanitize_style`). Las partidas sin `look` usan Caballero o Pícara según el sexo guardado; las anteriores a v0.48.1 traducen su «cara» (`LEGACY_FACES`). |
| `visuals/hair_kit.gd` | Peinados, barbas y colores disponibles, y las piezas de cada cabeza KayKit (rostro, cejas, pelo, barba, cráneo). |
| `save/save_system.gd` | JSON versionado, escritura atómica, `.bak`, migraciones y cuarentena de archivos ilegibles. |
| `session/game_session.gd` | Héroe activo y política de guardado. Es estático, sin autoload, para no tocar `project.godot`. |
| `ui/character/*` | `CharacterCreation`, `CharacterSheet` (marco y pestañas), `HeroTab` (reparto de atributos con vista previa), `TalentsTab` (tres ramas → árbol de la rama), `TalentTreeView`, `HeroPreview` (3D). |
| `ui/widgets/ui_card.gd`, `UiStyle.card/counter_pill/section_title` | Tarjetas con relieve y degradado, contadores y títulos de sección comunes. |

La escena consume: `Player` lee `CharacterStats` (vida, resistencia, regeneración y velocidad, más
`incoming_damage`); `PlayerCombat` usa `roll_critical`, `outgoing_damage` y `ATTACK_SPEED`;
`PlayerDodge` usa `DODGE_COST`; `LevelComponent` es una fachada de `ExperienceSystem` para el HUD.

## 3. Fórmulas (valores en `resources/progression/`)

**Experiencia (v0.81.0, por tramos: `ProgressionConfig.xp_tiers`).** Cada tramo tiene su fórmula y
el siguiente arranca donde acaba el anterior (un poco por encima, `jump`), redondeado a 5:

| Tramo | Niveles (desde) | Fórmula | XP por nivel | Para qué |
|---|---|---|---|---|
| 1 | 1–11 | 130 · n^1,2 | 130, 300, 485, 685 … 2 310 | Región 1: el prólogo deja en el 3, el bosque en el 8, el templo en el 10 y lo opcional en el 11 |
| 2 | 12–29 | ×1,1 y n^1,6 | 2 820 … 11 575 | Regiones 2 y 3 (provisional) |
| 3 | 30–79 | ×1,15 y n^1,8 | 14 055 … 80 290 | Más allá (provisional) |

Hasta el 12 hacen falta 12 715 XP; hasta el 80, unos 2,3 millones. Antes era una sola fórmula
(60 · n^1,5): el prólogo subía tres niveles en un minuto y lo opcional del final no daba ninguno.

**Atributos (v0.46.0).** Cuatro: **Fuerza, Agilidad, Intelecto y Vitalidad**. Todos empiezan en 5 y
**no suben solos**: cada nivel, desde el 1, da **3 puntos** que reparte el jugador (240 al nivel 80, el
máximo). Base = 5 + puntos asignados; efectivo = (base + planos) × (1 + %). En la ficha se preparan con
+/− y se confirman con «Aplicar», viendo antes cómo cambian las estadísticas; «Reiniciar» es gratis.
No hay clases ni bonos por clase en las fórmulas (la clase sólo da equipo inicial y el +25 % de
experiencia de maestría con su arma afín, que se mantiene por decisión de diseño).

**Tramos.** Cada fórmula usa el valor del tramo `T(x)`: completo hasta 40, al 70 % de 41 a 70 y al
40 % desde 71 (`T(70) = 61`, `T(245) = 131`). Se afina en `attribute_rules.tres`.

**Escalado por arma (`WeaponScaling`).** El daño del arma es siempre **80 % de su atributo principal
+ 20 % del secundario**; el crítico y la precisión salen del atributo de crítico del arma:

| Arma | Principal (80 %) | Secundario (20 %) | Crítico y precisión | Efectos «según arma» |
|---|---|---|---|---|
| Espada y escudo | Fuerza | Vitalidad | Fuerza | impacto, defensa, regeneración, algo de aguante |
| Mandoble | Fuerza | Agilidad | Fuerza | impacto, aguante, algo de defensa |
| Dagas dobles | Agilidad | Fuerza | Agilidad | movimiento, algo de aguante |
| Bastón arcano | Intelecto | Vitalidad | Intelecto | efectos, utilidad, algo de regeneración |
| Arco (pendiente) | Agilidad | Intelecto | Agilidad | movimiento, efectos |

| Estadística | Fórmula antes de modificadores (T = tramo) | Límite final |
|---|---|---|
| Daño del arma (físico o mágico) | 1 + 0,02 · (0,8 · T(principal) + 0,2 · T(secundario)) | — |
| Daño mágico con arma física / físico con arma mágica | 1 + 0,02 · T(INT) / T(FUE) | — |
| Vida | 82 + 15·(nivel−1) + 6·T(VIT) + 1,5·T(FUE) (la Fuerza da 1/4) | ≥ 1 |
| Defensa | 2·(nivel−1) + 0,5·T(VIT) + 0,5·T(FUE)·peso | reduce `DEF/(DEF+100)`, máx. 75 % |
| Resistencia / aguante | 100 + 0,6·T(VIT) / regeneración × (1 + 0,6 %·T(VIT)·peso) | — |
| Regeneración de vida | 0,6 + 0,05·T(VIT)·peso por segundo, **siempre** (también en combate; v0.62.0) | — |
| Regeneración de maná | 1,2 + 0,04·T(INT) por segundo, **siempre** (v0.62.0; antes 6/s fijos) | — |
| Crítico / precisión (daño crítico) | 10 % + 0,4 %·T(crítico) / ×1,77 + 0,006·T(crítico) | 50 % / — |
| Vel. de ataque | 1 + min(0,5 %·T(AGI), 40 %) | ×1,6 |
| Evasión | coste de rodar 1 − min(0,5 %·T(AGI), 25 %); +min(0,002·T(AGI), 0,15) s de invulnerabilidad | ≥ ×0,5 |
| Movimiento | velocidad × (1 + min(0,3 %·T(AGI)·peso, 15 %)) | — |
| Impacto (empuje y aturdimiento) | 1 + 0,8 %·T(FUE)·peso | ×2 |
| Maná / enfriamiento | 50 + 4·T(INT) / 1 − min(0,3 %·T(INT), 25 %) | — / ≥ ×0,6 |
| Efectos / utilidad (coste de maná) | 1 + 1 %·T(INT)·peso / 1 − min(0,4 %·T(INT)·peso, 30 %) | — / ≥ ×0,5 |

Decisiones tomadas: la evasión no es una probabilidad de que el golpe falle (el juego es de esquiva
manual), sino rodar más barato y una invulnerabilidad algo más larga; la precisión es daño crítico.
La vida base baja de 120 a 82 para que un héroe nuevo siga teniendo 120 con sus atributos iniciales.
Regeneración (v0.62.0): el ritmo es el mismo en combate y fuera. Para recuperarse más deprisa hay
pociones (`PotionBelt`, botica de la Plaza) o descansar en una hoguera. La vida y el maná se
conservan al cambiar de escena (bandera `hero_vitals`); se llenan al descansar, al volver a la
Plaza, al subir de nivel y al reaparecer tras morir.

**Daño del héroe** = arma × daño del arma (80/20) × (daño crítico si hay crítico) + arma × daño rúnico × daño mágico × potencia.
**Daño recibido** = bruto × (1 − mitigación por defensa) × multiplicador de daño recibido (mínimo ×0,4).

**Puntos de talento.** 1 por nivel desde el 2 (19 al llegar al 20), más `bonus_talent_points`.
Los disponibles (de atributo y de talento) **no se guardan**: se calculan como ganados − asignados.

**Talentos en pantalla.** La pestaña muestra las tres ramas (nombre, descripción y puntos asignados).
Al tocar una se abre su árbol: cada fila es un umbral de puntos en esa rama (`required_path_points`)
y la columna la da `tree_column`. Entre filas, una «puerta» muestra los puntos que faltan. El detalle
del talento elegido tiene el efecto actual y el siguiente, y el botón «Aprender».

## 4. Talentos, habilidades y sets (sistema de personaje, v0.46.0; sendas, v1.0)

Sin clases: la clase sólo da el equipo inicial y la afinidad (+25 % de maestría con su arma).

**Ramas.** Una por arma (espada y escudo, mandoble, dagas, bastón y arco), todas de **42 puntos**:
justo los que hay al nivel 80 (1 punto cada nivel par + 1 extra en el 40 y en el 80). Se pueden
repartir entre ramas, pero **sólo se puede completar una** (`TalentTree.check_invest` lo impide).
Las genera `tools/progression/make_talents.gd`.

**Sendas (v1.0).** Cada rama se bifurca en **dos sendas** y se sigue una: Baluarte o Juicio,
Furia o Coloso, Veneno o Sombra, Ascua o Escarcha, Halcón o Zarza. Una senda da una **regla** que
cambia el golpe básico y **formas** que transforman las habilidades del arma. El diseño completo,
los estados de los enemigos y lo que queda para la fase 2 están en **[TALENTS.md](TALENTS.md)**.

Forma de todas las ramas (umbral = puntos en la rama; la fila de arriba y la de abajo son los
carriles de las dos sendas):

| Umbral | Arriba | Centro | Abajo |
|---|---|---|---|
| 0 | **general** (3) | pasivo (5) | **general** (3) |
| 3 | **regla** de la senda A (1) | primera **habilidad estándar** (1) | **regla** de la senda B (1) |
| 5 | **forma** de esa habilidad en A (1) | pasivo (5) | **forma** en B (1) |
| 16 | pasivo que pide **30 del atributo principal** (5) | variante de la inicial (1) | pasivo (2) |
| 22 | pasivo (3) | **ulti** (1) | **general** (2) |
| 28 | pasivo (3) | tercera **habilidad estándar** (1) | |
| 34 | | pasivo cumbre que pide **60 del atributo principal** (5) | |

El primer umbral es **3** (v1.0; antes 5 y, antes, 8): con los seis puntos del nivel 12 se llega a
la habilidad, a la regla de la senda y a su forma.

- Los pasivos de una rama **sólo valen con su arma** puesta; los **generales**, con cualquiera (para
  híbridos: así los puntos fuera de tu rama aportan algo). `TalentTree.build_modifiers(style)`.
- Un nodo que pide atributos se **apaga** si se reinician los atributos (y se enciende al volver a
  tenerlos).
- Gastar puntos nuevos, en cualquier sitio; **reiniciar** talentos o atributos (gratis), **sólo en la
  Plaza del Corazón** (`CharacterProgression.at_base`).
- **Una senda por rama**: con un nodo de una, los de la otra no se pueden aprender. Para cambiar de
  senda se reinician los talentos (gratis, en la Plaza).

**Habilidades.** Cada arma tiene 3 estándar y 2 ultis: la estándar y la ulti iniciales del arma y tres
más en su rama (`SkillCatalog`, `resources/progression/skills/`). Dos ranuras fijas: **estándar** y
**ulti**, que no se intercambian. Sólo las del arma puesta; la elección se guarda por arma
(`SkillLoadout`) y se cambia desde el nodo de talento o en Códice › Armas. Tipos de habilidad de datos:
`BurstSkill` (estallido), `DashSkill` (desplazamiento), `ShotSkill` (proyectiles), `AuraSkill` (área
continua) y `LineSkill` (franja o rayo).

| Arma | Estándar (rama) | Ulti (rama) |
|---|---|---|
| Espada y escudo | Muro de escudo · Tajo giratorio | Bastión |
| Mandoble | Tajo ascendente · Grito de guerra | Hendidura del titán |
| Dagas | Abanico de cuchillas · Paso sombrío | Tormenta de cuchillas |
| Bastón | Nova de escarcha · Destello | Rayo arcano |
| Arco | Flecha helada · Retirada | Flecha estelar |

La primera estándar de cada rama tiene **dos formas**, una por senda (p. ej. Nova de escarcha →
Nova ígnea o Nova glacial): se aplican solas mientras su nodo esté activo (`PlayerSkill.get_skill`).

**Maestría (prompt 5: mejora, no desbloquea).** Cada nivel de maestría da **+5 % de daño y −3 % de
recarga a todas las habilidades** de esa arma (`CharacterProgression.skill_power` / `skill_cooldown`).
Desbloquear es sólo del árbol: las habilidades y la variante de la estándar inicial (nodo de 1 punto
en el umbral 16 de cada rama; el pasivo p4 pasa de 3 a 2 rangos para que la rama siga costando 42).

**Cambio de arma.** Sólo **fuera de combate** (daño recibido en los últimos 5 s o un enemigo vivo a
menos de 14 m): `CharacterProgression.in_combat`, que pone la escena.

**Sets.** Hasta 5, con nombre libre (`HeroSets`, pestaña «Sets» de la ficha). Guardan atributos,
talentos, las habilidades elegidas de cada arma, el arma y la armadura. Guardar, renombrar o borrar,
en cualquier sitio; **cargar, sólo en la Plaza** y fuera de combate. Si falta una pieza (vendida o
fundida), se avisa y se aplica lo demás.

## 5. Guardado

`user://save/profile.json` (más `.bak` y, durante la escritura, `.tmp`):

```json
{
  "schema": 5,
  "meta": {"save_id": "uuid", "revision": 12, "updated_at": 1765190000, "game_version": "0.1.0"},
  "profile": {"character_id": "uuid", "name": "Lyra", "sex": "female", "created_at": 1765100000,
              "level": 4, "xp": 10, "attributes": {"strength": 6, "agility": 3},
              "bonus_attribute_points": 0, "bonus_talent_points": 0, "talents": {"def_vigor": 1},
              "equipped_weapon": "greatsword",
              "mastery": {"greatsword": {"level": 3, "xp": 40, "variants": {"0": "slam_aftershock"}}},
              "inventory": {"bag": [{"uid": "uuid", "id": "iron_helm", "q": 0}],
                            "equipped": {"weapon": {"uid": "uuid", "id": "greatsword", "q": 0},
                                         "chest": {"uid": "uuid", "id": "chain_mail", "q": 2}}},
              "wallet": {"gold": 120, "gems": 0, "materials": {"slime_gel": 4}}}
}
```

- Se guarda **al momento** al crear el héroe, subir de nivel, cambiar talentos o arma, subir de
  maestría o elegir variante. La XP (también la de maestría) se guarda a los 3 s, o al pasar la
  app a segundo plano o cerrarla.
- No se guardan atributos ni estadísticas: si cambia el balance, las partidas se reequilibran solas.
  Al cargar, `TalentTree.sanitize()` quita talentos eliminados, recorta rangos y devuelve los puntos
  si las reglas ya no dan para lo invertido.
- **Formato (v0.80.0):** `SCHEMA_VERSION` 10. Sólo hay partidas de prueba: un guardado de otro
  formato se trata como no reconocido (se aparta y se crea un héroe nuevo). Cuando haya jugadores
  de verdad y cambie el formato, `SaveSystem.migrate()` llevará los pasos `n → n+1`. Al cargar,
  `WeaponMastery.sanitize()` y `TalentTree.sanitize()` siguen recortando lo que ya no existe.
- Una partida con `schema` mayor (de una versión más nueva) **no se carga ni se sobrescribe**: se
  aparta con el sufijo `.unreadable-<fecha>`, igual que una partida corrupta sin copia válida.
- **Nube (etapa futura):** `meta.save_id` y `revision` sirven para resolver conflictos. El
  documento completo se puede subir tal cual a Play Games Saved Games o a Firestore, añadiendo un
  segundo backend junto a `SaveSystem`.

## 6. Preparado para lo siguiente

- **Equipo:** `HeroInventory` (dentro de `CharacterProgression.inventory`) guarda la mochila y las
  6 ranuras de `GearSlot`. Sus modificadores entran en `CharacterStats` como la fuente
  `equipment`; `equip_item()` / `unequip_slot()` son la única puerta. `Equipment` (nodo del
  jugador) sólo lleva el arma en las manos, con la calidad de la que está puesta.
- **Armas:** su daño entra por `outgoing_damage(weapon.get_damage())`; la calidad lo multiplica.
  La fusión y la mejora (`WeaponFusion`, `WeaponUpgrade`) aún trabajan sobre `WeaponInventory`.
- **Habilidades mágicas:** `MAX_ENERGY`, `SPELL_COST` y `EFFECT_POWER` ya existen. Falta la reserva de energía en combate.
- **Misiones y mazmorras:** `grant_xp(cantidad, ExperienceSystem.SOURCE_QUEST / SOURCE_DUNGEON)`.
- **Desbloqueos:** añadir `{&"forja": 5}` a `feature_unlocks` y consultar `progression.is_feature_unlocked()`.
