# BRILLORIA — HUD de exploración y combate (TASK 004)

Estilo: el cartoon del juego (contorno grueso, botones de caramelo, `UiStyle`) con toques medievales
(`HudArt`): aros dorados con remaches en rombo, placas oscuras semitransparentes con ribete de oro,
cuernos dorados en la barra de jefe. Todo se dibuja por código, sin texturas.

## Zonas

```
┌ HeroPanel + VitalsPanel ────┐  subjefe (EnemyTargetPanel) / jefe (BossHealthBar)  [≡] ( MiniMap )
│ (retrato) nombre            │          HudBanner (avisos)                         QuestTracker
│  anillo   vida ▬▬▬▬▬▬▬▬     │
│  de XP    resistencia ▬▬▬   │
│   NV      energía ▬▬▬ · pasiva
LootFeed (botín)
                                                         InteractionPrompt  (sec.)  (PRINC.)
 ( joystick )                                                       (rodar)   (ATAQUE)
```

Todo cuelga de `SafeAreaFrame` salvo `DamageVignette` (bordes rojos) y `EnemyBarsOverlay` (barras sobre
los enemigos heridos y la flecha del objetivo), que ocupan la pantalla entera.

| Componente | Archivo | Qué hace | De dónde saca los datos |
|---|---|---|---|
| `Hud` | `ui/hud.gd` + `scenes/ui/hud.tscn` | Une las piezas, coloca las zonas (`_layout`), menú, ficha, derrota. API: `set_objective`, `notify_loot`, `set_minimap_enabled`, `show_toast`, `open_menu`, `open_character_sheet`, `boss_bar.show_boss`. | — |
| `SafeAreaFrame` | `ui/hud/safe_area_frame.gd` | Márgenes de la zona segura del sistema (cámara, esquinas) más un mínimo; en pantallas estrechas (< 1180 de ancho lógico: tabletas) escala el HUD hacia abajo. | `DisplayServer.get_display_safe_area()` |
| `HeroPanel` + `HeroPortrait` | `ui/hud/hero_panel.gd`, `hero_portrait.gd` | Retrato (la cabeza del personaje KayKit, renderizada unos frames y congelada), nombre, nivel, la XP como anillo alrededor del retrato, aviso de puntos sin gastar, animación al subir de nivel. Tocarlo (también sobre las barras) abre la ficha. | `LevelComponent.xp_changed`, `CharacterProgression.leveled_up/changed` |
| `VitalsPanel` | `ui/hud/vitals_panel.gd` | Encima de la placa de `HeroPanel`, junto al retrato (como en la mayoría de ARPG de móvil: el estado del héroe se lee de un vistazo en una sola esquina y abajo quedan sólo los controles). Vida (valor, rastro del daño, sacudida, latido con vida baja), resistencia (marcas del coste de esquiva, destello si no alcanza), energía sólo si el arma la usa, cargas de la pasiva. | `HealthComponent`, `Player.stamina_changed/energy_changed`, `PlayerDodge.dodge_failed` |
| `DamageVignette` | `ui/hud/damage_vignette.gd` | Destello rojo al recibir daño; latido mientras la vida es baja (≤ 30 %). | `HealthComponent` |
| `MiniMap` + `MinimapMarker` | `ui/hud/mini_map.gd`, `world/minimap_marker.gd` | Orientado como la cámara. Arena, obstáculos, jugador con su orientación, enemigos cercanos y marcas (objetivo, punto de interés, personaje, enemigo importante; las importantes se pegan al borde). 10 refrescos por segundo. Toque: abre `WorldMap`. Pulsación larga: panel de rendimiento. |
| `WorldMap` | `ui/hud/world_map.gd` | Mapa grande de la zona entera con leyenda; pausa el juego. Desde la v0.79.0 pinta el terreno (`MapTerrain`: suelo, caminos, agua, roca, simas, con borde oscuro en lo pisable), igual que el minimapa (un disco con esa imagen, sin recuadro). Desde la v0.80.0 el Bosque, la cueva y el templo tienen **niebla** (`MapFog`, `ui/hud/map_fog.gd`): lo no visitado queda cubierto y oculta nombres, enemigos y marcas (no el objetivo ni la marca propia); la despeja `RegionDirector` a tu paso y en las fogatas, y se guarda en la historia. Se abre tocando el minimapa (lo más rápido en combate) o desde el menú, «Mapa». Se cierra con ✕, tocando fuera, Esc o M. | `ArenaBuilder`, grupos `enemies` y `minimap_markers` | `ArenaBuilder`, grupos `enemies` y `minimap_markers` |
| `HudMenuButton` + `GameMenu` | `ui/hud/menu_button.gd`, `game_menu.gd` | Menú que pausa: Personaje y Talentos abren la ficha en su pestaña, Códice abre `CodexScreen`, Inventario abre la ficha en la pestaña Equipo, Mapa abre `WorldMap`, Misiones abre `QuestLog` y Ajustes abre `SettingsScreen`. Las secciones que la historia aún no ha abierto (`StoryFeatures`) no aparecen. El botón tiene zona táctil mayor que el dibujo. | — |
| `SettingsScreen` | `ui/hud/settings_screen.gd` | Ajustes (pausa): volumen de música y efectos, vibración, números de daño, calidad gráfica (en Baja, también el agua sin brillos, ondas ni rocío: `WaterFX.apply_quality`), FPS y «Borrar partida» con confirmación. Guarda en `GameSettings` al momento. | — |
| `FpsCounter` | `ui/hud/fps_counter.gd` | FPS abajo en el centro si está activado en Ajustes. | — |
| `QuestTracker` | `ui/hud/quest_tracker.gd` | Objetivo activo con progreso; tocarlo lo contrae. Sin objetivo no se ve. Muestra el paso de la misión seguida (`StoryProgress.tracked`); sin misión, «Limpia la arena» y las bajas. | `Main._refresh_objective` → `Hud.show_objective` |
| `DialogueBox` | `ui/hud/dialogue_box.gd` | Conversaciones con retrato (pausan, se avanza tocando) y comentarios de Lumo (no pausan, se van solos). Las conversaciones van antes que los comentarios. El oscurecido (`Dim`) cubre la pantalla entera, también fuera de la zona segura (v1.0.1). v1.0.1: retrato del personaje (`assets/icons/portraits/`; sin imagen, su inicial) y señal `talk_changed`: el HUD aparta los controles con un fundido mientras dura la conversación (no en las pistas del prólogo). | `Hud.play_dialogue`, `dialogue.say` |
| `Cutscene` | `story/cutscene.gd` | Escenas (v1.3): capa propia (20) sobre el HUD con dos bandas negras de 78 px, un rótulo (título y subtítulo) sobre la banda de abajo y el botón «Saltar» arriba a la derecha, dentro de la zona segura. Mientras dura, todo el HUD se funde menos la caja de diálogo, y los comentarios de Lumo suben bajo la banda (`DialogueBox.say_top`); la flecha de objetivo se calla (`ObjectiveArrow.muted`). | `Cutscene.open(director)`, `RegionScenes` |
| `TideResult` | `ui/hud/tide_result.gd` | Tarjeta de resultado de la Torre de la Marea (v1.4): pisos superados, tiempo, arma y mejor marca, con «Subir otra vez» y «Volver a la Plaza». Dentro de la torre sustituye a «Has caído» (`Hud.game_over_enabled`). El piso y la oleada en curso van en el aviso lateral (`HudNotice.hold`). | `TidePlay.finish` |
| `TideBlessing` | `ui/hud/tide_blessing.gd` | Elección de bendición de la torre (v1.5): tres tarjetas con nombre, efecto y «Elegir». No pausa el juego: la subida espera sin enemigos y con el reloj parado. `TideResult` añade la regla, las bendiciones, la marca de la semana y el premio. | `TidePlay._offer_blessing` |
| `TideBoard` | `ui/hud/tide_board.gd` | Tablón de marcas de la semana de la torre (v1.6): tu marca y las pegadas por código, de mejor a peor (7 filas; la tuya siempre se ve), tu código y los botones «Copiar mi código», «Pegar un código» (lee el portapapeles) y «Cerrar». Pausa el juego. | `TidePlay.open_board` (tablón de la sala) |
| `QuestLog` | `ui/hud/quest_log.gd` | Pestañas Principales y Secundarias (las diarias, cuando existan). Cada tarjeta: nombre, descripción corta, objetivo y recompensa; botón «Seguir» (una sola misión seguida, la que guía el waypoint). Las completadas abajo. Pausa. | `StoryProgress` |
| `DungeonPouch` | `ui/hud/dungeon_pouch.gd` | Bolsa del templo: llaves pequeñas, llave grande, mapa y brújula; lo nuevo da un salto. v1.1: a la derecha, el **nivel de la savia** en tres barras (la de abajo es el piso 1; verde = anegado). | `TempleBuilder.map_state` (`TempleRooms.refresh_map`) |
| `ObjectiveArrow` | `ui/hud/objective_arrow.gd` | Waypoint: flecha alrededor del héroe con la distancia al objetivo de la misión seguida. Se oculta a menos de 4 m y dentro del templo (v0.73.0: allí se guía con su mapa y su brújula); en los demás interiores apunta al objetivo o a la salida. En el minimapa y el mapa grande el objetivo de una principal es una **estrella** dorada y el de una secundaria un **rombo** violeta (`MinimapMarker.draw_icon`, prompt 5). v1.0.1: en combate se desvanece y vuelve al calmarse (`quiet`). | `RegionDirector.objective_point` |
| `EnemyTargetPanel` | `ui/hud/enemy_target_panel.gd` | Nombre y vida del **subjefe** seleccionado (`EnemyData.rank = ELITE`); los enemigos normales sólo llevan su barra encima. Al seleccionar un jefe (`BOSS`) el HUD abre `BossHealthBar` solo; se desvanece 2,5 s después de perderlo. Se oculta mientras hay jefe. | `PlayerCombat.target_changed`, vida del enemigo |
| `BossHealthBar` | `ui/hud/boss_health_bar.gd` | Lista para jefes: `show_boss(enemigo, nombre, fases)`; marca las fases y emite `phase_reached`. El jefe que enseña no lleva además la barra pequeña encima (v1.0.1). | Vida del jefe |
| `LootFeed` | `ui/hud/loot_feed.gd` | Avisos de botín (icono, nombre, cantidad) que se van solos; suma repetidos; máximo 4 filas en un solo nodo. Colores para oro, material, arma y equipo. Lo usa el botín de los enemigos (`Hud.show_loot`). | `Hud.notify_loot`, `Hud.show_loot` |
| `InteractionPrompt` + `Interactable` | `ui/hud/interaction_prompt.gd`, `world/interactable.gd` | Botón contextual sólo con un `Interactable` al alcance («Abrir cofre», «Hablar»…); llama a `interact()`. Tecla F / LB. | grupo `interactables` (cada 0,15 s) |
| `PotionButton` | `ui/potion_button.gd` | Dos frascos (vida rojo, maná azul) a la izquierda de la esquiva, con cuántas quedan y la espera como un sector; sin pociones se apagan. Teclas 1 y 2. Avisan si no quedan o ya está lleno (v0.62.0). Al pulsar, el héroe bebe (gesto con frasco) y la barra sube en 0,9 s desde el sorbo (v0.62.1). | `Player.drink`, `PotionBelt` |
| `ApothecaryScreen` | `ui/forge/apothecary_screen.gd` | Botica de la Plaza, la atiende Malva (pausa): comprar pociones (+1, «Llenar todo») y las mejoras Potencia, Capacidad y Destilado con oro. | `PotionBelt`, `Wallet` |
| `HudBanner` | `ui/hud/hud_banner.gd` | Avisos breves y la cinta de subida de nivel. | `Hud` |
| Joystick, ataque, rodar, habilidades | `ui/touch_joystick.gd`, `attack_button.gd`, `dodge_button.gd`, `skill_button.gd` | Sin cambios de comportamiento. Ahora miden el toque con `make_input_local()` porque el marco no empieza en (0, 0). | `Player`, `PlayerSkill`, `PlayerDodge` |
| Iconos de acción | `ui/skill_icons.gd` | (v1.0.1) Un dibujo propio por habilidad (25), por arma en el botón de ataque, y para rodar y parpadear: formas rellenas a dos tonos con contorno de tinta, teñidas del color de la habilidad. La clave es el `id` de la habilidad o, en las iniciales, su script (`SkillIcons.key`). Una habilidad nueva añade su dibujo a `glyph()` y a `GLYPHS`; lo exige `test_every_skill_has_its_own_icon`. Hoja con todos: `tools/preview/skill_icons_sheet.gd`. | `SkillButton`, `AttackButton`, `DodgeButton` |

