class_name ForgeScreen
extends Control
## Forja de Bram: elige una pieza (puesta o de la mochila) y súbela de nivel,
## fusiónala con dos iguales o afina sus huecos. Pausa el juego mientras está
## abierta. No calcula nada: muestra lo que dice GearForge y llama a sus reglas.

signal closed

enum Mode { LEVEL, FUSION, TUNING, CRAFT }

## «Fusionar» se llama «Ascender» con un arma avanzada.
const MODE_TITLES := {Mode.LEVEL: "Mejorar", Mode.FUSION: "Fusionar", Mode.TUNING: "Afinar", Mode.CRAFT: "Fabricar"}
const TILE := Vector2(82, 82)
const COLUMNS := 5
const UP := Color(0.45, 0.92, 0.45)
const MUTED := Color(0.72, 0.72, 0.86)
## Piezas que sirven para fusionar (no se confunde con el verde de Poco común).
const FUSE_MARK := Color(1.0, 0.6, 0.22)
## Material que está en un Set guardado: se puede gastar, pero sólo si se elige a mano.
const SET_MARK := Color(0.45, 0.75, 1.0)

var mode: Mode = Mode.LEVEL
var selected: GearItem
## Hueco de afinación elegido y estadística propuesta para él.
var tune_index: int = 0
var tune_stat: StringName = &""
## Arma avanzada elegida para fabricar.
var craft_id: StringName = &""
## Grupo de «Fabricar»: &"" = armas avanzadas; si no, el id de un conjunto avanzado.
var craft_group: StringName = &""

## Piezas de la mochila elegidas como material de fusión (por defecto, las que menos
## se pierden; en modo Fusionar se cambian tocando las piezas resaltadas).
var fusion_choice: Array[GearItem] = []

var _progression: CharacterProgression
var _grid: GridContainer
var _worn_grid: GridContainer
var _bag_header: Container
var _modes: Control
var _tile: ItemTile
var _name: Label
var _kind: Label
var _body: VBoxContainer
var _cost: CostView
var _message: Label
var _action: Button
var _quick: Button
## Piezas de los Sets guardados (identificador → nombre del set), al día en cada refresco.
var _saved: Dictionary = {}
var _refresh_queued: bool = false


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP


func open(progression: CharacterProgression) -> void:
	Sfx.play(Sfx.UI_OPEN)
	_progression = progression
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().paused = true
	_build()
	_progression.equipment_changed.connect(_queue_refresh)
	_progression.wallet.changed.connect(_queue_refresh)
	select(_progression.inventory.get_weapon())
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.15)


func close() -> void:
	Sfx.play(Sfx.UI_CLOSE)
	get_tree().paused = false
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


# --- Acciones (también las usan los tests) -----------------------------------

## Toca una pieza: la elige como base. En Fusionar, tocar una pieza que sirve de
## material la añade o la quita de las dos que se usarán.
func select(item: GearItem) -> void:
	if mode == Mode.FUSION and GearForge.can_fuse_with(selected, item) and _progression.inventory.bag.has(item):
		toggle_fusion_partner(item)
		return
	selected = item
	tune_index = 0
	tune_stat = &""
	_message.text = ""
	_reset_fusion_choice()
	_refresh()


## Afinar y fusionar se abren por la historia (StoryFeatures).
func is_mode_open(m: Mode) -> bool:
	if _progression == null:
		return true
	match m:
		Mode.FUSION:
			return _progression.story.is_unlocked(StoryFeatures.FUSION)
		Mode.TUNING:
			return _progression.story.is_unlocked(StoryFeatures.TUNING)
	return true


func set_mode(new_mode: Mode) -> void:
	if not is_mode_open(new_mode):
		Sfx.play(Sfx.SKILL_FAIL)
		return
	mode = new_mode
	_message.text = ""
	_reset_fusion_choice()
	_refresh()


func toggle_fusion_partner(item: GearItem) -> void:
	if fusion_choice.has(item):
		fusion_choice.erase(item)
	else:
		fusion_choice.append(item)
		if fusion_choice.size() > WeaponQuality.FUSION_COST - 1:
			fusion_choice.pop_front()
	_message.text = ""
	_refresh()


func _reset_fusion_choice() -> void:
	fusion_choice = GearForge.fusion_partners(_progression.inventory, selected) if selected else ([] as Array[GearItem])


## Abre la fusión rápida: sin pieza, funde lo que sobra de la mochila; con `raise_item`,
## sube esa pieza de un toque. null si la fusión aún no está abierta por la historia.
func open_quick_fusion(raise_item: GearItem = null) -> QuickFusionPanel:
	if not is_mode_open(Mode.FUSION):
		Sfx.play(Sfx.SKILL_FAIL)
		return null
	var panel := QuickFusionPanel.new()
	panel.name = "QuickFusionPanel"
	add_child(panel)
	panel.open(_progression, raise_item)
	panel.fused.connect(_on_quick_fused.bind(raise_item))
	return panel


func _on_quick_fused(outcome: QuickFusion.Outcome, raised: GearItem) -> void:
	_reset_fusion_choice()
	_refresh()
	_flash()
	if raised:
		UiBurst.play(self, _tile.get_global_rect().get_center(), raised.color(), "¡%s!" % raised.quality_name(), 1.3)
		_say("¡%s ya es %s! Te ha costado %d de oro." % [raised.display_name(), raised.quality_name(), outcome.gold], UP)
	else:
		_say("%s por %d de oro." % ["1 fusión hecha" if outcome.done == 1 else "%d fusiones hechas" % outcome.done, outcome.gold], UP)


