Trabajamos en Brilloria, un ARPG móvil en horizontal hecho con Godot 4.7, en /Users/jmblanco/Mio/Proyectos/game. La versión publicada es la v0.50.7.

## Contexto

Jugué la región 1 completa, con todas las secundarias. Según el registro de partida fueron:
- 15 minutos de juego en total;
- el prólogo pasado a los 1 min 18 s;
- el capítulo acabado a los 13 min 30 s, en nivel 10 y sin ninguna muerte.

Falta contenido y falta dificultad. No quiero sacar regiones nuevas hasta que la región 1 esté pulida y bien llena.

Meta: que la región 1 dure entre 2 y 3 horas con las secundarias, y que el héroe salga de ella en nivel 10–12.

Antes de tocar nada, inspecciona el proyecto. No reescribas sistemas que funcionan: amplíalos. Lee primero:
- docs/ROADMAP.md
- docs/PENDING.md
- docs/EQUIPMENT.md
- scripts/region/region_one.gd (datos de la región)
- scripts/region/region_director.gd
- los builders: forest_builder, cave_builder, temple_builder y clearing_builder

## Lo que encontré revisando el código (comprobado en la v0.50.7)

- **Mochila.** No tiene límite: `HeroInventory.add` siempre la mete.
  - Lo que vende piezas es la venta automática de `QuickSellPanel` (`profile.auto_sell_quality`), aplicada en `CharacterProgression.collect_loot`.
  - Cuando eso pasa, `hud.show_loot` muestra «Mochila llena: vendida por N de oro», que es falso.
