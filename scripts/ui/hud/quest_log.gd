class_name QuestLog
extends Control
## Misiones (menú → «Misiones»): pestañas Principales / Secundarias, las activas con
## sus pasos y las completadas. Una sola se sigue («Seguir»: HUD, waypoint y mapa).
## Pausa el juego. Sólo muestra lo que dice StoryProgress.
##
## Decisiones (prompt 5): cada tarjeta lleva nombre, descripción corta, objetivo y
## recompensa; una sola misión se sigue a la vez (StoryProgress.tracked) y es la única
## que guía el waypoint. La pestaña de diarias NO se muestra hasta que existan.
## TODO(prompt 5, pendiente — no implementar sin que lo pida el usuario): pestaña «Diarias»: pocas misiones al
## día con gemas moderadas (GemRewards). Añadir Tab.DAILY y QuestData.Kind.DAILY.

signal closed

const DONE := Color(0.55, 0.9, 0.55)
const MUTED := Color(0.7, 0.7, 0.84)

enum Tab { MAIN, SIDE }
const TAB_TITLES := {Tab.MAIN: "Principales", Tab.SIDE: "Secundarias"}

var _story: StoryProgress
var _tab := Tab.MAIN
var _tab_buttons: Array[Button] = []
var _list: VBoxContainer


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP


func open(story: StoryProgress) -> void:
	Sfx.play(Sfx.UI_OPEN)
	_story = story
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().paused = true
	_build()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.12)


func close() -> void:
	Sfx.play(Sfx.UI_CLOSE)
	get_tree().paused = false
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputSetup.MENU) or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.08, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	add_child(UiStyle.vignette())

	var panel := PanelContainer.new()
	UiStyle.ornate_panel(panel, 24)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(820, 0)
	add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	column.add_child(header)
	header.add_child(UiStyle.window_title("Misiones", 32))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	# Pestañas (prompt 4): principales y secundarias.
	for tab in [Tab.MAIN, Tab.SIDE]:
		var count := (_story.main_quests(true) if tab == Tab.MAIN else _story.side_quests(true)).size()
		var button := UiStyle.make_button("%s (%d)" % [TAB_TITLES[tab], count], Color(0.42, 0.36, 0.7), Vector2(200, 54), 20)
		UiStyle.tighten_button(button)
		button.name = "Tab%d" % tab
		button.toggle_mode = true
		button.pressed.connect(_show_tab.bind(tab))
		header.add_child(button)
		_tab_buttons.append(button)
	var close_button := UiStyle.make_button("✕", Color(0.85, 0.36, 0.36), Vector2(60, 54), 24)
	UiStyle.tighten_button(close_button)
	close_button.name = "Close"
	close_button.pressed.connect(close)
	header.add_child(close_button)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 470)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_list = VBoxContainer.new()
	_list.name = "List"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 14)
	scroll.add_child(_list)
	# Se abre en la pestaña de la misión seguida.
	var tracked := _story.tracked()
	_show_tab(Tab.SIDE if tracked and tracked.kind != QuestData.Kind.MAIN else Tab.MAIN)


## Rellena la lista con las misiones de una pestaña (activas y completadas).
func _show_tab(tab: Tab) -> void:
	_tab = tab
	for i in _tab_buttons.size():
		_tab_buttons[i].set_pressed_no_signal(i == tab)
		_tab_buttons[i].modulate = Color.WHITE if i == tab else Color(1, 1, 1, 0.6)
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var active := _story.main_quests(true) if tab == Tab.MAIN else _story.side_quests(true)
	if active.is_empty():
		_list.add_child(_empty_note(tab))
	for quest in active:
		_list.add_child(_quest_card(quest))
	var done := _story.main_quests(false) if tab == Tab.MAIN else _story.side_quests(false)
	if not done.is_empty():
		_list.add_child(UiStyle.section_title("COMPLETADAS (%d)" % done.size(), DONE))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 8)
		_list.add_child(grid)
		for quest in done:
			grid.add_child(_done_row(quest))


## «Seguir»: una sola misión activa se sigue (HUD, waypoint y marcadores).
func _follow(quest: QuestData) -> void:
	if _story.set_tracked(quest.id):
		Sfx.play(Sfx.UI_TAP)
		_show_tab(_tab)


