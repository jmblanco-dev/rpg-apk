# BRILLORIA — Diseño narrativo

> Estado: **aprobado** (diciembre de 2026), con las decisiones de §12. Los nombres de personajes
> se mantienen; los de los jefes, también, y cada jefe tendrá aspecto propio (§9). Plan por fases
> en §11. La pantalla de carga y el icono ya usan esta identidad.

## 0. En una frase

Un mundo de color que se está apagando: el viajero llega por un portal, despierta los seis cristales
que sostienen la luz de Brilloria y descubre que la Penumbra no es el enemigo, sino la mitad del
mundo que nadie quiso escuchar.

## 1. Tono y pilares

- **Luminoso, no oscuro.** Fantasía de colores saturados, humor amable y peligro real pero nunca
  sombrío. La amenaza se ve como _desaturación_: lo que la Penumbra toca pierde el color.
- **Sin elegido.** El jugador no es un héroe predestinado; es alguien que llegó y decidió quedarse.
  Los NPC lo tratan como a un vecino útil, no como a un mesías.
- **Lo que haces se ve.** Cada cristal restaurado transforma su región de forma visible y
  permanente (§7). Es la recompensa principal, por encima del botín.
- **Sesiones cortas.** Pensado para móvil: misiones de 3–8 minutos, cada capítulo cerrable en una
  tarde.

## 2. El mundo

**Brilloria** es un archipiélago de tierras unidas por luz. En su centro flota el **Corazón de
Brilloria**, un cristal que reparte la luz a seis **cristales primordiales**, uno por región. Los
cristales mantienen vivos el color, las estaciones y los caminos entre regiones.

**La Penumbra** es una niebla gris que apaga el color. Donde avanza, las plantas se vuelven de ceniza,
la gente olvida canciones y los animales se convierten en **apagados** (los enemigos comunes). En el
juego, la Penumbra es la razón de los enemigos y de las zonas bloqueadas.

### Las seis regiones

| # | Región | Cristal | Color | Qué pierde con la Penumbra | Qué gana al restaurarse |
|---|---|---|---|---|---|
| 1 | Bosque Esmeralda | Vida | Verde | Los árboles se petrifican, las luciérnagas no brillan | Florece, vuelven las luciérnagas, se abren raíces-puente |
| 2 | Dunas Doradas | Sol | Oro | Sol frío, oasis secos | Oasis llenos, espejismos que revelan caminos ocultos |
| 3 | Picos de Cristal | Hielo | Celeste | Hielo turbio que no refleja | Lagos-espejo, auroras de noche, toboganes de hielo |
| 4 | Tierras Ardientes | Fuego | Rojo | Volcanes apagados, forjas frías | Las forjas reabren (mejora de armas), ríos de lava navegables |
| 5 | Islas del Viento | Viento | Blanco | Calma total, islas que se hunden | Corrientes que conectan islas, planeo |
| 6 | Reino del Ocaso | Equilibrio | Violeta | Un crepúsculo detenido | Vuelve el ciclo día-noche (§5, la revelación) |

## 3. El protagonista: el Viajero

- Llega a Brilloria a través de un **portal** que se abre en el Bosque Esmeralda al inicio (el prólogo
  es esa llegada). No sabe por qué ha llegado, y el juego no lo revela como destino: el portal se abrió
  porque el Corazón _pidió ayuda a cualquiera_.
- Su **origen** (Caballero, Bárbaro, Pícara, Arcanista, Explorador; `docs/PROGRESSION.md`)
  cambia frases de diálogo y alguna opción secundaria, nunca la trama.
- Lleva un **farol de luz** que se carga con cada cristal restaurado. Es la llave de la exploración
  (§6.2).

## 4. Personajes principales

