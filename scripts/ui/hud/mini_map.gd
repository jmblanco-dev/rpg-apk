class_name MiniMap
extends Control
## Minimapa compacto (arriba a la derecha), orientado como la cámara: «arriba»
## en el mapa es «arriba» en la pantalla. Muestra la arena, los obstáculos, al
## jugador con su orientación, los enemigos cercanos y las MinimapMarker.
## Se redibuja unas veces por segundo, no en cada frame.
## Toque: abre el mapa grande (`tapped`). Pulsación larga: muestra u oculta el
## panel de rendimiento (pruebas en el móvil).

signal tapped
signal long_pressed

const SIZE := Vector2(172, 172)
const RADIUS := 76.0
const REFRESH_INTERVAL := 0.1
const LONG_PRESS := 0.7

## Metros del mundo que caben del centro al borde.
@export var view_radius: float = 18.0

var _player: Player
var _camera: Camera3D
var _arena: ArenaBuilder
var _since_refresh: float = 0.0
var _press_serial: int = 0
var _pressing: bool = false
var _long_fired: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Terreno y niebla suaves (la niebla es una celda por píxel).
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	custom_minimum_size = SIZE
	size = SIZE


func bind(player: Player, camera: Camera3D, arena: ArenaBuilder) -> void:
	_player = player
	_camera = camera
	_arena = arena
	# v0.74.0: en el templo, más alejado (unas tres salas de ancho), como el mapa de una mazmorra.
	if arena is TempleBuilder:
		view_radius = 30.0
	queue_redraw()


func _process(delta: float) -> void:
	_since_refresh += delta
	if _since_refresh >= REFRESH_INTERVAL:
		_since_refresh = 0.0
		queue_redraw()


## Posición en el mapa (relativa al centro) de un punto del mundo.
func world_to_map(point: Vector3) -> Vector2:
	if _player == null:
		return Vector2.ZERO
	var axes := _axes()
	var d := point - _player.global_position
	return Vector2(d.dot(axes[0]), -d.dot(axes[1])) * (RADIUS / view_radius)


func _axes() -> Array[Vector3]:
	return camera_axes(_camera)


## Ejes derecha y adelante de la cámara sobre el suelo (también los usa WorldMap).
static func camera_axes(camera: Camera3D) -> Array[Vector3]:
	var right := Vector3.RIGHT
	var forward := Vector3.FORWARD
	if camera:
		right = Vector3(camera.global_basis.x.x, 0, camera.global_basis.x.z).normalized()
		forward = Vector3(-camera.global_basis.z.x, 0, -camera.global_basis.z.z).normalized()
	return [right, forward]


func _gui_input(event: InputEvent) -> void:
	if UiStyle.is_emulated(event):
		return
	var pressed: bool
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pressed = event.pressed
	elif event is InputEventScreenTouch:
		pressed = event.pressed
	else:
		return
	accept_event()
	if pressed == _pressing:
		return
	_pressing = pressed
	_press_serial += 1
	if not pressed:
		# Al soltar: si no fue pulsación larga, es un toque.
		if not _long_fired:
			tapped.emit()
		return
	_long_fired = false
	var serial := _press_serial
	await get_tree().create_timer(LONG_PRESS, true, false, true).timeout
	if _pressing and serial == _press_serial:
		_long_fired = true
		long_pressed.emit()


## Todo lo de `_draw` va en un solo lote (CanvasBatch): menos llamadas de dibujo.
var _batch := CanvasBatch.new(self)


func _draw() -> void:
	_batch.begin()
	_draw_batched()
	_batch.flush()


func _draw_batched() -> void:
	var center := SIZE * 0.5
	# Fondo: disco de hierba oscura semitransparente.
	_batch.draw_circle(center + Vector2(0, 4), RADIUS + 4.0, Color(UiStyle.INK, 0.35))
	_batch.draw_circle(center, RADIUS, Color(0.12, 0.2, 0.14, 0.78))
	_batch.draw_circle(center, RADIUS * 0.66, Color(1, 1, 1, 0.025))
	if _player:
		_draw_arena(center)
		_draw_enemies(center)
		_draw_markers(center)
		_draw_player(center)
	# Sin remaches: en el mapa los rombos dorados son objetivos.
	HudArt.gold_ring(_batch, center, RADIUS + 2.0, 7.0, false)


func _clip(point: Vector2, margin: float) -> bool:
	return point.length() <= RADIUS - margin


