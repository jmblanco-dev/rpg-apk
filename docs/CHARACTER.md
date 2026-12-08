# PROJECT AETHER — Héroe y progresión (TASK 002)

Sin clases. El jugador crea un único héroe y su estilo sale de **atributos, talentos, armas y equipo**.
El sexo elegido es solo visual: no entra en ninguna fórmula (lo comprueba un test).

## 1. Flujo

```
boot → main.tscn ──¿hay héroe? (GameSession.ensure_loaded)──┐
          ▲                                                no│
          └──── CharacterCreation (sexo + nombre) ◄───────────┘
```

`main.gd` carga el héroe en `_enter_tree`, antes del `_ready` del jugador. Si no hay ninguno,
cambia a `scenes/ui/character_creation.tscn`. Al confirmar, se guarda el perfil y se vuelve al juego.
La ruta que abre `boot.gd` no cambia, así que todo esto se puede distribuir como parche `.pck`.

## 2. Componentes

| Archivo | Responsabilidad |
|---|---|
| `character/character_profile.gd` | Datos persistentes: id, nombre, sexo, fecha, nivel, XP, talentos, puntos extra. `to_dict`/`from_dict` tolerante. |
| `character/name_validator.gd` | Recorta y colapsa espacios. Admite de 3 a 16 caracteres: letras de cualquier idioma, números, espacio, `-` y `'`, empezando por letra. |
| `character/progression_config.gd` + `.tres` | Curva de XP, nivel máximo, puntos de talento por nivel y desbloqueos por nivel. |
| `character/experience_system.gd` | Suma XP, sube varios niveles de una vez y emite `leveled_up`. |
| `character/attribute_rules.gd` + `.tres` | **Único** sitio con fórmulas atributo → estadística, sus coeficientes y sus límites. |
| `character/stat.gd`, `stat_modifier.gd` | Identificadores de estadísticas y modificadores `FLAT`/`PERCENT`. |
| `character/character_stats.gd` | **Único** cálculo de estadísticas finales, además del daño saliente y entrante. Agrega fuentes de modificadores (`talents`, `equipment`…). |
| `character/talent_data.gd`, `talent_catalog.gd`, `talent_tree.gd` | Talentos como datos e inversión, validación, reinicio y modificadores. |
| `character/character_progression.gd` | Une perfil, XP, talentos y estadísticas. Es la puerta para modificar la progresión. |
| `character/hero_appearance.gd` + `resources/appearance/*.tres` | Aspecto por sexo (colores, peinado, silueta y un futuro `model_scene`). |
| `save/save_system.gd` | JSON versionado, escritura atómica, `.bak`, migraciones y cuarentena de archivos ilegibles. |
| `session/game_session.gd` | Héroe activo y política de guardado. Es estático, sin autoload, para no tocar `project.godot`. |
| `ui/character/*` | `CharacterCreation`, `CharacterSheet` (pestañas Héroe/Talentos) y `HeroPreview` (3D). |

La escena consume: `Player` lee `CharacterStats` (vida, resistencia, regeneración y velocidad, más
`incoming_damage`); `PlayerCombat` usa `roll_critical`, `outgoing_damage` y `ATTACK_SPEED`;
`PlayerDodge` usa `DODGE_COST`; `LevelComponent` es una fachada de `ExperienceSystem` para el HUD.

## 3. Fórmulas (valores en `resources/progression/`)

**Experiencia.** Para pasar del nivel n al n+1 hace falta `redondear_a_5(60 · n^1.5)`: 60, 170, 310,
480, 670… 1 895 (nivel 10)… 4 970 (nivel 19). El total acumulado hasta el nivel 20 es 40 275 XP.

**Atributos.** Base 5 y +1 por nivel en los tres, igual para todos. Efectivo = (base + planos) × (1 + %).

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
Los disponibles **no se guardan**: se calculan como ganados − invertidos.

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
  "schema": 1,
  "meta": {"save_id": "uuid", "revision": 12, "updated_at": 1765190000, "game_version": "0.1.0"},
  "profile": {"character_id": "uuid", "name": "Lyra", "sex": "female", "created_at": 1765100000,
              "level": 4, "xp": 10, "bonus_talent_points": 0, "talents": {"def_vigor": 1}}
}
```

- Se guarda **al momento** al crear el héroe, subir de nivel o cambiar talentos. La XP se guarda a
  los 3 s, o al pasar la app a segundo plano o cerrarla.
- No se guardan atributos ni estadísticas: si cambia el balance, las partidas se reequilibran solas.
  Al cargar, `TalentTree.sanitize()` quita talentos eliminados, recorta rangos y devuelve los puntos
  si las reglas ya no dan para lo invertido.
- **Nuevo formato:** subir `SCHEMA_VERSION` y añadir el paso `n → n+1` en `SaveSystem._migrations()`.
- Una partida con `schema` mayor (de una versión más nueva) **no se carga ni se sobrescribe**: se
  aparta con el sufijo `.unreadable-<fecha>`, igual que una partida corrupta sin copia válida.
- **Nube (etapa futura):** `meta.save_id` y `revision` sirven para resolver conflictos. El
  documento completo se puede subir tal cual a Play Games Saved Games o a Firestore, añadiendo un
  segundo backend junto a `SaveSystem`.

## 6. Preparado para lo siguiente

- **Equipo:** `Equipment.Slot` (8 ranuras) y `set_slot_modifiers()` → fuente `equipment` de `CharacterStats`.
- **Armas:** la fusión y la mejora no cambian. Su daño entra por `outgoing_damage(weapon.get_damage())`.
  Pendiente: guardar el inventario y el contador de `WeaponInstance.uid`.
- **Habilidades mágicas:** `MAX_ENERGY`, `SPELL_COST` y `EFFECT_POWER` ya existen. Falta la reserva de energía en combate.
- **Misiones y mazmorras:** `grant_xp(cantidad, ExperienceSystem.SOURCE_QUEST / SOURCE_DUNGEON)`.
- **Desbloqueos:** añadir `{&"forja": 5}` a `feature_unlocks` y consultar `progression.is_feature_unlocked()`.
