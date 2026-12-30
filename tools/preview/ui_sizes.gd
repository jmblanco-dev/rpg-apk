extends SceneTree
## HUD y menús en los tamaños de pantalla de los móviles y tabletas (v1.0.1). Abre el juego una
## vez, pasa por todas las pantallas en cada tamaño, guarda una imagen de cada una y comprueba:
## - que botones y textos quedan dentro de la zona segura (cámara frontal simulada);
## - que ningún texto sale cortado y que nada se monta encima de otra cosa.
##
##   tools/godot_bg.sh --path . -s res://tools/preview/ui_sizes.gd -- [tamaños] [--only pantalla,…]
##
## Tamaños: movil169, movil20, movil21, tableta1610, tableta43, plegable (todos, si no se dice).
## Sale en .preview/ui/<pantalla>_<tamaño>.png; acaba con 1 si hay algún problema.
## `--slot N`: carpeta de partida propia, para lanzar varios a la vez.

const OUT := "res://.preview/ui/"
## Tamaño de ventana y zona insegura (izquierda, arriba, derecha, abajo, en píxeles de ventana).
## En los móviles la cámara puede quedar a cualquiera de los dos lados: se simulan los dos.
const SIZES := {
	"movil169": [Vector2i(1280, 720), Vector4.ZERO],
	"movil20": [Vector2i(1600, 720), Vector4(64, 0, 64, 0)],
	"movil21": [Vector2i(1680, 720), Vector4(80, 0, 80, 14)],
	"tableta1610": [Vector2i(1152, 720), Vector4.ZERO],
	"tableta43": [Vector2i(960, 720), Vector4.ZERO],
	"plegable": [Vector2i(866, 720), Vector4(0, 24, 0, 0)],
}
const SCREENS: PackedStringArray = [
	"hud", "avisos", "cinta", "jefe", "dialogo", "menu", "heroe", "equipo", "venta", "talentos", "senda", "conjuntos",
	"forja", "fusionar", "fusion_rapida", "afinar", "fabricar", "botica", "cofres", "codice", "codice_conjuntos",
	"codice_logros", "diario", "mapa", "misiones", "fogata", "mundo", "ajustes", "registro", "actualizar", "capitulo", "ranuras", "creacion", "derrota",
]

var _problems := 0


func _initialize() -> void:
	preload("res://tools/preview/background_window.gd").apply(self)
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var sizes: Array = SIZES.keys().filter(func(id: String) -> bool: return id in args)
	if sizes.is_empty():
		sizes = SIZES.keys()
	var only := args.find("--only")
	var screens := args[only + 1].split(",") if only >= 0 else SCREENS
	var slot := args.find("--slot")
	GameSession.use_storage("user://tests/ui_sizes_%s" % (args[slot + 1] if slot >= 0 else "0"))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var hero := await _enter()
	for size_id: String in sizes:
		SafeAreaFrame.debug_insets = SIZES[size_id][1]
		DisplayServer.window_set_size(SIZES[size_id][0])
		await _wait(4)
		var hud: Hud = current_scene.get_node("HUD")
		hud.frame.refresh()
		await _wait(2)
		for screen in screens:
			if screen == "derrota" and size_id != sizes[-1]:
				continue
			var opened: Node = await _open(screen, hud, hero)
			await create_timer(0.35, true, false, true).timeout
			await _wait(2)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OUT + "%s_%s.png" % [screen, size_id])
			_check(size_id, screen, opened if opened else hud.frame, hud)
			await _close(opened, hud)
	print("Interfaz: %d pantallas × %d tamaños · %d problemas" % [screens.size(), sizes.size(), _problems])
	quit(1 if _problems > 0 else 0)