## Elige qué fabricar: un arma avanzada o una pieza de conjunto avanzado.
func choose_craft(weapon_id: StringName) -> void:
	craft_id = weapon_id
	_message.text = ""
	_refresh()


func choose_craft_group(group: StringName) -> void:
	craft_group = group
	craft_id = &""
	_message.text = ""
	_refresh()


func choose_tune_slot(index: int) -> void:
	tune_index = index
	tune_stat = &""
	_message.text = ""
	_refresh()


func choose_tune_stat(stat: StringName) -> void:
	tune_stat = stat
	_message.text = ""
	_refresh()


## Hace lo del modo actual. "" si se hizo; si no, el motivo (también se muestra).
func confirm() -> String:
	if selected == null and mode != Mode.CRAFT:
		return _say("Elige una pieza.")
	var problem := ""
	var done := ""
	match mode:
		Mode.CRAFT:
			if craft_id == &"":
				return _say("Elige qué fabricar.")
			var crafted_weapon := WeaponCatalog.get_default().find(craft_id)
			if crafted_weapon:
				problem = GearForge.craft(_progression, craft_id)
				done = "¡%s fabricada! Está en tu mochila." % crafted_weapon.display_name
			else:
				problem = GearForge.craft_piece(_progression, craft_id)
				var crafted_piece := ArmorCatalog.get_default().find(craft_id)
				done = "¡Hecho: %s! Está en tu mochila." % (crafted_piece.display_name if crafted_piece else "la pieza")
		Mode.LEVEL:
			problem = GearForge.level_up(_progression, selected)
			done = "¡Sube a nivel %d!" % selected.level
		Mode.FUSION:
			if GearForge.is_advanced(selected):
				problem = GearForge.ascend(_progression, selected)
			else:
				if fusion_choice.size() < WeaponQuality.FUSION_COST - 1:
					return _say("Elige %d pieza(s) más para fusionar." % (WeaponQuality.FUSION_COST - 1 - fusion_choice.size()))
				problem = GearForge.fuse(_progression, selected, fusion_choice)
				if problem.is_empty():
					_reset_fusion_choice()
			done = "¡Ahora es %s!" % selected.quality_name()
		Mode.TUNING:
			if tune_stat == &"":
				return _say("Elige qué estadística poner en el hueco.")
			problem = GearForge.tune(_progression, selected, tune_index, tune_stat)
			done = "Afinado: %s." % Stat.display_name(tune_stat)
			if problem.is_empty():
				tune_stat = &""
	if problem.is_empty():
		Sfx.play(Sfx.MASTERY_UP)
		_flash()
		_refresh()
		_say(done, UP)
		var burst_text: String = {Mode.LEVEL: "+1 nivel", Mode.FUSION: "¡%s!" % selected.quality_name() if selected else "", Mode.TUNING: "Afinado", Mode.CRAFT: "¡Fabricada!"}.get(mode, "")
		var tint := selected.color() if selected and mode == Mode.FUSION else Color(1.0, 0.72, 0.42)
		UiBurst.play(self, _tile.get_global_rect().get_center(), tint, burst_text, 1.3 if mode == Mode.FUSION else 1.0)
		return ""
	return _say(problem)


func get_item_tiles() -> Array[ItemTile]:
	var tiles: Array[ItemTile] = []
	for grid in [_worn_grid, _grid]:
		for child in grid.get_children():
			if child is ItemTile and child.item:
				tiles.append(child)
	return tiles


# --- Construcción --------------------------------------------------------------

