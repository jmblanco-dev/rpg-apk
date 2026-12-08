# PROJECT AETHER — Arquitectura

Motor: **Godot 4.7 estable** · GDScript con tipado estático · Renderizador **Mobile** · Android, horizontal.

## 1. Principios

1. **Un nodo, una responsabilidad.** El jugador y los enemigos son escenas con componentes hijos
   (vida, movimiento, esquiva, combate, animación…). El script raíz sólo *orquesta*: decide el
   orden de actualización y comparte el estado mínimo.
2. **Datos separados del comportamiento.** Todo lo que un diseñador quiera ajustar vive en
   `Resource` (`.tres`): armas, enemigos, estadísticas base. El código no contiene números de diseño
   salvo valores por defecto.
3. **Actualización explícita.** Los componentes no tienen `_physics_process` propio: el orquestador
   llama a `tick(delta)` en un orden fijo. Evita errores sutiles de orden entre nodos.
4. **Sin autoloads ni buses de eventos** por ahora. `main.gd` conecta los sistemas entre sí
   (jugador ↔ HUD ↔ generador de enemigos). El estado que sobrevive a los cambios de escena (héroe
   activo, guardado) vive en `GameSession`, una clase con variables estáticas: así no se toca
   `project.godot` y el cambio sigue pudiendo publicarse como parche.
5. **Reglas de progresión puras y testeadas.** Fusión y mejora de armas, experiencia, talentos,
   estadísticas y guardado son clases `RefCounted` sin dependencias de escena, cubiertas por tests
   headless. Las estadísticas finales solo se calculan en `CharacterStats` (ver `docs/CHARACTER.md`).

## 2. Estructura de carpetas

```
project.godot
art/                 # Recursos gráficos importados (modelos .glb, texturas, audio). Vacío en el MVP.
docs/                # Arquitectura, hoja de ruta, recursos gráficos.
resources/
  weapons/           # WeaponData (.tres): una por variante de arma, con su pasiva y habilidad.
                     #        catalog.tres: armas elegibles (WeaponCatalog).
  enemies/           # EnemyData (.tres): una por tipo de enemigo.
  stats/             # StatBlock (.tres): valores base del héroe (vida, resistencia…).
  progression/       # ProgressionConfig, AttributeRules, talents/ (TalentData + catalog).
  appearance/        # HeroAppearance por sexo (solo visual).
scenes/
  boot/boot.tscn     # Arranque: monta el parche de contenido descargado y pasa a main.
  main/main.tscn     # Escena de juego: luz, entorno, arena, cámara, jugador, enemigos, HUD.
  player/player.tscn
  enemies/slime.tscn, enemies/spore_caster.tscn
  ui/hud.tscn
scripts/
  core/              # Componentes genéricos: HealthComponent, LevelComponent, StatBlock, InputSetup, IdUtil.
  character/         # Héroe: perfil, XP, atributos, estadísticas, talentos, aspecto (docs/CHARACTER.md).
  save/              # SaveSystem: JSON versionado y atómico en user://save.
  session/           # GameSession: héroe activo entre escenas y política de guardado.
  items/             # Armas: WeaponQuality, WeaponData, WeaponInstance, WeaponInventory,
                     #        WeaponFusion, WeaponUpgrade, WeaponCatalog, AttackPattern, ProjectileData.
  player/            # Player (orquestador), PlayerMovement, PlayerDodge, PlayerCombat, PlayerSkill,
                     #        PlayerAnimator, HeroAnimations, Equipment.
  enemies/           # Enemy (base), EnemyData, EnemyBrain (IA base), SlimeAI, SlimeAnimator,
                     #        SporeCasterAI, SporeCasterAnimator, EnemyProjectile, EnemySpawner.
  combat/            # TargetFinder, WorldQuery, MagicProjectile, DelayedBlast, WeaponPassive (+ passives/), WeaponSkill,
                     #        SkillAction (+ skills/). Ver docs/WEAPONS.md.
  camera/            # IsoCamera.
  ui/                # character/: CharacterCreation, CharacterSheet, HeroPreview. UiIcons.
                     #        WeaponsTab. Hud, UiStyle, StatusPanel, TouchJoystick, AttackButton,
                     #        DodgeButton, SkillButton, EnemyBarsOverlay,
                     #        UpdateDialog.
  vfx/               # CombatFX: partículas, números de daño, tajos, hitstop, sacudida de cámara.
  visuals/           # ToonMaterials y modelos provisionales (KnightModel, SlimeModel,
                     #        MushroomModel) y WeaponTrail.
  world/             # ArenaBuilder, PropFactory, MeshBatcher.
  boot/              # boot.gd: aplica el parche .pck antes de cargar el juego (sólo API del motor).
  update/            # UpdateChecker (parche o APK), UpdateDownloader (progreso + SHA-256),
                     #        UpdateStore (archivos en user://updates). Ver docs/RELEASES.md.
  main/              # main.gd: cableado de la escena de juego.
  debug/             # demo_driver.gd: piloto automático para capturas (argumento --demo).
shaders/             # toon (+ toon_light.gdshaderinc), outline, ground y ground_marker
                     # (telegrafía, anillo de objetivo, ondas).
tests/               # run_tests.gd (armas, actualizaciones, progresión, guardado) y smoke_main.gd (escena de juego).
```

