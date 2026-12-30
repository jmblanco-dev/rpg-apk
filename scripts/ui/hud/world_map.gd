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


const OPENED := Color(0.55, 0.52, 0.5)
const LOOKOUT := Color(0.55, 0.8, 1.0)


func _region() -> RegionDirector:
	var main := get_tree().current_scene if is_inside_tree() else null
	var region: Variant = main.get(&"region") if main else null
	return region if region is RegionDirector else null


## Punto del mundo bajo una posición del mapa (relativa a su centro): la inversa de
## world_to_map (los ejes de la cámara sobre el suelo son ortogonales).
func map_to_world(at: Vector2) -> Vector3:
	var axes := MiniMap.camera_axes(_camera)
	return axes[0] * (at.x / _scale) - axes[1] * (at.y / _scale)


func _on_map_input(event: InputEvent) -> void:
	if not UiStyle.is_press(event):
		return
	_map.accept_event()
	var at: Vector2 = event.position - _map.size * 0.5
	place_pin(map_to_world(at))


## Pone o quita tu marca en `point` (lo usa el toque; público para las pruebas).
func place_pin(point: Vector3) -> MapPin:
	var main := get_tree().current_scene
	var story: StoryProgress = _player.progression.story if _player else null
	if main == null or story == null or _arena == null:
		return null
	var half := _arena.extents()
	point.x = clampf(point.x, -half.x, half.x)
	point.z = clampf(point.z, -half.y, half.y)
	var pin := MapPin.toggle(_arena, story, MapPin.key_here(main), point)
	Sfx.play(Sfx.UI_TAP)
	GameSession.mark_dirty()
	_map.queue_redraw()
	return pin


## Cofres ya abiertos y miradores vistos (v0.78.0): apagados, con una marca de hecho.
func _draw_done(c: Vector2) -> void:
	var region := _region()
	if region == null:
		return
	for id: StringName in RegionOne.here(RegionOne.CHESTS, region.place, region.floor_here):
		if region.state.is_chest_open(id):
			# v0.79.0: el cofre abierto (gris, con la tapa levantada) y la marca de hecho.
			var at := c + world_to_map(RegionOne.CHESTS[id][2])
			MinimapMarker.draw_chest_icon(_map, at, 8.0, RegionOne.CHESTS[id][3], true)
			_draw_check(at + Vector2(8, 6), OPENED, 0.7)
	if _arena is ForestBuilder:
		for id: StringName in SideQuests.LOOKOUTS:
			if region.state.is_lookout_found(id):
				_draw_check(c + world_to_map(SideQuests.LOOKOUTS[id][1]), LOOKOUT)


