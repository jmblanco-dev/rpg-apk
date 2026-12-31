class_name TideBlessing
extends Control
## Elección de bendición de la Torre de la Marea (v1.5): tras cada jefe, una de tres. Duran
## la subida. La subida espera (no hay enemigos y el reloj se para) hasta que se elige.

signal chosen(id: StringName)

var options: Array[StringName] = []


func open(ids: Array[StringName], floor_: int) -> void:
	options = ids
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.1, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	center.add_child(box)
	box.add_child(_label("PISO %d SUPERADO" % floor_, 30, TidePlay.COLOR))
	box.add_child(_label("Elige una bendición para el resto de la subida", 18, Color.WHITE))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	var room := SafeAreaFrame.centered_room(get_viewport()).x
	var width := clampf((room - 32.0) / 3.0, 220.0, 290.0)
	for id in ids:
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(width, 0)
		UiStyle.ornate_panel(panel)
		row.add_child(panel)
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 10)
		panel.add_child(card)
		card.add_child(_label(TideTower.blessing_name(id), 22, UiStyle.GOLD))
		var text := _label(TideTower.blessing_text(id), 17, Color.WHITE)
		text.custom_minimum_size = Vector2(0, 52)
		card.add_child(text)
		var button := UiStyle.make_button("Elegir", Color(0.36, 0.5, 0.8), Vector2(width - 60.0, 64), 22)
		button.pressed.connect(func() -> void: chosen.emit(id))
		card.add_child(button)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.3)


func _label(text: String, size: int, color: Color) -> Label:
	var label := UiStyle.make_label(text, size, color, 8 if size >= 22 else 5)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label
