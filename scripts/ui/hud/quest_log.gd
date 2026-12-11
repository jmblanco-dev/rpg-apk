class_name QuestLog
extends Control
## Misiones (menú → «Misiones»): las activas con sus pasos y las completadas.
## Pausa el juego. Sólo muestra lo que dice StoryProgress.

signal closed

const DONE := Color(0.55, 0.9, 0.55)
const MUTED := Color(0.7, 0.7, 0.84)

var _story: StoryProgress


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
	column.add_child(header)
	var title := UiStyle.make_label("Misiones", 34, UiStyle.GOLD, 10)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_button := UiStyle.make_button("✕", Color(0.85, 0.36, 0.36), Vector2(64, 60), 26)
	UiStyle.tighten_button(close_button)
	close_button.name = "Close"
	close_button.pressed.connect(close)
	header.add_child(close_button)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 470)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.name = "List"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 14)
	scroll.add_child(list)

	var active := _story.active_quests()
	if active.is_empty():
		list.add_child(UiStyle.make_label("No tienes misiones activas.", 20, MUTED, 5))
	for quest in active:
		list.add_child(_quest_card(quest))
	var done := _story.done_quests()
	if not done.is_empty():
		list.add_child(UiStyle.section_title("Completadas"))
		for quest in done:
			list.add_child(UiStyle.make_label("✓  %s" % quest.title, 18, DONE, 5))


func _quest_card(quest: QuestData) -> Control:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiStyle.panel_box(Color(0.22, 0.18, 0.34), 18, 16))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)
	var tracked := quest == _story.tracked()
	box.add_child(UiStyle.make_label(("◆ " if tracked else "") + quest.title, 24, UiStyle.GOLD if tracked else Color.WHITE, 7))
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