## Una partida con el capítulo hecho, nivel 14, dinero, materiales y botín variado.
func _enter() -> Player:
	GameSession.delete_hero()
	GameSession.start_new("Maximiliana", CharacterProfile.Sex.FEMALE, "rogue")
	var story := GameSession.progression.story
	for quest_id in StoryProgress.PROLOGUE_QUESTS + [&"arena_bram"] + StoryProgress.REGION_ONE_STORY:
		story.profile.story["done"][String(quest_id)] = true
	for milestone: StringName in StoryFeatures.MILESTONES:
		story.reach(milestone)
	story.start_available()
	story.set_flag(ChapterFinale.FLAG, true)
	story.profile.story["seen"] = {}
	story.set_location("forest")
	GameSession.save_now()
	change_scene_to_file("res://scenes/main/main.tscn")
	await _wait(90)
	var hud: Hud = current_scene.get_node("HUD")
	var hero := current_scene.get_node("Player") as Player
	hero.health.invulnerable = true if "invulnerable" in hero.health else false
	for i in 200:
		if hero.progression.profile.level >= 14:
			break
		hero.progression.grant_xp(500)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ids := LootRoll.all_gear_ids()
	for i in 40:
		hero.progression.inventory.add(GearItem.create(ids[rng.randi_range(0, ids.size() - 1)], i % 6, "", rng.randi_range(6, 14)))
	hero.progression.sets.save(-1, "Pícara veloz")
	hero.progression.wallet.add_gold(1250000)
	hero.progression.wallet.add_gems(12500)
	for material in MaterialCatalog.get_default().materials:
		hero.progression.wallet.add_material(material.id, 340)
	for i in 30:
		await process_frame
		hud.dialogue.skip_all()
	# Sin guías ni enemigos: lo que se mide es la colocación.
	hud.guides.process_mode = Node.PROCESS_MODE_DISABLED
	hud.guides.visible = false
	current_scene.get("spawner").process_mode = Node.PROCESS_MODE_DISABLED
	for enemy in get_nodes_in_group(&"enemies"):
		enemy.queue_free()
	await create_timer(3.0, true, false, true).timeout
	return hero


