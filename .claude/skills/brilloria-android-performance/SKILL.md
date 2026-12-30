---
name: brilloria-android-performance
description: Rendimiento gráfico de Brilloria en Android - FPS, tirones, llamadas de dibujo, triángulos, sombras, shaders que compilan tarde, memoria, tiempos de carga, la calidad gráfica Baja, Media y Alta, y los fallos de dibujo que sólo salen en el móvil. Úsalo cuando el juego «va lento», «da tirones», «se calienta» o «en el móvil se ve raro», cuando se pida optimizar o medir, y antes de dar por bueno cualquier cambio que añada mallas, materiales, partículas, luces o shaders o que toque project.godot, export_presets.cfg o GraphicsSettings. Para decidir cómo debe verse algo usa brilloria-art, brilloria-environment-art o brilloria-vfx; esta skill dice cuánto puede costar y cómo medirlo.
---

# Rendimiento en Android

Objetivo: 60 FPS estables en un Android de gama media con el renderizador Mobile. Se mide
antes y después con la misma herramienta; una optimización sin cifra no cuenta.

## Presupuesto

De docs/ASSETS.md, «Presupuesto orientativo»:

| | Tope |
|---|---|
| Escena visible | 100 000 triángulos y 150 llamadas de dibujo, sumando 3D, sombras y HUD (el HUD son unas 30) |
| Enemigo | 1 500 triángulos |
| Personaje | 3 000 triángulos |
| Luces | un sol con sombras; las puntuales, sin sombra |
| Texturas | atlas de paleta de 256 o 512 px, ETC2/ASTC |

El héroe supera su tope y está aceptado así: en el juego usa una versión ligera
(`HeroModel.lite_mesh`; la pícara, unos 5 100 triángulos de malla y 8 631 dibujados con
contorno y silueta; docs/AUDIT_V1.md §28). Que no suba.

## Dónde se ajusta

- **`GraphicsSettings`** (`scripts/main/graphics_settings.gd`), en tiempo de ejecución:
  60 FPS fijos, el 3D dibujado a 900 / 760 / 620 px de alto según la calidad y escalado,
  sombras del sol, cantidad de adorno y de partículas, y margen de los niveles de detalle.
  La tabla de qué cambia cada calidad está en su cabecera.
- **`project.godot` y `export_presets.cfg`, casi nunca.** Un cambio ahí (salvo la versión)
  cambia la huella nativa, y la actualización deja de ser un parche de contenido: el
  jugador tiene que instalar un APK entero (docs/RELEASES.md). Lo mismo pasa con
  `scripts/boot/boot.gd`, con un autoload y con un addon. Si un ajuste sólo puede ir ahí,
  díselo al usuario antes de tocarlo.
- Hoy en `project.godot`: renderizador `mobile`, MSAA 3D ×2, sombra direccional de 2048
  con filtro suave 1, y texturas ETC2/ASTC.

## Lo que ya está resuelto

| Problema | Solución del proyecto |
|---|---|
| Cientos de piezas de decorado | `MeshBatcher` (MultiMesh por celdas, lotes pequeños fundidos, una malla de sombra por celda o por trozo) |
| Modelo hecho de muchas piezas | `MergedParts`, `ModelMerger`, `SkinMerger` (una malla por material y pivote) |
| Mallas enteras a 100 px de alto | niveles de detalle (`lod_bias`, `GraphicsSettings.lod_threshold`, `HeroModel.lite_mesh`) |
| HUD con 300 llamadas | `CanvasBatch` |
| Tirón la primera vez que aparece algo | `ShaderPrewarm` |
| Mapa grande | trozos de 16 m generados en hilos (`scripts/world/streaming/`, docs/STREAMING.md) |
| Cambios de estado en la GPU | materiales cacheados en `ToonMaterials` (colores exactos, sin variaciones de ±0,01) |

La tabla completa, con el porqué de cada una, es la sección 5 de docs/ARCHITECTURE.md.
`tests/test_performance.gd` fija casi todas: si se pone en rojo, se ha deshecho una.

## Fallos que sólo salen en el móvil

Metal (el Mac) los esconde. Antes de publicar un cambio de dibujo, repite la captura o la
herramienta con el driver de Android:

