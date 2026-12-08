# PROJECT AETHER — Recursos gráficos

## Estado actual (MVP)

Todo el arte es **provisional y generado por código** (`scripts/visuals/`, `scripts/world/`):
primitivas low-poly facetadas, material *toon* con borde (*rim*) y contorno, colores de la paleta
del proyecto. No hay ficheros de terceros → ningún riesgo de licencia.

## Qué necesitaremos

| Recurso | Uso | Fuente propuesta | Licencia |
|---|---|---|---|
| Caballero con esqueleto y animaciones (idle, run, attack, roll, hit, death) | Jugador | KayKit *Adventurers* (Kay Lousberg) o Quaternius *Ultimate Modular Characters* | CC0 |
| Slimes y criaturas | Enemigos | Quaternius *Ultimate Monsters* / KayKit *Skeletons* | CC0 |
| Árboles, rocas, vallas, ruinas | Escenario | KayKit *Forest Nature Pack*, Kenney *Nature Kit* | CC0 |
| Armas | Visual del arma equipada | KayKit *Adventurers* (incluye armas), Quaternius *Medieval Weapons* | CC0 |
| Iconos de UI | Botones, calidades | Kenney *Game Icons* / diseño propio | CC0 |
| Fuente | HUD | *Cinzel* o *Kalam* (Google Fonts) | OFL |
| Sonido | Golpes, pasos, esquiva | Kenney *RPG Audio*, *Impact Sounds* | CC0 |

CC0 y OFL permiten uso comercial sin atribución obligatoria (OFL sólo prohíbe vender la fuente sola).
Guardar una copia de cada licencia en `art/LICENSES/` al incorporar un pack.

## Héroe masculino y femenino

Ahora mismo hay un único modelo procedural (`KnightModel`) con dos variantes definidas en
`resources/appearance/hero_male.tres` y `hero_female.tres`: colores, mechones y coleta, pestañas
y un torso algo más estrecho. Es un **placeholder**.

Recursos que faltan:

| Recurso | Requisitos |
|---|---|
| `hero_male.glb` y `hero_female.glb` | Mismo esqueleto (o compatible) y mismas animaciones: idle, run, attack, roll, hit, death. Mismas proporciones de arma en la mano. |

Para integrarlos: crear una escena por modelo que exponga los mismos pivotes que `KnightModel`
(`rig`, `body`, `head`, `cape`, `leg_l/r`, `arm_l/r`, `sword`) o un `AnimationTree`, y asignarla en
`model_scene` del `.tres` correspondiente. La lógica (estadísticas, progresión) no cambia.

## Cómo se integrarán

1. Descargar el pack desde la web oficial del autor y copiar sólo los `.glb` necesarios en `art/models/`.
2. Crear una escena heredada del `.glb` que exponga los mismos pivotes/animaciones que usa el animador.
3. Sustituir el nodo `Model` de `player.tscn` / `slime.tscn`. El resto de componentes no cambia.

## Presupuesto orientativo (gama media Android)

- Personaje: ≤ 3 000 triángulos, 1 material.
- Enemigo: ≤ 1 500 triángulos.
- Escena visible: ≤ 100 000 triángulos, ≤ 150 llamadas de dibujo, 1 luz direccional con sombras.
- Texturas: atlas de paleta 256×256 o 512×512, compresión ETC2/ASTC.
