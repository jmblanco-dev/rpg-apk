---
name: brilloria-vfx
description: Efectos visuales y shaders de efecto de Brilloria - partículas, tajos, impactos, estelas, auras, sellos, ondas, destellos, avisos de ataque en el suelo y la «sensación» del golpe (parada de impacto, sacudida de cámara). Úsalo siempre que vayas a crear o retocar el efecto de una habilidad, un golpe, un jefe, el botín o un brillo (scripts/vfx/, shaders/, CombatFX, CPUParticles3D), o cuando se pida que algo «se note más», «brille» o «tenga más impacto», aunque nadie diga «VFX». También si aparece una luz o una franja rara ligada a un efecto. Para agua, suelo, niebla o la luz de una zona usa brilloria-environment-art; para la forma y el color de un arma, enemigo o personaje, brilloria-art; si el problema es que va lento, brilloria-android-performance.
---

# Efectos de Brilloria

Un efecto vale si se lee en medio segundo desde la cámara alta (ortográfica, 12 m de alto,
−48°), sobre hierba clara y en la pantalla de un móvil.

## Bucle: foto antes, foto después

1. Fotografía lo que hay antes de tocar y lee el PNG.
2. Cambia el código, repite la misma foto y compara las dos.
3. Enseña al usuario el antes y el después (SendUserFile) antes de darlo por hecho.

Todas se lanzan con `tools/godot_bg.sh --path . -s <script> -- <opciones>` (comandos base en
`AGENTS.md`) y escriben en `.preview/`:

| Qué quieres ver | Script y opciones | Sale en |
|---|---|---|
| Golpe, crítico, baja, golpe contra el suelo, caída del Draco, pisotón | `res://tools/preview/capture_fx.gd -- [prefijo]` | `fx_<prefijo>.png` |
| Un arma atacando, fotograma a fotograma | `res://tools/preview/capture_combat.gd -- <arma> [skill\|main] [--every N] [--frames N] [--wide]` | `combat_<arma>….png` |
| Una senda con su habilidad y sus estados | `res://tools/preview/capture_place.gd -- plaza --senda <id> [--still]` | `place_<nombre>.png` |
| Los ataques de Sylvaryn | `res://tools/preview/capture_dragon.gd` | `dragon_<paso>.png` |

## Reglas ya pagadas

Cada una costó una versión; el porqué va con ella.

- **Mezcla normal y color que contraste.** `blend_mix`, colores saturados u oscuros y un
  borde de tinta fino. Con aditivo y colores pálidos el efecto se lava sobre la hierba
  clara (los tajos antes de la v0.88.0). El aditivo queda para lo pequeño, lo que dura un
  instante o lo que va sobre fondo oscuro: destello de interacción, aura de conjunto,
  fogonazo de impacto (`impact_flash`), estela fantasma (`afterimage`), pilar de luz,
  estelas, proyectiles, rayos de luz y los halos y chispas de portales y puertas.
- **`CPUParticles3D`**, que es lo que usa todo el juego. Un emisor que nace apagado lo
  vigila solo `ParticleGuard`; si le cambias `amount` estando apagado, llama a
  `ParticleGuard.quiet(emisor)`. Sin eso, Vulkan (Android) dibuja restos de memoria: la
  franja de luz amarilla o blanca al salir de portales y cuevas (docs/AUDIT_V1.md §52).
- **Recursos de una vez.** Malla, material y curva se crean una vez y se comparten (los
  `static var` de `CombatFX`); lo que cambia de un efecto a otro va en `instance uniform`
  (color, progreso, intensidad), así todos usan un material. Excepción aprendida: en un
  efecto que está siempre en pantalla, saca la variación de la posición; los parámetros
  por instancia llegaban mal en algunas GPU de Android (`interact_glint.gdshader`, v0.83.0).
- **Cabecera de un shader de efecto:** `render_mode unshaded, cull_disabled,
  depth_draw_never, shadows_disabled` más la mezcla, y `fog_disabled` si la niebla no debe
  teñirlo.
- **El shader trabaja con lo que ya sabe:** UV, `TIME`, posición y uniformes. Leer la
  pantalla o la profundidad obliga al renderizador Mobile a copiarla cada fotograma; hoy
  ningún shader del juego lo hace.
