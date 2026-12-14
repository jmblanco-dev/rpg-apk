class_name TravelPanel
extends Control
## Panel de una fogata de la región 1 (prompt 4): descansar o viajar a otra fogata ya
## descubierta (el altar de la aldea también lleva a la Plaza). Pausa el juego y
## devuelve la elección con `chosen` (&"" al cerrar sin elegir).

signal chosen(id: StringName)

const MUTED := Color(0.7, 0.7, 0.84)

var _done := false


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP


## `options`: [{"id": StringName, "text": String, "detail": String}], la primera es descansar.
func open(title: String, options: Array[Dictionary]) -> void:
	Sfx.play(Sfx.UI_OPEN)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().paused = true
	_build(title, options)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.12)


func choose(id: StringName) -> void:
	if _done:
		return
	_done = true
	Sfx.play(Sfx.UI_CLOSE if id == &"" else Sfx.UI_TAP)
	get_tree().paused = false
	chosen.emit(id)
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputSetup.MENU) or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		choose(&"")


func _build(title: String, options: Array[Dictionary]) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.08, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.panel_box(Color(0.15, 0.12, 0.24, 0.97), 26, 24))
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.custom_minimum_size = Vector2(640, 0)
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var label := UiStyle.make_label(title, 28, UiStyle.GOLD, 8)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(label)
	var close_button := UiStyle.make_button("✕", Color(0.85, 0.36, 0.36), Vector2(64, 60), 26)
	UiStyle.tighten_button(close_button)
	close_button.name = "Close"
	close_button.pressed.connect(choose.bind(&""))
	header.add_child(close_button)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, mini(420, 92 * options.size() + 40))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var list := VBoxContainer.new()
	list.name = "Options"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	for i in options.size():
		var option: Dictionary = options[i]
		if i == 1:
			list.add_child(UiStyle.section_title("Viajar a"))
		var color := Color(0.95, 0.62, 0.28) if option["id"] == &"rest" else Color(0.36, 0.5, 0.86)
		var button := UiStyle.make_button("%s\n%s" % [option["text"], option["detail"]], color, Vector2(560, 80), 21)
		button.name = "Option_%s" % option["id"]
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(choose.bind(option["id"]))
		list.add_child(button)
	if options.size() == 1:
		list.add_child(UiStyle.make_label("Descubre más fogatas para viajar entre ellas.", 17, MUTED, 4))
