# BRILLORIA — Arquitectura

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
assets/characters/kaykit/  # Personajes KayKit (.glb, CC0) y biblioteca de animaciones del héroe.
tools/kaykit/        # Herramienta que genera esa biblioteca desde el pack (no se usa en el juego).
docs/                # Arquitectura, hoja de ruta, recursos gráficos.
resources/
  weapons/           # WeaponData (.tres): una por variante de arma, con su pasiva y habilidad.
                     #        catalog.tres: armas elegibles (WeaponCatalog).
  enemies/           # EnemyData (.tres): una por tipo de enemigo.
  stats/             # StatBlock (.tres): valores base del héroe (vida, resistencia…).
  progression/       # ProgressionConfig, AttributeRules, talents/ (TalentData + catalog).
  appearance/        # HeroAppearance: un personaje KayKit cada uno (solo visual).
scenes/
  boot/boot.tscn     # Arranque: monta el parche de contenido descargado y pasa a loading.
  boot/loading.tscn  # Pantalla de carga (LoadingScreen): carga main en segundo plano.
  main/main.tscn     # Escena de juego: luz, entorno, arena, cámara, jugador, enemigos, HUD.
  player/player.tscn
  enemies/slime.tscn, enemies/spore_caster.tscn
  ui/hud.tscn
scripts/
  core/              # Componentes genéricos: HealthComponent, LevelComponent, StatBlock, InputSetup, IdUtil.
  character/         # Héroe: perfil, XP, atributos, estadísticas, talentos, aspecto (docs/CHARACTER.md).
  save/              # SaveSystem: JSON versionado y atómico en user://save.
  audio/             # Sfx: efectos y música por eventos (SoundBank en resources/audio/).
  session/           # GameSession: héroe activo y guardado. GameSettings: ajustes del jugador y vibración.
  items/             # Armas: WeaponQuality, WeaponData, WeaponInstance, WeaponInventory,
                     #        WeaponFusion, WeaponUpgrade, WeaponCatalog, AttackPattern, ProjectileData.
                     # Equipo: GearSlot, GearItem, GearTuning, HeroInventory, StarterKit, ArmorData, ArmorCatalog.
                     #        Diseño: docs/EQUIPMENT.md.
  economy/           # Wallet, MaterialData, MaterialCatalog, LootTable, LootRoll.
                     # (las reglas de la forja, en items/gear_forge.gd; su pantalla, en ui/forge/)
  player/            # Player (orquestador), PlayerMovement, PlayerDodge, PlayerCombat, PlayerSkill,
                     #        PlayerAnimator, HeroClips, Equipment.
  enemies/           # Enemy (base), EnemyData, EnemyBrain (IA base), Detour (rodeo), SlimeAI,
                     #        SlimeAnimator, SporeCasterAI, SporeCasterAnimator, EnemyProjectile, EnemySpawner.
  combat/            # TargetFinder, WorldQuery, MagicProjectile, DelayedBlast, WeaponPassive (+ passives/), WeaponSkill,
                     #        SkillAction (+ skills/). Ver docs/WEAPONS.md.
  camera/            # IsoCamera.
  ui/                # character/: CharacterCreation, CharacterSheet, HeroPreview. UiIcons.
                     #        WeaponsTab. Hud, UiStyle, TouchJoystick, AttackButton,
                     #        DodgeButton, SkillButton, EnemyBarsOverlay, UpdateDialog.
                     #        hud/: componentes del HUD (zona segura, héroe, vitales, minimapa,
                     #        menú, objetivo, enemigo, jefe, botín, interacción). Ver docs/HUD.md.
  vfx/               # CombatFX: partículas, números de daño, tajos, hitstop, sacudida de cámara.
  visuals/           # ToonMaterials, HeroModel (KayKit) y modelos provisionales (SlimeModel,
                     #        MushroomModel) y WeaponTrail.
  world/             # ArenaBuilder, PropFactory, MeshBatcher. ClearingBuilder (prólogo) y
                     #        ForestBuilder (exterior de la región 1). DunesBuilder (llegada a
                     #        la región 2). PortalAltar: altar de portales de la Plaza.
  region/            # WorldRegions: las seis regiones, su estado (sale de la historia), el
                     #        nivel de mundo y el viaje entre ellas (fase D; mapa del mundo en
                     #        ui/hud/world_travel_panel.gd).
                     # Región 1 (docs/REGION1.md): RegionOne (datos), RegionState (guardado),
                     #        RegionPuzzles (lógica pura), RegionDirector (une mundo, historia
                     #        y HUD), CaveBuilder y TempleBuilder (sobre InteriorBuilder) y sus
                     #        piezas (fogata, higuera, cofre, esquirla, foco de Penumbra).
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
| `Model` | `hero_model.gd` | Instancia el personaje KayKit elegido con sombreado toon y cuelga el arma de las manos (`handslot.r/l`). Expone `rig` (deformación), `character` (raíz de las animaciones), `sword`/`offhand`. |
| `Health` | `health_component.gd` | Vida, invulnerabilidad, señales `damaged`/`died`. |
| `Level` | `level_component.gd` | Fachada de `ExperienceSystem` para el HUD (nivel, XP, señales). |
| `Equipment` | `equipment.gd` | Arma en las manos (`WeaponInstance`, con la calidad de la que está puesta). Las ranuras y sus estadísticas viven en `HeroInventory`. |
| `Movement` | `player_movement.gd` | Aceleración/frenado hacia la velocidad objetivo. |
| `Dodge` | `player_dodge.gd` | Esquiva: coste, duración, invulnerabilidad, enfriamiento. |
| `Combat` | `player_combat.gd` | Selección de objetivo, ataque con botón (búfer y asistencia de puntería), combo y remate, proyectiles, estado de la pasiva y `deal_damage()` (único punto de daño del héroe). |
| `Skill` | `player_skill.gd` | Habilidades del arma (secundaria y principal): enfriamientos, energía y el `SkillAction` en curso. |
| `Animator` | `player_animator.gd` | Crea un `AnimationPlayer` (clips KayKit de `HeroClips`) y un `AnimationTree`; reacciona a las señales de combate, esquiva y habilidades. Encima, capa procedural: squash/stretch, estelas, polvo. |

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

