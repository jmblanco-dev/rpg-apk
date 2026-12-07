class_name UpdateDialog
extends Control
## Aviso de actualización disponible. Pausa el juego mientras está abierto.
## "Actualizar" abre la URL del APK: Android lo descarga y, al abrirlo desde
## la notificación, pregunta si se quiere actualizar la app.

signal closed

const MAX_NOTES_LENGTH := 420


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP


func open(info: UpdateChecker.ReleaseInfo) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().paused = true
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.06, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(540, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.1, 0.18, 0.97)
	style.border_color = Color(1.0, 0.8, 0.32)
	style.set_border_width_all(3)
	style.set_corner_radius_all(22)
	style.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	box.add_child(_label("¡Actualización disponible!", 32, Color(1.0, 0.82, 0.35)))
	box.add_child(_label("Versión %s  ·  tienes la %s" % [info.version, UpdateChecker.current_version()], 18, Color(0.8, 0.85, 0.95)))
	if not info.notes.is_empty():
		var notes := info.notes
		if notes.length() > MAX_NOTES_LENGTH:
			notes = notes.substr(0, MAX_NOTES_LENGTH) + "…"
		var notes_label := _label(notes, 17, Color(0.92, 0.92, 0.95))
		notes_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		box.add_child(notes_label)
	box.add_child(_label("Se descargará el APK. Ábrelo desde la notificación para instalar.", 14, Color(0.65, 0.7, 0.8)))

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 18)
	box.add_child(buttons)
	var later := _button("Más tarde", Color(0.3, 0.32, 0.42), Color(1, 1, 1))
	later.pressed.connect(close)
	buttons.add_child(later)
	var update := _button("Actualizar", Color(0.95, 0.72, 0.25), Color(0.15, 0.08, 0.05))
	update.pressed.connect(func() -> void:
		OS.shell_open(info.download_url)
		close())
	buttons.add_child(update)


func close() -> void:
	get_tree().paused = false
	closed.emit()
	queue_free()


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(480, 0)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _button(text: String, background: Color, font_color: Color) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(200, 64)
	button.add_theme_font_size_override("font_size", 24)
	var normal := StyleBoxFlat.new()
	normal.bg_color = background
	normal.set_corner_radius_all(32)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = background.lightened(0.15)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(state, font_color)
	return button
