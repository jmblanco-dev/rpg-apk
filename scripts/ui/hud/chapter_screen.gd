class_name ChapterScreen
extends Control
## «Capítulo N completado» (v0.76.0): una tarjeta dorada con rayos detrás, el título del
## capítulo y el resumen (ChapterFinale.summary). Pausa el juego hasta «Continuar».

signal closed

const GOLD_LIGHT := Color(1.0, 0.86, 0.45)

var rows: Array = []
var _rays: Control
var _time := 0.0


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP


func open(chapter: int, chapter_title: String, summary_rows: Array) -> void:
	rows = summary_rows
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().paused = true
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.03, 0.03, 0.08, 0.8)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	_rays = Control.new()
	_rays.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rays.draw.connect(_draw_rays)
	add_child(_rays)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var card := UiCard.new()
	card.name = "Card"
	card.color = Color(0.12, 0.11, 0.2)
	card.accent = Color(UiStyle.GOLD, 0.85)
	card.radius = 28
	card.ornate = true
	card.padding = 22
	card.custom_minimum_size = Vector2(680, 0)
	center.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	card.add_child(column)
	var kicker := UiStyle.make_label("CAPÍTULO %d · COMPLETADO" % chapter, 20, GOLD_LIGHT, 6)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(kicker)
	var title := UiStyle.make_label(chapter_title, 40, Color.WHITE, 9)
	title.name = "Title"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	column.add_child(UiStyle.section_title("Tu paso por el bosque"))
	var grid := GridContainer.new()
	grid.name = "Rows"
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 6)
	column.add_child(grid)
	for row: Array in rows:
		var pair := HBoxContainer.new()
		pair.custom_minimum_size = Vector2(300, 0)
		var label := UiStyle.make_label(row[0], 18, Color(0.8, 0.8, 0.92), 4)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pair.add_child(label)
		pair.add_child(UiStyle.make_label(row[1], 20, GOLD_LIGHT, 5))
		grid.add_child(pair)
	var go := UiStyle.make_button("Continuar", UiStyle.GOLD.darkened(0.1), Vector2(260, 60), 22)
	go.name = "Continue"
	go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	go.pressed.connect(close)
	column.add_child(go)
	Sfx.play(Sfx.FANFARE_LEGENDARY)
	card.pivot_offset = Vector2(340, 200)
	card.scale = Vector2.ONE * 0.85
	modulate.a = 0.0
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "modulate:a", 1.0, 0.35)
	tween.tween_property(card, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func close() -> void:
	Sfx.play(Sfx.UI_CLOSE)
	get_tree().paused = false
	closed.emit()
	queue_free()


func _process(delta: float) -> void:
	_time += delta
	if _rays:
		_rays.queue_redraw()


## Rayos dorados que giran despacio detrás de la tarjeta.
func _draw_rays() -> void:
	var c := _rays.size * 0.5
	var reach := _rays.size.length()
	for i in 16:
		var a := TAU * i / 16.0 + _time * 0.12
		var points := PackedVector2Array([c, c + Vector2(cos(a - 0.07), sin(a - 0.07)) * reach, c + Vector2(cos(a + 0.07), sin(a + 0.07)) * reach])
		_rays.draw_colored_polygon(points, Color(1.0, 0.85, 0.4, 0.07 if i % 2 == 0 else 0.035))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"ui_accept"):
		get_viewport().set_input_as_handled()
		close()