Desde v0.48 (prompt de combate) cada enemigo tiene 2–3 ataques y **sólo avisa el fuerte**:
el limo añade un topetazo (`BUMP`) y el hongo un escupitajo (`SPIT`), ambos sin marca. Tras cada
ataque hay una ventana de castigo (`RECOVER`); `EnemyBrain.is_exposed()` la expone para los golpes
"con ventaja".

`BeastAI` (`beast_ai.gd`) es la IA común de los enemigos nuevos de la región 1: Lobo de ceniza,
Escarabajo acorazado, Champiñón saltarín y Espectro de raíz. Cada `kit` es una lista de ataques
(`STRIKE`, `LEAP`, `SLAM`, `CHARGE`, `CLOUD`, `ERUPT`, `BURROW`) con alcance, tiempos, daño
relativo y si avisa. `BeastModel` construye los cuatro modelos sin descargas y `BeastAnimator` los
anima por estado. `PoisonCloud` y `RootSpikes` son los efectos de la nube y de las raíces.
Datos y escenas salen de `tools/enemies/make_beasts.py`.

**Rodear lo sólido** (v1.0, `Detour`, `EnemyBrain.steer`): todas las IA andaban en línea
recta hacia el héroe y, con un tronco, una roca o una columna en medio, se quedaban
empujando contra ello. `Enemy` apunta en `world_contacts` las normales de lo sólido que
tocó en el último paso (el héroe y los demás enemigos no cuentan) y `steer()` devuelve la
velocidad con la que andar: la misma si nada corta el paso; si choca de frente, a lo largo
del estorbo, siempre con el mismo giro mientras dura el rodeo, hasta que el camino queda
libre. El lado se elige al empezar con unos pocos rayos (`_open_side`: dónde hay paso más
cerca, hasta 6 m); de frente y a igual distancia, cada enemigo tiene el suyo y una manada
se abre. Si en 3 s no lo libra o sólo se aleja, prueba el otro lado; si tampoco, descansa
2,5 s empujando de frente (un muro sin paso) y vuelve a intentarlo. Con el héroe en lo alto
de una loma no rodea nada: las lomas siguen siendo sitios tranquilos. `Detour` es sólo la
decisión, sin física, y tiene sus pruebas (`tests/test_detour.gd`). Una IA nueva pasa por
`steer()` lo que sea **andar**; las embestidas, los saltos y los viajes bajo tierra van en
línea recta a propósito y no pasan por ahí.

