class_name SettingsScreen
extends Control
## Pantalla de Ajustes (desde el menú). Pausa el juego. Cada cambio se aplica y
## se guarda al momento en GameSettings.
## «Borrar partida» pide dos toques en botones distintos: primero abre la
## confirmación (con el nombre y nivel del héroe) y después hay que confirmar.

signal closed
## Se ha borrado la partida; justo después se vuelve a la creación de héroe.
signal hero_deleted

const MAIN_SCENE := "res://scenes/main/main.tscn"
const LOADING_SCENE := "res://scenes/boot/loading.tscn"
const ON_COLOR := Color(0.36, 0.78, 0.4)
const OFF_COLOR := Color(0.42, 0.4, 0.52)
const PICK_COLOR := Color(0.36, 0.65, 1.0)
const DANGER := Color(0.86, 0.32, 0.32)
const VOLUME_STEP := 0.1

var _opened_msec: int = 0
var _hero_summary: String = ""
var _controls: Dictionary = {}
var _delete_row: Control
var _confirm_row: Control
var _log_view: Control
var _log_label: Label


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP


## `hero_summary`: texto como «Aria · nivel 7» para la confirmación de borrado.
func open(hero_summary: String = "") -> void:
	Sfx.play(Sfx.UI_OPEN)
	GameSettings.ensure_loaded()
	_hero_summary = hero_summary
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().paused = true
	_opened_msec = Time.get_ticks_msec()
	_build()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.12)


func close() -> void:
	Sfx.play(Sfx.UI_CLOSE)
	get_tree().paused = false
	closed.emit()
	queue_free()


## Para tests y para la propia pantalla: el control de un ajuste ("vibration", "music"…).
func get_control(key: String) -> Control:
	return _controls.get(key)


func is_confirming_delete() -> bool:
	return _confirm_row != null and _confirm_row.visible


func ask_delete() -> void:
	_delete_row.visible = false
	_confirm_row.visible = true


func cancel_delete() -> void:
	_delete_row.visible = true
	_confirm_row.visible = false


## Borra la partida y vuelve a empezar (sólo si se está confirmando).
func confirm_delete() -> bool:
	if not is_confirming_delete():
		return false
	GameSession.delete_hero()
	hero_deleted.emit()
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred(MAIN_SCENE)
	queue_free()
	return true


## Guarda y vuelve a la elección de partida (pantalla de carga → partidas).
func switch_slot() -> void:
	GameSession.save_now()
	LoadingScreen.open_slots_on_ready = true
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred(LOADING_SCENE)
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputSetup.MENU) or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		if _log_view:
			close_log()
		else:
			close()