| Personaje | Rol | Notas |
|---|---|---|
| **Lumo** | Compañero | Una chispa del Corazón con forma de pequeño espíritu brillante. Flota junto al jugador, da pistas, comenta. Sustituye a un tutorial de texto. Se vuelve más grande y colorido con cada cristal. |
| **Abuela Rama** | Guardiana del Bosque | Árbol-anciana que acoge al Viajero. Da la misión del prólogo y del capítulo 1. |
| **Sefi** | Cartógrafa | Va dibujando el mapa del mundo; cada región que cartografía amplía el mapa del juego. Da misiones secundarias de exploración. |
| **Bram** | Herrero (un tejón grandote, con delantal y gafas de forja) | Está junto a su yunque y se habla con él para usar la forja. Su forja está en la Plaza del Corazón (§6.3): mejora, afinación, fusión y armas avanzadas. En el cap. 4 necesita fuego vivo de las Tierras Ardientes para mejorarla. |
| **Los Lumenari** | Antiguos guardianes de los cristales | Ausentes al principio. Se van descubriendo por murales y ecos. Clave de la revelación. |
| **Noctra** | La voz de la Penumbra | Aparece como sombra que habla en cada jefe regional. No es malvada: es la Noche, a la que los Lumenari encerraron. |

## 5. La revelación (giro de la historia)

Los Lumenari, hace siglos, quisieron un mundo **siempre de día**. Partieron el ciclo: encerraron la
Noche en el Reino del Ocaso y usaron los cristales para que la luz no se fuera nunca. Sin noche, el
mundo se desequilibró; lo que se encerró se acumuló y empezó a salir como Penumbra.

- La Penumbra no es oscuridad mala, sino **noche sin sitio**.
- Noctra no quiere apagar el mundo: quiere volver a existir.
- El final no es destruirla, sino **restaurar el equilibrio**: el sexto cristal (Equilibrio) no se
  arranca a un jefe, se _comparte_ entre Día y Noche.

**Recompensa del final:** se activa el **ciclo día-noche** en todo el mundo. De noche aparecen
enemigos y misiones distintos, brillan las luciérnagas y las auroras. La historia termina abriendo
contenido nuevo, no cerrándolo.

## 6. Estructura de la campaña

### 6.1 Capítulos

| Etapa | Capítulo | Región | Gancho | Jefe | Final del capítulo |
|---|---|---|---|---|---|
| 1 | Prólogo: _La llegada_ | Claro del portal (Bosque) | El portal te deja en un claro gris; Lumo te encuentra | **Guardián de gel** (tutorial de jefe; v0.51.0) | Primera luz en el farol |
| 1 | Cap. 1: _El bosque sin color_ | Bosque Esmeralda (región 1, `docs/REGION1.md`) | Las higueras sagradas se duermen; la Abuela Rama se apaga | **Ciervo de Ceniza** (subjefe: Rey Limo) | Cristal de Vida; el bosque florece |
| 2 | Cap. 2: _El sol que se enfría_ | Dunas Doradas | Una caravana atrapada en una tormenta gris | **Escarabajo Eclipse** | Cristal del Sol; oasis llenos |
| 3 | Cap. 3: _Espejos rotos_ | Picos de Cristal | Los lagos no reflejan; aparece el primer mural Lumenari | **Golem Escarcha** | Cristal de Hielo; auroras |
| 4 | Cap. 4: _La forja fría_ | Tierras Ardientes | Bram necesita fuego vivo para forjar | **Salamandra Cenicienta** | Cristal de Fuego; forja mejorada |
| 5 | Cap. 5: _Sin viento_ | Islas del Viento | Las islas se hunden; Noctra habla claro por primera vez | **Roc de Niebla** | Cristal del Viento; planeo |
| 6 | Final: _El ocaso detenido_ | Reino del Ocaso | La verdad sobre los Lumenari | **Noctra** (combate que se gana equilibrando, no matando) | Ciclo día-noche |

Cada capítulo sigue el mismo ritmo (fácil de producir como datos):

1. **Llegada:** la región está gris. Un NPC local presenta el problema.
2. **Tres hogueras de color:** tres misiones que limpian tres focos de Penumbra. Cada foco limpiado
   devuelve el color a una zona del mapa (restauración parcial, ya visible).
3. **Mazmorra:** el santuario del cristal, con un subjefe (rango ELITE).
4. **Jefe** (rango BOSS) y **restauración** completa de la región.
5. **Epílogo corto:** algo nuevo se abre (tienda, atajo, habilidad de exploración).

### 6.2 Orden de las regiones y nivel de mundo

