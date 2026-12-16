# Mapa por trozos (streaming): prueba técnica

Fase 2 del brief de la región 1 (`docs/prompts/region1_expansion.md`). La pregunta era si
se puede tener un mapa grande que se genere y se dibuje por partes según avanzas, sin
cargarlo de una vez. Empezó como prototipo aparte; **desde la v0.52.0 el exterior de la
región 1 se carga así** (ver «En el juego (v0.52.0)» al final).

## Qué hay

- `scripts/world/streaming/chunk_streamer.gd` (`ChunkStreamer`): divide el suelo en
  trozos de 16 m. Mantiene cargados los que están a `load_radius` trozos del héroe y libera
  los que pasan de `keep_radius` (el margen evita que un trozo entre y salga al ir y venir
  por el borde). Genera en el WorkerThreadPool (como mucho 4 trozos a la vez). En el hilo
  principal sólo engancha el trozo ya hecho y le pone la colisión: uno por fotograma,
  empezando por el más cercano. `load_now()` carga lo de alrededor de golpe (al entrar
  en la zona, tras la pantalla de carga).
- `scripts/world/streaming/forest_chunks.gd` (`ForestChunks`): genera un trozo de bosque.
  Sale sólo de su coordenada y de la semilla, así que es igual se genere cuando se genere
  y en el hilo que sea. Usa las mismas piezas (`PropFactory`) y los mismos materiales
  compartidos (`ToonMaterials`) que el bosque actual, con su suelo de 1 m de rejilla, dos
  caminos largos y obstáculos en los troncos. Las mallas y los materiales se crean antes en
  el hilo principal (`prepare`), y la física se toca sólo en el principal (`finish`).
- `tools/streaming/bench_streaming.gd`: el banco de pruebas (abajo).
- `tests/test_streaming.gd`: qué se carga y qué se libera, cómo se llena con hilos, que un
  trozo es igual en cualquier hilo y que no hay troncos en los caminos.