# --- Construcción -------------------------------------------------------------------

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.08, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(_on_dim_input)
	add_child(dim)
	add_child(UiStyle.vignette())

	var panel := PanelContainer.new()
	UiStyle.ornate_panel(panel, 24)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	column.add_child(header)
	header.add_child(UiStyle.window_title("Ajustes", 32))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var close_button := UiStyle.make_button("✕", Color(0.85, 0.36, 0.36), Vector2(60, 54), 24)
	UiStyle.tighten_button(close_button)
	close_button.name = "Close"
	close_button.pressed.connect(close)
	header.add_child(close_button)

	column.add_child(UiStyle.section_title("SONIDO Y VIBRACIÓN"))
	var grid := _grid(column)
	grid.add_child(_volume_row("music", "Música", GameSettings.music_volume, GameSettings.set_music_volume))
	grid.add_child(_volume_row("sfx", "Efectos", GameSettings.sfx_volume, GameSettings.set_sfx_volume))
	grid.add_child(_toggle_row("vibration", "Vibración", func() -> bool: return GameSettings.vibration,
		func(on: bool) -> void:
			GameSettings.vibration = on
			if on:
				GameSettings.vibrate(GameSettings.Haptic.TOGGLE)))
	grid.add_child(_note_row("El juego aún no tiene sonido: los volúmenes ya quedan guardados."))

	column.add_child(UiStyle.section_title("PANTALLA"))
	grid = _grid(column)
	grid.add_child(_toggle_row("damage_numbers", "Números de daño", func() -> bool: return GameSettings.damage_numbers,
		func(on: bool) -> void: GameSettings.damage_numbers = on))
	grid.add_child(_quality_row())
	grid.add_child(_toggle_row("show_fps", "Mostrar FPS", func() -> bool: return GameSettings.show_fps,
		func(on: bool) -> void: GameSettings.show_fps = on))

	column.add_child(UiStyle.section_title("PARTIDA", Color(1.0, 0.55, 0.5)))
	_delete_row = HBoxContainer.new()
	_delete_row.add_theme_constant_override("separation", 16)
	column.add_child(_delete_row)
	var info := UiStyle.make_label("Partida %d de %d." % [GameSession.slot, GameSession.SLOT_COUNT], 19, Color(0.85, 0.84, 0.95), 5)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_delete_row.add_child(info)
	var switch := UiStyle.make_button("Cambiar de partida", Color(0.4, 0.75, 1.0), Vector2(250, 58), 21)
	switch.name = "SwitchSlot"
	switch.pressed.connect(switch_slot)
	_delete_row.add_child(switch)
	var delete := UiStyle.make_button("Borrar partida", DANGER, Vector2(220, 58), 21)
	delete.name = "DeleteSave"
	delete.pressed.connect(ask_delete)
	_delete_row.add_child(delete)

	_confirm_row = HBoxContainer.new()
	_confirm_row.add_theme_constant_override("separation", 14)
	_confirm_row.visible = false
	column.add_child(_confirm_row)
	var who := ("¿Borrar a %s? " % _hero_summary) if not _hero_summary.is_empty() else "¿Borrar la partida? "
	var warning := UiStyle.make_label(who + "No se puede deshacer.", 19, Color(1.0, 0.72, 0.68), 5)
	warning.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_row.add_child(warning)
	var cancel := UiStyle.make_button("Cancelar", OFF_COLOR, Vector2(150, 58), 21)
	cancel.name = "CancelDelete"
	cancel.pressed.connect(cancel_delete)
	_confirm_row.add_child(cancel)
	var confirm := UiStyle.make_button("Sí, borrar", DANGER, Vector2(170, 58), 21)
	confirm.name = "ConfirmDelete"
	confirm.pressed.connect(confirm_delete)
	_confirm_row.add_child(confirm)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 16)
	column.add_child(footer)
	var log_button := UiStyle.make_button("Registro de partida", Color(0.55, 0.5, 0.85), Vector2(250, 52), 19)
	log_button.name = "PlaytestLog"
	log_button.pressed.connect(open_log)
	footer.add_child(log_button)
	var version := UiStyle.make_label("Brilloria v%s" % ProjectSettings.get_setting("application/config/version", ""), 15, Color(1, 1, 1, 0.5), 4)
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	version.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	version.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(version)


# --- Registro de partida ------------------------------------------------------------

## Abre el resumen del registro (PlaytestLog): se lee aquí y se copia para pasarlo.
func open_log() -> void:
	Sfx.play(Sfx.UI_OPEN)
	if PlaytestLog.current:
		PlaytestLog.current.save()
	if _log_view:
		_log_view.queue_free()
	_log_view = Control.new()
	_log_view.name = "LogView"
	_log_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_log_view.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_log_view)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.08, 0.75)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_log_view.add_child(dim)
	var panel := PanelContainer.new()
	UiStyle.ornate_panel(panel, 22)
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 60
	panel.offset_right = -60
	panel.offset_top = 30
	panel.offset_bottom = -30
	_log_view.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	column.add_child(header)
	var title := UiStyle.make_label("Registro de partida", 30, UiStyle.GOLD, 9)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var copy := UiStyle.make_button("Copiar", Color(0.4, 0.75, 1.0), Vector2(150, 54), 21)
	copy.name = "CopyLog"
	copy.pressed.connect(copy_log)
	header.add_child(copy)
	var wipe := UiStyle.make_button("Vaciar", OFF_COLOR, Vector2(130, 54), 21)
	wipe.name = "ClearLog"
	wipe.pressed.connect(clear_log)
	header.add_child(wipe)
	var back := UiStyle.make_button("✕", Color(0.85, 0.36, 0.36), Vector2(64, 54), 24)
	UiStyle.tighten_button(back)
	back.name = "CloseLog"
	back.pressed.connect(close_log)
	header.add_child(back)
	var note := UiStyle.make_label("Se guarda sólo en este móvil. «Copiar» lo pone en el portapapeles para pegarlo en un mensaje.", 15, Color(0.75, 0.74, 0.86), 4)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(note)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_log_label = UiStyle.make_label(log_text(), 16, Color(0.92, 0.92, 1.0), 3)
	_log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_log_label)