- **Obligatorio:** Prólogo y Bosque Esmeralda (cap. 1), en ese orden: son el tutorial.
- **Después, semilibre:** al terminar el Bosque se abren **Dunas y Picos a la vez**, en el orden
  que el jugador quiera; luego **Tierras Ardientes e Islas**; el **Reino del Ocaso** es el final.
- **Nivel de mundo:** sube con cada cristal restaurado (0 al empezar, 5 antes del Ocaso). Los
  enemigos de cualquier región tienen como mínimo el nivel que marca el nivel de mundo, y la
  probabilidad de piezas Épicas y Legendarias crece con él. Así el orden libre no rompe la
  dificultad y volver a una región antigua sigue mereciendo la pena.
- El equipo de cada región no es un escalón de poder sino un estilo (ver `docs/EQUIPMENT.md` §7b).

### 6.3 La Plaza del Corazón (lugar central)

Alrededor del Corazón de Brilloria, una plaza a la que se vuelve entre regiones:

- **Forja de Bram** y **tienda de cofres**.
- **Portales** a cada región: se encienden al abrirla y brillan más al restaurarla. Es el viaje
  entre regiones (fase D).
- **Campo de entrenamiento:** la antigua arena de pruebas, con muñecos para probar armas,
  habilidades y equipo sin riesgo. Es sólo para probar combos y daño: aquí no salen
  enemigos ni jefe, y golpear los muñecos no da experiencia ni maestría. El Rey Limo
  pasa a ser subjefe del Bosque (santuario).
- Se abre al terminar el prólogo; antes, el jugador sólo conoce el claro del portal.

### 6.4 Progresión de exploración: el farol

Cada cristal da al farol una propiedad que abre caminos en regiones anteriores (estilo
metroidvania suave, sin obligar a volver):

| Cristal | Poder del farol | Abre |
|---|---|---|
| Vida | Hacer crecer brotes-puente | Lagunas y huecos del bosque |
| Sol | Revelar espejismos | Cofres y caminos ocultos |
| Hielo | Congelar agua | Ríos y cascadas |
| Fuego | Encender braseros | Puertas antiguas Lumenari |
| Viento | Planear | Islas y salientes altos |
| Equilibrio | Cambiar entre día y noche en altares | Contenido nocturno |

## 7. Restauración visible (cómo se ve el cambio)

Cada región tiene tres estados: **apagada**, **en recuperación** (por cada hoguera limpiada) y
**restaurada**. Técnicamente:

- Un **parámetro de saturación** por región (shader de pantalla o color de los materiales) va de 0,15
  a 1,0. Es barato en móvil y se nota mucho.
- Grupos de nodos `restored_only` / `dimmed_only` que se activan o se ocultan (flores, luciérnagas,
  puentes, NPC que vuelven).
- Los enemigos de la región cambian: los apagados dan paso a criaturas amistosas o a variantes de
  día/noche.
- En el mapa del mundo (`WorldMap`), la región pasa de gris a color.

## 8. Misiones

### 8.1 Tipos

- **Principales:** las del capítulo (§6.1).
- **De región:** encargos de NPC locales (cazar, recoger, escoltar, encontrar).
- **De Lumo:** pequeños retos de habilidad (derrotar a 5 enemigos sin recibir daño, usar una
  habilidad de arma concreta). Enlazan con la maestría de arma.
- **Ecos Lumenari:** murales escondidos; leerlos todos cuenta la historia antigua (coleccionable con
  recompensa).

### 8.2 Ejemplos del Bosque Esmeralda (región 1, v0.49.0)

Desde el prompt 4 el capítulo 1 sigue `docs/REGION1.md`. En lugar de «tres hogueras de color»,
tres higueras sagradas: cada una despierta con una misión secundaria y las tres abren el templo.

| Misión | Tipo | Objetivo | Recompensa |
|---|---|---|---|
| _Semillas perdidas_ | Secundaria | Recuperar 3 semillas (bosque, cascada, cueva) | 1.ª higuera + XP |
| _Alimañas en las raíces_ | Secundaria | Acabar con 6 alimañas del nido | 2.ª higuera + XP |
| _Savia corrupta_ | Secundaria | Quemar 3 focos de Penumbra | 3.ª higuera + XP |
| _El mapa de Sefi_ | Secundaria | Encender fogatas | Pistas de esquirlas + oro |
| _El Templo del Bosque_ | Principal | Tres enigmas, Rey Limo y Ciervo de Ceniza | Cristal de Vida |