func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.05, 0.02, 0.03, 0.8)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	add_child(UiStyle.vignette())
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 30)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	add_child(margin)
	var frame := UiCard.new()
	frame.color = Color(0.17, 0.11, 0.13)
	frame.radius = 28
	frame.ornate = true
	frame.padding = 18
	margin.add_child(frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	frame.add_child(column)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	column.add_child(header)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", -4)
	header.add_child(titles)
	titles.add_child(UiStyle.window_title("Forja de Bram", 28, Color(1.0, 0.72, 0.42)))
	titles.add_child(UiStyle.make_label("«Tráeme oro y material, y lo dejo como nuevo.»", 14, Color(0.85, 0.78, 0.74), 4))
	var wallet := WalletBar.new()
	wallet.name = "Wallet"
	wallet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wallet.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(wallet)
	wallet.setup(_progression.wallet)
	var close_button := UiStyle.make_button("✕", Color(0.86, 0.33, 0.38), Vector2(58, 54), 24)
	UiStyle.tighten_button(close_button)
	close_button.pressed.connect(close)
	header.add_child(close_button)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	column.add_child(body)

	# Izquierda: todo el equipo (lo puesto primero).
	var left := UiCard.new()
	left.color = Color(0.22, 0.14, 0.16)
	left.padding = 14
	left.custom_minimum_size.x = 486
	body.add_child(left)
	var left_column := VBoxContainer.new()
	left_column.add_theme_constant_override("separation", 8)
	left.add_child(left_column)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_column.add_child(scroll)
	var lists := VBoxContainer.new()
	lists.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lists.add_theme_constant_override("separation", 10)
	scroll.add_child(lists)
	lists.add_child(UiStyle.section_title("Equipado", UiStyle.GOLD))
	_worn_grid = _item_grid("Worn")
	lists.add_child(_worn_grid)
	_bag_header = MarginContainer.new()
	lists.add_child(_bag_header)
	_grid = _item_grid("Items")
	lists.add_child(_grid)
	_quick = UiStyle.make_button("Fusión rápida", Color(0.78, 0.42, 0.24), Vector2(0, 50), 18)
	_quick.name = "QuickFusion"
	UiStyle.tighten_button(_quick)
	_quick.pressed.connect(open_quick_fusion)
	left_column.add_child(_quick)

	# Derecha: la pieza elegida y lo que se le puede hacer.
	var right := UiCard.new()
	right.color = Color(0.24, 0.15, 0.18)
	right.padding = 16
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	var right_column := VBoxContainer.new()
	right_column.add_theme_constant_override("separation", 10)
	right.add_child(right_column)
	var item_row := HBoxContainer.new()
	item_row.add_theme_constant_override("separation", 14)
	right_column.add_child(item_row)
	_tile = ItemTile.new()
	_tile.custom_minimum_size = Vector2(88, 88)
	_tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item_row.add_child(_tile)
	var names := VBoxContainer.new()
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_row.add_child(names)
	_name = UiStyle.make_label("", 24, Color.WHITE, 7)
	_name.name = "ItemName"
	names.add_child(_name)
	_kind = UiStyle.make_label("", 15, MUTED, 5)
	names.add_child(_kind)

	var modes_holder := CenterContainer.new()
	right_column.add_child(modes_holder)
	_modes = Control.new()
	_modes.name = "Modes"
	_modes.custom_minimum_size = Vector2(560, 50)
	_modes.mouse_filter = Control.MOUSE_FILTER_STOP
	_modes.draw.connect(_draw_modes)
	_modes.gui_input.connect(_on_modes_input)
	modes_holder.add_child(_modes)

	_body = VBoxContainer.new()
	_body.name = "ModeBody"
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 8)
	right_column.add_child(_body)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	right_column.add_child(footer)
	var footer_text := VBoxContainer.new()
	footer_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_text.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_child(footer_text)
	_cost = CostView.new()
	_cost.name = "Cost"
	footer_text.add_child(_cost)
	_message = UiStyle.make_label("", 15, MUTED, 5)
	_message.name = "Message"
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer_text.add_child(_message)
	_action = UiStyle.make_button("", Color(1.0, 0.56, 0.26), Vector2(210, 64), 22)
	_action.name = "Action"
	_action.pressed.connect(confirm)
	footer.add_child(_action)


# --- Refresco ------------------------------------------------------------------

func _queue_refresh() -> void:
	if not _refresh_queued:
		_refresh_queued = true
		_refresh.call_deferred()


func _refresh() -> void:
	_refresh_queued = false
	if _grid == null:
		return
	var inventory := _progression.inventory
	if selected and not inventory.owns(selected):
		selected = inventory.get_weapon()
	_saved = inventory.saved_uids()
	_refresh_grid()
	_refresh_quick()
	_modes.queue_redraw()
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	_tile.item = selected
	if mode == Mode.CRAFT:
		_build_craft()
		return
	if selected == null:
		return
	_name.text = selected.display_name()
	_name.add_theme_color_override("font_color", selected.color().lightened(0.25))
	var worn := inventory.get_equipped(selected.slot()) == selected
	var kind_name := GearSlot.display_name(selected.slot())
	if selected.weapon and selected.weapon.advanced:
		kind_name = "Arma avanzada"
	elif GearForge.advanced_set(selected):
		kind_name += " de conjunto avanzado"
	_kind.text = "%s · %s · Nv.\u00a0%d%s" % [kind_name, selected.quality_name(), selected.level, "  ·\u00a0Puesto" if worn else ""]
	match mode:
		Mode.LEVEL:
			_build_level()
		Mode.FUSION:
			_build_fusion()
		Mode.TUNING:
			_build_tuning()


## El botón de fusión rápida dice cuántas fusiones hay a mano con lo que sobra.
func _refresh_quick() -> void:
	_quick.visible = is_mode_open(Mode.FUSION)
	if not _quick.visible:
		return
	var count := QuickFusion.plan_spares(_progression).steps.size()
	_quick.text = "Fusión rápida" if count == 0 else "Fusión rápida · %d con lo que sobra" % count
	_quick.modulate.a = 0.6 if count == 0 else 1.0


func _item_grid(grid_name: String) -> GridContainer:
	var grid := GridContainer.new()
	grid.name = grid_name
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 14)
	return grid