- **Marcas en el suelo con una malla plana:** `ground_marker.gdshader`
  (`CombatFX.create_ground_marker`, `aim_strip`) o un shader propio como `dive_lane`. Un
  `Decal` pintó de amarillo media pantalla en un Galaxy S24 Ultra (v0.97.1) y ya no queda
  ninguno.
- **El brillo florece a partir de 1,1** (`glow_hdr_threshold` en `scenes/main/main.tscn`).
  Una emisión que pase de ahí se vuelve blanca: que sea a propósito.
- **Precalienta lo nuevo.** Cada combinación nueva de shader y estado se compila la primera
  vez que se dibuja y congela el móvil. Añádela a `ShaderPrewarm`: `_build` para efectos
  reales, `_effect_materials` para materiales que se crean bajo demanda.
- **Respeta la calidad gráfica:** `CombatFX.burst`, `streaks` y `poof` ya multiplican su
  cantidad por `GraphicsSettings.particle_scale()` (50 / 75 / 100 %). Un emisor propio no
  pasa por ahí: multiplica tú su `amount` si lleva muchas partículas (los pequeños, como
  el polvo de los pasos, van con cantidad fija).
- **El efecto vive en la escena y se libera solo** (`CombatFX._spawn`), así sobrevive a
  quien lo lanza. Lo que se repite sin parar (huellas) reutiliza un `MultiMesh`.

## Sensación del golpe

`CombatFX.hitstop(segundos)` (hoy entre 0,05 y 0,1 s según la habilidad), `camera_punch`,
`shake` y `slow_motion`. Una parada no se apila sobre otra ni sobre la cámara lenta:
`hitstop` ya lo descarta.

Antes de escribir una función nueva, mira las de `CombatFX`: `burst`, `hit_sparks`,
`weapon_impact`, `slash`, `impact_flash`, `shockwave`, `impact_ring`, `ground_slam`,
`light_pillar`, `streaks`, `poof`, `boss_impact`, `damage_number`, `floating_text`,
`coin_burst`, `level_up`.

## Avisos de ataque

Un aviso se rellena de 0 a 1 (`fill`) hasta que cae el golpe y cubre exactamente la zona
que hace daño. Los bots de `tools/balance/boss_duel.gd` también lo leen (ruedan al pisar
una marca): si cambias cómo se crea un aviso, vuelve a pasar el duelo.

## Dónde está cada cosa

- `scripts/vfx/combat_fx.gd`: la caja de herramientas (funciones estáticas).
- `scripts/vfx/<nombre>_fx.gd`: un efecto con vida propia por habilidad (remolino, sello,
  grietas, danza de sombras, embestida, orbe).
- `scripts/vfx/restore_wave.gd`: la vuelta del color; anima saturación, brillo y sol.
- `shaders/*.gdshader`: el comentario de cabecera de cada uno dice para qué sirve y desde
  qué versión.
- Materiales de lo que no es efecto: `ToonMaterials` (brilloria-art).

## Comprobar

- Coste del combate con el efecto nuevo:
  `tools/godot_bg.sh --path . -s res://tools/preview/measure_combat.gd -- forest -40,-30`
  (presupuesto y lectura de cifras en brilloria-android-performance).
- Emisores apagados y shaders con el driver de Android (Metal no enseña estos fallos):
  `tools/godot_bg.sh --rendering-driver vulkan --rendering-method mobile --path . -s res://tools/preview/check_idle_particles.gd -- --shots`
  Sale con 1 si un emisor apagado se dibuja o una captura sale quemada.
- Pruebas: `tests/test_particle_guard.gd`, `tests/test_sendas.gd` y la prueba del juego.

## Antes de terminar

- [ ] Foto de antes y de después, comparadas y enseñadas al usuario.
- [ ] Se lee sobre hierba clara y también en el bosque gris de la Penumbra
      (`capture_place.gd -- forest … --fresh`).
- [ ] Material compartido y registrado en `ShaderPrewarm`.
- [ ] Con emisores o shader nuevos: pasada con Vulkan.
- [ ] Unitarias y prueba del juego en verde.
- [ ] Informe que separa lo visto en captura del Mac de lo que falta ver en el móvil.