func log_text() -> String:
	return PlaytestLog.summary(PlaytestLog.current.data if PlaytestLog.current else PlaytestLog.load_data())


func copy_log() -> void:
	DisplayServer.clipboard_set(log_text())
	Sfx.play(Sfx.UI_TAP)
	var copy := _log_view.find_child("CopyLog", true, false) as Button
	if copy:
		copy.text = "¡Copiado!"


## Empieza de cero (p. ej. antes de una prueba concreta).
func clear_log() -> void:
	PlaytestLog.clear()
	if PlaytestLog.current:
		PlaytestLog.current.data = {}
		PlaytestLog.current.restart()
	_log_label.text = log_text()
	Sfx.play(Sfx.UI_TAP)


func close_log() -> void:
	Sfx.play(Sfx.UI_CLOSE)
	if _log_view:
		_log_view.queue_free()
		_log_view = null


func _grid(parent: Control) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 34)
	grid.add_theme_constant_override("v_separation", 10)
	parent.add_child(grid)
	return grid


## Iconos de cada ajuste (UiIcons).
const ROW_ICONS := {"Música": &"music", "Efectos": &"sound", "Vibración": &"wind", "Números de daño": &"burst",
	"Calidad gráfica": &"display", "Mostrar FPS": &"speed"}


## Fila de un ajuste: placa oscura con icono y nombre a la izquierda; el control a la derecha.
func _row(title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(450, 64)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 10)
	row.draw.connect(func() -> void:
		HudArt.plate(row, Rect2(Vector2.ZERO, row.size), 14, 0.9)
		if ROW_ICONS.has(title):
			UiIcons.draw(row, ROW_ICONS[title], Vector2(30, row.size.y * 0.5), 12.0, Color(0.78, 0.74, 0.95)))
	var lead := Control.new()
	lead.custom_minimum_size = Vector2(50 if ROW_ICONS.has(title) else 14, 0)
	lead.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lead)
	var label := UiStyle.make_label(title, 21, Color.WHITE, 7)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	return row


## Margen derecho de una fila (después del control).
func _end(row: HBoxContainer) -> void:
	var tail := Control.new()
	tail.custom_minimum_size = Vector2(2, 0)
	tail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(tail)


func _note_row(text: String) -> Control:
	var note := UiStyle.make_label(text, 15, Color(0.75, 0.74, 0.86), 4)
	note.custom_minimum_size = Vector2(440, 0)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return note


## Volumen con botones − / + (más fácil de tocar que un deslizador pequeño).
func _volume_row(key: String, title: String, value: float, setter: Callable) -> Control:
	var row := _row(title)
	var minus := UiStyle.make_button("−", PICK_COLOR, Vector2(58, 54), 26)
	UiStyle.tighten_button(minus)
	var shown := UiStyle.make_label("", 22, UiStyle.GOLD, 7)
	shown.custom_minimum_size = Vector2(78, 0)
	shown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shown.name = "Value"
	var plus := UiStyle.make_button("+", PICK_COLOR, Vector2(58, 54), 26)
	UiStyle.tighten_button(plus)
	var state := {"value": value}
	var refresh := func() -> void:
		shown.text = "%d %%" % roundi(state.value * 100.0)
		minus.disabled = state.value <= 0.001
		plus.disabled = state.value >= 0.999
	var change := func(direction: int) -> void:
		state.value = clampf(snappedf(state.value + direction * VOLUME_STEP, VOLUME_STEP), 0.0, 1.0)
		setter.call(state.value)
		GameSettings.save()
		refresh.call()
	minus.name = "Minus"
	plus.name = "Plus"
	minus.pressed.connect(change.bind(-1))
	plus.pressed.connect(change.bind(1))
	refresh.call()
	minus.custom_minimum_size = Vector2(50, 46)
	plus.custom_minimum_size = Vector2(50, 46)
	minus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(minus)
	row.add_child(shown)
	row.add_child(plus)
	_end(row)
	row.name = "Setting_%s" % key
	_controls[key] = row
	return row


## Interruptor Sí/No.
func _toggle_row(key: String, title: String, getter: Callable, setter: Callable) -> Control:
	var row := _row(title)
	var button := _switch(getter)
	button.pressed.connect(func() -> void:
		setter.call(not getter.call())
		GameSettings.save()
		button.queue_redraw())
	row.add_child(button)
	_end(row)
	row.name = "Setting_%s" % key
	_controls[key] = button
	return row