**Campamentos fijos**: cada mapa da `ArenaBuilder.camp_layout()` (grupos con sitio fijo) y
`EnemySpawner.spawn_camps()` los pone al cargar. Un grupo no reaparece al caer; vuelven todos al
descansar en una hoguera (`respawn_camps`), al morir o al entrar desde la Plaza (la escena se
recarga). Sin campamentos queda el modo antiguo de población continua; ya no lo usa ningún mapa
jugable.

**Escalado suave** (`EnemyScaling`): cada mapa tiene una franja de niveles (`main.zone_levels_for`,
subida al mínimo del nivel de mundo: 12 por cristal recuperado, `WorldRegions.with_floor`). El
enemigo toma el nivel del héroe acotado a esa franja y gana un 7 % de vida y un 6,5 % de daño por nivel
sobre `EnemyData.base_level`. Ningún golpe quita más del 40 % de la vida máxima del héroe
(`Player.MAX_HIT_FRACTION`).

**Vida por nivel de los enemigos comunes** (v1.0, `EnemyData.level_health`,
`EnemyScaling.health_at`): los que llevan ese campo multiplican además su vida por
`level_health` × su nivel. Lobo, seta, espectro y escarabajo llevan 0,75: ×1,5 a nivel 2,
×3,75 a nivel 5, ×9 a nivel 12 (`LEVEL_HEALTH_CAP`: por encima no crece más, no está
medido). El héroe gana daño mucho más deprisa que el +7 %, y sin esto un campamento caía en
1–2 s. Se aplica allá donde salgan (campamentos, emboscadas, salas de reto, oleadas de
misión). Los jefes no llevan el campo, y lo que invoca un jefe sale sin él
(`EnemySpawner.spawn_special(…, summon = true)`). El Códice enseña la vida al nivel para
el que está hecho cada enemigo.

**Muerte e incursión** (`RaidLedger`): al salir de la Plaza se guarda una foto de la cartera. Al
morir se pierde el 30 % del oro y de los materiales ganados desde entonces (nunca equipo ni gemas).
Se reaparece en la última hoguera encendida o usada para descansar, o en la Plaza si no hay ninguna.

`WorldQuery` (`scripts/combat/world_query.gd`) centraliza los rayos contra el mundo (capa 1,
obstáculos y muros) a la altura de los disparos: `hit_point()` y `has_line_of_sight()`.
`can_stand()` (v1.0) dice si alguien cabe de pie en un punto llegando desde otro: sin nada
sólido en el sitio (tampoco bajo) ni un muro por medio. Lo usa lo que coloca al héroe de
golpe, sin andar (la Ejecución); cualquier teletransporte nuevo debe pasar por ahí.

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
- Retroalimentación (v0.48):
  - tajo visual y destello;
  - partículas de impacto según el arma (`CombatFX.weapon_impact`);
  - número de daño por tipo (`CombatFX.Hit`): blanco normal, amarillo con ventaja, azul elemental y
    rojo crítico, más grande y con rayo;
  - retroceso;
  - *hitstop* acotado a 0,05–0,1 s según el peso del arma;
  - sacudida de cámara sólo en críticos, ultis y golpes recibidos.
- **Golpe con ventaja**: el enemigo está en su ventana de castigo (además recibe +15 % de daño) o la
  pasiva del arma da ventaja (Puñalada por la espalda, Lejanía a partir de ~6 m).
- **Bloqueo**: sólo pasivo. La Guardia del escudo tiene un 25 % de probabilidad de anular por
  completo un golpe frontal; no hay bloqueo activo. Desde la v1.0 la Guardia también suma
  daño según la defensa del portador (`docs/WEAPONS.md`).

### Animación

**Héroe.** Personaje KayKit con esqueleto (`Rig_Medium`) y clips de *KayKit Character
Animations* (`HeroClips` decide qué clip usa cada arma y habilidad). `PlayerAnimator` monta:

```
BlendSpace2D "loco" (espera del arma + correr adelante/atrás/izquierda/derecha; posición =
                     velocidad en el espacio del modelo → 8 direcciones)
  → OneShot "upper" (filtrado al torso: golpes en carrera y respingo; las piernas siguen corriendo)
  → OneShot "full"  (cuerpo entero: golpes parado, remates, esquiva, habilidades)
  → Blend2 "death"  (se queda en la pose de muerte)
```