func _draw_check(at: Vector2, color: Color, k: float = 1.0) -> void:
	_map.draw_circle(at, 7.5 * k, UiStyle.INK)
	_map.draw_circle(at, 5.5 * k, color)
	_map.draw_polyline(PackedVector2Array([at + Vector2(-3, 0) * k, at + Vector2(-1, 2.5) * k, at + Vector2(3.5, -2.5) * k]), Color.WHITE, 1.8 * k, true)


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
	add_child(UiStyle.vignette())

	var screen := SafeAreaFrame.centered_room(get_viewport())
	var side := clampf(minf(screen.x - 420.0, screen.y - 142.0), 280.0, 860.0)
	var panel := PanelContainer.new()
	panel.name = "Panel"
	UiStyle.ornate_panel(panel, 26)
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
	# v0.78.0: tocar el mapa pone (o quita) tu marca.
	_map.mouse_filter = Control.MOUSE_FILTER_STOP
	_map.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_map.gui_input.connect(_on_map_input)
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
	if _arena is TempleBuilder:
		var items := UiStyle.make_label(temple_items_text((_arena as TempleBuilder).map_state), 16, UiStyle.GOLD, 4)
		items.name = "TempleItems"
		items.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(items)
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
	# v0.74.0: en el templo, qué es cada color de puerta.
	if _arena is TempleBuilder:
		for entry: Array in [["Candado (llave pequeña)", DOOR_COLORS[&"lock"]], ["Sello (enigma)", DOOR_COLORS[&"seal"]], ["Paso de raíz (cántaro)", ROOT_DOOR], ["Puerta del jefe", DOOR_COLORS[&"boss"]]]:
			column.add_child(_legend_row(entry[0], entry[1]))
		# v0.99.16: la savia del piso, con los mismos colores que se pintan en el mapa.
		var floor_: int = (_arena as TempleBuilder).temple_floor
		# Una sola fila: la leyenda del piso 1 ya llena la columna en 16:9.
		if not TempleSap.tanks_of(floor_).is_empty() or TempleSap.GATES.has(floor_):
			column.add_child(_legend_row("Savia: estanque y compuerta", SAP_WET))
	if _region():
		column.add_child(_legend_row("Cofre abierto", OPENED, -1, -2))
		if _arena is ForestBuilder:
			column.add_child(_legend_row("Mirador visto", LOOKOUT))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)
	var hint := UiStyle.make_label("Toca el mapa para poner tu marca (otra vez, para quitarla). Toca fuera para volver.", 14, Color(0.7, 0.72, 0.85), 4)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(hint)

	# La zona girada con la cámara: que quepa entera (las cuatro esquinas).
	_scale = fit_scale(MiniMap.camera_axes(_camera), (_arena.extents() if _arena else Vector2(15, 15)) + Vector2.ONE * 4.0, side * 0.5 - 8.0)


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
static func draw_forest_layout(canvas, to_map: Callable, scale: float, path_color: Color) -> void:
	for i in ForestLayout.PATHS.size():
		var path: Array = ForestLayout.PATHS[i]
		var width := ForestLayout.PATH_WIDTHS[i]
		var line := PackedVector2Array()
		for point: Vector2 in path:
			line.append(to_map.call(Vector3(point.x, 0, point.y)))
		canvas.draw_polyline(line, path_color, maxf(3.0, 2.4 * scale) * width, true)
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


## Llaves, llave grande, mapa y brújula del templo, en una línea.
static func temple_items_text(state: Dictionary) -> String:
	var parts: Array[String] = ["Llaves: %d" % int(state.get("keys", 0))]
	if state.get("big", false):
		parts.append("llave grande")
	if state.get("map", false):
		parts.append("mapa")
	if state.get("compass", false):
		parts.append("brújula")
	var sap := int(state.get("sap", TempleSap.FULL))
	parts.append("savia hasta el piso %d" % sap if sap > 0 else "sin savia")
	return " · ".join(parts)


const SAP_WET := Color(0.35, 0.7, 0.38, 0.95)
const SAP_DRY := Color(0.2, 0.22, 0.2, 0.95)
const ROOM_SEEN := Color(0.42, 0.44, 0.4, 0.95)
const ROOM_MAPPED := Color(0.26, 0.28, 0.3, 0.85)
const ROOT_DOOR := Color(0.72, 0.5, 0.3)
const DOOR_COLORS := {&"open": Color(0.42, 0.44, 0.4), &"lock": Color(1.0, 0.78, 0.3), &"boss": Color(0.95, 0.3, 0.25), &"seal": Color(0.5, 1.0, 0.65)}