### 8.4 Las voces de la región 1 (v1.0)

Para que Noctra no aparezca de golpe al final y Rama no sea sólo quien encarga recados:

| Momento | Quién | Qué deja |
|---|---|---|
| Al conocerla (`forest_call`) | Rama | Los guardianes cantaban bajo sus ramas cuando era un brote |
| 1.ª higuera (`r1_seeds`) | Noctra | Un susurro («Verde otra vez»); Lumo cree que es el viento |
| Con una y dos higueras (al hablarle) | Rama | Recuerda su nombre entero; la tercera higuera es su hermana |
| Tras la Raíz Apagada (`r1_corruption`) | Noctra | «Arrancas mis raíces… casi como si te dolieran» |
| Tras las tres higueras (`r1_clues`) | Rama | La plantaron para vigilar el templo y nunca preguntó qué guardaba |
| Templo abierto (al hablarle) | Rama | Conoció a Ondra, Cendal y Raíz Vieja; creía que se fueron contentos |
| Tras el Ciervo (`r1_temple`) | Noctra | «Él guardaba vuestra luz. Nadie le preguntó si quería» |
| Al entregar el cristal (`r1_heart`) | Rama | Si oyes la voz gris, escúchala un momento: los guardianes no lo hicieron |
| Tras la Prueba (`r1_dusk`) | Noctra | Algo bajo el templo también la escucha: «pregúntale a la vieja» (lleva al Draco) |
| Tras el capítulo (al hablarle) | Rama | Alterna frases; con el Draco calmado, se apiada de Sylvaryn |

Nadie dice qué es Noctra: sólo se insinúa que alguien la dejó sin sitio (§5 no avanza).

### 8.3 Formato de datos (data-driven)

Las misiones serán recursos `.tres` editables, sin código nuevo por misión:

```
QuestData
  id: StringName              # "forest_main_01"
  chapter: int                # 0 = prólogo
  kind: MAIN | REGION | LUMO | ECHO
  title, summary: String
  giver: StringName           # id de NPC
  objectives: Array[QuestObjective]
  prerequisites: Array[StringName]
  rewards: QuestReward         # xp, oro, mastery_xp, item, unlock
  on_complete: Array[StoryEffect]   # restaurar foco, abrir zona, mostrar diálogo

QuestObjective
  type: KILL | COLLECT | REACH | TALK | USE_SKILL | DEFEAT_BOSS
  target: StringName          # tipo de enemigo, objeto, marcador o NPC
  count: int
```

El progreso se guarda en el perfil (nuevo campo `story` en el esquema 4 de `SaveSystem`):
misiones activas, completadas, contadores de objetivos, estado de cada región y diálogos vistos.

`QuestTracker` (ya en el HUD) mostrará la misión activa. Los marcadores (`MinimapMarker`) señalarán
los objetivos en el minimapa y en el mapa grande.

## 9. Jefes y mazmorras

Cada jefe tiene **nombre, silueta y aspecto propios** (no un enemigo común más grande) y enseña
una idea de combate. Reutiliza los sistemas existentes (rango BOSS en `EnemyData`, barra superior
del HUD). Su modelo sale de piezas por código (como las armas) o de un pack CC0 de criaturas,
según lo que se apruebe al llegar a cada uno. El Rey Limo pasa a subjefe / reto del campo de
entrenamiento.

**Raíz Apagada** (hecha por código, `RootModel` + `RootAI` + `RootAnimator`,
`scenes/enemies/withered_root.tscn`): tocón gris con un ojo de Penumbra y brazos-raíz.
v0.51.0: deja el prólogo y es el **subjefe del bosque** (misión «Savia corrupta», tras los
tres focos). Lleva un núcleo de Penumbra en el corte de arriba y grietas violetas, y pasó de
~19 000 a ~1 750 triángulos. El prólogo lo cierra el Guardián de gel.
Tres ataques, todos marcados en el suelo: **golpe** de brazos delante (círculo rojo),
**raíces** que brotan bajo el jugador y a su alrededor (círculos violetas) y **enterrarse**
(se hunde, la marca roja sigue al jugador y se queda quieta medio segundo antes de salir;
bajo tierra no se la puede golpear ni apuntar). Tras cada ataque el ojo se apaga: es el
momento de golpear. Con media vida se enfurece (avisa un 20 % antes y brotan más raíces).

