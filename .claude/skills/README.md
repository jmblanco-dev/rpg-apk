# Skills de Brilloria

Seis guías de trabajo del proyecto, una por área. Viven aquí, dentro del repositorio, y
se versionan con Git: no se suben a la cuenta de Claude ni se copian a `~/.claude/skills/`.

Cada una recoge lo que no se deduce leyendo el código: las reglas ya decididas y su
porqué, qué herramienta de `tools/` enseña o mide cada cosa, y qué comprobar antes de dar
el trabajo por hecho. Las cifras y las tablas siguen en `docs/`; las skills apuntan allí.

## Qué hace cada una

| Skill | Se ocupa de | Úsala cuando | No es para |
|---|---|---|---|
| [`brilloria-art`](brilloria-art/SKILL.md) | Lo que tiene silueta propia: héroe, armas, prendas, adornos de conjunto, enemigos, jefes y PNJ | Crear o cambiar un modelo, sus colores o sus materiales | El escenario; los efectos de habilidad |
| [`brilloria-vfx`](brilloria-vfx/SKILL.md) | Partículas, tajos, impactos, auras, avisos de ataque, shaders de efecto y la sensación del golpe | Un efecto nuevo o que «no se nota»; una luz rara ligada a un efecto | Agua, suelo y luz de zona |
| [`brilloria-environment-art`](brilloria-environment-art/SKILL.md) | El aspecto del mundo: suelo, agua, vegetación, rocas, decorado, niebla, luz y color de cada zona | «Enriquecer la zona», la cascada, la niebla, la luz, piezas de decorado | Decidir dónde va cada cosa |
| [`brilloria-level-design`](brilloria-level-design/SKILL.md) | El trazado: caminos, cruces, alturas, atajos, fogatas, campamentos, cofres, secretos, navegación y ritmo | Mover, añadir o quitar algo del mapa; una zona nueva; el jugador se pierde | Cómo se ve el sitio |
| [`brilloria-ui-ux`](brilloria-ui-ux/SKILL.md) | HUD, botones táctiles, menús, ficha, forja, mapa, diálogos, avisos y textos | Una pantalla o un texto nuevos; algo no se lee, se solapa o cuesta de pulsar | Lo que se dibuja sobre el mundo 3D |
| [`brilloria-android-performance`](brilloria-android-performance/SKILL.md) | Presupuesto, medición, calidad gráfica y fallos que sólo salen en el móvil | «Va lento», tirones, «en el móvil se ve raro»; antes de aceptar un cambio que añade mallas, materiales, partículas o shaders | Decidir el aspecto |

## Cómo se combinan

El orden habitual: primero **dónde y para qué** (level-design), luego **cómo se ve**
(art, environment-art, vfx, ui-ux) y al final **cuánto cuesta** (android-performance).

| Encargo | Consulta juntas |
|---|---|
| Habilidad nueva o retocada | `brilloria-vfx` + `brilloria-android-performance`; `brilloria-art` si cambia el arma |
| Enemigo o jefe nuevo | `brilloria-art` (modelo) + `brilloria-vfx` (avisos e impactos) + `brilloria-level-design` (dónde va y qué mueve en experiencia) + `brilloria-android-performance` |
| Zona o paraje nuevo, o enriquecer uno | `brilloria-level-design` → `brilloria-environment-art` → `brilloria-android-performance` |
| Arma o conjunto nuevo | `brilloria-art` + `brilloria-vfx` (tajo, aura) + `brilloria-ui-ux` (icono y ficha) |
| Pantalla, panel o aviso del HUD | `brilloria-ui-ux`; `brilloria-android-performance` si dibuja en cada fotograma |
| «En el móvil se ve raro» | `brilloria-android-performance` primero (reproducir con Vulkan) y después la skill del área que lo dibuja |
| «Va lento» en un sitio concreto | `brilloria-android-performance` + la skill de lo que más pesa en la medición |

Cuando dos skills hablan de lo mismo, manda la del área: el coste lo fija
`brilloria-android-performance` y los materiales de modelo, `brilloria-art`.

## Qué se carga solo y qué hay que pedir

Comprobado el 29 de diciembre de 2026 en la pestaña Code de la app de escritorio y con la
documentación de Claude Code (`code.claude.com/docs`: skills, memoria y subagentes).

| Dónde trabajas | Qué se carga solo | Qué hay que hacer a mano |
|---|---|---|
| Claude Code en la terminal y pestaña **Code** de la app de escritorio | Al abrir la sesión, el nombre y la descripción de cada skill de esta carpeta. El cuerpo de un `SKILL.md` entra cuando se invoca: Claude lo hace sola si el encargo encaja con la descripción. También `CLAUDE.md` de la raíz, que importa `AGENTS.md` | Nada. Para forzar una: `/brilloria-vfx` (o el nombre que toque) |
| Subagentes lanzados desde una sesión | No traen skills precargadas, pero pueden invocarlas | Nombrar en el encargo la skill que deben leer |
| Pestaña **Chat** de la app de escritorio y claude.ai | Nada de este repositorio: usan las skills de la cuenta, y este proyecto no sube las suyas | Adjuntar o pegar el `SKILL.md` que haga falta |
| Sesiones en la nube | Sin confirmar en la documentación | Tratarlo como lectura a mano |
| Otros agentes (Codex, Cursor, Gemini…) | `AGENTS.md` de la raíz, por convención | Seguir su tabla y leer el `SKILL.md` del área |

Este `README.md` no lo carga ningún cliente: se llega a él por el puntero de `AGENTS.md`.
Lo de la pestaña Chat es lo que se deduce de cómo funcionan las skills de cuenta; la
documentación consultada no lo dice de forma expresa.

## Si tu cliente no carga las skills

1. Busca en la tabla de arriba el área del encargo; si toca varias, mira «Cómo se combinan».
2. Lee entero el `SKILL.md` de cada una **antes** de abrir código.
3. Sigue su bucle (captura o medida antes y después) y su lista «Antes de terminar».
4. Di en el informe qué skills seguiste.

## Comprobar que se están usando

- En una sesión nueva de Claude Code, las seis `brilloria-*` salen en la lista de skills
  (escribe `/brilloria` y mira el autocompletado, o pregunta «¿qué skills del proyecto
  tienes?»).
- Pide algo de un área sin nombrar la skill («haz que el tajo del mandoble se note más»):
  la sesión debe invocar `brilloria-vfx` antes de tocar código y enseñarte una captura de
  antes y otra de después.
- Si no la invoca, dilo con `/brilloria-vfx` y avisa: la descripción de esa skill necesita
  las palabras que usaste.

## Mantenerlas

- Una carpeta por skill con su `SKILL.md`. En la cabecera, sólo `name` (igual que la
  carpeta, en minúsculas y con guiones) y `description` (una sola línea, sin «dos puntos y
  espacio» dentro, de menos de 1 024 caracteres): es lo que pide el estándar Agent Skills
  y lo que entiende cualquier cliente.
- La descripción decide cuándo se usa la skill: di qué cubre, con las palabras que usa
  quien pide el trabajo, y a qué otra skill ir para lo vecino.
- Cuando una regla cambie (una decisión nueva, un fallo nuevo del móvil, una herramienta
  nueva en `tools/`), cámbiala en la skill en el mismo commit que el código.
- Lo que aún no está decidido o medido se marca como tal («decisión abierta», «pendiente
  de medir en el móvil»), no se rellena.
- Antes de añadir una séptima, mira si cabe en una de éstas.