## 3. Componentes y responsabilidades

### Jugador (`scenes/player/player.tscn`)

| Nodo | Script | Responsabilidad |
|---|---|---|
| `Player` (CharacterBody3D) | `player.gd` | Lee la entrada, ordena la actualización, resistencia, recibir golpes. Toma el héroe de `GameSession` y sus estadísticas de `CharacterStats`. |
| `Model` | `knight_model.gd` | Construye el modelo y expone sus *pivotes* (piernas, brazos, arma y mano izquierda). Las piezas del arma dependen de su estilo. |
| `Health` | `health_component.gd` | Vida, invulnerabilidad, señales `damaged`/`died`. |
| `Level` | `level_component.gd` | Fachada de `ExperienceSystem` para el HUD (nivel, XP, señales). |
| `Equipment` | `equipment.gd` | Arma equipada (`WeaponInstance`) y 8 ranuras que aportan modificadores. |
| `Movement` | `player_movement.gd` | Aceleración/frenado hacia la velocidad objetivo. |
| `Dodge` | `player_dodge.gd` | Esquiva: coste, duración, invulnerabilidad, enfriamiento. |
| `Combat` | `player_combat.gd` | Selección de objetivo, ataque con botón (búfer y asistencia de puntería), combo y remate, proyectiles, estado de la pasiva y `deal_damage()` (único punto de daño del héroe). |
| `Skill` | `player_skill.gd` | Habilidades del arma (secundaria y principal): enfriamientos, energía y el `SkillAction` en curso. |
| `Animator` | `player_animator.gd` | Crea un `AnimationPlayer` (biblioteca de `HeroAnimations`, una por arma) y un `AnimationTree`; reacciona a las señales de combate, esquiva y habilidades. Encima, capa procedural: squash/stretch, estelas, polvo. |

El modelo se orienta con `+Z` como "delante". El cuerpo físico no rota; sólo rota `Model`.

### Enemigos

`Enemy` (`enemy.gd`) es la base común: vida, retroceso, destello al recibir daño, muerte y
efectos. Su comportamiento lo decide un nodo hijo `AI` que hereda de `EnemyBrain` y devuelve
la velocidad deseada en `physics_tick(delta)`. Para un nuevo enemigo basta con:

1. Crear un `EnemyData` (`.tres`).
2. Crear un `EnemyBrain` nuevo (p. ej. `archer_ai.gd`) si el comportamiento difiere.
3. Crear la escena con su modelo y añadirla a `EnemySpawner.enemy_scenes`.

`SlimeAI` es una máquina de estados: `IDLE → CHASE → WINDUP → LEAP → RECOVER` (+ `STAGGER` al
recibir un golpe y `STUNNED` al ser aturdido; en el aire no se le puede aturdir). Durante
`WINDUP` dibuja en el suelo el área donde caerá; el jugador tiene tiempo de esquivar o salir.

`SporeCasterAI` (hongo lanzaesporas, a distancia): `IDLE → MOVE → AIM → RECOVER` (+ `STAGGER`,
`STUNNED`). Mantiene `preferred_distance` con el jugador moviéndose de lado; si una roca le tapa
la vista, rodea hasta recuperar la línea de visión. En `AIM` dibuja una línea roja en el suelo
(recortada en el primer obstáculo) y fija la dirección `aim_lock` s antes de disparar una
`EnemyProjectile`, que se detiene en los obstáculos y se puede esquivar rodando.

`EnemySpawner.spawn_weights` reparte la aparición entre `enemy_scenes` (ahora slime 2 : hongo 1).

`WorldQuery` (`scripts/combat/world_query.gd`) centraliza los rayos contra el mundo (capa 1,
obstáculos y muros) a la altura de los disparos: `hit_point()` y `has_line_of_sight()`.

### Combate híbrido

- `PlayerCombat` elige el enemigo vivo más cercano dentro de `acquire_range`, con histéresis
  para no cambiar de objetivo constantemente (sólo para orientar al jugador y la interfaz).