func _open(screen: String, hud: Hud, hero: Player) -> Node:
	hud.dialogue.skip_all()
	match screen:
		"avisos":
			hud.set_objective("Ve al círculo de la Penumbra (suroeste del Claro) y enciende las tres llamas", "2/3")
			hud.show_notice("Nueva misión", "El latido bajo el templo")
			hud.show_toast("Las doce esquirlas: +10 % de vida máxima. Un cofre épico espera en la aldea.", UiStyle.GOLD, 3.0)
			for i in 5:
				hud.notify_loot(["Escama de dragón ancestral", "Fragmento comodín", "Madera", "Ámbar del guardián"][i % 4], 12 + i, &"gem")
			var item := GearItem.create(hero.progression.inventory.get_weapon().id, WeaponQuality.Grade.EPIC)
			hero.progression.inventory.add(item)
			hud.quick_equip.offer([item] as Array[GearItem])
		"cinta":
			hud.banner.show_ribbon("¡Maestría 5 · Espada y escudo!", "Tus habilidades de espada y escudo hacen más daño y se recargan antes", UiStyle.GOLD, 3.0)
		"jefe":
			var boss: Enemy = current_scene.get("spawner").spawn_special(load("res://scenes/enemies/ash_stag.tscn"), 0.0, hero.global_position + Vector3(4, 0, -3), false)
			boss.process_mode = Node.PROCESS_MODE_DISABLED
			hud.boss_bar.show_boss(boss)
		"dialogo":
			hud.dialogue.play([DialogueLine.make(&"rama", "El bosque guarda memoria de cada paso. Escúchalo antes de seguir: siempre avisa a quien sabe pararse, y esta noche tiene mucho que contar.")] as Array[DialogueLine])
			hud.dialogue.advance()
		"menu":
			return hud.open_menu()
		"heroe":
			return hud.open_character_sheet(CharacterSheet.Tab.HERO)
		"equipo", "venta":
			var sheet := hud.open_character_sheet(CharacterSheet.Tab.EQUIPMENT)
			sheet.equipment_tab.select_bag_item(hero.progression.inventory.bag[5])
			if screen == "venta":
				sheet.equipment_tab.open_quick_sell().choose(WeaponQuality.Grade.UNCOMMON)
			return sheet
		"talentos", "senda":
			var sheet := hud.open_character_sheet(CharacterSheet.Tab.TALENTS)
			sheet.talents_tab.open_path(2)
			if screen == "senda":
				sheet.talents_tab.open_senda_choice(2)
			return sheet
		"conjuntos":
			return hud.open_character_sheet(CharacterSheet.Tab.SETS)
		"forja", "fusionar", "fusion_rapida", "afinar", "fabricar":
			var forge := hud.open_forge()
			match screen:
				"fusionar":
					forge.set_mode(ForgeScreen.Mode.FUSION)
				"fusion_rapida":
					forge.set_mode(ForgeScreen.Mode.FUSION)
					forge.open_quick_fusion()
				"afinar":
					forge.set_mode(ForgeScreen.Mode.TUNING)
				"fabricar":
					forge.set_mode(ForgeScreen.Mode.CRAFT)
			return forge
		"botica":
			return hud.open_apothecary()
		"cofres":
			return hud.open_chests()
		"codice":
			return hud.open_codex(CodexScreen.Section.WEAPONS)
		"codice_conjuntos":
			return hud.open_codex(CodexScreen.Section.SETS)
		"codice_logros":
			return hud.open_codex(CodexScreen.Section.ACHIEVEMENTS)
		"diario":
			return hud.open_codex(CodexScreen.Section.DIARY)
		"mapa":
			return hud.open_map()
		"misiones":
			return hud.open_quests()
		"fogata":
			var options: Array[Dictionary] = [{"id": &"rest", "text": "Descansar", "detail": "Recupera la vida y guarda la partida"}]
			for id: StringName in RegionOne.WAYPOINTS:
				if RegionOne.waypoint_location(id) != "forest":
					continue
				options.append({"id": id, "text": RegionOne.waypoint_name(id), "detail": "Fogata descubierta", "at": RegionOne.waypoint_position(id)})
			options.append({"id": &"world", "text": "Otras regiones", "detail": "El mapa del mundo", "button": true})
			var panel := hud.open_travel("Fogata del Claro de los Susurros", options)
			panel.select(options[2]["id"])
			return panel
		"mundo":
			return hud.open_world_travel(hero.progression.story, &"forest")
		"ajustes", "registro":
			var settings := hud.open_settings()
			if screen == "registro":
				settings.open_log()
			return settings
		"actualizar":
			var info := UpdateChecker.ReleaseInfo.new()
			info.version = "1.1.0"
			info.notes = "- El bosque gana luz, agua y vida.\n- Los jefes avisan mejor de sus golpes.\n- Menús que caben en cualquier pantalla."
			hud.show_update(info)
			return hud.get_child(-1)
		"capitulo":
			var chapter := ChapterScreen.new()
			hud.add_child(chapter)
			chapter.open(1, "El bosque sin color", ChapterFinale.summary(hero.progression.story, RegionState.new(hero.progression.story), hero.progression))
			return chapter
		"ranuras", "creacion":
			var layer := CanvasLayer.new()
			layer.layer = 50
			root.add_child(layer)
			layer.add_child(SlotScreen.new() if screen == "ranuras" else load("res://scenes/ui/character_creation.tscn").instantiate())
			return layer
		"derrota":
			hud.set_death_info("Pierdes 1 240 de oro. Vuelves a la Fogata del Claro de los Susurros.", "Volver a la fogata")
			hud.call("_build_game_over")
			return hud.get("_game_over")
	return null


func _close(opened: Node, hud: Hud) -> void:
	hud.dialogue.skip_all()
	hud.boss_bar.visible = false
	hud.quick_equip.visible = false
	for enemy in get_nodes_in_group(&"enemies"):
		enemy.queue_free()
	if opened and is_instance_valid(opened):
		opened.queue_free()
	paused = false
	await _wait(2)


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


# --- Comprobaciones ---------------------------------------------------------------------