## v0.79.0: el terreno (MapTerrain) en el disco: lo pisable claro con su borde oscuro,
## agua, paredes, simas y lo de fuera más oscuro. Sin el rectángulo dorado de antes: el
## límite es el propio borde del terreno, como en los mapas de otros juegos de aventura.
func _draw_arena(center: Vector2) -> void:
	if _arena == null:
		return
	var terrain := MapTerrain.of(_arena)
	if terrain == null:
		return
	var axes := _axes()
	var k := view_radius / RADIUS
	var disc := PackedVector2Array()
	var uvs := PackedVector2Array()
	var segments := 40
	for i in segments:
		var angle := TAU * i / segments
		var v := Vector2(cos(angle), sin(angle)) * (RADIUS - 1.0)
		disc.append(center + v)
		# Inversa de world_to_map: del punto del disco al del mundo.
		var world := _player.global_position + axes[0] * (v.x * k) - axes[1] * (v.y * k)
		uvs.append(terrain.uv(world))
	_batch.draw_colored_polygon(disc, Color.WHITE, uvs, terrain.texture)
	# v0.80.0: la niebla de lo no pisado, con los mismos puntos del disco.
	var fog := MapFog.cached(_arena)
	if fog:
		var fog_uvs := PackedVector2Array()
		for i in segments:
			var v := disc[i] - center
			fog_uvs.append(fog.uv(_player.global_position + axes[0] * (v.x * k) - axes[1] * (v.y * k)))
		_batch.draw_colored_polygon(disc, Color.WHITE, fog_uvs, fog.get_texture())
	if _arena is TempleBuilder:
		var temple := _arena as TempleBuilder
		WorldMap.draw_temple(_batch, func(point: Vector3) -> Vector2: return center + world_to_map(point), temple.temple_floor, temple.map_state, temple.doors, _disc(center), 0.6, false)


func _disc(center: Vector2) -> PackedVector2Array:
	var disc := PackedVector2Array()
	for i in 32:
		var angle := TAU * i / 32.0
		disc.append(center + Vector2(cos(angle), sin(angle)) * (RADIUS - 3.0))
	return disc


func _draw_enemies(center: Vector2) -> void:
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Enemy
		if enemy == null or not enemy.is_alive() or WorldMap.fogged(_arena, enemy.global_position):
			continue
		if _arena is TempleBuilder and not ((_arena as TempleBuilder).map_state.get("seen", {}) as Dictionary).has(TempleLayout.cell_at(enemy.global_position)):
			continue
		var p := world_to_map(enemy.global_position)
		if _clip(p, 4.0):
			_batch.draw_circle(center + p, 5.5, UiStyle.INK)
			_batch.draw_circle(center + p, 3.8, Color(1.0, 0.36, 0.32))


func _draw_markers(center: Vector2) -> void:
	for node in get_tree().get_nodes_in_group(MinimapMarker.GROUP):
		var marker := node as MinimapMarker
		if marker == null or not marker.is_visible_in_tree() or WorldMap.marker_fogged(_arena, marker):
			continue
		var p := world_to_map(marker.global_position)
		if not _clip(p, 8.0):
			if not marker.pin_to_edge:
				continue
			p = p.normalized() * (RADIUS - 8.0)
			# v0.78.0: tu marca, lejos, es una flecha en el borde (brújula).
			if marker.kind == MinimapMarker.Kind.PIN:
				_edge_arrow(center, p.normalized(), marker.get_color())
				continue
		MinimapMarker.draw_marker(_batch, center + p, 6.0, marker)


func _edge_arrow(center: Vector2, direction: Vector2, color: Color) -> void:
	var tip := center + direction * (RADIUS - 2.0)
	var base := center + direction * (RADIUS - 16.0)
	var side := direction.orthogonal() * 8.0
	_batch.draw_colored_polygon(PackedVector2Array([tip + direction * 3.0, base + side * 1.35 - direction * 2.0, base - side * 1.35 - direction * 2.0]), UiStyle.INK)
	_batch.draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), color)


func _draw_player(center: Vector2) -> void:
	draw_player_arrow(_batch, center, _player.facing, _camera)


## Flecha del jugador orientada como la cámara (también la usa WorldMap).
static func draw_player_arrow(canvas, center: Vector2, facing: Vector3, camera: Camera3D, scale: float = 1.0) -> void:
	var axes := camera_axes(camera)
	var direction := Vector2(facing.dot(axes[0]), -facing.dot(axes[1]))
	if direction.length_squared() < 0.0001:
		direction = Vector2.UP
	direction = direction.normalized() * scale
	var side := direction.orthogonal()
	var tip := center + direction * 11.0
	var arrow := PackedVector2Array([tip, center - direction * 7.0 + side * 8.0, center - direction * 3.0, center - direction * 7.0 - side * 8.0])
	var outline := PackedVector2Array([tip + direction * 3.5, center - direction * 9.5 + side * 11.0, center - direction * 4.0, center - direction * 9.5 - side * 11.0])
	canvas.draw_colored_polygon(outline, UiStyle.INK)
	canvas.draw_colored_polygon(arrow, Color.WHITE)
