class_name CharacterSheet
extends Control
## Ficha del héroe (pestañas «Héroe» y «Talentos»). Pausa el juego mientras
## está abierta. Sólo muestra datos y llama a CharacterProgression: no calcula nada.

signal closed

enum Tab { HERO, TALENTS }

const ATTRIBUTE_TEXT := {
	&"strength": "Potencia física. Aumenta el daño de tus ataques físicos.",
	&"agility": "Velocidad y precisión. Mejora el crítico, la velocidad de ataque y la esquiva.",
	&"spirit": "Poder mágico. Aumenta el daño mágico, la energía y la potencia de los efectos.",
}
const ATTRIBUTE_COLORS := {
	&"strength": UiIcons.STRENGTH_COLOR,
	&"agility": UiIcons.AGILITY_COLOR,
	&"spirit": UiIcons.SPIRIT_COLOR,
}

var _progression: CharacterProgression
var _tab: Tab = Tab.HERO
var _content: Control
var _tab_buttons: Dictionary = {}
var _points_pill: Control
var _preview: HeroPreview
var _refresh_queued: bool = false


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP


func open(progression: CharacterProgression, tab: Tab = Tab.HERO) -> void:
	_progression = progression
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().paused = true
	_build_frame()
	_progression.talents_changed.connect(_queue_refresh)
	_progression.changed.connect(_on_progression_changed)
	show_tab(tab)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.15)


func close() -> void:
	get_tree().paused = false
	closed.emit()
	queue_free()


func show_tab(tab: Tab) -> void:
	_tab = tab
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(InputSetup.CHARACTER):
		get_viewport().set_input_as_handled()
		close()


func _on_progression_changed() -> void:
	if _points_pill:
		_points_pill.queue_redraw()


## Se reconstruye al final del frame: el botón pulsado no se libera durante su propia señal.
func _queue_refresh() -> void:
	if not _refresh_queued:
		_refresh_queued = true
		_refresh.call_deferred()


func _refresh() -> void:
	_refresh_queued = false
	for key: int in _tab_buttons:
		(_tab_buttons[key] as Control).queue_redraw()
	_points_pill.queue_redraw()
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_preview = null
	if _tab == Tab.HERO:
		_build_hero_tab()
	else:
		_build_talents_tab()


# --- Marco ---------------------------------------------------------------------------

func _build_frame() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.08, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	add_child(margin)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.panel_box(Color(0.15, 0.12, 0.25, 0.97), 28, 20))
	margin.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	column.add_child(header)
	for tab: Tab in [Tab.HERO, Tab.TALENTS]:
		var button := _tab_button(tab)
		header.add_child(button)
		_tab_buttons[tab] = button
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	_points_pill = Control.new()
	_points_pill.custom_minimum_size = Vector2(250, 52)
	_points_pill.draw.connect(_draw_points_pill)
	header.add_child(_points_pill)
	var close_button := UiStyle.make_button("✕", Color(0.85, 0.32, 0.36), Vector2(64, 56), 26)
	close_button.add_theme_constant_override("outline_size", 8)
	for state in ["normal", "hover", "pressed"]:
		var style := close_button.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		style.content_margin_left = 8
		style.content_margin_right = 8
		close_button.add_theme_stylebox_override(state, style)
	close_button.pressed.connect(close)
	header.add_child(close_button)

	_content = MarginContainer.new()
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_content)


func _tab_button(tab: Tab) -> Control:
	var button := Control.new()
	button.custom_minimum_size = Vector2(190, 56)
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	var title := "Héroe" if tab == Tab.HERO else "Talentos"
	button.gui_input.connect(func(event: InputEvent) -> void:
		if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed):
			_tab = tab
			_queue_refresh())
	button.draw.connect(func() -> void:
		var active := _tab == tab
		var rect := Rect2(Vector2.ZERO, button.size)
		var fill := UiStyle.GOLD if active else Color(0.27, 0.23, 0.4)
		button.draw_style_box(UiStyle.box(Color(UiStyle.INK, 0.4), 18), Rect2(rect.position + Vector2(0, 4), rect.size))
		button.draw_style_box(UiStyle.box(fill, 18, UiStyle.INK, 4), rect)
		var badge := _progression.talents.points_available() > 0 and tab == Tab.TALENTS and _progression.is_feature_unlocked(&"talents")
		UiStyle.text(button, Vector2(0, 37), title, 24, Color.WHITE if active else Color(0.8, 0.78, 0.9), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 8)
		if badge:
			button.draw_circle(Vector2(rect.size.x - 8, 6), 11, UiStyle.INK)
			button.draw_circle(Vector2(rect.size.x - 8, 6), 8, Color(1.0, 0.3, 0.3)))
	return button