| Jefe | Idea que enseña |
|---|---|
| Raíz Apagada ✅ | Esquivar ataques con aviso en el suelo |
| Ciervo de Ceniza ✅ | Cargas en línea recta: esquiva lateral |
| Escarabajo Eclipse | Fases: se hace invulnerable bajo la arena |
| Golem Escarcha | Romper puntos débiles (rotura de guardia) |
| Salamandra Cenicienta | Zonas del suelo que queman (como `LingeringField`) |
| Roc de Niebla | Enemigo en el aire: atacar cuando baja |
| Sylvaryn ✅ (semanal) | Fases: tierra (raíces si te alejas), vuelo con semillas y picado, coraza que romper y pulsos de Penumbra |
| Noctra | Combate de equilibrio: no se gana bajando su vida, sino encendiendo altares de día y de noche |

**Los Dracos guardianes** (v0.82.0, jefes semanales, `WeeklyBoss`): bajo cada cristal duerme un
draco cuyo sueño mantiene cerrada la Noche. Cada semana la Marea gris lo posee y hay que
calmarlo, y Noctra habla a través de él: «No le duele a él. Me duele a mí, a través de él».
Uno por región, con el tema de su región: **Sylvaryn** (Bosque, hecho), Solkhar (Dunas),
Glacivern (hielo), Pyrrhavel (fuego), Aerothyn (cielo) y Umbravel (sombra).

**Sylvaryn, el Draco de Musgo** (`SylvarynModel` + `SylvarynAI` + `SylvarynAnimator`,
`scenes/enemies/sylvaryn.tscn`): dragón robusto de piel verde azulada con un manto de musgo
claro, cuernos de hueso con hojas otoñales, alas de hoja de tres dedos, flores que brillan en el
lomo y un núcleo de savia en el pecho (rediseño de v1.0). Vive en la Hondonada del Draco
(`LairBuilder`), un claro redondo de raíces. Se llega con «El latido bajo el templo» (Lumo, la
leyenda de Rama, Sefi marca la Hondonada, el mural lumenari). Tres fases: en tierra muerde,
barre con la cola, escupe esporas y, si te quedas lejos, hace brotar raíces bajo tus pies una
tras otra; al 60 % vuela y siembra semillas que estallan (sueltas o en corro), marca una franja
y baja en picado por ella, y se queda aturdido; desde ahí encadena mordisco y coletazo; al 25 %
la Penumbra lo cubre con una coraza que hay que romper, invoca dos apagados y suelta el Pulso
de Penumbra, tres anillos que se esquivan rodando a través. Al calmarlo, el musgo de la
Hondonada se enciende.

Mazmorras: un santuario por región, de 3 a 5 salas cortas con un rompecabezas que usa el poder del
farol más reciente.

## 10. Ideas innovadoras propuestas

1. **Lumo como tutorial vivo.** Nada de ventanas de texto: Lumo señala, comenta y celebra. Ahorra
   pantallas y da personalidad.
2. **El mundo como barra de progreso.** El color del mapa es el progreso de la historia. Abrir el
   mapa ya cuenta cuánto has hecho.
3. **El final abre el juego.** El ciclo día-noche como recompensa final da una segunda vida a todas
   las regiones (enemigos y misiones nocturnas), base natural para temporadas futuras.
4. **Origen en el diálogo.** Una línea distinta por origen en momentos clave: barata de escribir,
   hace sentir que tu personaje importa sin ramificar la trama.
5. **Ecos Lumenari opcionales.** La historia profunda está para quien la busque; el jugador casual
   no se pierde nada principal.
6. **Restauración compartida (futuro).** Si hay multijugador o eventos, la comunidad podría
   restaurar regiones de evento juntas.

## 11. Plan de implementación por fases