func _refresh_grid() -> void:
	for grid in [_worn_grid, _grid]:
		for child in grid.get_children():
			grid.remove_child(child)
			child.queue_free()
	var inventory := _progression.inventory
	for slot in GearSlot.all():
		var worn := inventory.get_equipped(slot)
		if worn:
			_worn_grid.add_child(_grid_tile(worn, true))
	for child in _bag_header.get_children():
		_bag_header.remove_child(child)
		child.queue_free()
	_bag_header.add_child(UiStyle.section_title("Mochila (%d)" % inventory.bag.size(), Color(1.0, 0.72, 0.42)))
	var bag := inventory.bag.duplicate()
	bag.sort_custom(func(a: GearItem, b: GearItem) -> bool:
		if a.slot() != b.slot():
			return a.slot() < b.slot()
		if a.id != b.id:
			return String(a.id) < String(b.id)
		return a.quality > b.quality)
	for item in bag:
		_grid.add_child(_grid_tile(item, false))


func _grid_tile(item: GearItem, worn: bool) -> ItemTile:
	var tile := ItemTile.new()
	tile.item = item
	tile.custom_minimum_size = TILE
	tile.caption = "Nv. %d" % item.level
	tile.selected = item == selected
	if worn:
		tile.badge = "PUESTO"
		tile.badge_color = UiStyle.GOLD
	if mode == Mode.FUSION and not worn and GearForge.can_fuse_with(selected, item) and not WeaponQuality.is_max(selected.quality):
		tile.highlight = Color(FUSE_MARK, 1.0 if fusion_choice.has(item) else 0.5)
		if fusion_choice.has(item):
			tile.badge = "USAR"
			tile.badge_color = FUSE_MARK
		elif _saved.has(item.uid):
			tile.badge = "SET"
			tile.badge_color = SET_MARK
	tile.pressed.connect(select.bind(item))
	return tile


func _build_level() -> void:
	var item := selected
	var cap := GearForge.level_cap(item, _progression.profile.level)
	var maxed := item.level >= GearForge.max_level(item)
	if maxed:
		_compare([["Nivel", str(item.level), ""]] + _stat_rows(item, null), "Al máximo", "")
	else:
		var next := GearItem.create(item.id, item.quality, "", item.level + 1)
		_compare([["Nivel", str(item.level), str(item.level + 1)]] + _stat_rows(item, next), "Ahora", "Nivel %d" % (item.level + 1))
	_body.add_child(_level_track(item.level, cap, GearForge.max_level(item)))
	_add_note("Una pieza puede subir hasta tu nivel (%d). La calidad no cambia." % _progression.profile.level)
	var cost := GearForge.level_cost(item)
	_cost.show_cost(cost, _progression.wallet)
	_cost.visible = cost != null and item.level < cap
	_action.text = "Subir nivel"
	_action.disabled = maxed or item.level >= cap
	if maxed:
		_hint("Ya está al nivel máximo.")
	elif item.level >= cap:
		_hint("Sube tú de nivel para poder mejorarla más.")


func _build_fusion() -> void:
	var item := selected
	if GearForge.is_advanced(item):
		_build_ascend()
		return
	_action.text = "Fusionar"
	if WeaponQuality.is_max(item.quality):
		_add_line("Ya es [b]Mítica[/b]: la calidad más alta.", 20)
		_cost.visible = false
		_action.disabled = true
		return
	# Tope de calidad de la región (v0.51.0).
	if item.quality + 1 > GearForge.quality_cap(_progression):
		_add_line("[b]%s[/b]: el tope de calidad por ahora." % item.quality_name(), 20)
		_add_note(GearForge.cap_text(_progression))
		_cost.visible = false
		_action.disabled = true
		return
	var partners := fusion_choice
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	_body.add_child(row)
	row.add_child(_small_tile(item, "Base"))
	for i in 2:
		row.add_child(_small_tile(partners[i] if i < partners.size() else null, "+"))
	row.add_child(UiStyle.make_label("→", 30, Color(1.0, 0.72, 0.42), 7))
	var result := GearItem.create(item.id, item.quality + 1, "", item.level)
	if partners.size() == 2:
		result.level = maxi(item.level, maxi(partners[0].level, partners[1].level))
	row.add_child(_small_tile(result, WeaponQuality.display_name(result.quality)))
	var fusion_rows: Array = [["Calidad", item.quality_name(), result.quality_name()], ["Nivel", str(item.level), str(result.level)], ["Huecos", str(item.tunings.size()), str(result.tunings.size())]]
	if item.weapon:
		fusion_rows.append(["Daño por golpe", str(item.weapon_damage()), str(result.weapon_damage())])
	_compare(fusion_rows, item.quality_name(), result.quality_name(), result.color())
	var passive := GearPassiveCatalog.get_default().for_item(item.id)
	if passive and GearPassive.tier(result.quality) >= 0:
		var verb := "Activa" if GearPassive.tier(item.quality) < 0 else "Mejora"
		_add_line("[color=#%s]✦ %s %s:[/color] %s" % [passive.color.to_html(false), verb, passive.display_name, passive.describe(result.quality)], 16)
	_add_note("Sirven 2 piezas de %s %s cualesquiera (marcadas en naranja): toca una para usarla o quitarla. La base conserva su modelo, conjunto y afinación, y se queda con el nivel más alto." % [GearSlot.display_name(item.slot()), item.quality_name()])
	for partner in partners:
		if _saved.has(partner.uid):
			_add_line("[color=#%s]%s está en tu set «%s»: si la gastas, ese set se queda sin ella.[/color]" % [SET_MARK.to_html(false), partner.display_name(), _saved[partner.uid]], 14)
	_add_raise_button(item)
	var cost := GearForge.fusion_cost(item)
	_cost.show_cost(cost, _progression.wallet)
	_cost.visible = true
	_action.disabled = partners.size() < 2
	if partners.size() < 2:
		var available := GearForge.fusion_candidates(_progression.inventory, item).size()
		if available < 2:
			_hint("Tienes %d de 3 piezas de %s %s." % [available + 1, GearSlot.display_name(item.slot()), item.quality_name()])
		else:
			_hint("Elige %d pieza(s) más de las marcadas en naranja." % (2 - partners.size()))