- Cada clip de ataque guarda su instante de impacto (`contact`, medido por la herramienta).
  `PlayerAnimator.fit()` calcula velocidad y desfase para que ese instante coincida con el daño
  (`impact_point / swing_portion`): con armas rápidas se salta parte de la preparación en vez de
  acelerar más de ×2,4. Tras el golpe se deja ver una recuperación corta y la capa se funde.
- Las habilidades usan los tiempos de la propia habilidad (p. ej. el Salto del Juicio golpea justo
  en `jump_time`); las de golpes repetidos repiten en bucle el tramo del impacto.
- `Rig` queda fuera del árbol: lo usa la capa procedural (squash/stretch al golpear, recibir daño
  y aterrizar). Las imágenes residuales hornean la pose actual del esqueleto.

**Enemigos.** Procedural por estado de su IA (`SlimeAnimator`, `SporeCasterAnimator`) más
muelles `SquashSpring` para el rebote de gelatina e inclinarse hacia el lado del golpe
(`Enemy.hit_reacted`). Si el nodo `Animator` de un enemigo tiene `play_death()`, `Enemy` lo usa:
el slime revienta en gotas que salen despedidas y salpican alrededor del charco, y al hongo se
le vuela el sombrero entre esporas. Desde la v0.95.0 sólo los limos dejan charco del color del
cuerpo; el resto, ya caído, se hunde en la tierra con polvo (`Enemy._sink`) y deja una mancha
oscura y suave (`CombatFX.scorch`).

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

### Rendimiento en móvil

- `GraphicsSettings` (al abrir la partida y la creación, sólo en móvil): 60 FPS fijos (las
  pantallas de 120 Hz alternarían 120/60 y se notaría como tirones) y el 3D a ~900 px de alto,
  escalado; la interfaz sigue a resolución nativa. Por código, no en `project.godot`, para que
  las actualizaciones sigan siendo un parche.
- `ShaderPrewarm`: al empezar la partida dibuja durante 4 fotogramas, bajo el suelo y en
  miniatura, cada material y efecto del combate (enemigos con y sin destello, héroe con
  destello, residuales, tajo, estelas, proyectiles, ondas) y los dígitos de los números de daño.
  Así no se compilan shaders en mitad del combate.
- Imágenes residuales: 6 copias del personaje reutilizadas por héroe; sólo se les copia la pose
  de los huesos (la GPU deforma la malla).
