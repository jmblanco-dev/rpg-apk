class_name TideBoard
extends Control
## Tablón de marcas de la semana de la Torre de la Marea (v1.6): la tuya y las que has
## pegado por código, de la mejor a la peor. No hay servidor: tu marca sale como un código
## que copias y mandas por donde quieras; quien lo pega te ve en su tablón. Pausa el juego.

signal closed

const ROWS := 7

var story: StoryProgress
var _list: VBoxContainer
var _status: Label
var _code: Label
var _copy: Button


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP


func open(progress: StoryProgress) -> void:
	story = progress
	Sfx.play(Sfx.UI_OPEN)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().paused = true
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.1, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(minf(760.0, SafeAreaFrame.centered_room(get_viewport()).x), 0)
	UiStyle.ornate_panel(panel)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	box.add_child(_label("MARCAS DE LA SEMANA", 28, TidePlay.COLOR))
	var rule := TideTower.rule_of(TideTower.week())
	var left := WeeklyBoss.countdown_text(WeeklyBoss.seconds_to_reset(WeeklyBoss.local_now()))
	box.add_child(_label("%s · cambia en %s" % [TideTower.rule_name(rule), left], 15, Color(0.8, 0.84, 0.95)))
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	_list.custom_minimum_size = Vector2(0, ROWS * 30.0)
	box.add_child(_list)
	_code = _label("", 14, Color(0.8, 0.84, 0.95))
	box.add_child(_code)
	_status = _label("", 16, Color(0.6, 1.0, 0.6))
	_status.custom_minimum_size = Vector2(0, 24)
	box.add_child(_status)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 14)
	box.add_child(buttons)
	_copy = UiStyle.make_button("Copiar mi código", Color(1.0, 0.74, 0.2), Vector2(240, 66), 20)
	_copy.pressed.connect(copy_code)
	buttons.add_child(_copy)
	var paste := UiStyle.make_button("Pegar un código", Color(0.36, 0.5, 0.8), Vector2(240, 66), 20)
	paste.pressed.connect(func() -> void: paste_code(DisplayServer.clipboard_get()))
	buttons.add_child(paste)
	var close := UiStyle.make_button("Cerrar", Color(0.45, 0.45, 0.58), Vector2(160, 66), 20)
	close.pressed.connect(close_board)
	buttons.add_child(close)
	refresh()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.12)


func refresh() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var rows := TideTower.board(story)
	if rows.is_empty():
		_list.add_child(_label("Aún no hay marcas esta semana.\nSube la torre y pega aquí los códigos de tus amigos.", 17, Color(0.8, 0.84, 0.95)))
	var mine := -1
	for k in rows.size():
		if rows[k]["me"]:
			mine = k
	for k in rows.size():
		# Si no caben todas, la tuya no se queda fuera: ocupa la última fila.
		if k >= ROWS - 1 and rows.size() > ROWS and not (k == mine or (mine < ROWS - 1 and k == ROWS - 1)):
			continue
		if _list.get_child_count() >= ROWS:
			break
		var row: Dictionary = rows[k]
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		var color := UiStyle.GOLD if row["me"] else Color.WHITE
		var place := UiStyle.make_label("%d." % (k + 1), 18, color, 5)
		place.custom_minimum_size = Vector2(44, 0)
		place.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(place)
		var who := UiStyle.make_label("%s (tú)" % row["name"] if row["me"] else str(row["name"]), 18, color, 5)
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		who.clip_text = true
		line.add_child(who)
		line.add_child(UiStyle.make_label(TideTower.describe(row["floors"], row["time"]), 18, color, 5))
		_list.add_child(line)
	var code := TideTower.my_code(story)
	_copy.disabled = code == ""
	_code.text = "Tu código: %s" % code if code != "" else "Supera un piso esta semana para tener tu código"


func copy_code() -> void:
	var code := TideTower.my_code(story)
	if code == "":
		return
	DisplayServer.clipboard_set(code)
	_say("Código copiado: pégalo en un mensaje", true)


func paste_code(text: String) -> void:
	if text.strip_edges() == "":
		_say("No hay nada copiado", false)
		return
	if TideTower.read_code(text).get("name", "") != "" and text.strip_edges() == TideTower.my_code(story):
		_say("Ese código es el tuyo", false)
		return
	var problem := TideTower.add_rival(story, text)
	if problem != "":
		_say(problem, false)
		return
	GameSession.save_now()
	_say("Marca de %s apuntada" % TideTower.read_code(text)["name"], true)
	refresh()


func status() -> String:
	return _status.text


func close_board() -> void:
	get_tree().paused = false
	Sfx.play(Sfx.UI_CLOSE)
	closed.emit()
	queue_free()


func _say(text: String, good: bool) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", Color(0.6, 1.0, 0.6) if good else Color(1.0, 0.6, 0.5))


func _label(text: String, size: int, color: Color) -> Label:
	var label := UiStyle.make_label(text, size, color, 8 if size >= 22 else 5)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label