- **Diálogos.** `DialogueBox.play()` pausa el juego. `DialogueBox.say()` (los consejos de Lumo) no pausa, así que en el prólogo te pegan mientras lees.
- **Rarezas.**
  - Las tablas están en resources/economy/loot/*.tres y en resources/economy/chests/*.tres.
  - `RegionChest.roll`: el cofre épico da arma épica el 35 % de las veces que da arma.
  - Hay 3 cofres legendarios con pieza legendaria fija.
  - `WeaponFusion`: 3 armas iguales suben un grado sin tope, así que se puede llegar a mítica muy pronto.
- **Mapas.**
  - El bosque es un cuadrado abierto de 80×80 m (`HALF_SIZE` 40) que se genera entero al entrar.
  - La cueva mide 40×40 m.
  - El templo tiene 3 pisos de 32×32 m, con un puzzle y un campamento por piso.
- **Prólogo.** Tiene dos jefes: el guardián de gel (el limo grande) y la Raíz Apagada (withered_root).

## Lo que quiero, por fases

Haz una fase cada vez. Al acabar cada una:
1. pasa los tests unitarios y la prueba de humo;
2. haz capturas;
3. añade la entrada en el ROADMAP;
4. pregúntame si la publico.

### Fase 1 · v0.51.0: arreglos de base

1. **Inventario infinito de verdad.**
   - Quita la venta automática al recoger. La venta rápida a mano se queda.
   - Corrige o elimina el aviso de «Mochila llena».
   - Migra con cuidado las partidas guardadas que tengan `auto_sell_quality` puesto.
2. **Prólogo pausado.** Mientras se conoce el juego, cada cartel o consejo del prólogo pausa el juego hasta que se toca. No se recibe daño leyendo.
3. **Guías paso a paso, como en la mayoría de juegos.**
   - Ejemplo: al recibir el primer objeto, se resalta el botón del menú, luego la pestaña Equipo, luego la pieza y luego «Equipar». Lo demás está bloqueado o atenuado hasta completar el paso.
   - Lo mismo para la primera habilidad, los atributos o talentos, la forja y la fusión, y el mapa y los viajes.
   - Cada guía se ve una sola vez (con su bandera en la partida) y se puede saltar.
4. **Jefes.**
   - El jefe del prólogo es sólo el limo grande.
   - La Raíz Apagada sale del prólogo y pasa a ser subjefe del bosque o del templo, con su entrada y nombre. Decide tú dónde encaja mejor y justifícalo.
5. **Progresión de rarezas, difícil al principio como en otros ARPG.**
   - Las épicas, raras.
   - Las legendarias, sólo del jefe final de la región y de algún secreto muy escondido.
   - Las míticas, imposibles de conseguir en la región 1.
   - Pon tope de grado a la fusión y a las mejoras según la región o el nivel.
   - Revisa todas las fuentes (enemigos, cofres, jefes, fusión, forja) y documenta la tabla final en docs/EQUIPMENT.md.

### Fase 2: prueba técnica de mapa por trozos (streaming)

- Quiero comprobar si se puede tener un mapa grande que se vaya generando y renderizando por partes según avanzo, sin cargarlo de una vez.
- Haz un prototipo con trozos (chunks) generados y liberados por distancia, a ser posible en un hilo aparte (WorkerThreadPool) para que no haya tirones.
- Mídelo con el registro de partida (PlaytestLog) y con PerfMonitor.
- Dime los resultados antes de construir encima.

### Fase 3: bosque nuevo

- Una zona más grande, pero no un cuadrado que se recorre entero.
- Caminos delimitados por acantilados, ríos, zarzas o raíces, con varias subzonas de carácter propio.
- Atajos que se abren al volver, y secretos fuera del camino.
- Más enemigos variados, campamentos con algo de dificultad y alguna secundaria más.

### Fase 4: templo tipo mazmorra, al estilo de los templos de los Zelda (en mecánicas, sin copiar nada suyo)

- Más grande, con varias salas por piso conectadas.
- Llaves pequeñas, una llave del jefe, y mapa y brújula del templo.
- Un objeto propio del templo que abre caminos nuevos y se usa en los puzzles.
- Puzzles encadenados entre salas, retos de combate, un subjefe a mitad y el jefe al final.
- Que se tarde de verdad en completarlo.

## Reglas fijas

- Respóndeme siempre en español.
- Commit y push sólo cuando yo lo pida. Antes de publicar, pregunta «¿Lo publico como vX?».
- Al publicar:
  1. commit y push;
  2. tag anotado vX.Y.Z y push del tag;
  3. `gh run watch` de la release de Android;
  4. comprobar los assets y update.json.
- Al hacer commit:
  - Añade sólo `git add docs resources scenes scripts shaders tests tools` más los assets nuevos concretos.
  - No toques ni subas `.claude/`, `.github/workflows/pages.yml`, `web/` ni el `.github/workflows/android-release.yml` modificado.
  - Los mensajes de commit terminan con la línea Co-Authored-By de siempre.
- No toques project.godot ni export_presets.cfg. Se mantienen project-aether.apk/.pck y el paquete com.projectaether.game.
- Descargar cosas requiere mi permiso. Los assets (modelos, sonidos, texturas) se generan por código, como los de tools/.
- Nunca toques la partida real: las capturas usan `user://capture_save`.
- Nada de compras reales, pagos, anuncios, SDK de pago ni pantallas de compra falsas.
- Rendimiento en móvil: pocos emisores de partículas y materiales compartidos.
- Los 7 sistemas de docs/PENDING.md (jefe semanal, diarias, talentos mixtos, sets avanzados, altar de portales, gacha y curva fina de XP) NO se implementan hasta que yo lo pida.
- Pruebas, con el binario /Applications/Godot.app/Contents/MacOS/Godot:
  - Tests unitarios: `--headless --path . -s res://tests/run_tests.gd`.
  - Prueba de humo: `--headless --path . -s res://tests/smoke_main.gd`, unos 5 minutos.
  - Después de añadir archivos o class_name, ejecuta `--import`.
  - La comprobación del joystick «el héroe se queda quieto al soltar» falla de vez en cuando. Si puedes, arréglala.

Empieza por la fase 1. Antes de escribir código, dime en pocas líneas qué vas a cambiar en cada punto.