## «Subir hasta Épica»: sólo si hace más que una fusión normal (varias seguidas, o
## fabricar antes el material que falta).
func _add_raise_button(item: GearItem) -> void:
	var plan := QuickFusion.plan_raise(_progression, item)
	if plan.steps.size() < 2:
		return
	var button := UiStyle.make_button("Subir hasta %s de un toque · %d fusiones" % [WeaponQuality.display_name(plan.reach), plan.steps.size()], WeaponQuality.color(plan.reach).darkened(0.25), Vector2(0, 46), 17)
	button.name = "Raise"
	UiStyle.tighten_button(button)
	button.pressed.connect(open_quick_fusion.bind(item))
	_body.add_child(button)


## Armas y piezas de conjunto avanzadas: suben de calidad con la esencia del Draco de su
## región, sin duplicados.
func _build_ascend() -> void:
	var item := selected
	var gear_set := GearForge.advanced_set(item)
	_action.text = "Ascender"
	if WeaponQuality.is_max(item.quality):
		_add_line("Ya es [b]Mítica[/b]: %s." % ("la calidad más alta" if gear_set else "su habilidad está al máximo"), 20)
		_cost.visible = false
		_action.disabled = true
		return
	if item.quality + 1 > GearForge.quality_cap(_progression):
		_add_line("[b]%s[/b]: el tope de calidad por ahora." % item.quality_name(), 20)
		_add_note(GearForge.cap_text(_progression))
		_cost.visible = false
		_action.disabled = true
		return
	var result := GearItem.create(item.id, item.quality + 1, "", item.level)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	_body.add_child(row)
	row.add_child(_small_tile(item, item.quality_name()))
	row.add_child(UiStyle.make_label("→", 30, Color(1.0, 0.72, 0.42), 7))
	row.add_child(_small_tile(result, result.quality_name()))
	if gear_set:
		# Pieza de conjunto: sus estadísticas y, si lo tiene, el efecto de las seis piezas.
		var rows: Array = []
		var now_mods := item.armor.modifiers_for(item.quality, item.level)
		var next_mods := result.armor.modifiers_for(result.quality, result.level)
		for i in now_mods.size():
			rows.append([Stat.display_name(now_mods[i].stat), Stat.format_amount(now_mods[i].stat, now_mods[i].op, now_mods[i].value), Stat.format_amount(next_mods[i].stat, next_mods[i].op, next_mods[i].value)])
		rows.append(["Huecos", str(item.tunings.size()), str(result.tunings.size())])
		_compare(rows, item.quality_name(), result.quality_name(), result.color())
		if gear_set.effect:
			_add_line("[color=#%s]✦ Con las 6 en %s:[/color] %s" % [gear_set.effect.color.to_html(false), result.quality_name(), gear_set.describe_effect(result.quality)], 15)
		_add_note("%s, conjunto avanzado: no se fusiona. Bram asciende cada pieza con %s, que suelta cada semana el Draco de su región. Conserva nivel y afinación." % [gear_set.display_name, WeeklyBoss.essence_plural(gear_set.region)])
	else:
		_compare([["Daño por golpe", str(item.weapon_damage()), str(result.weapon_damage())], ["Huecos", str(item.tunings.size()), str(result.tunings.size())]], item.quality_name(), result.quality_name(), result.color())
		var passive := GearPassiveCatalog.get_default().for_item(item.id)
		if passive:
			_add_line("[color=#%s]✦ Mejora %s:[/color] %s" % [passive.color.to_html(false), passive.display_name, passive.describe(result.quality)], 16)
		_add_note("Arma avanzada: no se fusiona. Bram la asciende con %s, que suelta cada semana el Draco de su región. Conserva nivel y afinación." % WeeklyBoss.essence_plural(item.weapon.region))
	_cost.show_cost(GearForge.ascend_cost(item, _progression.wallet), _progression.wallet)
	_cost.visible = true
	_action.disabled = false


## Región cuyas armas avanzadas se fabrican aquí (de momento sólo el Bosque).
const CRAFT_REGION := WorldRegions.FOREST


