# PROJECT AETHER — HUD de exploración y combate (TASK 004)

Estilo: el cartoon del juego (contorno grueso, botones de caramelo, `UiStyle`) con toques medievales
(`HudArt`): aros dorados con remaches en rombo, placas oscuras semitransparentes con ribete de oro,
cuernos dorados en la barra de jefe. Todo se dibuja por código, sin texturas.

## Zonas

```
┌ HeroPanel ─────────┐   EnemyTargetPanel / BossHealthBar   [≡] ( MiniMap )
│ retrato · nombre   │          HudBanner (avisos)               QuestTracker
│ NV · barra de XP   │
LootFeed (botín)
                                                         InteractionPrompt  (sec.)  (PRINC.)
 ( joystick )   VitalsPanel: vida · resistencia · energía          (rodar)   (ATAQUE)
```

Todo cuelga de `SafeAreaFrame` salvo `DamageVignette` (bordes rojos) y `EnemyBarsOverlay` (barras sobre
los enemigos heridos y la flecha del objetivo), que ocupan la pantalla entera.

| Componente | Archivo | Qué hace | De dónde saca los datos |
|---|---|---|---|
| `Hud` | `ui/hud.gd` + `scenes/ui/hud.tscn` | Une las piezas, coloca las zonas (`_layout`), menú, ficha, derrota. API: `set_objective`, `notify_loot`, `set_minimap_enabled`, `show_toast`, `open_menu`, `open_character_sheet`, `boss_bar.show_boss`. | — |
| `SafeAreaFrame` | `ui/hud/safe_area_frame.gd` | Márgenes de la zona segura del sistema (cámara, esquinas) más un mínimo; en pantallas estrechas (< 1180 de ancho lógico: tabletas) escala el HUD hacia abajo. | `DisplayServer.get_display_safe_area()` |
| `HeroPanel` + `HeroPortrait` | `ui/hud/hero_panel.gd`, `hero_portrait.gd` | Retrato (la cabeza del personaje KayKit, renderizada unos frames y congelada), nombre, nivel, XP con números, aviso de puntos sin gastar, animación al subir de nivel. Tocarlo abre la ficha. | `LevelComponent.xp_changed`, `CharacterProgression.leveled_up/changed` |
| `VitalsPanel` | `ui/hud/vitals_panel.gd` | Vida (valor, rastro del daño, sacudida, latido con vida baja), resistencia (marcas del coste de esquiva, destello si no alcanza), energía sólo si el arma la usa, cargas de la pasiva. | `HealthComponent`, `Player.stamina_changed/energy_changed`, `PlayerDodge.dodge_failed` |
| `DamageVignette` | `ui/hud/damage_vignette.gd` | Destello rojo al recibir daño; latido mientras la vida es baja (≤ 30 %). | `HealthComponent` |
| `MiniMap` + `MinimapMarker` | `ui/hud/mini_map.gd`, `world/minimap_marker.gd` | Orientado como la cámara. Arena, obstáculos, jugador con su orientación, enemigos cercanos y marcas (objetivo, punto de interés, personaje, enemigo importante; las importantes se pegan al borde). 10 refrescos por segundo. Pulsación larga: panel de rendimiento. | `ArenaBuilder`, grupos `enemies` y `minimap_markers` |
| `HudMenuButton` + `GameMenu` | `ui/hud/menu_button.gd`, `game_menu.gd` | Menú que pausa: Personaje, Armas y Talentos abren la ficha en su pestaña; Inventario, Mapa, Misiones y Ajustes salen apagados con «Próximamente». | — |
| `QuestTracker` | `ui/hud/quest_tracker.gd` | Objetivo activo con progreso; tocarlo lo contrae. Sin objetivo no se ve. En la arena: «Limpia la arena» y las bajas. | Quien tenga el objetivo (`Hud.set_objective`, `register_kill`) |
| `EnemyTargetPanel` | `ui/hud/enemy_target_panel.gd` | Nombre y vida del enemigo seleccionado; se desvanece 2,5 s después de perderlo. Se oculta mientras hay jefe. | `PlayerCombat.target_changed`, vida del enemigo |
| `BossHealthBar` | `ui/hud/boss_health_bar.gd` | Lista para jefes: `show_boss(enemigo, nombre, fases)`; marca las fases y emite `phase_reached`. Sin uso todavía. | Vida del jefe |
| `LootFeed` | `ui/hud/loot_feed.gd` | Avisos de botín (icono, nombre, cantidad) que se van solos; suma repetidos; máximo 4 filas en un solo nodo. Colores para oro, material, arma y equipo. Sin uso todavía. | `Hud.notify_loot` |
| `InteractionPrompt` + `Interactable` | `ui/hud/interaction_prompt.gd`, `world/interactable.gd` | Botón contextual sólo con un `Interactable` al alcance («Abrir cofre», «Hablar»…); llama a `interact()`. Tecla F / LB. | grupo `interactables` (cada 0,15 s) |
| `HudBanner` | `ui/hud/hud_banner.gd` | Avisos breves y la cinta de subida de nivel. | `Hud` |
| Joystick, ataque, rodar, habilidades | `ui/touch_joystick.gd`, `attack_button.gd`, `dodge_button.gd`, `skill_button.gd` | Sin cambios de comportamiento. Ahora miden el toque con `make_input_local()` porque el marco no empieza en (0, 0). | `Player`, `PlayerSkill`, `PlayerDodge` |

## Reglas

- El HUD no calcula vida, daño, experiencia ni resistencia: sólo los muestra.
- Se redibuja cuando algo cambia. Los componentes activan `_process` mientras animan y lo apagan al
  terminar. Lo que no tiene señal (cargas de la pasiva, enfriamientos) se consulta desde `Hud`.
- No se crean ni destruyen nodos durante el combate (el botín usa una lista, no nodos).
- Los controles táctiles gestionan su propio índice de toque, así funcionan a la vez que el joystick.
- Algo que todavía no existe se ve apagado y no hace nada; nunca un botón que aparente funcionar.

## Añadir

- **Objetivo de misión:** `hud.set_objective("Encuentra la entrada de las ruinas")` y `hud.quest_tracker.set_progress("1 / 3")`.
- **Algo en el mapa:** un `MinimapMarker` hijo del objeto, con su `kind`.
- **Algo interactivo:** un `Interactable` hijo del objeto (texto, tipo, radio) y conectar `interacted`.
- **Botín:** `hud.notify_loot("Mineral de hierro", 3, &"rune", LootFeed.MATERIAL)`.
- **Jefe:** `hud.boss_bar.show_boss(jefe, "Rey Slime", PackedFloat32Array([0.66, 0.33]))`.
- **Quitar el minimapa** en zonas pequeñas: `hud.set_minimap_enabled(false)`.

## Pruebas

- `tests/test_hud.gd`: márgenes de zona segura y escala en tabletas, botín, objetivo, menú.
- `tests/smoke_main.gd` (`_check_hud`): zonas dentro de pantalla y sin solaparse, vida real, enemigo
  seleccionado, barra de jefe con fases, botín, interacción con un cofre, menú que pausa y abre la ficha.
- Zona segura simulada para capturas: `SafeAreaFrame.debug_insets = Vector4(izq, arr, der, abj)` (píxeles de ventana).
