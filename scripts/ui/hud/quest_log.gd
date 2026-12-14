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

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.panel_box(Color(0.15, 0.12, 0.24, 0.97), 26, 24))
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
	var title := UiStyle.make_label("Misiones", 34, UiStyle.GOLD, 10)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	# Pestañas (prompt 4): principales y secundarias.
	for tab in [Tab.MAIN, Tab.SIDE]:
		var count := (_story.main_quests(true) if tab == Tab.MAIN else _story.side_quests(true)).size()
		var button := UiStyle.make_button("%s (%d)" % [TAB_TITLES[tab], count], Color(0.42, 0.36, 0.7), Vector2(220, 60), 22)
		UiStyle.tighten_button(button)
		button.name = "Tab%d" % tab
		button.toggle_mode = true
		button.pressed.connect(_show_tab.bind(tab))
		header.add_child(button)
		_tab_buttons.append(button)
	var close_button := UiStyle.make_button("✕", Color(0.85, 0.36, 0.36), Vector2(64, 60), 26)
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
		_list.add_child(UiStyle.make_label("No tienes misiones %s activas." % ("principales" if tab == Tab.MAIN else "secundarias"), 20, MUTED, 5))
	for quest in active:
		_list.add_child(_quest_card(quest))
	var done := _story.main_quests(false) if tab == Tab.MAIN else _story.side_quests(false)
	if not done.is_empty():
		_list.add_child(UiStyle.section_title("Completadas"))
		for quest in done:
			_list.add_child(UiStyle.make_label("✓  %s" % quest.title, 18, DONE, 5))


## «Seguir»: una sola misión activa se sigue (HUD, waypoint y marcadores).
func _follow(quest: QuestData) -> void:
	if _story.set_tracked(quest.id):
		Sfx.play(Sfx.UI_TAP)
		_show_tab(_tab)


func _quest_card(quest: QuestData) -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.panel_box(Color(0.22, 0.18, 0.34), 18, 16))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)
	var tracked := quest == _story.tracked()
	var top := HBoxContainer.new()
	box.add_child(top)
	var name_label := UiStyle.make_label(("◆ " if tracked else "") + quest.title, 24, UiStyle.GOLD if tracked else Color.WHITE, 7)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_label)
	if tracked:
		top.add_child(UiStyle.make_label("Siguiendo", 18, UiStyle.GOLD, 5))
	else:
		var follow := UiStyle.make_button("Seguir", Color(0.3, 0.62, 0.42), Vector2(150, 54), 20)
		UiStyle.tighten_button(follow)
		follow.name = "Follow_%s" % quest.id
		follow.pressed.connect(_follow.bind(quest))
		top.add_child(follow)
	box.add_child(UiStyle.make_label("%s · %s" % [quest.kind_name(), StorySpeakers.display_name(quest.giver)], 14, MUTED, 4))
	var summary := UiStyle.make_label(quest.summary, 17, Color(0.88, 0.88, 0.96), 4)
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(summary)
	var step := _story.step_of(quest)
	for i in quest.objectives.size():
		var objective := quest.objectives[i]
		if i > step:
			break
		var text := objective.text
		var color := Color.WHITE
		if i < step:
			text = "✓  " + text
			color = DONE
		else:
			var progress := _story.progress_text(quest)
			text = "•  " + text + ("  " + progress if progress != "" else "")
		box.add_child(UiStyle.make_label(text, 18, color, 5))
	var rewards: PackedStringArray = []
	if quest.reward_xp > 0:
		rewards.append("%d XP" % quest.reward_xp)
	if quest.reward_gold > 0:
		rewards.append("%d oro" % quest.reward_gold)
	if quest.reward_mastery > 0:
		rewards.append("%d maestría" % quest.reward_mastery)
	if not rewards.is_empty():
		box.add_child(UiStyle.make_label("Recompensa: " + " · ".join(rewards), 14, UiStyle.GOLD.darkened(0.1), 4))
	return card