- Los botones del HUD sólo se redibujan cuando cambia lo que pintan.
- `PerfMonitor`: pulsación larga en el minimapa (un toque abre el mapa grande). FPS, peor fotograma, gráfica,
  llamadas de dibujo y los últimos tirones (> 40 ms) con el evento que los precedió
  (`PerfMonitor.mark()`: golpe, muerte, aparición, esquiva, ataque, habilidad).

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
| Héroe KayKit (CC0) con nuestro sombreado toon; enemigos, armas y escenario por código | Las animaciones hechas a mano por código se veían rígidas; KayKit aporta un esqueleto y clips de calidad con el mismo estilo *chibi*. Las armas siguen siendo nuestras para conservar colores, calidades y estelas. |
| Biblioteca de animación generada por herramienta | Sólo se incluyen los clips usados, sin desplazamiento de raíz y con el impacto medido: el juego no necesita los 5 MB de `.glb` de animación. |
| Shader *cel* propio (`toon.gdshader` + `toon_light.gdshaderinc`) y contorno en espacio de pantalla (`outline.gdshader`) | Banda de luz suave con sombra fría, *rim* y brillo opcional; el contorno tiene grosor constante en píxeles y extruye por la posición local para no abrir grietas en aristas duras. Un único shader para personajes, decorado (color por instancia, convertido de sRGB a lineal) y suelo. |
| Suelo coloreado por píxel con una máscara horneada (`ground.gdshader`) | `ArenaBuilder` hornea camino/variación/manchas/exterior en una textura de 3 px/m (~90 ms en PC, una vez). Umbrales sobre la máscara interpolada → bordes de camino nítidos y redondeados sin geometría extra. |
| Sombra circular bajo personajes (`ToonMaterials.make_blob_shadow`) | Los personajes no proyectan sombra direccional (en piezas pequeñas se ve ruidosa); la del slime se encoge al saltar. |
| Actualizaciones híbridas: parche `.pck` o APK completo | La mayoría de cambios son de contenido y se aplican montando un `.pck` al arrancar, sin reinstalar. Lo nativo (motor, `project.godot`, exportación, arranque) se detecta con una huella y se distribuye como APK. Instalación con el `FileProvider` que ya trae Godot: sin plugin nativo ni Gradle. Ver `docs/RELEASES.md`. |
| HUD dibujado con `UiStyle` | Fuente gruesa redondeada del sistema (con respaldo), texto con contorno, barras y botones con borde oscuro y brillo. Un solo sitio para el estilo de la interfaz. |
| HUD en lotes (`CanvasBatch`) | Godot dibuja cada círculo, arco, polígono o caja redondeada con su propia llamada: el HUD hacía ~300 por fotograma. Cada control del HUD dibuja en un `CanvasBatch` (mismos métodos `draw_*` que `CanvasItem`) que lo junta todo en un lote de triángulos con color por vértice (`canvas_item_add_triangle_array`). El texto y las texturas vacían el lote y los dibuja el control, en su orden. Queda en ~30 llamadas; el coste de CPU es parecido. |
| Decoración con `MultiMeshInstance3D` (`MeshBatcher`) | Cientos de elementos en pocas llamadas de dibujo. |
| Sombra del decorado en un lote por pieza en el templo (`MeshBatcher.shadow_whole`) | En escenarios pequeños, los lotes partidos por celdas no proyectan sombra cada uno: un lote «sólo sombra» por pieza cubre el piso. Sombras del templo: de 33 a 16 llamadas. En el bosque no, porque la sombra dibujaría el mapa entero. |
| Trozos pequeños de lotes partidos, fundidos (`MeshBatcher.bake_split`, v1.0.1) | En la Plaza, un lote de 30 rocas partido en celdas eran 10 mallas de 3 piezas. Con las sombras por cuadrante (`shadow_cell`), de 149 a 117 llamadas sin contar el HUD. |
| Piezas iguales que se mueven con su nodo (`MovingLot`, v1.0.1) | Compuertas y palancas de la cascada y del canal: un lote por tipo en vez de tres llamadas por pieza. |
| Enemigo entero en una malla (`ModelMerger.whole`, `toon_pieces.gdshader`, v1.0.1) | Color, borde, brillo, emisión y contorno de cada pieza van en el vértice; un hueso por pivote. Tres llamadas por enemigo en vez de 7–11; una pelea de cinco, de 150 a 130 sin contar el HUD. |
| Piezas de enemigos fundidas (`ModelMerger`) | Los modelos procedurales (lobo, escarabajo, espectro, champiñón, Ciervo) funden las piezas del mismo pivote y material en una malla al construirse. La animación no cambia (mueve pivotes) y la malla fundida se guarda en caché por tipo de enemigo. Ciervo: de 41 mallas a 25; lobo: de 20 a 13. |
| Piezas de colores en una malla (`ModelMerger`, `by_color`, v0.98.0) | Los enemigos funden además las piezas toon lisas del mismo pivote aunque sean de otro color: el color va en el vértice (`ToonMaterials.toon_vertex`). Lo que brilla o cambia de color se queda aparte. Ciervo: de 25 mallas a 15; Sylvaryn: de 46 a 28. |
| Prendas con piel en una malla (`SkinMerger`, v0.98.0) | Las prendas KayKit sobre el esqueleto del héroe que comparten material (misma textura y tinte) se funden en una malla con una piel común; el rostro no. El héroe pasa de unas 45 llamadas de dibujo a 24. `HeroModel.wears_part` dice si una pieza está puesta, suelta o fundida. |
| Patas y brazos en una malla con esqueleto (`ModelMerger.rig`, v0.99.1) | Tras `merge(..., true)`, las piezas toon lisas de pivotes distintos (patas, brazos, cabeza) van a una sola malla con un `Skeleton3D`: un hueso por pivote, que `RigDriver` mueve cada fotograma a donde está su pivote, así la animación no cambia. El contorno sigue la dirección de cada pieza suelta, guardada en la tangente (`ToonMaterials.tangent_outline`). Lobo, escarabajo, champiñón saltarín y espectro: de 15–22 llamadas a 7–8; lanzaesporas: de 21 a 11. |
| Decorado fundido (v0.98.0) | Rueda del molino, higueras y núcleos de Penumbra funden sus piezas por material: la higuera pasa de 77 llamadas a 17 y la rueda de 21 a 3. |
| Viento en el shader (`wind.gdshaderinc`, `ToonMaterials.vertex_colored_sway`) | Hierba, flores, copas y arbustos se mecen en la GPU, sin coste en CPU; la fase sale de la posición de cada instancia. Lo comparten el toon y el contorno para que no se despeguen. Dos materiales más en todo el mapa (hierba y follaje). |
| Ambiente por zona (`ZoneAtmosphere`) | Sol, luz ambiente, ajuste de color y niebla de profundidad por lugar, cambiando valores del `Environment` que ya existía: sin efectos de pantalla nuevos. |
| Ver a través del decorado alto (`cutaway` en `wind.gdshaderinc`, `ToonMaterials.set_cutaway`) | Lo que queda por encima de la cabeza del héroe y entre él y la cámara (copas, tejados, peñas) se trama alrededor de él con un patrón 4×4 y se le quita el contorno: sin transparencia ni ordenar nada. La posición se pasa cada fotograma a unos pocos materiales compartidos, como el empuje de la hierba. |
| Partículas de ambiente que siguen a la vista (`AmbientDrift`) | Hojas, ceniza y brasas en un emisor pequeño sobre el punto que mira la cámara (`local_coords = false`), en lugar de cientos de partículas por todo el mapa. |
| Oclusión de contacto falsa (`ToonMaterials.contact_shadow`) | Mancha difuminada en la base de árboles, rocas y columnas, todas en un MultiMesh: una llamada de dibujo. Giro y forma salen de la posición, no del generador del mapa (no cambia el reparto del decorado). |
| Inercia del héroe (`PlayerAnimator._update_inertia`) | El modelo KayKit no tiene huesos de capa ni de pelo: el cuerpo entero (`Rig`) se inclina con un muelle amortiguado al acelerar, girar y frenar, y un único emisor suelta polvo al correr. |
| Campamentos fijos en lugar de aparición continua (`EnemySpawner.camps`) | Prompt de combate: el mapa se lee y se puede limpiar; las hogueras son el ritmo (descansar repone todo). |
| Una IA de datos para los enemigos nuevos (`BeastAI.kit_attacks`) | Cuatro enemigos con 2–3 ataques cada uno sin cuatro máquinas de estados distintas; un ataque nuevo es una línea de datos. |
| Cabezas KayKit partidas en rostro, cejas, pelo y barba (`HairKit`) | Peinado y barba independientes, con su color, sin modelar pelo nuevo: se separan por el color de la textura y por islas de triángulos, y bajo cascos y capuchas se ocultan piezas enteras en lugar de recortar la cabeza por alturas (dejaba huecos). Rostro fijo por sexo; el cráneo calvo del Bárbaro rellena la coronilla y la nuca. |
| Atravesar enemigos saliendo de la capa del héroe (`Player.set_phasing`) | Quitar sólo la máscara del héroe hacía que el `move_and_slide()` del enemigo lo sacara del solape: el héroe empujaba a los jefes. Fuera de su capa, los enemigos no lo ven; vuelve a ella cuando ya no solapa a ninguno. Los golpes enemigos miden distancias, no usan física. |
| Soltar el joystick al pausar o salir del árbol (`TouchJoystick.release`) | `Input.action_press()` deja la acción pulsada hasta que alguien la suelte, y el «levantar dedo» se pierde si llega en pausa. |
| Penalización de muerte por foto de la cartera (`RaidLedger`) | Cubre todo lo ganado (botín, cofres, recompensas) sin tocar cada fuente de oro, y dura entre mapas y al cerrar la app. |
| Una sola luz direccional con sombras ortogonales; sin luces puntuales | Rendimiento en gama media. El brillo del cristal es emisión + glow. |
| Partículas `CPUParticles3D` | Pocas partículas, coste predecible y compatible con todos los renderizadores. |
| Detección de golpes por distancia/ángulo en lugar de `Area3D` | Pocos enemigos; más simple, determinista y fácil de testear. Revisar si hay > 30 enemigos. |
| Tests con un ejecutor propio (`tests/run_tests.gd`) | Sin dependencias externas; se ejecuta en CI con `--headless`. |