- **No hay ataque automático**: se ataca mientras el botón está pulsado (`attack_held`) o si se pulsó
  hace menos de `attack_buffer_time` (búfer). Cada golpe se orienta hacia el enemigo más cercano al
  alcance del arma (+`aim_assist` en cuerpo a cuerpo); sin enemigo, hacia donde empuja el joystick o
  hacia donde mira. Así uno puede acercarse y colocarse sin que el héroe se ponga a pegar solo.
- Cada arma tiene su forma de ataque, remate de combo, pasiva y habilidad (segundo botón):
  ver `docs/WEAPONS.md`.
- El golpe se resuelve en el *frame de impacto* (no al iniciar el ataque) y afecta a **todos** los
  enemigos dentro del arco del arma → el posicionamiento importa.
- Mientras ataca, el jugador se mueve más lento (`WeaponData.attack_move_multiplier`) y la esquiva
  cancela el ataque y el combo. Así, atacar tiene coste y esquivar a tiempo es la decisión clave.
- Retroalimentación: tajo visual, chispas, número de daño (crítico en grande), destello, retroceso,
  *hitstop* (~45 ms × peso del arma) y sacudida de cámara.

### Animación

**Héroe.** `KnightModel` es una jerarquía articulada:
`Rig → Body → {LegL/R → KneeL/R, Chest → {Head, Cape, ArmL/R → ElbowL/R → Offhand/Sword}}`.
`PlayerAnimator` monta:

```
BlendSpace2D "loco" (idle + correr adelante/atrás/izquierda/derecha; posición = velocidad
                     en el espacio del modelo → 8 direcciones, de lado o de espaldas al atacar)
  → OneShot "upper" (filtrado al torso: ataques y respingo; las piernas siguen corriendo)
  → OneShot "full"  (cuerpo entero: voltereta, habilidades, torbellino)
  → Blend2 "death"  (se queda en la pose de muerte)
```

- Los clips de ataque duran 1 s y se reproducen a la duración real del golpe; su impacto cae en
  `impact_point / swing_portion`, el mismo instante en que se aplica el daño.
- Los clips de habilidad usan los tiempos de la propia habilidad (p. ej. el Salto del Juicio cae
  justo en `jump_time`, cuando golpea).
- `Rig` queda fuera del árbol: lo usa la capa procedural (squash/stretch al golpear, recibir daño
  y aterrizar).
- Las vueltas completas (voltereta, torbellino…) saltan de 2π a 0 antes del fundido de salida
  (`HeroAnimations._snap_turn`): si no, la mezcla con la locomoción desharía el giro hacia atrás.

**Enemigos.** Procedural por estado de su IA (`SlimeAnimator`, `SporeCasterAnimator`) más
muelles `SquashSpring` para el rebote de gelatina e inclinarse hacia el lado del golpe
(`Enemy.hit_reacted`). Si el nodo `Animator` de un enemigo tiene `play_death()`, `Enemy` lo usa:
el slime revienta en un charco y al hongo se le vuela el sombrero.

### Entrada

`InputSetup` registra las acciones por código (`move_*`, `attack`, `dodge`, `skill`, `ultimate`, `character`) con teclado y mando
(ataque J/Enter/A, rodar Espacio/Shift/B, secundaria E/X, principal Q/R/RB, ficha C/Tab/Y).
El joystick virtual **inyecta** su vector con `Input.action_press(acción, intensidad)`: el
jugador lee siempre `Input.get_vector(...)` y no sabe si la entrada viene del teclado o de la
pantalla táctil. Los botones táctiles emiten señales que `Hud` conecta al jugador:
`AttackButton` (grande, esquina inferior derecha) → `Player.set_attack_pressed()`, y en arco sobre él,
de izquierda a derecha, `DodgeButton` → `request_dodge()`, `SkillButton` secundaria y principal →
`request_skill()`. Los tres pequeños se colocan relativos al botón de ataque (`anchor` + desplazamiento).

### Interfaz

`Hud` (CanvasLayer) contiene controles dibujados por código (`_draw`), sin texturas, que se
adaptan al tamaño de pantalla. Se usa `stretch_mode = canvas_items` + `aspect = expand` con
base 1280×720: la altura lógica es siempre 720 y en pantallas más anchas se ve más mundo.

## 4. Sistema de armas

```
WeaponData (Resource, definición estática)   WeaponInstance (Resource, ejemplar del jugador)
  variant_id   ← clave de fusión               data: WeaponData
  family_id    ← agrupación (espadas…)          quality: WeaponQuality.Grade
  daño base, daño por nivel, velocidad…         level: int
  costes de mejora                              get_damage()
```

