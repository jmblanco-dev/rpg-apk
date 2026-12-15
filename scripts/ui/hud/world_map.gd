class_name WorldMap
extends Control
## Mapa grande: se abre al tocar el minimapa o desde el menú («Mapa»). Pausa la
## partida y muestra la zona entera con la misma orientación que la cámara
## (como el minimapa), con obstáculos, enemigos, marcadores y una leyenda.
## Se dibuja una vez al abrir: con el juego en pausa nada se mueve.

signal closed

const LEGEND := [
	["Tú", Color.WHITE],
	["Enemigo", Color(1.0, 0.36, 0.32)],
]

var _player: Player
var _camera: Camera3D
var _arena: ArenaBuilder
var _map: Control
var _opened_msec: int = 0
## Metros del mundo → píxeles del mapa.
var _scale: float = 1.0


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP


func open(player: Player, camera: Camera3D, arena: ArenaBuilder) -> void:
	Sfx.play(Sfx.UI_OPEN)
	_player = player
	_camera = camera
	_arena = arena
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


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputSetup.MENU) or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _gui_input(event: InputEvent) -> void:
	# Tocar fuera del mapa lo cierra (menos el propio toque que lo abrió).
	if UiStyle.is_press(event) and Time.get_ticks_msec() - _opened_msec > 250:
		accept_event()
		close()


## Posición en el mapa (relativa a su centro) de un punto del mundo.
func world_to_map(point: Vector3) -> Vector2:
	var axes := MiniMap.camera_axes(_camera)
	return Vector2(point.dot(axes[0]), -point.dot(axes[1])) * _scale


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.08, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var screen := get_viewport_rect().size
	var side := clampf(minf(screen.x - 420.0, screen.y - 130.0), 280.0, 860.0)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.add_theme_stylebox_override("panel", UiStyle.panel_box(Color(0.15, 0.12, 0.24, 0.97), 26, 20))
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	panel.add_child(row)
	_map = Control.new()
	_map.name = "Map"
	_map.custom_minimum_size = Vector2(side, side)
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.draw.connect(_draw_map)
	row.add_child(_map)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	column.custom_minimum_size = Vector2(250, 0)
	row.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := UiStyle.make_label("Mapa", 32, UiStyle.GOLD, 10)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_button := UiStyle.make_button("✕", Color(0.85, 0.36, 0.36), Vector2(60, 56), 24)
	UiStyle.tighten_button(close_button)
	close_button.name = "Close"
	close_button.pressed.connect(close)
	header.add_child(close_button)
	var place := UiStyle.make_label(place_name(_arena), 18, Color(0.85, 0.86, 0.96), 5)
	place.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(place)
	for entry: Array in LEGEND:
		column.add_child(_legend_row(entry[0], entry[1]))
	# Marcadores por tipo (prompt 4): sólo los que hay en este mapa.
	var kinds: Array[int] = []
	for node in get_tree().get_nodes_in_group(MinimapMarker.GROUP):
		var marker := node as MinimapMarker
		if marker and marker.is_visible_in_tree() and not marker.kind in kinds:
			kinds.append(marker.kind)
	for kind: int in MinimapMarker.KIND_NAMES:
		if kind in kinds:
			column.add_child(_legend_row(MinimapMarker.KIND_NAMES[kind], MinimapMarker.KIND_COLORS[kind], kind))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)
	var hint := UiStyle.make_label("Toca fuera del mapa para volver.", 14, Color(0.7, 0.72, 0.85), 4)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(hint)

	# La zona girada con la cámara: que quepa entera (las cuatro esquinas).
	_scale = fit_scale(MiniMap.camera_axes(_camera), _arena.extents() if _arena else Vector2(15, 15), side * 0.5 - 18.0)


## Metros → píxeles para que un rectángulo de medio tamaño `half` girado con la cámara
## (ejes `axes`) quepa en un cuadrado de `room` píxeles del centro al borde (también lo usa
## el panel de viaje).
static func fit_scale(axes: Array[Vector3], half: Vector2, room: float) -> float:
	var reach := Vector2.ZERO
	for corner: Vector3 in [Vector3(half.x, 0, half.y), Vector3(half.x, 0, -half.y), Vector3(-half.x, 0, half.y), Vector3(-half.x, 0, -half.y)]:
		reach.x = maxf(reach.x, absf(corner.dot(axes[0])))
		reach.y = maxf(reach.y, absf(corner.dot(axes[1])))
	return room / maxf(reach.x, reach.y)