## Reglas

- El HUD no calcula vida, daño, experiencia ni resistencia: sólo los muestra.
- Se redibuja cuando algo cambia. Los componentes activan `_process` mientras animan y lo apagan al
  terminar. Lo que no tiene señal (cargas de la pasiva, enfriamientos) se consulta desde `Hud`.
- No se crean ni destruyen nodos durante el combate (el botín usa una lista, no nodos).
- Los controles táctiles gestionan su propio índice de toque, así funcionan a la vez que el joystick.
- Los toques se leen con `UiStyle.is_press()`, que ignora los eventos **emulados**: en Android cada
  dedo genera también un clic de ratón, y sin el filtro un mismo toque abría el menú y lo cerraba al
  llegar a la capa oscura (por eso el botón de menú «fallaba»).
- Algo que todavía no existe se ve apagado y no hace nada; nunca un botón que aparente funcionar.

## Añadir

- **Objetivo de misión:** `hud.set_objective("Encuentra la entrada de las ruinas")` y `hud.quest_tracker.set_progress("1 / 3")`.
- **Algo en el mapa:** un `MinimapMarker` hijo del objeto, con su `kind`.
- **Algo interactivo:** un `Interactable` hijo del objeto (texto, tipo, radio) y conectar `interacted`.
  Ejemplo: la forja (`ArenaBuilder.forge`, tipo `FORGE`) abre `Hud.open_forge()` (`ui/forge/forge_screen.gd`).