func _draw_points_pill() -> void:
	var rect := Rect2(Vector2(0, 4), _points_pill.size - Vector2(0, 8))
	var radius := int(rect.size.y * 0.5)
	_points_pill.draw_style_box(UiStyle.box(Color(0.08, 0.06, 0.14), radius, UiStyle.INK, 3), rect)
	var available := _progression.talents.points_available()
	UiIcons.medallion(_points_pill, &"burst", Vector2(rect.position.x + radius, rect.get_center().y), radius - 5.0, UiStyle.GOLD, available > 0)
	UiStyle.text(_points_pill, Vector2(rect.position.x + radius * 2.0 + 6.0, rect.get_center().y + 8), "Puntos de talento", 16, Color(0.8, 0.8, 0.92), HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
	UiStyle.text(_points_pill, Vector2(rect.end.x - 54, rect.get_center().y + 11), str(available), 28, UiStyle.GOLD if available > 0 else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 44, 9)


# --- Pestaña Héroe ----------------------------------------------------------------------

func _build_hero_tab() -> void:
	var stats := _progression.stats
	var profile := _progression.profile
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	_content.add_child(row)

	# Retrato, nombre, nivel y experiencia.
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 330
	left.add_theme_constant_override("separation", 6)
	row.add_child(left)
	_preview = HeroPreview.new()
	_preview.camera_distance = 4.6
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(_preview)
	_preview.set_appearance(HeroAppearance.for_sex(profile.sex))
	var name_label := UiStyle.make_label(profile.display_name, 34, Color.WHITE, 12)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(name_label)
	var subtitle := UiStyle.make_label("%s  ·  Nivel %d" % [HeroAppearance.for_sex(profile.sex).display_name, profile.level], 19, UiStyle.GOLD, 7)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(subtitle)
	var xp_bar := Control.new()
	xp_bar.custom_minimum_size = Vector2(0, 48)
	var experience := _progression.experience
	xp_bar.draw.connect(func() -> void:
		var rect := Rect2(Vector2(8, 8), Vector2(xp_bar.size.x - 16, 20))
		UiStyle.bar(xp_bar, rect, UiStyle.XP, experience.get_progress())
		var text := "NIVEL MÁXIMO" if experience.is_max_level() else "%d / %d XP" % [experience.xp, experience.xp_to_next()]
		UiStyle.text(xp_bar, Vector2(rect.position.x, rect.position.y + 16), text, 15, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 6))
	left.add_child(xp_bar)

	# Atributos y estadísticas.
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	row.add_child(right)
	right.add_child(_section_title("Atributos"))
	for attribute in Stat.ATTRIBUTES:
		right.add_child(_attribute_row(attribute, stats))
	right.add_child(_section_title("Estadísticas"))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	right.add_child(grid)
	var mitigation := "−%s daño" % Stat.percent_text(stats.get_mitigation()) if stats.get_mitigation() > 0.0 else "sin reducción"
	grid.add_child(_stat_tile(&"heart", "Vida", str(stats.get_int(Stat.MAX_HEALTH)), "", UiStyle.HP))
	grid.add_child(_stat_tile(&"shield", "Defensa", str(stats.get_int(Stat.DEFENSE)), mitigation, Color(0.55, 0.75, 1.0)))
	grid.add_child(_stat_tile(&"crosshair", "Crítico", Stat.percent_text(stats.get_value(Stat.CRIT_CHANCE)), "daño ×%s" % Stat.decimal_text(stats.get_value(Stat.CRIT_DAMAGE)), Color(1.0, 0.6, 0.35)))
	grid.add_child(_stat_tile(&"sword", "Daño físico", "×" + Stat.decimal_text(snappedf(stats.get_value(Stat.PHYSICAL_DAMAGE), 0.01)), "vel. ataque " + Stat.format_value(Stat.ATTACK_SPEED, stats.get_value(Stat.ATTACK_SPEED)), Color(1.0, 0.45, 0.32)))
	grid.add_child(_stat_tile(&"orb", "Daño mágico", "×" + Stat.decimal_text(snappedf(stats.get_value(Stat.MAGIC_DAMAGE), 0.01)), _rune_text(stats), UiIcons.SPIRIT_COLOR))
	grid.add_child(_stat_tile(&"drop", "Energía", str(stats.get_int(Stat.MAX_ENERGY)), "para hechizos", Color(0.45, 0.8, 1.0)))


func _rune_text(stats: CharacterStats) -> String:
	var rune := stats.get_value(Stat.ON_HIT_MAGIC)
	return "rúnico +%s por golpe" % Stat.format_value(Stat.ON_HIT_MAGIC, rune) if rune > 0.0 else "potencia " + Stat.format_value(Stat.EFFECT_POWER, stats.get_value(Stat.EFFECT_POWER))


func _attribute_effect(attribute: StringName, stats: CharacterStats) -> String:
	match attribute:
		Stat.STRENGTH:
			return "Daño físico " + Stat.format_value(Stat.PHYSICAL_DAMAGE, 1.0 + stats.get_value(Stat.STRENGTH) * stats.rules.strength_physical_damage)
		Stat.AGILITY:
			var agility := stats.get_value(Stat.AGILITY)
			return "Crítico +%s  ·  Vel. ataque +%s  ·  Esquiva −%s coste" % [
				Stat.percent_text(agility * stats.rules.agility_crit_chance),
				Stat.percent_text(minf(agility * stats.rules.agility_attack_speed, stats.rules.agility_attack_speed_cap)),
				Stat.percent_text(minf(agility * stats.rules.agility_dodge_cost, stats.rules.agility_dodge_cost_cap)),
			]
	var spirit := stats.get_value(Stat.SPIRIT)
	return "Daño mágico +%s  ·  Energía +%d" % [Stat.percent_text(spirit * stats.rules.spirit_magic_damage), roundi(spirit * stats.rules.spirit_energy)]


func _attribute_row(attribute: StringName, stats: CharacterStats) -> Control:
	var row := Control.new()
	row.custom_minimum_size = Vector2(0, 88)
	var color: Color = ATTRIBUTE_COLORS[attribute]
	var total := stats.get_int(attribute)
	var bonus := total - stats.get_base_attribute(attribute)
	var effect := _attribute_effect(attribute, stats)
	row.draw.connect(func() -> void:
		var rect := Rect2(Vector2.ZERO, row.size)
		row.draw_style_box(UiStyle.box(Color(0.1, 0.08, 0.18), 18, UiStyle.INK, 3), rect)
		UiIcons.medallion(row, attribute, Vector2(44, rect.size.y * 0.5), 27.0, color)
		UiStyle.text(row, Vector2(86, 30), Stat.display_name(attribute), 22, color.lightened(0.25), HORIZONTAL_ALIGNMENT_LEFT, -1, 7)
		UiStyle.text(row, Vector2(86, 54), ATTRIBUTE_TEXT[attribute], 14, Color(0.82, 0.82, 0.94), HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 220, 4)
		UiStyle.text(row, Vector2(86, 76), effect, 14, color.lightened(0.45), HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 220, 4)
		UiStyle.text(row, Vector2(rect.size.x - 120, 52), str(total), 38, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 80, 11)
		if bonus != 0:
			UiStyle.text(row, Vector2(rect.size.x - 120, 76), "(+%d)" % bonus, 15, UiStyle.HP, HORIZONTAL_ALIGNMENT_RIGHT, 80, 5))
	return row


func _stat_tile(icon: StringName, title: String, value: String, detail: String, color: Color) -> Control:
	var tile := Control.new()
	tile.custom_minimum_size = Vector2(0, 66)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.draw.connect(func() -> void:
		var rect := Rect2(Vector2.ZERO, tile.size)
		tile.draw_style_box(UiStyle.box(Color(0.1, 0.08, 0.18), 16, UiStyle.INK, 3), rect)
		UiIcons.draw(tile, icon, Vector2(32, rect.size.y * 0.5), 15.0, color)
		UiStyle.text(tile, Vector2(58, 26), title, 15, Color(0.82, 0.82, 0.94), HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
		UiStyle.text(tile, Vector2(58, 52), value, 22, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 7)
		if not detail.is_empty():
			UiStyle.text(tile, Vector2(58, 52), detail, 12, color.lightened(0.35), HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - 70, 4))
	return tile


func _section_title(text: String) -> Label:
	return UiStyle.make_label(text.to_upper(), 16, UiStyle.GOLD, 6)


# --- Pestaña Talentos ---------------------------------------------------------------------

func _build_talents_tab() -> void:
	if not _progression.is_feature_unlocked(&"talents"):
		var locked := UiStyle.make_label("Los talentos se desbloquean en el nivel %d.\n¡Derrota enemigos para ganar experiencia!" % _progression.config.unlock_level(&"talents"), 26, Color(0.85, 0.85, 0.95), 9)
		locked.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		locked.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_content.add_child(locked)
		return
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	_content.add_child(column)
	var paths := HBoxContainer.new()
	paths.size_flags_vertical = Control.SIZE_EXPAND_FILL
	paths.add_theme_constant_override("separation", 14)
	column.add_child(paths)
	for path: TalentData.Path in [TalentData.Path.OFFENSIVE, TalentData.Path.DEFENSIVE, TalentData.Path.MYSTIC]:
		paths.add_child(_path_column(path))
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 14)
	column.add_child(footer)
	var help := UiStyle.make_label("Combina libremente los tres caminos. Puedes reiniciar tus talentos cuando quieras.", 15, Color(0.75, 0.77, 0.92), 5)
	help.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(help)
	var reset := UiStyle.make_button("Reiniciar", Color(0.42, 0.42, 0.56), Vector2(170, 54), 20)
	reset.disabled = _progression.talents.points_spent() == 0
	reset.pressed.connect(func() -> void: _progression.reset_talents())
	footer.add_child(reset)


func _path_column(path: TalentData.Path) -> Control:
	var color := UiIcons.path_color(path)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := UiStyle.box(Color(0.1, 0.08, 0.18), 20, UiStyle.INK, 3).duplicate() as StyleBoxFlat
	style.border_color = color.darkened(0.35)
	style.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var header := HBoxContainer.new()
	box.add_child(header)
	var title := UiStyle.make_label(TalentData.path_name(path), 24, color.lightened(0.2), 8)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(UiStyle.make_label("%d pts" % _progression.talents.path_points(path), 18, Color(0.85, 0.85, 0.95), 6))
	for talent in _progression.catalog.in_path(path):
		box.add_child(_talent_card(talent, color))
	return panel


func _talent_card(talent: TalentData, color: Color) -> Control:
	var tree := _progression.talents
	var rank := tree.rank(talent.id)
	var problem := tree.check_invest(talent.id)
	var maxed := rank >= talent.max_rank
	var card := PanelContainer.new()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var style := UiStyle.box(Color(0.17, 0.14, 0.28), 16, UiStyle.INK, 3).duplicate() as StyleBoxFlat
	style.set_content_margin_all(8)
	if rank > 0:
		style.bg_color = color.darkened(0.62)
	card.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)

	var icon := Control.new()
	icon.custom_minimum_size = Vector2(62, 0)
	icon.draw.connect(func() -> void:
		var center := Vector2(31, minf(38.0, icon.size.y * 0.5))
		UiIcons.medallion(icon, talent.icon, center, 24.0, color, rank > 0 or problem.is_empty())
		# Rangos como pastillas bajo el medallón.
		var pip_w := 50.0 / talent.max_rank
		for i in talent.max_rank:
			var pip := Rect2(Vector2(6 + i * pip_w, center.y + 32), Vector2(pip_w - 3, 8))
			icon.draw_style_box(UiStyle.box(UiStyle.GOLD if i < rank else Color(0.3, 0.27, 0.4), 4, UiStyle.INK, 2), pip))
	row.add_child(icon)

	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 1)
	row.add_child(texts)
	var name_row := UiStyle.make_label("%s  %d/%d" % [talent.display_name, rank, talent.max_rank], 18, Color.WHITE, 6)
	texts.add_child(name_row)
	var effect_text := "Por rango: " + talent.describe_effect(1)
	if rank > 0:
		effect_text = "Ahora: " + talent.describe_effect(rank)
	var effect := UiStyle.make_label(effect_text, 13, color.lightened(0.45), 4)
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(effect)
	var flavor := UiStyle.make_label(talent.description if problem.is_empty() or maxed else problem, 12, Color(0.75, 0.75, 0.88) if problem.is_empty() or maxed else Color(1.0, 0.7, 0.5), 4)
	flavor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(flavor)

	var plus := UiStyle.make_button("✓" if maxed else "+", color if problem.is_empty() else Color(0.36, 0.34, 0.44), Vector2(52, 52), 26)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var button_style := plus.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		button_style.content_margin_left = 4
		button_style.content_margin_right = 4
		plus.add_theme_stylebox_override(state, button_style)
	plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plus.disabled = not problem.is_empty()
	plus.pressed.connect(func() -> void: _progression.invest_talent(talent.id))
	row.add_child(plus)
	return card
