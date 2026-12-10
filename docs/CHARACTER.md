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
| `character/hero_appearance.gd` + `resources/appearance/*.tres` | Seis personajes KayKit (`model_scene`, nombre, descripción). Las partidas sin `look` usan Caballero o Pícara según el sexo guardado. |
| `save/save_system.gd` | JSON versionado, escritura atómica, `.bak`, migraciones y cuarentena de archivos ilegibles. |
| `session/game_session.gd` | Héroe activo y política de guardado. Es estático, sin autoload, para no tocar `project.godot`. |
| `ui/character/*` | `CharacterCreation`, `CharacterSheet` (marco y pestañas), `HeroTab` (reparto de atributos con vista previa), `TalentsTab` (tres ramas → árbol de la rama), `TalentTreeView`, `HeroPreview` (3D). |
| `ui/widgets/ui_card.gd`, `UiStyle.card/counter_pill/section_title` | Tarjetas con relieve y degradado, contadores y títulos de sección comunes. |

La escena consume: `Player` lee `CharacterStats` (vida, resistencia, regeneración y velocidad, más
`incoming_damage`); `PlayerCombat` usa `roll_critical`, `outgoing_damage` y `ATTACK_SPEED`;
`PlayerDodge` usa `DODGE_COST`; `LevelComponent` es una fachada de `ExperienceSystem` para el HUD.

## 3. Fórmulas (valores en `resources/progression/`)

**Experiencia.** Para pasar del nivel n al n+1 hace falta `redondear_a_5(60 · n^1.5)`: 60, 170, 310,
480, 670… 1 895 (nivel 10)… 4 970 (nivel 19). El total acumulado hasta el nivel 20 es 40 275 XP.

**Atributos.** Todos empiezan en 5 y **no suben solos**: cada nivel (desde el 2) da **3 puntos** que el
jugador reparte libremente (`attribute_points_per_level`). Es el mismo presupuesto que antes
(+1 a cada uno), pero ahora lo decide el jugador. Base = 5 + puntos asignados;
efectivo = (base + planos) × (1 + %). En la ficha se preparan con +/− y se confirman con «Aplicar»,
viendo antes cómo cambian las estadísticas. «Reiniciar» devuelve todos los puntos (gratis por ahora).

Riesgo de balance a vigilar: al poder concentrar, en el nivel 20 un héroe puede tener 62 en un
atributo (antes 24). Daño físico ×2,24 con todo en Fuerza; crítico 35 % con todo en Agilidad. Los
topes (`AttributeRules`) limitan crítico, velocidad de ataque y coste de esquiva.

| Estadística | Fórmula antes de modificadores | Límite final |
|---|---|---|
| Vida | 120 + 15·(nivel−1) | ≥ 1 |
| Defensa | 0 + 2·(nivel−1) | reduce `DEF/(DEF+100)`, máx. 75 % |
| Daño físico | 1 + 0,02·FUE | — |
| Crítico | 10 % + 0,4 %·AGI | 50 % |
| Daño crítico | ×1,8 | — |
| Vel. de ataque | 1 + min(0,5 %·AGI, 40 %) | ×1,6 |
| Coste de esquiva | 1 − min(0,5 %·AGI, 25 %) | ≥ ×0,5 |
| Daño mágico | 1 + 0,02·ESP | — |
| Energía | 50 + 4·ESP | — |
| Potencia mágica | 1 + 0,01·ESP | — |

**Daño del héroe** = arma × daño físico × (daño crítico si hay crítico) + arma × daño rúnico × daño mágico × potencia.
**Daño recibido** = bruto × (1 − mitigación por defensa) × multiplicador de daño recibido (mínimo ×0,4).

**Puntos de talento.** 1 por nivel desde el 2 (19 al llegar al 20), más `bonus_talent_points`.
Los disponibles (de atributo y de talento) **no se guardan**: se calculan como ganados − asignados.

**Talentos en pantalla.** La pestaña muestra las tres ramas (nombre, descripción y puntos asignados).
Al tocar una se abre su árbol: cada fila es un umbral de puntos en esa rama (`required_path_points`)
y la columna la da `tree_column`. Entre filas, una «puerta» muestra los puntos que faltan. El detalle
del talento elegido tiene el efecto actual y el siguiente, y el botón «Aprender».

## 4. Talentos iniciales

| Camino | Talento | Rangos | Por rango | Requisito |
|---|---|---|---|---|
| Ofensivo | Filo afilado | 5 | +4 % daño físico | — |
| | Ojo certero | 5 | +2 % crítico | — |
| | Golpe brutal | 3 | +15 % daño crítico | 3 pts en Ofensivo |
| Defensivo | Vigor | 5 | +5 % vida máx. | — |
| | Piel de hierro | 5 | −3 % daño recibido | — |
| | Segundo aliento | 3 | +10 % regeneración de resistencia, −5 % coste de esquiva | 3 pts en Defensivo |
| Místico | Afinidad arcana | 5 | +4 % daño mágico | — |
| | Pozo de energía | 5 | +10 energía | — |
| | Hoja rúnica | 3 | +6 % del daño del arma como daño mágico por golpe | 3 pts en Místico |

Añadir un talento: crear `resources/progression/talents/<id>.tres` (id, textos, camino, icono, rangos,
requisitos, `modifiers_per_rank`) y añadirlo a `catalog.tres`. No hay que tocar código.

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
- **Nuevo formato:** subir `SCHEMA_VERSION` y añadir el paso `n → n+1` en `SaveSystem._migrations()`.
  Formato 2 (v0.3.0): `attributes`. Las partidas del formato 1 cargan sin puntos asignados y
  reciben todos los de su nivel (3 por subida) para repartirlos.
  Formato 3 (TASK 005): `mastery`. Las partidas anteriores empiezan con todas las armas en maestría 1
  y las habilidades originales. Sólo se guardan los tipos de arma con progreso; al cargar,
  `WeaponMastery.sanitize()` recorta niveles y descarta variantes que ya no existen.
  Formato 4 (v0.13.0): `inventory` (mochila y equipo puesto, ver `HeroInventory`). Las partidas
  anteriores reciben el equipo inicial y conservan el arma que llevaban. Al cargar se descartan
  los objetos que ya no existen. `equipped_weapon` se sigue escribiendo (es el arma de la ranura).
  Formato 5 (v0.15.0): `wallet` (oro, gemas y materiales). Las partidas anteriores empiezan a 0.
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