## Planta del piso del templo (v0.55.0): las salas pisadas, o todas con el mapa; las puertas
## por tipo (las abiertas, del color de la sala) y la sala del jefe con la brújula.
## `clip` (v0.74.0, minimapa): polígono al que se recorta todo (vacío = sin recorte).
## `rooms`: pinta también las salas (el terreno ya las pinta desde la v0.80.0).
static func draw_temple(canvas, to_map: Callable, floor_: int, state: Dictionary, doors: Dictionary, clip := PackedVector2Array(), icon_scale := 1.0, rooms := true) -> void:
	var seen: Dictionary = state.get("seen", {})
	var mapped: bool = state.get("map", false)
	var inset := 1.2
	var icons: Array = []
	for cell: Vector2i in TempleLayout.ROOMS.get(floor_, {}):
		if not seen.has(cell) and not mapped:
			continue
		var center := TempleLayout.center(cell)
		var half := TempleLayout.ROOM * 0.5 - inset
		var points := PackedVector2Array()
		for corner: Vector3 in [Vector3(-half, 0, -half), Vector3(half, 0, -half), Vector3(half, 0, half), Vector3(-half, 0, half)]:
			points.append(to_map.call(center + corner))
		if rooms:
			_clipped_polygon(canvas, points, clip, ROOM_SEEN if seen.has(cell) else ROOM_MAPPED)
		# v0.74.0: la escalera de subida, en cuanto se ve su sala (o con el mapa).
		if floor_ < RegionOne.TEMPLE_FLOORS and cell == TempleLayout.cell_at(RegionOne.TEMPLE_STAIRS):
			icons.append([&"stairs", to_map.call(RegionOne.TEMPLE_STAIRS)])
		if state.get("compass", false) and TempleLayout.boss_in(floor_, cell) != &"":
			icons.append([&"boss", to_map.call(center)])
	# v1.1: estanques (verdes con savia, oscuros en seco) y la compuerta del piso.
	var wet := TempleSap.flooded(int(state.get("sap", TempleSap.FULL)), floor_)
	for id in TempleSap.tanks_of(floor_):
		var rect: Rect2 = TempleSap.TANKS[id]["rect"]
		if not (seen.has(TempleLayout.cell_at(Vector3(rect.get_center().x, 0, rect.get_center().y))) or mapped):
			continue
		var quad := PackedVector2Array()
		for corner: Vector2 in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
			quad.append(to_map.call(Vector3(corner.x, 0, corner.y)))
		_clipped_polygon(canvas, quad, clip, SAP_WET if wet else SAP_DRY)
	if TempleSap.GATES.has(floor_) and (seen.has(TempleLayout.cell_at(TempleSap.GATES[floor_])) or mapped):
		icons.append([&"gate", to_map.call(TempleSap.GATES[floor_])])
	for id in TempleLayout.doors_of(floor_):
		var door: Array = TempleLayout.DOORS[id]
		if not (seen.has(door[1]) or seen.has(door[2]) or mapped):
			continue
		var kind: StringName = door[3]
		var opened := doors.has(id) and (doors[id] as TempleDoor).is_open
		# Pasos de raíz (pit, ledge, stone, grate): marrón de raíz.
		var color: Color = DOOR_COLORS[&"open"] if opened else DOOR_COLORS.get(kind, ROOT_DOOR)
		var point := TempleLayout.door_point(id)
		var along := Vector3(0, 0, 1.6) if TempleLayout.door_across_x(id) else Vector3(1.6, 0, 0)
		var across := Vector3(1.4, 0, 0) if TempleLayout.door_across_x(id) else Vector3(0, 0, 1.4)
		var quad := PackedVector2Array([to_map.call(point - along - across), to_map.call(point + along - across), to_map.call(point + along + across), to_map.call(point - along + across)])
		_clipped_polygon(canvas, quad, clip, color)
	for icon: Array in icons:
		var at: Vector2 = icon[1]
		if not clip.is_empty() and not Geometry2D.is_point_in_polygon(at, clip):
			continue
		if icon[0] == &"stairs":
			draw_stairs(canvas, at, 12.0 * icon_scale)
		elif icon[0] == &"gate":
			canvas.draw_circle(at, 8.0 * icon_scale, UiStyle.INK)
			canvas.draw_circle(at, 5.5 * icon_scale, SAP_WET.lightened(0.25))
		else:
			canvas.draw_circle(at, 13.0 * icon_scale, UiStyle.INK)
			canvas.draw_circle(at, 10.0 * icon_scale, DOOR_COLORS[&"boss"])


static func _clipped_polygon(canvas, points: PackedVector2Array, clip: PackedVector2Array, color: Color) -> void:
	if clip.is_empty():
		canvas.draw_colored_polygon(points, color)
		return
	for piece: PackedVector2Array in Geometry2D.intersect_polygons(points, clip):
		if piece.size() >= 3:
			canvas.draw_colored_polygon(piece, color)


## Escalones (tres barras que suben) sobre un círculo oscuro.
static func draw_stairs(canvas, at: Vector2, s: float) -> void:
	canvas.draw_circle(at, s + 3.0, UiStyle.INK)
	canvas.draw_circle(at, s, Color(0.35, 0.33, 0.4))
	for k in 3:
		var width := s * (0.5 + k * 0.4)
		var y := at.y - s * 0.55 + k * s * 0.42
		canvas.draw_rect(Rect2(at.x - s * 0.6, y, width, s * 0.3), UiStyle.GOLD)