## Fabricar otra arma avanzada, o una pieza de un conjunto avanzado, de una región cuyo
## jefe ya se ha vencido. Arriba se elige el grupo (las armas o uno de los conjuntos) y
## debajo, qué de ese grupo.
func _build_craft() -> void:
	_action.text = "Fabricar"
	_name.text = "Armas y conjuntos avanzados"
	_name.add_theme_color_override("font_color", Color(1.0, 0.82, 0.4))
	_kind.text = "Bosque · %s" % BossRewards.boss_name_for(CRAFT_REGION)
	_tile.item = null
	_tile.slot = GearSlot.Slot.WEAPON
	var unlocked := BossRewards.region_unlocked(_progression, CRAFT_REGION)
	var chosen_set := GearSetCatalog.get_default().find(craft_group) if craft_group != &"" else null
	var groups := _craft_grid()
	groups.add_child(_craft_button("Armas", chosen_set == null, choose_craft_group.bind(&""), "CraftGroup_weapons", Color(0.3, 0.24, 0.4)))
	for gear_set in SetRewards.region_sets(CRAFT_REGION):
		groups.add_child(_craft_button(gear_set.display_name, gear_set == chosen_set, choose_craft_group.bind(gear_set.id), "CraftGroup_%s" % gear_set.id, Color(0.3, 0.24, 0.4)))
	var cost: Wallet.Cost = null
	if chosen_set:
		cost = _build_craft_pieces(chosen_set)
	else:
		cost = _build_craft_weapons()
	if not unlocked:
		_add_note("Derrota al %s en el templo para que Bram pueda fabricarlas. La primera victoria ya te da el arma de tu clase." % BossRewards.boss_name_for(CRAFT_REGION))
		_cost.visible = false
		_action.disabled = true
		return
	_cost.show_cost(cost, _progression.wallet)
	_cost.visible = cost != null
	_action.disabled = cost == null


## Las armas avanzadas de la región. Devuelve el coste de la elegida (null si ninguna).
func _build_craft_weapons() -> Wallet.Cost:
	var weapons := BossRewards.region_weapons(CRAFT_REGION)
	if WeaponCatalog.get_default().find(craft_id) == null and not weapons.is_empty():
		craft_id = weapons[0].variant_id
	var grid := _craft_grid()
	for weapon in weapons:
		grid.add_child(_craft_button("%s%s" % [weapon.display_name, "  ✓" if _owns_weapon(weapon.variant_id) else ""], weapon.variant_id == craft_id, choose_craft.bind(weapon.variant_id), "Craft_%s" % weapon.variant_id))
	var chosen := WeaponCatalog.get_default().find(craft_id)
	if chosen == null:
		return null
	_tile.item = GearItem.create(chosen.variant_id, WeaponQuality.Grade.EPIC)
	var passive := GearPassiveCatalog.get_default().for_item(chosen.variant_id)
	_add_line("%s · Épica · Daño %d" % [WeaponsTab.style_name(chosen.style), _tile.item.weapon_damage()], 17)
	if passive:
		_add_line("[color=#%s]✦ %s:[/color] %s" % [passive.color.to_html(false), passive.display_name, passive.describe(WeaponQuality.Grade.EPIC)], 15)
	return GearForge.craft_cost(chosen, _progression.wallet)


## Las seis piezas de un conjunto avanzado. Devuelve el coste de la elegida (null si ninguna).
func _build_craft_pieces(gear_set: GearSet) -> Wallet.Cost:
	if not gear_set.pieces.has(craft_id):
		craft_id = gear_set.pieces[0]
	var grid := _craft_grid()
	for piece_id in gear_set.pieces:
		var armor := ArmorCatalog.get_default().find(piece_id)
		grid.add_child(_craft_button("%s%s" % [GearSlot.display_name(armor.slot), "  ✓" if _progression.inventory.owns_id(piece_id) else ""], piece_id == craft_id, choose_craft.bind(piece_id), "Craft_%s" % piece_id))
	_tile.item = GearItem.create(craft_id, WeaponQuality.Grade.EPIC, "", _progression.profile.level)
	_tile.slot = _tile.item.slot()
	var stats: PackedStringArray = []
	for modifier in _tile.item.armor.modifiers_for(_tile.item.quality, _tile.item.level):
		stats.append("%s %s" % [Stat.format_amount(modifier.stat, modifier.op, modifier.value), Stat.display_name(modifier.stat)])
	_add_line("[color=#%s]%s[/color] · Épica · %s" % [gear_set.color.to_html(false), _tile.item.display_name(), " · ".join(stats)], 16)
	_add_line("[font_size=14]2: %s  ·  4: %s  ·  6: %s[/font_size]" % [gear_set.describe_bonus(2), gear_set.describe_bonus(4), gear_set.describe_bonus(6)], 14)
	if gear_set.effect:
		_add_line("[color=#%s]✦ Con las 6:[/color] %s" % [gear_set.effect.color.to_html(false), gear_set.describe_effect()], 14)
	return GearForge.craft_piece_cost(gear_set, _progression.wallet)


func _craft_grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	_body.add_child(grid)
	return grid


func _craft_button(label: String, active: bool, action: Callable, node_name: String, idle: Color = Color(0.36, 0.28, 0.42)) -> Button:
	var button := UiStyle.make_button(label, UiStyle.GOLD if active else idle, Vector2(176, 38), 14)
	button.name = node_name
	button.pressed.connect(action)
	return button


func _owns_weapon(weapon_id: StringName) -> bool:
	var inventory := _progression.inventory
	if inventory.get_weapon() and inventory.get_weapon().id == weapon_id:
		return true
	return inventory.find_in_bag(weapon_id) != null


