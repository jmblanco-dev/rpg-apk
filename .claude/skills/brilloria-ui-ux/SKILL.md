---
name: brilloria-ui-ux
description: Interfaz y experiencia de usuario de Brilloria - HUD de combate, botones táctiles, menús, ficha de personaje, inventario, forja, botica, cofres, mapa, diálogos, misiones, ajustes, avisos y textos de pantalla. Úsalo siempre que vayas a crear o tocar una pantalla, un panel, un botón, un icono, un aviso o un texto de interfaz (scripts/ui/, UiStyle, HudArt, UiIcons, CanvasBatch, SafeAreaFrame), o cuando algo «no se lee», «no se entiende», «se solapa», «queda pequeño» o cuesta de pulsar, aunque nadie diga «UI». Para por dónde se camina y qué hay en el mapa usa brilloria-level-design; para lo que se dibuja sobre el mundo 3D (números de daño, avisos en el suelo), brilloria-vfx; si la interfaz hace ir lento el juego, brilloria-android-performance.
---

# Interfaz de Brilloria

Juego de móvil apaisado que se juega con los dos pulgares. Estilo cartoon con toques
medievales: fuente gruesa, texto blanco con contorno oscuro, botones de caramelo y placas
oscuras con ribete dorado.

El mapa de componentes del HUD, de dónde saca cada uno sus datos y cómo añadir cada cosa
están en docs/HUD.md. Léelo antes de tocar el HUD.

## Todo se dibuja por código

No hay temas `.tres` ni texturas de interfaz. Lo que ya existe:

| Necesitas | Usa |
|---|---|
| Fuente, etiquetas, botones, cajas, barras, tarjetas, marcos y títulos de ventana | `UiStyle` (`make_label`, `make_button`, `panel_box`, `card`, `bar`, `ornate_panel`, `window_title`, `section_title`…) |
| Aros dorados, placas, remaches, estrella de objetivo | `HudArt` |
| Iconos de atributos, estadísticas, talentos y sendas | `UiIcons` (vectoriales) |
| Icono de una habilidad, del arma en el botón de ataque, de rodar | `SkillIcons` (uno por habilidad; hoja: `tools/preview/skill_icons_sheet.gd`) |
| Pestañas o un selector de dos o más opciones | `UiStyle.segmented` + `segment_rect`; el rótulo elegido, con `text_on_light` |
| Icono de un objeto | `ItemIcon`; los de arma son PNG sacados del modelo (brilloria-art) |
| Color de la calidad de una pieza | `WeaponQuality`, el mismo en todo el juego |

Los colores con significado (vida, vida baja, resistencia, experiencia, energía, oro,
acento) son constantes de `UiStyle`: mismo significado, mismo color.

## Lienzo y dedos

- Lienzo lógico de 1280 × 720 que se estira (`canvas_items`, `expand`): el alto vale
  720 y una pantalla más ancha enseña más mundo; en una más estrecha que 16:9 (tableta,
  plegable) el ancho se queda en 1280 y crece el alto. Coloca respecto a los bordes.
- Todo el HUD cuelga de `SafeAreaFrame`: respeta la cámara frontal y las esquinas, y con
  menos de 1180 de ancho lógico (tabletas) se escala hacia abajo.
- Un menú a pantalla completa pone sus márgenes con `SafeAreaFrame.pad()`; uno de panel
  centrado mide la pantalla con `SafeAreaFrame.centered_room()`.
- Botón estándar: 210 × 70 (`UiStyle.make_button`).
- Lee los toques con `UiStyle.is_press()`. Android manda además un clic de ratón emulado
  por cada dedo, y sin ese filtro un mismo toque abre y cierra lo mismo.
- Cada control táctil lleva su propio índice de toque (funciona a la vez que el joystick)
  y convierte la posición con `make_input_local()`, porque el marco no empieza en (0, 0).

## Reglas del HUD

- El HUD muestra; la vida, el daño y la experiencia los calcula el juego.
- Se redibuja cuando algo cambia, y `_process` corre sólo mientras anima.
- En combate, los nodos ya existen: el botín es una lista dibujada, no nodos que nacen.
- Cada control dibuja a través de `CanvasBatch` (una llamada de dibujo por control; sin
  él, el HUD hacía unas 300 por fotograma). El texto y las texturas vacían el lote, así
  que van agrupados.
- Lo que todavía no existe se ve apagado y no responde.
- Las pantallas de menú pausan el juego; los comentarios de Lumo, no.

## Texto

- Español, frases cortas y de tú. Los nombres propios del juego se escriben igual en todas
  partes: búscalos en el código antes de escribir una variante.
- Tamaños en uso: de 13 a 16 para cuerpo y datos, de 20 a 24 para botones y de 28 a 30
  para títulos. Hoy no hay nada por debajo de 13.
- Un texto que puede crecer (nombre de objeto, objetivo de misión) lleva su plan: partir
  en líneas (`UiStyle.wrap` respeta `\n`), encoger (`fit_size`) o recortar con «…»
  (`text_fit`).

## Tipografía: decisión abierta

`UiStyle.font()` es una `SystemFont` (`Arial Rounded MT Bold`, `Nunito`, `Roboto`,
`sans-serif`, peso 800): el juego no lleva fuente propia. Las capturas del Mac salen en
Arial Rounded; un Android, según esa lista, usará Roboto. Por eso:

- La captura no es lo que verá el jugador. Deja holgura alrededor de cada texto.
- En los tests comprueba el texto y que cabe en su caja, no una medida exacta: la máquina
  de integración mide con otra fuente.
- Incluir una fuente propia (con licencia OFL) cambiaría el aspecto de todo el juego y el
  peso de la descarga. Es decisión del usuario: pregúntale antes de añadirla.

## Mirar antes de dar por hecho

```bash
tools/godot_bg.sh --path . -s res://tools/preview/capture_place.gd -- <lugar> [x,z] [nombre] [opciones]
```

Opciones de interfaz: `--hud <método>` (abre esa pantalla: `open_menu`, `open_settings`,
`open_forge`…), `--bag [pestaña]`, `--codex <sección> --scroll PX`, `--map`, `--world`,
`--rich` (oro, gemas y materiales de sobra), `--loot N`, `--idle` y `--size AxB` para otra
pantalla (`1600x720` es un 20:9; `960x720`, una tableta 4:3). La cabecera del script las
lista todas. Para simular la cámara frontal: `SafeAreaFrame.debug_insets`.

Todas las pantallas en seis tamaños, con sus comprobaciones (zona segura, textos cortados,
solapes): `tools/preview/ui_sizes.gd -- [tamaños] [--only pantalla,…]`; deja las imágenes
en `.preview/ui/`. Una pantalla nueva se añade a su lista.

Mira cada pantalla en 16:9, en 20:9 y en 4:3; si es del HUD, también con una pelea en
marcha. Lee el PNG y enséñaselo al usuario.

## Antes de terminar

- [ ] Captura de antes y de después, enseñadas; comprobadas las tres proporciones.
- [ ] Nada se solapa ni se sale de la zona segura.
- [ ] `tests/test_hud.gd` y `_check_hud` de la prueba del juego en verde, con una
      comprobación nueva si añadiste un componente.
- [ ] docs/HUD.md al día (tabla de componentes).
- [ ] Informe que dice qué se vio en captura del Mac y que falta tocarlo en el móvil.