static func place_name(arena: ArenaBuilder) -> String:
	if arena is ForestBuilder:
		return "Región 1 · Bosque Esmeralda"
	if arena is CaveBuilder:
		return "Región 1 · Cueva de raíces"
	if arena is TempleBuilder:
		return "Región 1 · Templo del Bosque, piso %d" % (arena as TempleBuilder).temple_floor
	if arena is LairBuilder:
		return "Región 1 · Hondonada del Draco"
	if arena is ClearingBuilder:
		return "Claro del portal"
	return "Plaza del Corazón"


## `kind` = tipo de marcador (su icono); −1, un punto de color (tú, enemigos).
## `chest`: un cofre de esa calidad como muestra (−2 = abierto) en vez del punto.
func _legend_row(text: String, color: Color, kind: int = -1, chest: int = -1) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var swatch := Control.new()
	swatch.custom_minimum_size = Vector2(22, 22)
	swatch.draw.connect(func() -> void:
		if chest != -1:
			MinimapMarker.draw_chest_icon(swatch, Vector2(11, 11), 9.0, maxi(chest, 0), chest == -2)
			return
		if kind == MinimapMarker.Kind.CHEST:
			MinimapMarker.draw_chest_icon(swatch, Vector2(11, 11), 9.0, 1)
			return
		if kind >= 0:
			MinimapMarker.draw_icon(swatch, Vector2(11, 11), 8.0, kind)
			return
		swatch.draw_circle(Vector2(11, 11), 9.0, UiStyle.INK)
		swatch.draw_circle(Vector2(11, 11), 6.5, color))
	row.add_child(swatch)
	row.add_child(UiStyle.make_label(text, 17, Color.WHITE, 5))
	return row


## v0.79.0: el terreno (MapTerrain) girado como la cámara y recortado al panel: lo que
## se pisa, sus bordes, agua, roca y simas; sin el rectángulo dorado ni los círculos.
func _draw_terrain(c: Vector2) -> void:
	var terrain := MapTerrain.of(_arena)
	if terrain == null:
		return
	var h := _arena.extents() + Vector2.ONE * 4.0
	var quad := PackedVector2Array()
	for corner: Vector3 in [Vector3(-h.x, 0, -h.y), Vector3(h.x, 0, -h.y), Vector3(h.x, 0, h.y), Vector3(-h.x, 0, h.y)]:
		quad.append(c + world_to_map(corner))
	var inset := 5.0
	var panel := PackedVector2Array([Vector2(inset, inset), Vector2(_map.size.x - inset, inset), _map.size - Vector2(inset, inset), Vector2(inset, _map.size.y - inset)])
	for piece: PackedVector2Array in Geometry2D.intersect_polygons(quad, panel):
		var uvs := PackedVector2Array()
		for v in piece:
			uvs.append(terrain.uv(map_to_world(v - c)))
		_map.draw_colored_polygon(piece, Color.WHITE, uvs, terrain.texture)
		var fog := MapFog.cached(_arena)
		if fog:
			var fog_uvs := PackedVector2Array()
			for v in piece:
				fog_uvs.append(fog.uv(map_to_world(v - c)))
			_map.draw_colored_polygon(piece, Color.WHITE, fog_uvs, fog.get_texture())


## v0.80.0: ¿lo tapa la niebla? (fuera de la región no hay niebla).
static func fogged(arena: ArenaBuilder, point: Vector3) -> bool:
	var fog := MapFog.cached(arena)
	return fog != null and not fog.is_revealed(point)


## Los objetivos de misión y tu marca se ven siempre; lo demás, sólo donde ya estuviste.
static func marker_fogged(arena: ArenaBuilder, marker: MinimapMarker) -> bool:
	if marker.kind in [MinimapMarker.Kind.OBJECTIVE, MinimapMarker.Kind.SIDE_OBJECTIVE, MinimapMarker.Kind.PIN]:
		return false
	return fogged(arena, marker.global_position)


const UNKNOWN := Color(0.72, 0.8, 0.95, 0.75)
## Separación mínima entre marcas y lo más que se aparta una de su sitio (píxeles).
const MARK_GAP := 19.0
const MARK_SHIFT := 20.0