## Interruptor deslizante (pista verde con «SÍ» o gris con «NO» y una perilla).
## Sigue siendo un Button: `pressed` lo cambia.
func _switch(getter: Callable) -> Button:
	var button := Button.new()
	button.name = "Toggle"
	button.custom_minimum_size = Vector2(104, 48)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.pressed.connect(Sfx.play.bind(Sfx.UI_TAP))
	button.draw.connect(func() -> void:
		var on: bool = getter.call()
		var track := Rect2(Vector2(0, 4), Vector2(button.size.x, button.size.y - 8))
		var radius := int(track.size.y * 0.5)
		var fill := ON_COLOR if on else Color(0.24, 0.22, 0.32)
		button.draw_style_box(UiStyle.box(Color(UiStyle.INK, 0.4), radius), Rect2(track.position + Vector2(0, 3), track.size))
		button.draw_style_box(UiStyle.box(fill, radius, UiStyle.INK, 3), track)
		button.draw_style_box(UiStyle.box(Color(0, 0, 0, 0.18), radius - 4), Rect2(track.position + Vector2(4, 4), Vector2(track.size.x - 8, 6)))
		var knob_r := track.size.y * 0.5 - 5.0
		var knob := Vector2(track.end.x - knob_r - 6.0 if on else track.position.x + knob_r + 6.0, track.get_center().y)
		button.draw_circle(knob + Vector2(0, 2), knob_r + 1.0, Color(UiStyle.INK, 0.45))
		button.draw_circle(knob, knob_r + 1.5, UiStyle.INK)
		button.draw_circle(knob, knob_r - 1.0, Color(0.96, 0.95, 1.0))
		button.draw_circle(knob - Vector2(0, knob_r * 0.35), knob_r * 0.45, Color(1, 1, 1, 0.6))
		var label_x := track.position.x + 10.0 if on else knob.x + knob_r + 4.0
		var label_w := knob.x - knob_r - 4.0 - label_x if on else track.end.x - 8.0 - label_x
		UiStyle.text(button, Vector2(label_x, track.get_center().y + 6), "SÍ" if on else "NO", 16, Color.WHITE if on else Color(0.7, 0.68, 0.8), HORIZONTAL_ALIGNMENT_CENTER, label_w, 5))
	return button


func _quality_row() -> Control:
	var row := _row("Calidad gráfica")
	var buttons := {}
	var refresh := func() -> void:
		for quality: int in buttons:
			_paint(buttons[quality], PICK_COLOR if GameSettings.quality == quality else OFF_COLOR)
	for entry: Array in [[GameSettings.Quality.LOW, "Baja"], [GameSettings.Quality.MEDIUM, "Media"], [GameSettings.Quality.HIGH, "Alta"]]:
		var button := UiStyle.make_button(entry[1], OFF_COLOR, Vector2(80, 46), 19)
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UiStyle.tighten_button(button, 10)
		button.name = "Quality_%s" % entry[1]
		var quality: GameSettings.Quality = entry[0]
		button.pressed.connect(func() -> void:
			GameSettings.quality = quality
			GameSettings.save()
			GraphicsSettings.apply(get_viewport())
			GraphicsSettings.apply_scene(get_tree().current_scene)
			refresh.call())
		buttons[quality] = button
		row.add_child(button)
	refresh.call()
	_end(row)
	row.name = "Setting_quality"
	_controls["quality"] = row
	return row


func _paint(button: Button, color: Color) -> void:
	var pressed := UiStyle.button_box(color.darkened(0.08))
	pressed.border_width_bottom = 4
	pressed.content_margin_top = 15
	var styles := {"normal": UiStyle.button_box(color), "hover": UiStyle.button_box(color.lightened(0.12)), "pressed": pressed}
	for state: String in styles:
		var style: StyleBoxFlat = styles[state]
		var current := button.get_theme_stylebox(state) as StyleBoxFlat
		if current:
			style.content_margin_left = current.content_margin_left
			style.content_margin_right = current.content_margin_right
		button.add_theme_stylebox_override(state, style)


func _on_dim_input(event: InputEvent) -> void:
	if UiStyle.is_press(event) and Time.get_ticks_msec() - _opened_msec > 250:
		close()