func _build_tuning() -> void:
	var item := selected
	_action.text = "Afinar"
	if item.tunings.is_empty():
		_add_line("Las piezas comunes no tienen huecos.", 20)
		_add_note("Fusiona 3 iguales para conseguir una Poco común (1 hueco). Las Raras y Épicas tienen 2; las Legendarias y Míticas, 3.")
		_cost.visible = false
		_action.disabled = true
		return
	tune_index = clampi(tune_index, 0, item.tunings.size() - 1)
	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation", 8)
	_body.add_child(slots)
	for i in item.tunings.size():
		var stat := item.tunings[i]
		var label := "◇ Hueco %d" % (i + 1) if stat == &"" else "◆ %s" % Stat.display_name(stat)
		var button := UiStyle.make_button(label, Color(1.0, 0.56, 0.26) if i == tune_index else Color(0.42, 0.3, 0.36), Vector2(150, 46), 16)
		button.name = "TuneSlot%d" % i
		button.pressed.connect(choose_tune_slot.bind(i))
		slots.add_child(button)
	var current := item.tunings[tune_index]
	_add_note("Hueco %d: %s. Elige qué poner:" % [tune_index + 1, "libre" if current == &"" else "%s %s" % [Stat.display_name(current), _tune_amount(current)]])
	var options := GridContainer.new()
	options.columns = 2
	options.add_theme_constant_override("h_separation", 8)
	options.add_theme_constant_override("v_separation", 8)
	_body.add_child(options)
	for stat: StringName in GearTuning.allowed_for(item):
		var taken: bool = item.tunings.has(stat) and item.tunings[tune_index] != stat
		var chosen: bool = stat == tune_stat
		var label := "%s  %s" % [Stat.display_name(stat), _tune_amount(stat)]
		if taken:
			label = "%s · en otro hueco" % Stat.display_name(stat)
		elif stat == current:
			label = "%s · ya puesto" % Stat.display_name(stat)
		var button := UiStyle.make_button(label, UiStyle.GOLD if chosen else Color(0.36, 0.28, 0.42), Vector2(250, 44), 16)
		button.name = "Stat_%s" % stat
		button.disabled = taken or stat == current
		button.pressed.connect(choose_tune_stat.bind(stat))
		options.add_child(button)
	_cost.show_cost(GearForge.tune_cost(item, tune_stat), _progression.wallet)
	_cost.visible = tune_stat != &""
	_action.disabled = tune_stat == &""
	if tune_stat == &"":
		_hint("Puedes cambiarla cuando quieras, pagando de nuevo.")


# --- Ayudas ----------------------------------------------------------------------

func _tune_amount(stat: StringName) -> String:
	return Stat.format_amount(stat, StatModifier.Op.FLAT, GearTuning.value(stat, selected.quality))


## Líneas «Defensa 5 → 6» entre la pieza actual y la mejorada.
## Filas [nombre, ahora, después] de las estadísticas de una pieza (después = "" si no sube).
func _stat_rows(item: GearItem, next: GearItem) -> Array:
	var rows: Array = []
	if item.weapon:
		rows.append(["Daño por golpe", str(item.weapon_damage()), str(next.weapon_damage()) if next else ""])
		return rows
	var now := item.armor.modifiers_for(item.quality, item.level)
	var later := next.armor.modifiers_for(next.quality, next.level) if next else []
	for i in now.size():
		var stat := now[i].stat
		rows.append([Stat.display_name(stat), Stat.format_amount(stat, now[i].op, now[i].value),
			Stat.format_amount(stat, later[i].op, later[i].value) if next else ""])
	return rows


## Comparación en dos tarjetas: «Ahora» a la izquierda y el resultado a la derecha, con
## una flecha en medio; lo que cambia sale en verde. Sin `next_title`, sólo una tarjeta.
func _compare(rows: Array, now_title: String, next_title: String, next_color: Color = UP) -> void:
	var box := Control.new()
	box.name = "Compare"
	box.custom_minimum_size = Vector2(0, 46 + rows.size() * 30)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.draw.connect(func() -> void:
		var single := next_title.is_empty()
		var gap := 0.0 if single else 46.0
		var width := box.size.x if single else (box.size.x - gap) * 0.5
		var cards := [Rect2(0, 0, width, box.size.y)]
		if not single:
			cards.append(Rect2(width + gap, 0, width, box.size.y))
		for c in cards.size():
			var rect: Rect2 = cards[c]
			var tint: Color = Color(0.72, 0.7, 0.86) if c == 0 else next_color
			HudArt.plate(box, rect, 14, 0.95)
			if c == 1:
				box.draw_style_box(UiStyle.box(Color.TRANSPARENT, 14, Color(next_color, 0.55), 2), rect.grow(-2))
			UiStyle.text(box, Vector2(rect.position.x, 28), now_title if c == 0 else next_title, 16, tint.lightened(0.2), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 5)
			for r in rows.size():
				var row: Array = rows[r]
				var y := 60.0 + r * 30.0
				var value: String = row[1] if c == 0 else row[2]
				var changed: bool = c == 1 and row[2] != row[1]
				UiStyle.text(box, Vector2(rect.position.x + 14, y), row[0], 15, MUTED, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x * 0.6, 4)
				UiStyle.text(box, Vector2(rect.position.x, y), value + ("  ▲" if changed else ""), 17, UP if changed else Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - 14, 5)
		if not single:
			var mid := Vector2(width + gap * 0.5, box.size.y * 0.5)
			box.draw_circle(mid, 19, UiStyle.INK)
			box.draw_circle(mid, 16, Color(1.0, 0.72, 0.42))
			box.draw_colored_polygon(PackedVector2Array([mid + Vector2(-6, -8), mid + Vector2(8, 0), mid + Vector2(-6, 8)]), UiStyle.INK))
	_body.add_child(box)