## Cómo se midió

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path . -s res://tools/streaming/bench_streaming.gd -- --seconds 30
```

Con ventana (sin `--headless` no se dibuja nada), 1280×720, sin vsync, renderizador
`mobile`, en un MacBook Pro M1 Max. Recorre cada caso a la velocidad del héroe (5,6 m/s)
con la cámara del juego (`IsoCamera`), y al final hace un viaje (salto a la otra punta,
como con una fogata) y una carrera a ×3 para forzar la carga. Cuenta los fotogramas con
los mismos umbrales que `PlaytestLog` y `PerfMonitor` (tirón: más de 40 ms; FPS bajos:
menos de 30), con el panel de `PerfMonitor` en pantalla, y apunta cada trozo enganchado con
`PerfMonitor.mark(&"chunk")`, para que un tirón lo pudiera señalar como causa. Escribe
`.preview/streaming/results.json` y una captura por caso.

## Resultados (v0.51.0, M1 Max)

| Caso | Entrar (ms) | ms/fotograma media · p99 · máx | Tirones >40 ms | Draw calls media (máx) | Triángulos por fotograma | Memoria (MB) | Generar un trozo, ms (media · máx) | Enganchar, ms máx | Fotogramas con hueco |
|---|---|---|---|---|---|---|---|---|---|
| Bosque actual, 80×80 m, todo al entrar | 757 | 5,1 · 17,1 · 26 | 0 | 96 (173) | **4,64 M** | 19,1 | — | — | — |
| Mapa 384×384 m de golpe (576 trozos) | 340 | 4,7 · 17,5 · 28 | 0 | 102 (120) | 351 k | 73,6 | — | — | — |
| Trozos, hilo principal, radio 2 | 16 | 4,7 · 18,2 · 27 | 0 | 67 (81) | 268 k | 3,4 | 0,9 · 3,1 | 0,8 | 10 |
| Trozos + WorkerThreadPool, radio 2 | 18 | 4,6 · 18,9 · 27 | 0 | 68 (81) | 268 k | 3,4 | 1,7 · 6,4 | 0,6 | 10 |
| Trozos + WorkerThreadPool, radio 1 | 11 | 4,6 · 18,8 · 32 | 0 | 55 (69) | 216 k | 1,4 | 1,7 · 7,4 | 0,8 | **112** |
| Trozos + WorkerThreadPool, radio 2, doble densidad | 25 | 4,8 · 18,9 · 28 | 0 | 79 (95) | 558 k | 4,7 | 2,4 · 5,2 | 0,7 | 10 |

Radio 2 son 5×5 trozos (80×80 m cargados alrededor del héroe, unos 33 de media contando el
margen); radio 1, 3×3 (48×48 m). «Fotogramas con hueco»: fotogramas en que faltaba algún
trozo de los 3×3 que rodean al héroe. En radio 2 son sólo los del viaje: al aparecer lejos,
todo lo de alrededor está en unos 40–50 ms (3 fotogramas), tapado por el fundido del viaje.
La memoria es la que el caso suma a la del motor. Los nodos van de 300 a 1 050 por trozos,
frente a 13 000 con el mapa grande de golpe.

## Qué dicen

1. **Se puede.** Un mapa de 384×384 m (23 veces el bosque actual) por trozos cuesta lo
   mismo por fotograma que uno pequeño. Se entra en 16 ms en vez de 757, y ocupa 3,4 MB en
   vez de 73,6 (de golpe) o 19 (el bosque actual). No hubo ningún tirón en ningún caso.
2. **El hilo aparte hace falta en el móvil, aunque en el Mac no se note.** Generar un trozo
   cuesta 1–3 ms en el M1 Max; en un móvil de gama media puede costar 4–8 veces más (5–25 ms, sin medir),
   lo que en el hilo principal sería un tirón por trozo. Con el WorkerThreadPool, al hilo
   principal sólo le toca enganchar (≤ 0,8 ms). En los hilos tarda algo más (1,7 frente a
   0,9 ms de media) porque van a núcleos de eficiencia y a la vez, pero no importa: va por
   detrás.
3. **Radio 2, no 1.** Con radio 1 se ven trozos por aparecer en el borde de la pantalla
   (112 fotogramas con hueco solo andando); con radio 2, ninguno salvo al viajar.
4. **Hallazgo aparte, y el más útil ya mismo: el bosque actual dibuja 4,6 millones de
   triángulos por fotograma.** Tiene unos 640 000 triángulos de decorado, y todos se dibujan
   siempre: cada MultiMesh agrupa las piezas de todo el mapa, así que su caja ocupa el mapa
   entero, la cámara nunca la deja fuera, y además se pinta el contorno y las cascadas de
   sombra. Con MultiMesh por trozo de 16 m se dibuja sólo lo que se ve: el mismo bosque de
   384 m cargado entero dibuja 351 000. En el Mac no cambia los ms (la GPU sobra), pero en
   un móvil es probablemente lo que más pesa. Se arregla sin streaming: basta con que
   `MeshBatcher` agrupe por celdas.

## Lo que no se ha medido

- **En el móvil.** Todo esto es en el Mac, que va muy sobrado: los ms por fotograma no
  distinguen los casos. Lo que sí vale para el móvil son las cuentas (triángulos, draw
  calls, memoria, ms de generar y enganchar) y la ausencia de tirones en el hilo principal.
  Para medirlo allí haría falta poder lanzar este banco desde el juego (una opción oculta
  en Ajustes, por ejemplo) y leer el `PlaytestLog`.
- **GPU por separado.** `viewport_get_measured_render_time_gpu` devuelve 0 en el Mac con
  este renderizador; el banco lo guarda igualmente en el JSON por si en el móvil sí lo da.
- **Lo que no es decorado.** El prototipo sólo pone suelo, árboles, hierba y piedras.
  Lo que tiene estado (enemigos de campamento, cofres, PNJ, puzzles, esquirlas, la
  restauración del color) tendría que vivir fuera de los trozos: datos fijos de la región,
  como hoy en `RegionOne`, que se crean al entrar su trozo y recuerdan su estado en la
  partida. El color que vuelve (el shader de Penumbra con focos) funciona con cualquier
  malla y no depende de los trozos.
- **Minimapa y mapa grande.** Hoy los dibuja el propio builder del bosque. Con trozos
  saldrían de los datos de la región (caminos, zonas), no de lo cargado.

## Propuesta para la fase 3

- El bosque nuevo, por trozos de 16 m con radio 2 y generación en el WorkerThreadPool, con
  `load_now()` tras la pantalla de carga.
- Diseño a mano encima: caminos, acantilados, ríos y subzonas como datos de la región (igual
  que hoy `PATHS_R1` y `ZONES`); los trozos rellenan el decorado alrededor y respetan esos
  datos.
- Antes, y aunque no se haga lo demás: agrupar el decorado de las zonas actuales (Plaza,
  claro, bosque, cueva, templo) en MultiMesh por celdas, para que la cámara deje fuera lo
  que no ve.

## En el juego (v0.52.0)

- `ForestBuilder` construye lo fijo (aldea, fogatas, higueras, cascada, puertas, río,
  colisiones del trazado) y crea un `ChunkStreamer` con `ForestDecor` como generador:
  trozos de 16 m, radio 2 (5 × 5 cargados), soltar a más de 3, generación en el
  WorkerThreadPool. `main.gd` llama a `stream_around(héroe)` tras colocarlo: carga ya lo de
  alrededor (`load_now`) y precalienta los sombreadores.
- `ForestDecor` lee `ForestLayout` (caminos, río, acantilados, raíces, zarzas) y
  `RegionOne` (lo reservado): cada trozo trae su suelo (los cuatro canales de la máscara en
  el color de los vértices, `ground.gdshader` con `vertex_mask`), su decorado con el estilo
  de la subzona, las rocas de acantilados y bordes que caen en él y sus troncos con
  colisión. Usa los materiales apagables del builder: el color que devuelven las higueras
  y el cristal les llega igual que al resto. `is_free` cuenta el trazado y los troncos de
  los trozos enganchados.
- **Probado 32 m con radio 1**: el doble de triángulos (440 000) y casi las mismas llamadas
  de dibujo. Se queda en 16 m.
- **Llamadas de dibujo**: con el HUD oculto, el 3D del bosque son unas 110 (los trozos,
  unas 55). El resto de lo que marca el monitor (~350) es el HUD.
- **Precalentado**: sin él había tirones de 300–550 ms la primera vez que la cámara veía
  algo (una puerta, un charco): se compilaba su combinación de malla y material. Al entrar,
  durante tres fotogramas, se dibuja todo lo fijo sin recorte y una copia de cada pieza de
  los trozos con cada material. Queda uno de 57 ms junto al templo.

| Caso (M1 Max, 1280×720, sin vsync, 40 s + viaje + carrera ×3) | Entrar | ms/fotograma media · p99 | Tirones > 40 ms | Llamadas | Triángulos | Memoria | Viaje listo | Generar trozo (media · máx) |
|---|---|---|---|---|---|---|---|---|
| Bosque hasta la v0.51.0 (80 × 80, todo al entrar) | 757 ms | — | 0 | — | 4,64 M | 19,1 MB | — | — |
| Bosque v0.52.0 (240 × 200, por trozos) | 202 ms | 7,6 · 19,9 | 1 (57 ms) | 109 | 290 000 | 23,2 MB | 87 ms | 6,3 · 11,1 ms |
| Bosque v0.53.0 (piezas pintadas) | 352 ms | 4,7 · 17,4 | 1 (52 ms) | 123 | 267 000 | 24,8 MB | — | 6,6 · 11,6 ms |
| Bosque v0.54.0 (jefes, atajos, murallas de raíces) | 308 ms | 8,3 · 10,7 (topado a 120 Hz) | 1 (42 ms) | 121 | 244 000 | 25,1 MB | — | 8,8 · 18,2 ms |

### Las demás zonas: lotes por celdas

`MeshBatcher.cell_size` (16 m en Plaza, claro, cueva y templo): los lotes de más de 24
piezas (hierba, copas, troncos…) se parten por celdas y la cámara deja fuera las que no ve;
los pequeños siguen en uno (partirlos todos triplicaba las llamadas de dibujo).

| Zona (sin HUD) | Antes: llamadas · triángulos | Ahora: llamadas · triángulos |
|---|---|---|
| Claro del portal | 155 · 818 000 | 220 · 497 000 |
| Plaza del Corazón | 139 · 1 312 000 | 241 · 738 000 |
| Cueva de raíces | 294 · 399 000 | 314 · 318 000 |
| Templo (piso 1) | 302 · 369 000 | 302 · 368 000 |

Lo que más pesa en la Plaza y el claro son las copas y rocas (`PropFactory.blob`, 396
triángulos cada una, con contorno y sombra): aligerarlas es trabajo de las piezas de la
v0.53.0.

v0.53.0: las piezas pintadas bajan triángulos e instancias, pero hay más mallas distintas por
trozo (setas de tres colores, dos árboles muertos, dos peñas…) y suben un poco las llamadas
de dibujo. Entrar tarda más porque se precalientan más combinaciones de malla y material.

Pendiente: medir en un móvil de gama media (no se ha podido aquí).