```bash
tools/godot_bg.sh --rendering-driver vulkan --rendering-method mobile --path . -s res://tools/preview/<herramienta>.gd -- <opciones>
```

Ya ha pasado:

- Un `Decal` pintó de amarillo pálido todo lo que tocaba en un Galaxy S24 Ultra (v0.97.1).
  Ahora eso lo hace el shader del suelo.
- Un emisor de partículas que nace apagado se dibuja en Vulkan como láminas de luz enormes
  (docs/AUDIT_V1.md §52). Lo evita `ParticleGuard` y lo comprueba
  `tools/preview/check_idle_particles.gd`.
- Los parámetros por instancia de un efecto siempre visible llegaban mal en algunas GPU y
  dejaban una mancha de luz fija (`interact_glint.gdshader`, v0.83.0).
- Leer la pantalla o la profundidad desde un shader obliga a Mobile a copiarla cada
  fotograma. Ningún shader del juego lo hace.

## Medir

| Pregunta | Herramienta | Notas |
|---|---|---|
| ¿Cuánto dibuja este encuadre y qué pesa más? | `tools/preview/capture_place.gd -- <lugar> x,z nombre --breakdown` | `--hide <nodo>` quita algo antes de medir |
| ¿Cuánto añade cada enemigo, y un grupo? | `tools/preview/measure_combat.gd -- forest -40,-30 [--group N] [--census] [--detail]` | visibles, sombras y triángulos; mediana de 15 fotogramas |
| ¿Cuánto dibuja el héroe? | `tools/preview/measure_hero.gd` | con y sin silueta |
| ¿Qué script se lleva la CPU en una pelea? | `tools/balance/measure_cpu.gd -- [caso] [--split]` | `--headless --fixed-fps 60` |
| ¿Cuánto tarda en cargar cada lugar y cuánta memoria usa? | `tools/region/load_times.gd [-- lugar…]` | en frío y en caliente |
| ¿Se queda algo en memoria tras muchos viajes? | `tools/region/soak.gd -- [--laps 6] [--fight 12] [--slot N]` | `--headless --fixed-fps 60`; con ventana, también la memoria gráfica; sale con 1 si un lugar crece en cada vuelta |
| ¿Aguanta el mapa por trozos? | `tools/streaming/bench_streaming.gd [-- --seconds 40 --vsync]` | |

Las que dibujan se lanzan con `tools/godot_bg.sh`. Al leer las cifras:

- `capture_place` y el monitor cuentan las llamadas **visibles**. Las de sombras (entre 35
  y 70 en el bosque) y las del HUD van aparte, y el tope de 150 las incluye.
- El Mac va sobrado: sus milisegundos por fotograma no distinguen un caso de otro. Lo que
  vale para el móvil son las cuentas (triángulos, llamadas, memoria, milisegundos de
  generar un trozo) y que no haya tirones en el hilo principal.
- Un tirón es un fotograma de más de 40 ms (`PerfMonitor.HITCH_MS`).

En el teléfono: el contador de FPS se activa en Ajustes, y `PerfMonitor` (pulsación larga
en el contador de bajas) enseña las llamadas de dibujo y los últimos tirones con el evento
del juego que los precedió.

## Pendiente de medir en el móvil

No hay ninguna cifra tomada en un teléfono: ni FPS, ni milisegundos, ni temperatura. Todo
lo anterior se midió en un Mac. Hasta que el usuario pruebe en su móvil, escribe «medido
en Mac» y deja «verificado en Android» sin marcar. Una cuenta del Mac no es una promesa
de FPS.

## Antes de terminar

- [ ] Cifra de antes y de después con la misma herramienta y el mismo encuadre.
- [ ] Dentro del presupuesto, sumando sombras y HUD.
- [ ] Captura de antes y de después: lo que se ve no cambia, o el usuario aceptó el cambio.
- [ ] Con un cambio de dibujo: pasada con Vulkan.
- [ ] `tests/run_tests.gd` (cubre `test_performance` y `test_streaming`) y la prueba del
      juego.
- [ ] `project.godot`, `export_presets.cfg` y `boot.gd` intactos, o el usuario avisado de
      que toca APK.
- [ ] Informe con «medido en Mac» y «pendiente en Android» por separado.