## Caminos, río, acantilados y raíces del bosque de la región 1 (mapa grande y viaje).
static func draw_forest_layout(canvas: CanvasItem, to_map: Callable, scale: float, path_color: Color) -> void:
	for path: Array in ForestLayout.PATHS:
		var line := PackedVector2Array()
		for point: Vector2 in path:
			line.append(to_map.call(Vector3(point.x, 0, point.y)))
		canvas.draw_polyline(line, path_color, maxf(3.0, 2.4 * scale), true)
	var river := PackedVector2Array()
	for point: Vector2 in ForestLayout.RIVER:
		river.append(to_map.call(Vector3(point.x, 0, point.y)))
	canvas.draw_polyline(river, Color(0.4, 0.62, 0.95, 0.95), maxf(4.0, ForestLayout.RIVER_WIDTH * scale), true)
	for spot: Vector2 in ForestLayout.BRIDGES + ForestLayout.FORDS:
		canvas.draw_circle(to_map.call(Vector3(spot.x, 0, spot.y)), maxf(3.0, 2.0 * scale), path_color)
	for line_: Array in ForestLayout.CLIFFS + ForestLayout.ROOTS:
		var line := PackedVector2Array()
		for point: Vector2 in line_:
			line.append(to_map.call(Vector3(point.x, 0, point.y)))
		canvas.draw_polyline(line, Color(0.6, 0.58, 0.66, 0.95), maxf(3.0, ForestLayout.CLIFF_THICKNESS * scale), true)


## Nombre del lugar que se enseña (región y subzona o piso).
static func place_name(arena: ArenaBuilder) -> String:
	if arena is ForestBuilder:
		return "Región 1 · Bosque sin color"
	if arena is CaveBuilder:
		return "Región 1 · Cueva de raíces"
	if arena is TempleBuilder:
		return "Región 1 · Templo del Bosque, piso %d" % (arena as TempleBuilder).temple_floor
	if arena is ClearingBuilder:
		return "Claro del portal"
	return "Plaza del Corazón"


## `kind` = tipo de marcador (su icono); −1, un punto de color (tú, enemigos).
func _legend_row(text: String, color: Color, kind: int = -1) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var swatch := Control.new()
	swatch.custom_minimum_size = Vector2(22, 22)
	swatch.draw.connect(func() -> void:
		if kind >= 0:
			MinimapMarker.draw_icon(swatch, Vector2(11, 11), 8.0, kind)
			return
		swatch.draw_circle(Vector2(11, 11), 9.0, UiStyle.INK)
		swatch.draw_circle(Vector2(11, 11), 6.5, color))
	row.add_child(swatch)
	row.add_child(UiStyle.make_label(text, 17, Color.WHITE, 5))
	return row


func _draw_map() -> void:
	var c := _map.size * 0.5
	_map.draw_style_box(UiStyle.box(Color(0.12, 0.2, 0.14, 0.95), 18, UiStyle.INK, 4), Rect2(Vector2.ZERO, _map.size))
	if _arena:
		var h := _arena.extents()
		var corners := PackedVector2Array()
		for corner: Vector3 in [Vector3(-h.x, 0, -h.y), Vector3(h.x, 0, -h.y), Vector3(h.x, 0, h.y), Vector3(-h.x, 0, h.y)]:
			corners.append(c + world_to_map(corner))
		_map.draw_colored_polygon(corners, Color(0.3, 0.5, 0.28, 0.6))
		corners.append(corners[0])
		_map.draw_polyline(corners, Color(0.95, 0.82, 0.55, 0.9), 4.0, true)
		if _arena is ForestBuilder:
			draw_forest_layout(_map, func(point: Vector3) -> Vector2: return c + world_to_map(point), _scale, Color(0.86, 0.76, 0.56, 0.7))
		for obstacle: Dictionary in _arena.obstacles:
			var r := maxf(3.0, float(obstacle["radius"]) * _scale)
			_map.draw_circle(c + world_to_map(obstacle["position"]), r, Color(0.62, 0.6, 0.68, 0.9))
	if _arena is ForestBuilder:
		# Nombres de las subzonas sobre el mapa.
		for id: StringName in RegionOne.ZONES:
			var entry: Array = RegionOne.ZONES[id]
			var at := c + world_to_map(entry[1])
			UiStyle.text(_map, at + Vector2(-90, -14), entry[0], 15, Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_CENTER, 180.0, 5)
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Enemy
		if enemy and enemy.is_alive():
			var p := c + world_to_map(enemy.global_position)
			_map.draw_circle(p, 8.0, UiStyle.INK)
			_map.draw_circle(p, 5.5, LEGEND[1][1])
	for node in get_tree().get_nodes_in_group(MinimapMarker.GROUP):
		var marker := node as MinimapMarker
		if marker and marker.is_visible_in_tree():
			MinimapMarker.draw_icon(_map, c + world_to_map(marker.global_position), 9.0, marker.kind)
	if _player:
		MiniMap.draw_player_arrow(_map, c + world_to_map(_player.global_position), _player.facing, _camera, 1.5)
