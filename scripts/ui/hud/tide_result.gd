class_name TideResult
extends Control
## Tarjeta de resultado de una subida a la Torre de la Marea (v1.4): pisos superados,
## tiempo, con qué se subió y la mejor marca. Dos botones: subir otra vez o volver a la
## Plaza. Sustituye a la pantalla de «Has caído» dentro de la torre.

signal chosen(again: bool)

var _lines: PackedStringArray = PackedStringArray()


func open(data: Dictionary) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.1, 0.0)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(minf(620.0, SafeAreaFrame.centered_room(get_viewport()).x), 0)
	UiStyle.ornate_panel(panel)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	panel.add_child(box)
	var floors := int(data["floors"])
	var title := "TE RETIRAS DE LA TORRE" if data["retired"] else "LA MAREA TE ALCANZA"
	_add(box, title, 30, TidePlay.COLOR if data["retired"] else Color(1.0, 0.5, 0.45))
	var rule := String(data.get("rule", ""))
	_add(box, "Torre de la Marea · %s" % rule if rule != "" else "Torre de la Marea", 16, Color(0.8, 0.84, 0.95))
	_add(box, "%d" % floors, 64, UiStyle.GOLD)
	_add(box, "piso superado" if floors == 1 else "pisos superados", 20, Color.WHITE)
	if floors > 0:
		_add(box, "Tiempo: %s" % TideTower.format_time(float(data["time"])), 22, Color.WHITE)
	_add(box, "Caíste en el piso %d" % int(data["reached"]) if not data["retired"] and int(data["reached"]) > 0 else "", 16, Color(0.8, 0.84, 0.95))
	_add(box, "%s · nivel %d" % [data["weapon"], int(data["level"])], 16, Color(0.8, 0.84, 0.95))
	if String(data.get("blessings", "")) != "":
		_add(box, "Bendiciones: %s" % data["blessings"], 15, TidePlay.COLOR)
	if data["record"]:
		_add(box, "¡Nueva mejor marca!", 24, Color(0.6, 1.0, 0.6))
		if int(data["best_floor"]) > 0:
			_add(box, "Antes: %s" % TideTower.describe(int(data["best_floor"]), float(data["best_time"])), 16, Color(0.8, 0.84, 0.95))
	else:
		_add(box, "Mejor marca: %s" % TideTower.describe(int(data["best_floor"]), float(data["best_time"])), 18, Color(0.8, 0.84, 0.95))
	if data.get("week_record", false):
		_add(box, "¡Mejor marca de la semana!", 20, Color(0.6, 1.0, 0.6))
	elif int(data.get("week_floor", 0)) > 0 and not data["record"]:
		_add(box, "Esta semana: %s" % TideTower.describe(int(data["week_floor"]), float(data.get("week_time", 0.0))), 16, Color(0.8, 0.84, 0.95))
	if String(data.get("titles", "")) != "":
		_add(box, "Título nuevo: %s" % data["titles"], 18, Color(0.6, 1.0, 0.6))
	if String(data.get("reward", "")) != "":
		_add(box, "Premio de la semana: %s" % data["reward"], 18, UiStyle.GOLD)
	if data.has("rewards_left"):
		var left := int(data["rewards_left"])
		var next := "Quedan %d premios esta semana" % left if left != 1 else "Queda 1 premio esta semana"
		_add(box, "%s · cambia en %s" % [next if left > 0 else "Premios de la semana cobrados", data.get("reset", "")], 14, Color(0.7, 0.75, 0.88))
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 18)
	box.add_child(buttons)
	var again := UiStyle.make_button("Subir otra vez", Color(1.0, 0.74, 0.2), Vector2(250, 70), 24)
	again.pressed.connect(func() -> void: chosen.emit(true))
	buttons.add_child(again)
	var leave := UiStyle.make_button("Volver a la Plaza", Color(0.36, 0.5, 0.8), Vector2(250, 70), 24)
	leave.pressed.connect(func() -> void: chosen.emit(false))
	buttons.add_child(leave)
	panel.modulate.a = 0.0
	var tween := create_tween().set_parallel()
	tween.tween_property(dim, "color:a", 0.7, 0.4)
	tween.tween_property(panel, "modulate:a", 1.0, 0.4)


## Lo que dice la tarjeta, línea a línea (para las pruebas).
func lines() -> PackedStringArray:
	return _lines


func _add(box: VBoxContainer, text: String, size: int, color: Color) -> void:
	if text == "":
		return
	var label := UiStyle.make_label(text, size, color, 8 if size >= 24 else 5)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(label)
	_lines.append(text)