## Color e icono de cada tipo de misión.
static func _kind_look(quest: QuestData) -> Array:
	return [UiStyle.GOLD, &"star"] if quest.kind == QuestData.Kind.MAIN else [Color(0.45, 0.78, 1.0), &"scroll"]


func _quest_card(quest: QuestData) -> Control:
	var tracked := quest == _story.tracked()
	var look := _kind_look(quest)
	var tint: Color = look[0]
	var card := UiCard.new()
	card.color = Color(0.2, 0.17, 0.32)
	card.accent = UiStyle.GOLD if tracked else Color.TRANSPARENT
	card.radius = 18
	card.padding = 14
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	# Medallón del tipo de misión.
	var badge := Control.new()
	badge.custom_minimum_size = Vector2(64, 64)
	badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.draw.connect(func() -> void:
		badge.draw_circle(Vector2(32, 32), 32, Color(tint, 0.1))
		UiIcons.medallion(badge, look[1], Vector2(32, 32), 25.0, tint))
	row.add_child(badge)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	row.add_child(box)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	box.add_child(top)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -2)
	top.add_child(titles)
	titles.add_child(UiStyle.make_label(quest.title, 24, UiStyle.GOLD if tracked else Color.WHITE, 7))
	titles.add_child(UiStyle.make_label("%s · %s" % [quest.kind_name(), StorySpeakers.display_name(quest.giver)], 14, tint.lightened(0.2), 4))
	if tracked:
		top.add_child(_tracking_pill())
	else:
		var follow := UiStyle.make_button("Seguir", Color(0.3, 0.62, 0.42), Vector2(140, 50), 19)
		UiStyle.tighten_button(follow)
		follow.name = "Follow_%s" % quest.id
		follow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		follow.pressed.connect(_follow.bind(quest))
		top.add_child(follow)
	var summary := UiStyle.make_label(quest.summary, 16, Color(0.86, 0.86, 0.95), 4)
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(summary)

	# Pasos: lista con casillas, y una barra de pasos.
	var step := _story.step_of(quest)
	var steps := quest.objectives.size()
	var objectives := VBoxContainer.new()
	objectives.add_theme_constant_override("separation", 4)
	box.add_child(objectives)
	for i in steps:
		if i > step:
			break
		var progress := _story.progress_text(quest) if i == step else ""
		objectives.add_child(_objective_row(quest.objectives[i].text + ("  " + progress if progress != "" else ""), i < step))
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	box.add_child(footer)
	if steps > 1:
		footer.add_child(_step_bar(mini(step, steps), steps, tint))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(gap)
	if quest.reward_xp > 0:
		footer.add_child(_reward_chip(&"orb", "%d XP" % quest.reward_xp, UiStyle.XP))
	if quest.reward_gold > 0:
		footer.add_child(_reward_chip(&"coin", "%d" % quest.reward_gold, UiStyle.GOLD))
	if quest.reward_mastery > 0:
		footer.add_child(_reward_chip(&"sword", "%d maestría" % quest.reward_mastery, Color(1.0, 0.6, 0.4)))
	return card


## «Siguiendo»: píldora dorada con una diana.
func _tracking_pill() -> Control:
	var pill := Control.new()
	pill.custom_minimum_size = Vector2(150, 40)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.draw.connect(func() -> void:
		var rect := Rect2(Vector2.ZERO, pill.size)
		pill.draw_style_box(UiStyle.box(Color(UiStyle.GOLD, 0.18), 20, UiStyle.GOLD, 2), rect)
		UiIcons.draw(pill, &"crosshair", Vector2(24, rect.size.y * 0.5), 10.0, UiStyle.GOLD)
		UiStyle.text(pill, Vector2(40, rect.size.y * 0.5 + 7), "Siguiendo", 18, UiStyle.GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, 5))
	return pill


