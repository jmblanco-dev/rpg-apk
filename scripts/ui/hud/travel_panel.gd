class_name TravelPanel
extends Control
## Panel de una fogata de la región 1: descansar o viajar a otra fogata ya descubierta
## (el altar de la aldea también lleva a la Plaza). Pausa el juego y devuelve la
## elección con `chosen` (&"" al cerrar sin elegir).
##
## Viaje con mapa (v0.50.3): antes era una lista de nombres y nadie se los aprende. Ahora
## a la izquierda está el mapa de la región, con la misma orientación que la cámara y
## los caminos, y cada fogata es un pin: se toca, se ve su nombre a la derecha y se
## pulsa «Viajar». Las de la cueva y el templo están en su entrada. Las que aún no has
## descubierto salen como «?» y no se pueden elegir. «Descansar» queda siempre a mano.

signal chosen(id: StringName)

const MUTED := Color(0.7, 0.7, 0.84)
const PIN := Color(1.0, 0.6, 0.26)
const PIN_LOCKED := Color(0.5, 0.5, 0.58)
const HERE := Color(0.55, 1.0, 0.6)
const PATH := Color(0.93, 0.8, 0.55, 0.55)
const PORTAL := Color(0.4, 0.86, 1.0)
## Radio con el que un toque acierta un pin (px).
const PIN_HIT := 34.0

var _done := false
## Las opciones con sitio en el mapa: {"id", "text", "detail", "at", "here", "locked"}.
var _pins: Array[Dictionary] = []
var _rest: Dictionary = {}
## Opciones sin sitio en el mapa que van como botón (fase D: «Otras regiones»).
var _buttons: Array[Dictionary] = []
var _selected: Dictionary = {}
var _map: Control
var _scale := 1.0
var _axes: Array[Vector3] = [Vector3.RIGHT, Vector3.FORWARD]
var _name_label: Label
var _detail_label: Label
var _go_button: Button


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP


## `options`: [{"id", "text", "detail", "at": Vector3?, "here": bool?, "locked": bool?, "button": bool?}].
## La de id &"rest" (descansar) y las de "button" van como botón; las demás, como pines.
func open(title: String, options: Array[Dictionary]) -> void:
	Sfx.play(Sfx.UI_OPEN)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().paused = true
	for option in options:
		if option["id"] == &"rest":
			_rest = option
		elif option.get("button", false):
			_buttons.append(option)
		elif option.has("at"):
			_pins.append(option)
	_axes = MiniMap.camera_axes(get_viewport().get_camera_3d())
	_build(title)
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


## Marca un destino (como tocar su pin). Devuelve false si no se puede elegir.
func select(id: StringName) -> bool:
	for pin in _pins:
		if pin["id"] == id and _can_pick(pin):
			_selected = pin
			Sfx.play(Sfx.UI_TAP)
			_refresh()
			return true
	return false


func selected_id() -> StringName:
	return _selected.get("id", &"")


## Ids de los destinos que se pueden elegir en el mapa.
func destinations() -> Array[StringName]:
	var result: Array[StringName] = []
	for pin in _pins:
		if _can_pick(pin):
			result.append(pin["id"])
	return result


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputSetup.MENU) or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		choose(&"")


static func _can_pick(pin: Dictionary) -> bool:
	return not pin.get("locked", false) and not pin.get("here", false)


func _build(title: String) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.08, 0.65)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var screen := get_viewport_rect().size
	var side := clampf(minf(screen.x - 440.0, screen.y - 120.0), 300.0, 820.0)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.panel_box(Color(0.15, 0.12, 0.24, 0.97), 26, 20))
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	panel.add_child(row)
	_map = Control.new()
	_map.name = "Map"
	_map.custom_minimum_size = Vector2(side, side)
	_map.mouse_filter = Control.MOUSE_FILTER_STOP
	_map.draw.connect(_draw_map)
	_map.gui_input.connect(_on_map_input)
	row.add_child(_map)
	# La región girada con la cámara ocupa como mucho la diagonal: que quepa entera.
	_scale = WorldMap.fit_scale(_axes, RegionOne.HALF_EXTENTS, side * 0.5 - 22.0)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	column.custom_minimum_size = Vector2(270, 0)
	row.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var label := UiStyle.make_label(title, 24, UiStyle.GOLD, 8)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(label)
	var close_button := UiStyle.make_button("✕", Color(0.85, 0.36, 0.36), Vector2(60, 56), 24)
	UiStyle.tighten_button(close_button)
	close_button.name = "Close"
	close_button.pressed.connect(choose.bind(&""))
	header.add_child(close_button)
	if not _rest.is_empty():
		var rest := UiStyle.make_button("%s\n%s" % [_rest["text"], _rest["detail"]], Color(0.95, 0.62, 0.28), Vector2(260, 84), 18)
		rest.name = "Option_rest"
		rest.pressed.connect(choose.bind(&"rest"))
		column.add_child(rest)
	for option in _buttons:
		var button := UiStyle.make_button("%s\n%s" % [option["text"], option["detail"]], Color(0.36, 0.62, 0.9), Vector2(260, 84), 18)
		button.name = "Option_%s" % option["id"]
		button.pressed.connect(choose.bind(option["id"]))
		column.add_child(button)
	column.add_child(UiStyle.section_title("Viajar a"))
	_name_label = UiStyle.make_label("", 22, Color.WHITE, 6)
	_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_name_label)
	_detail_label = UiStyle.make_label("", 16, MUTED, 4)
	_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_detail_label)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)
	_go_button = UiStyle.make_button("Viajar", Color(0.36, 0.5, 0.86), Vector2(260, 72), 24)
	_go_button.name = "Travel"
	_go_button.pressed.connect(func() -> void:
		if not _selected.is_empty():
			choose(_selected["id"]))
	column.add_child(_go_button)
	_refresh()