## Barra de nivel: un tramo por nivel; lleno hasta el actual, marcado hasta tu tope.
func _level_track(level: int, cap: int, max_level: int) -> Control:
	var track := Control.new()
	track.name = "LevelTrack"
	track.custom_minimum_size = Vector2(0, 46)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.draw.connect(func() -> void:
		var width := track.size.x
		var count := maxi(1, max_level)
		var step := width / count
		for i in count:
			var rect := Rect2(i * step + 1.0, 4, step - 2.0, 12)
			var color := Color(1.0, 0.72, 0.42) if i < level else (Color(0.36, 0.3, 0.38) if i < cap else Color(0.18, 0.15, 0.2))
			track.draw_rect(rect, color)
		track.draw_rect(Rect2(0, 3, width, 14), UiStyle.INK, false, 2.0)
		if cap < count:
			var x := cap * step
			track.draw_line(Vector2(x, -1), Vector2(x, 22), UiStyle.GOLD, 3.0)
		UiStyle.text(track, Vector2(0, 40), "Nivel %d de %d" % [level, max_level], 14, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
		UiStyle.text(track, Vector2(0, 40), "Tu tope ahora: %d" % cap, 14, UiStyle.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, width, 4))
	return track


func _add_line(bbcode: String, font_size: int) -> void:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("normal_font", UiStyle.font())
	label.add_theme_font_override("bold_font", UiStyle.font())
	label.add_theme_font_size_override("normal_font_size", font_size)
	label.add_theme_font_size_override("bold_font_size", font_size)
	label.add_theme_color_override("font_outline_color", UiStyle.INK)
	label.add_theme_constant_override("outline_size", 5)
	label.text = bbcode
	_body.add_child(label)


func _add_note(text: String) -> void:
	var label := UiStyle.make_label(text, 14, MUTED, 4)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(label)


func _small_tile(item: GearItem, caption: String) -> ItemTile:
	var tile := ItemTile.new()
	tile.item = item
	tile.caption = caption if item else "Falta"
	tile.custom_minimum_size = Vector2(80, 80)
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if item == null:
		tile.slot = selected.slot()
		tile.modulate.a = 0.6
	return tile


## Ayuda del modo: no tapa el resultado de la última acción.
func _hint(text: String) -> void:
	if _message.text.is_empty():
		_say(text, MUTED, false)


func _say(text: String, color: Color = Color(1.0, 0.5, 0.45), sound: bool = true) -> String:
	_message.text = text
	_message.add_theme_color_override("font_color", color)
	if sound and color != UP:
		Sfx.play(Sfx.SKILL_FAIL)
	return "" if color == UP else text


func _flash() -> void:
	_tile.pivot_offset = _tile.size * 0.5
	var tween := create_tween()
	tween.tween_property(_tile, "scale", Vector2(1.15, 1.15), 0.1)
	tween.tween_property(_tile, "scale", Vector2.ONE, 0.18)


## Rectángulo en pantalla de un modo (para las guías).
func mode_rect(m: Mode) -> Rect2:
	var width := _modes.size.x / MODE_TITLES.size()
	return Rect2(_modes.global_position + Vector2(width * m, 0), Vector2(width, _modes.size.y))


func _draw_modes() -> void:
	var rect := Rect2(Vector2.ZERO, _modes.size)
	var radius := int(rect.size.y * 0.5)
	_modes.draw_style_box(UiStyle.box(Color(UiStyle.INK, 0.4), radius), Rect2(rect.position + Vector2(0, 3), rect.size))
	_modes.draw_style_box(UiStyle.box(Color(0.1, 0.05, 0.07), radius, UiStyle.INK, 3), rect)
	var width := rect.size.x / MODE_TITLES.size()
	for m: Mode in MODE_TITLES:
		var segment := Rect2(Vector2(width * m, 0), Vector2(width, rect.size.y)).grow(-5.0)
		var active := m == mode
		if active:
			UiStyle.card(_modes, segment, Color(1.0, 0.56, 0.26), int(segment.size.y * 0.5), Color.TRANSPARENT, true)
		var title: String = MODE_TITLES[m]
		if m == Mode.FUSION and GearForge.is_advanced(selected):
			title = "Ascender"
		var open := is_mode_open(m)
		UiStyle.text(_modes, Vector2(segment.position.x, segment.get_center().y + 8), title, 20, Color.WHITE if active else (Color(0.75, 0.66, 0.7) if open else Color(0.45, 0.38, 0.42)), HORIZONTAL_ALIGNMENT_CENTER, segment.size.x, 7 if active else 5)
		if not open:
			UiIcons.padlock(_modes, Vector2(segment.position.x + 22, segment.get_center().y), 8.0, Color(0.55, 0.45, 0.5))


func _on_modes_input(event: InputEvent) -> void:
	if UiStyle.is_press(event):
		set_mode(clampi(int(event.position.x / (_modes.size.x / MODE_TITLES.size())), 0, MODE_TITLES.size() - 1) as Mode)