## Un paso: casilla (marcada en verde si ya se hizo) y su texto.
func _objective_row(text: String, done: bool) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var box := Control.new()
	box.custom_minimum_size = Vector2(26, 26)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.draw.connect(func() -> void:
		var rect := Rect2(2, 2, 22, 22)
		box.draw_style_box(UiStyle.box(DONE.darkened(0.35) if done else Color(0.1, 0.08, 0.16), 6, UiStyle.INK, 3), rect)
		if done:
			UiStyle.icon_line(box, PackedVector2Array([Vector2(7, 13), Vector2(11, 18), Vector2(19, 8)]), Color.WHITE, 3.0)
		else:
			box.draw_circle(rect.get_center(), 4.0, UiStyle.GOLD))
	row.add_child(box)
	var label := UiStyle.make_label(text, 17, DONE if done else Color.WHITE, 5)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	return row


## Barra de pasos: un tramo por paso, lleno hasta el actual.
func _step_bar(done: int, total: int, tint: Color) -> Control:
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(220, 34)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.draw.connect(func() -> void:
		var width := 120.0
		var step := width / total
		for i in total:
			bar.draw_rect(Rect2(i * step + 1.0, 12, step - 2.0, 10), tint if i < done else Color(0.3, 0.27, 0.4))
		bar.draw_rect(Rect2(0, 11, width, 12), UiStyle.INK, false, 2.0)
		UiStyle.text(bar, Vector2(width + 10, 23), "Paso %d de %d" % [mini(done + 1, total), total], 14, MUTED, HORIZONTAL_ALIGNMENT_LEFT, -1, 4))
	return bar


## Recompensa: píldora oscura con icono y cantidad.
func _reward_chip(icon: StringName, text: String, color: Color) -> Control:
	var chip := Control.new()
	var width := UiStyle.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 50.0
	chip.custom_minimum_size = Vector2(width, 34)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.draw.connect(func() -> void:
		var rect := Rect2(Vector2.ZERO, chip.size)
		chip.draw_style_box(UiStyle.box(Color(0.07, 0.05, 0.13), 17, UiStyle.INK, 2), rect)
		UiIcons.draw(chip, icon, Vector2(18, 17), 9.0, color)
		UiStyle.text(chip, Vector2(34, 23), text, 16, color.lightened(0.3), HORIZONTAL_ALIGNMENT_LEFT, -1, 4))
	return chip


## Misión completada: fila compacta con su icono y una marca verde.
func _done_row(quest: QuestData) -> Control:
	var look := _kind_look(quest)
	var row := Control.new()
	row.custom_minimum_size = Vector2(370, 44)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.draw.connect(func() -> void:
		var rect := Rect2(Vector2.ZERO, row.size)
		HudArt.plate(row, rect, 12, 0.7)
		UiIcons.draw(row, look[1], Vector2(24, rect.size.y * 0.5), 9.0, Color(look[0], 0.6))
		UiStyle.text(row, Vector2(44, rect.size.y * 0.5 + 7), quest.title, 17, Color(0.85, 0.85, 0.92), HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 90, 5)
		var check := Vector2(rect.end.x - 24, rect.size.y * 0.5)
		row.draw_circle(check, 12, UiStyle.INK)
		row.draw_circle(check, 9.5, DONE.darkened(0.25))
		UiStyle.icon_line(row, PackedVector2Array([check + Vector2(-5, 0), check + Vector2(-1, 4), check + Vector2(5, -4)]), Color.WHITE, 2.5))
	return row


## Pestaña sin misiones activas: medallón apagado y una frase.
func _empty_note(tab: Tab) -> Control:
	var note := Control.new()
	note.custom_minimum_size = Vector2(0, 150)
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.draw.connect(func() -> void:
		var center := Vector2(note.size.x * 0.5, 54)
		UiIcons.medallion(note, &"scroll", center, 30.0, Color(0.5, 0.48, 0.62), false)
		var line := "No tienes misiones %s activas." % ("principales" if tab == Tab.MAIN else "secundarias")
		UiStyle.text(note, Vector2(0, 118), line, 20, MUTED, HORIZONTAL_ALIGNMENT_CENTER, note.size.x, 5)
		if tab == Tab.SIDE:
			UiStyle.text(note, Vector2(0, 142), "Habla con la gente de la Plaza: a veces piden ayuda.", 15, Color(0.6, 0.58, 0.72), HORIZONTAL_ALIGNMENT_CENTER, note.size.x, 4))
	return note