| Fase | Contenido | Entregable |
|---|---|---|
| **A — Base de historia** ✅ v0.39.0 | `QuestData`, `QuestObjective`, `StoryEffect`, `StoryProgress` (esquema 4 con migración), conexión con `QuestTracker` y marcadores; diálogos simples (caja de texto con retrato, habla Lumo o el NPC); **funciones por hitos** (§13) | Tests de misiones, hitos y guardado; una misión de prueba en la arena actual |
| **B — Prólogo** ✅ (B1 claro, recorrido y jefes; B2 primera luz y color; B3 Plaza y campo de entrenamiento) | Claro del portal, llegada, Lumo como tutorial vivo, Raíz Apagada (aspecto propio), primera luz del farol; la arena pasa a campo de entrenamiento de la Plaza del Corazón | Prólogo jugable de inicio a fin |
| **C — Bosque Esmeralda** ✅ (C1 bosque, Rama y tres hogueras; C2 Pip, Sefi y reto de Lumo; C3 santuario, Rey Limo, Ciervo de Ceniza y Cristal de Vida) | Región gris, tres hogueras, NPC (Rama, Sefi, Pip), misiones de §8.2, santuario, Ciervo de Ceniza, restauración visible | Capítulo 1 completo, publicable como versión |
| **D — Sistema de regiones** ✅ v0.65.0 (altar de portales, mapa del mundo, nivel de mundo y la llegada a las Dunas; el estado de cada región sale de sus misiones e hitos) | Plaza del Corazón con portales, cambio de región/escena con la pantalla de carga, mapa del mundo con regiones, estado guardado por región, nivel de mundo | Viaje entre regiones |
| **E — Capítulos 2–5** | Una región por versión, reutilizando el ritmo de §6.1 | Una versión por región |
| **F — Final y día-noche** | Reino del Ocaso, Noctra, ciclo día-noche | Fin de la campaña |

Prioridad: **A → B → C**. Requiere también arte de entorno por región (`docs/ASSETS.md`), que hoy
es el mayor coste.

## 12. Decisiones tomadas (diciembre de 2026)

1. **Diálogo:** el Viajero es **silencioso**; Lumo habla por él. No hay respuestas de relleno.
   Como mucho **una decisión real por capítulo**, con consecuencia local de la región (a quién
   ayudas, qué tienda o atajo se abre, qué recompensa recibes). La trama principal no se ramifica.
2. **Tutorial e introducción:** el prólogo es el tutorial (5–8 min), guiado por Lumo, sin
   ventanas de texto. Las funciones se abren **por hitos de la historia**, no por nivel (§13).
3. **Regiones:** orden semilibre con nivel de mundo (§6.2). El equipo de región es horizontal
   (estilos, no escalones de poder): `docs/EQUIPMENT.md` §7b.
4. **Arena de pruebas:** pasa a ser el campo de entrenamiento de la Plaza del Corazón (§6.3).
5. **Nombres:** los de los personajes se mantienen. Los jefes tienen aspecto propio (§9).

## 13. Funciones por hitos

Lo que aún no está abierto no aparece en el menú (no «Próximamente»). Cada apertura trae una
frase de Lumo y un aviso.

| Hito | Se abre |
|---|---|
| Inicio del prólogo | Moverse, atacar, esquivar, minimapa |
| Primer enemigo vencido | Habilidad secundaria |
| Primera pieza de botín | Equipo y mochila |
| Nivel 2 en el prólogo (v0.51.0; antes, el subjefe) | Habilidad principal |
| Jefe del prólogo (Guardián de gel, v0.51.0) | Subida de nivel: atributos y talentos |
| Llegada a la Plaza del Corazón | Forja de Bram (sólo subir de nivel) |
| Primera pieza Rara | Afinación |
| Tres piezas de la misma ranura y calidad | Fusión |
| Primer nivel 3 de maestría | Códice (las variantes de habilidad, desde el prompt 5, las abre el árbol de talentos) |
| Primera pieza de conjunto | Panel de conjuntos |
| Primeras gemas | Tienda de cofres |
| Mochila con muchas piezas | Venta rápida y venta al recoger |
| Sefi cartografía la región | Mapa grande |
| Fin del capítulo 1 | Portales: viaje entre regiones |

Las partidas existentes (anteriores a la historia) tienen todo abierto.