## Aparta los puntos que se pisan, sin alejarlos más de MARK_SHIFT de su sitio.
static func spread(points: PackedVector2Array) -> PackedVector2Array:
	var result := points.duplicate()
	for _round in 12:
		for i in result.size():
			for j in range(i + 1, result.size()):
				var apart := result[j] - result[i]
				var distance := apart.length()
				if distance >= MARK_GAP:
					continue
				var way := apart / distance if distance > 0.01 else Vector2.RIGHT.rotated(j * 2.4)
				var push := way * (MARK_GAP - distance) * 0.5
				result[i] = points[i] + (result[i] - push - points[i]).limit_length(MARK_SHIFT)
				result[j] = points[j] + (result[j] + push - points[j]).limit_length(MARK_SHIFT)
	return result


func _draw_map() -> void:
	var c := _map.size * 0.5
	var back := Color(0.12, 0.2, 0.14, 0.95)
	if _arena and MapTerrain.of(_arena):
		back = MapTerrain.of(_arena).out_color()
	# v1.0.1: con niebla, el fondo es de la misma bruma: el mapa ya no flota en un marco verde.
	if MapFog.cached(_arena):
		back = back.lerp(MapFog.FOG, MapFog.FOG_ALPHA)
	_map.draw_style_box(UiStyle.box(back, 18, UiStyle.INK, 4), Rect2(Vector2.ZERO, _map.size))
	if _arena:
		_draw_terrain(c)
	if _arena is TempleBuilder:
		# v0.80.0: las salas son el terreno (con la niebla de las no vistas); encima, las
		# puertas por tipo, la escalera y el jefe con la brújula.
		var temple := _arena as TempleBuilder
		draw_temple(_map, func(point: Vector3) -> Vector2: return c + world_to_map(point), temple.temple_floor, temple.map_state, temple.doors, PackedVector2Array(), 1.0, false)
	_draw_done(c)
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Enemy
		if enemy and enemy.is_alive():
			# En el templo, sólo los de las salas ya pisadas (el mapa no los delata).
			if _arena is TempleBuilder and not ((_arena as TempleBuilder).map_state.get("seen", {}) as Dictionary).has(TempleLayout.cell_at(enemy.global_position)):
				continue
			if fogged(_arena, enemy.global_position):
				continue
			var p := c + world_to_map(enemy.global_position)
			_map.draw_circle(p, 8.0, UiStyle.INK)
			_map.draw_circle(p, 5.5, LEGEND[1][1])
	# v1.0.1: las marcas que caen juntas (la aldea) se apartan un poco para verse todas.
	var markers: Array[MinimapMarker] = []
	var places := PackedVector2Array()
	for node in get_tree().get_nodes_in_group(MinimapMarker.GROUP):
		var marker := node as MinimapMarker
		if marker and marker.is_visible_in_tree() and not marker_fogged(_arena, marker):
			markers.append(marker)
			places.append(c + world_to_map(marker.global_position))
	places = spread(places)
	for i in markers.size():
		var marker := markers[i]
		var at := places[i]
		var half := 13.0 if marker.kind == MinimapMarker.Kind.DRAGON else 9.0
		MinimapMarker.draw_marker(_map, at, half, marker)
		var caption := marker.get_caption()
		if caption != "":
			UiStyle.text(_map, at + Vector2(-90, half + 4.0), caption, 15, MinimapMarker.KIND_COLORS.get(marker.kind, Color.WHITE), HORIZONTAL_ALIGNMENT_CENTER, 180.0, 5)
	if _arena is ForestBuilder:
		# Nombres de las subzonas (sólo las descubiertas). v1.0: encima de las marcas y un
		# poco por encima del centro: en la aldea, los personajes y la fogata los tapaban.
		for id: StringName in RegionOne.ZONES:
			var entry: Array = RegionOne.ZONES[id]
			var at := c + world_to_map(entry[1])
			if fogged(_arena, entry[1]):
				# v1.0.1: aquí hay un paraje por descubrir (sin decir cuál).
				UiStyle.text(_map, at + Vector2(-20, 8), "?", 24, UNKNOWN, HORIZONTAL_ALIGNMENT_CENTER, 40.0, 5)
				continue
			UiStyle.text(_map, at + Vector2(-90, -34), entry[0], 15, Color(1, 1, 1, 0.92), HORIZONTAL_ALIGNMENT_CENTER, 180.0, 5)
	if _player:
		MiniMap.draw_player_arrow(_map, c + world_to_map(_player.global_position), _player.facing, _camera, 1.5)