- **Calidad** (`WeaponQuality.Grade`): Común, Poco común, Rara, Épica, Legendaria. Sólo cambia por
  fusión. Multiplica las estadísticas.
- **Nivel**: sube con oro y materiales (`WeaponUpgrade.get_upgrade_cost()` / `apply_level_up()`).
  No toca la calidad.
- **Fusión** (`WeaponFusion.fuse(inventario, [a, b, c])`):
  - Exactamente `FUSION_COST = 3` unidades, siempre, sea cual sea el grado.
  - Mismo `variant_id` **y** mismo grado. Misma familia no basta.
  - Las tres deben ser instancias distintas y estar en el inventario.
  - Legendaria no se puede fusionar.
  - **Atomicidad**: primero se valida todo; después `WeaponInventory.apply_transaction()` construye
    la nueva lista y la asigna en una sola operación. Si algo falla, el inventario no cambia.
  - Decisión: el resultado conserva el **nivel más alto** de las tres para que el jugador no pierda
    lo invertido. Cambiarlo es una línea en `WeaponFusion._result_level()`.

Añadir una arma nueva = crear un `.tres` con otro `variant_id` (con su pasiva y habilidad) y añadirla
a `catalog.tres`. La fusión no cambia. Detalles de combate en `docs/WEAPONS.md`.

## 5. Decisiones técnicas

| Decisión | Motivo |
|---|---|
| El joystick se llama `TouchJoystick` | Godot 4.7 ya trae una clase nativa `VirtualJoystick`. |
| Modelos provisionales construidos por código (primitivas suaves, proporciones *chibi*, sombreado *cel* + contorno) | Validar mecánicas sin depender de descargas; el aspecto es coherente y estilizado. Se sustituirán por `.glb` CC0 manteniendo la interfaz de pivotes del modelo. |
| Animación del héroe con `AnimationTree` sin esqueleto | El modelo es jerárquico (cadera, cintura, hombros, codos, rodillas) y los clips animan esos nodos por ruta: animación real, mezclas y filtros sin `Skeleton3D` ni archivos externos. Los clips se generan por código (`HeroAnimations`) porque dependen del arma y de los tiempos de sus habilidades. Si algún día se usa un modelo con esqueleto, sólo cambian las rutas de las pistas. |
| Shader *cel* propio (`toon.gdshader` + `toon_light.gdshaderinc`) y contorno en espacio de pantalla (`outline.gdshader`) | Banda de luz suave con sombra fría, *rim* y brillo opcional; el contorno tiene grosor constante en píxeles y extruye por la posición local para no abrir grietas en aristas duras. Un único shader para personajes, decorado (color por instancia, convertido de sRGB a lineal) y suelo. |
| Suelo coloreado por píxel con una máscara horneada (`ground.gdshader`) | `ArenaBuilder` hornea camino/variación/manchas/exterior en una textura de 3 px/m (~90 ms en PC, una vez). Umbrales sobre la máscara interpolada → bordes de camino nítidos y redondeados sin geometría extra. |
| Sombra circular bajo personajes (`ToonMaterials.make_blob_shadow`) | Los personajes no proyectan sombra direccional (en piezas pequeñas se ve ruidosa); la del slime se encoge al saltar. |
| Actualizaciones híbridas: parche `.pck` o APK completo | La mayoría de cambios son de contenido y se aplican montando un `.pck` al arrancar, sin reinstalar. Lo nativo (motor, `project.godot`, exportación, arranque) se detecta con una huella y se distribuye como APK. Instalación con el `FileProvider` que ya trae Godot: sin plugin nativo ni Gradle. Ver `docs/RELEASES.md`. |
| HUD dibujado con `UiStyle` | Fuente gruesa redondeada del sistema (con respaldo), texto con contorno, barras y botones con borde oscuro y brillo. Un solo sitio para el estilo de la interfaz. |
| Decoración con `MultiMeshInstance3D` (`MeshBatcher`) | Cientos de elementos en pocas llamadas de dibujo. |
| Una sola luz direccional con sombras ortogonales; sin luces puntuales | Rendimiento en gama media. El brillo del cristal es emisión + glow. |
| Partículas `CPUParticles3D` | Pocas partículas, coste predecible y compatible con todos los renderizadores. |
| Detección de golpes por distancia/ángulo en lugar de `Area3D` | Pocos enemigos; más simple, determinista y fácil de testear. Revisar si hay > 30 enemigos. |
| Tests con un ejecutor propio (`tests/run_tests.gd`) | Sin dependencias externas; se ejecuta en CI con `--headless`. |