- **Botín:** `hud.notify_loot("Mineral de hierro", 3, &"rune", LootFeed.MATERIAL)`.
- **Subjefe o jefe:** `rank = ELITE` o `BOSS` en su `EnemyData`. Para fases: `hud.boss_bar.show_boss(jefe, "Rey Slime", PackedFloat32Array([0.66, 0.33]))`.
- **Quitar el minimapa** en zonas pequeñas: `hud.set_minimap_enabled(false)`.

## Pruebas

- `tests/test_hud.gd`: márgenes de zona segura y escala en tabletas, botín, objetivo, menú.
- `tests/smoke_main.gd` (`_check_hud`): zonas dentro de pantalla y sin solaparse, vida real, enemigo
  seleccionado, barra de jefe con fases, botín, interacción con un cofre, menú que pausa y abre la ficha, el clic emulado que no cierra el menú, el mapa grande y que un enemigo normal no sale arriba.
- `tools/preview/ui_sizes.gd`: HUD y menús en seis tamaños de pantalla, con cámara simulada; guarda las
  imágenes en `.preview/ui/` y acaba con 1 si algo se sale de la zona segura, se corta o se monta.
- Los menús también respetan la zona segura (v1.0.1): a pantalla completa, con `SafeAreaFrame.pad(margen,
  lado, borde)`; los de panel centrado miden con `SafeAreaFrame.centered_room()`.
- Textos que pueden crecer: `UiStyle.wrap()` (líneas), `fit_size()` (encoger) y `text_fit()` (una línea que
  encoge y acaba en «…»). Los avisos de `HudBanner` van en dos líneas si no caben.
- Zona segura simulada para capturas: `SafeAreaFrame.debug_insets = Vector4(izq, arr, der, abj)` (píxeles de ventana).