func _refresh() -> void:
	if _selected.is_empty():
		var any := not destinations().is_empty()
		_name_label.text = "Toca una fogata del mapa" if any else "Aún no hay otras fogatas"
		_detail_label.text = "Las que no has descubierto salen con «?»." if any else "Descubre más fogatas para viajar entre ellas."
	else:
		_name_label.text = _selected["text"]
		_detail_label.text = _selected["detail"]
	_go_button.disabled = _selected.is_empty()
	_map.queue_redraw()


func _on_map_input(event: InputEvent) -> void:
	if not UiStyle.is_press(event):
		return
	var at: Vector2 = (event as InputEventMouseButton).position if event is InputEventMouseButton else (event as InputEventScreenTouch).position if event is InputEventScreenTouch else Vector2.INF
	if not at.is_finite():
		return
	_map.accept_event()
	var best: Dictionary = {}
	var best_distance := PIN_HIT
	for pin in _pins:
		var distance := at.distance_to(_pin_point(pin))
		if distance < best_distance and _can_pick(pin):
			best = pin
			best_distance = distance
	if not best.is_empty():
		select(best["id"])


func _to_map(point: Vector3) -> Vector2:
	return _map.size * 0.5 + Vector2(point.dot(_axes[0]), -point.dot(_axes[1])) * _scale


## Para las guías: rectángulo en pantalla de la primera fogata elegible (o Rect2()).
func first_destination_rect() -> Rect2:
	for pin in _pins:
		if _can_pick(pin):
			return Rect2(_map.global_position + _pin_point(pin) - Vector2(30, 30), Vector2(60, 60))
	return Rect2()


func has_selection() -> bool:
	return not _selected.is_empty()


func _pin_point(pin: Dictionary) -> Vector2:
	return _to_map(pin["at"])


func _draw_map() -> void:
	_map.draw_style_box(UiStyle.box(Color(0.12, 0.2, 0.14, 0.95), 18, UiStyle.INK, 4), Rect2(Vector2.ZERO, _map.size))
	var h := RegionOne.HALF_EXTENTS
	var corners := PackedVector2Array()
	for corner: Vector3 in [Vector3(-h.x, 0, -h.y), Vector3(h.x, 0, -h.y), Vector3(h.x, 0, h.y), Vector3(-h.x, 0, h.y)]:
		corners.append(_to_map(corner))
	_map.draw_colored_polygon(corners, Color(0.3, 0.5, 0.28, 0.75))
	corners.append(corners[0])
	_map.draw_polyline(corners, Color(0.95, 0.82, 0.55, 0.9), 4.0, true)
	WorldMap.draw_forest_layout(_map, _to_map, _scale, PATH)
	var named: Array[String] = []
	for pin in _pins:
		if not pin.get("locked", false):
			named.append(String(pin["text"]))
	for id: StringName in RegionOne.ZONES:
		var entry: Array = RegionOne.ZONES[id]
		if String(entry[0]) in named:
			continue
		UiStyle.text(_map, _to_map(entry[1]) + Vector2(-90, -24), entry[0], 14, Color(1, 1, 1, 0.55), HORIZONTAL_ALIGNMENT_CENTER, 180.0, 4)
	for pin in _pins:
		var p := _pin_point(pin)
		if pin.get("locked", false):
			_map.draw_circle(p, 15.0, UiStyle.INK)
			_map.draw_circle(p, 12.0, PIN_LOCKED)
			UiStyle.text(_map, p + Vector2(-12, 7), "?", 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 24.0, 4)
			continue
		var chosen_one: bool = not _selected.is_empty() and _selected["id"] == pin["id"]
		var here: bool = pin.get("here", false)
		if chosen_one:
			_map.draw_arc(p, 27.0, 0.0, TAU, 40, UiStyle.INK, 8.0, true)
			_map.draw_arc(p, 27.0, 0.0, TAU, 40, UiStyle.GOLD, 4.5, true)
		_map.draw_circle(p, 19.0, UiStyle.INK)
		_map.draw_circle(p, 16.0, HERE if here else (PORTAL if pin["id"] == &"plaza" else PIN))
		_flame(p, 9.0)
		var caption: String = "Estás aquí" if here else String(pin["text"])
		UiStyle.text(_map, p + Vector2(-90, 40), caption, 15, UiStyle.GOLD if chosen_one else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 180.0, 5)


## Llamita dentro del pin.
func _flame(center: Vector2, s: float) -> void:
	var outer := PackedVector2Array([center + Vector2(0, -s * 1.3), center + Vector2(s * 0.75, s * 0.1), center + Vector2(s * 0.45, s * 0.8), center + Vector2(-s * 0.45, s * 0.8), center + Vector2(-s * 0.75, s * 0.1)])
	_map.draw_colored_polygon(outer, Color(1.0, 0.95, 0.8))
	_map.draw_colored_polygon(PackedVector2Array([center + Vector2(0, -s * 0.4), center + Vector2(s * 0.35, s * 0.4), center + Vector2(-s * 0.35, s * 0.4)]), Color(1.0, 0.55, 0.2))