func _check(size_id: String, screen: String, top: Node, hud: Hud) -> void:
	var canvas := root.get_visible_rect().size
	var window := Vector2(SIZES[size_id][0])
	var unsafe: Vector4 = SIZES[size_id][1]
	var unit := canvas / window
	var safe := Rect2(unsafe.x * unit.x, unsafe.y * unit.y, canvas.x - (unsafe.x + unsafe.z) * unit.x, canvas.y - (unsafe.y + unsafe.w) * unit.y)
	var texts: Array[Label] = []
	var pressables: Array[Control] = []
	for node in top.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or control.modulate.a < 0.05 or control.size.x < 1.0:
			continue
		var label := control as Label
		var button := control as BaseButton
		if label and label.text.strip_edges() != "":
			texts.append(label)
			if _is_cut(label):
				_problem(size_id, screen, "texto cortado", label)
		elif button:
			pressables.append(button)
			if button is Button and (button as Button).clip_text and _text_width(button) > button.size.x:
				_problem(size_id, screen, "botón con el texto cortado", button)
		if label or button:
			var shown := _shown(control)
			if button and button.size.y < 40.0:
				_problem(size_id, screen, "botón de sólo %d de alto" % int(button.size.y), button)
			if shown.size.x > 1.0 and shown.size.y > 1.0 and not safe.grow(1.0).encloses(shown):
				_problem(size_id, screen, "fuera de la zona segura", control, str(Rect2i(shown)))
	for list: Array in [texts, pressables]:
		for i in list.size():
			for k in range(i + 1, list.size()):
				var both := _shown(list[i]).intersection(_shown(list[k]))
				if both.size.x > 6.0 and both.size.y > 6.0 and not list[i].is_ancestor_of(list[k]) and _layer(list[i], top) == _layer(list[k], top):
					_problem(size_id, screen, "se monta con %s" % _name_of(list[k]), list[i])
	if top == hud.frame:
		var zones := hud.frame.get_children().filter(func(node: Node) -> bool: return node is Control and node.is_visible_in_tree() and (node.anchor_right < 1.0 or node is QuestTracker) and node != hud.vitals)
		for i in zones.size():
			for k in range(i + 1, zones.size()):
				var both: Rect2 = zones[i].get_global_rect().intersection(zones[k].get_global_rect())
				if both.size.x > 4.0 and both.size.y > 4.0:
					_problem(size_id, screen, "zona encima de %s" % zones[k].name, zones[i], str(Rect2i(both)))


func _problem(size_id: String, screen: String, what: String, control: Control, extra: String = "") -> void:
	_problems += 1
	print("  %s · %s · %s · %s %s" % [size_id, screen, what, _name_of(control), extra])


func _name_of(control: Control) -> String:
	var said := String(control.get("text")).left(34).replace("\n", " / ") if "text" in control else ""
	return "%s «%s»" % [control.get_class() if String(control.name).begins_with("@") else String(control.name), said]


## Lo que se ve del control: su caja en el lienzo, recortada por quien recorte sus hijos.
func _shown(control: Control) -> Rect2:
	var shown := control.get_global_rect()
	# De una etiqueta centrada cuenta lo que ocupa el texto, no la caja.
	var label := control as Label
	if label and label.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER and label.autowrap_mode == TextServer.AUTOWRAP_OFF:
		shown = shown.grow_individual(minf(0.0, (label.get_minimum_size().x - shown.size.x) * 0.5), 0, minf(0.0, (label.get_minimum_size().x - shown.size.x) * 0.5), 0)
	var parent := control.get_parent()
	while parent is Control:
		if (parent as Control).clip_contents or parent is ScrollContainer:
			shown = shown.intersection((parent as Control).get_global_rect())
		parent = parent.get_parent()
	return shown


## Una ventana sobre otra (venta rápida sobre la ficha) no es un solape.
func _layer(control: Control, top: Node) -> Node:
	var node: Node = control
	var layer: Node = top
	while node and node != top:
		if node is QuickSellPanel or node is QuickFusionPanel or String(node.name) in ["SendaChoice", "LogView"]:
			layer = node
		node = node.get_parent()
	return layer


func _text_width(control: Control) -> float:
	return control.get_theme_font("font").get_string_size(control.get("text"), HORIZONTAL_ALIGNMENT_LEFT, -1, control.get_theme_font_size("font_size")).x


func _is_cut(label: Label) -> bool:
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
		return (label.clip_text or label.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING) and _text_width(label) > label.size.x + 1.0 and not label.text.contains("\n")
	return label.get_visible_line_count() < label.get_line_count()
