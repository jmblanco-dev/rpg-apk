class_name MapFog
extends RefCounted
## Niebla del mapa (v0.80.0): lo que aún no has pisado se ve tapado en el mapa grande y en
## el minimapa, como en otros juegos de aventura, y se va descubriendo al pasar (REVEAL
## metros a tu alrededor) y al encender una fogata (CAMP_REVEAL). Se guarda por lugar y
## piso en la historia (`map_fog_<lugar>`), como una cadena de bits en base64.
##
## La rejilla cubre el mismo rectángulo que MapTerrain (mismas coordenadas de textura): el
## mapa dibuja la niebla con los mismos UV que el terreno. En el templo no se guarda nada:
## la niebla sale de las salas vistas (`map_state`).

const CELL := 4.0
const REVEAL := 15.0
const CAMP_REVEAL := 22.0
const INTERIOR_REVEAL := 10.0
## Tinta de la niebla. v1.0.1: bruma azulada en vez de casi negro, y deja intuir los caminos.
const FOG := Color(0.2, 0.25, 0.34)
const FOG_ALPHA := 0.86

var key := ""
var width := 1
var height := 1
var origin := Vector2.ZERO
var texture: ImageTexture
var _bits := PackedByteArray()
var _dirty_texture := true
## v0.83.0: los píxeles RGBA se guardan y al descubrir sólo se tocan las celdas nuevas; la
## textura se actualiza en sitio (antes se rehacía la imagen entera en GDScript y se creaba
## una textura nueva de GPU cada 0,35 s al explorar: tirones «?» en el bosque del móvil).
var _pixels := PackedByteArray()
## Hace falta rehacer todos los píxeles (al cargar o con `_alpha_rule`).
var _dirty_pixels := true
## Alfa por celda para la textura (0 descubierto … 1 tapado), si no sale de los bits.
var _alpha_rule: Callable
## v0.80.1: celdas pisables (1 byte por celda) y cuántas de ellas has visto: el «Mapa» del
## Diario cuenta sólo lo que se puede pisar (las rocas y el agua no hace falta verlas).
var _walk := PackedByteArray()
var _walk_total := 0
var _walk_seen := 0


## La niebla del lugar de `arena` (null fuera de la región: la Plaza y las dunas se ven
## enteras). Se guarda en el constructor como el terreno.
static func of(arena: ArenaBuilder, story: StoryProgress, location: String, floor_: int) -> MapFog:
	if arena == null or story == null:
		return null
	if arena.has_meta(&"map_fog"):
		return arena.get_meta(&"map_fog")
	var terrain := MapTerrain.of(arena)
	if terrain == null:
		return null
	var fog: MapFog
	if arena is TempleBuilder:
		fog = MapFog.new()
		fog._fit(terrain, 3.0)
		var temple := arena as TempleBuilder
		fog._alpha_rule = func(point: Vector3) -> float:
			var state: Dictionary = temple.map_state
			if (state.get("seen", {}) as Dictionary).has(TempleLayout.cell_at(point)):
				return 0.0
			return 0.5 if state.get("map", false) else 1.0
	elif location == RegionOne.FOREST or location == RegionOne.CAVE:
		fog = MapFog.new()
		fog._fit(terrain, CELL)
		fog._mark_walkable(terrain)
		fog.key = "map_fog_%s" % (location if floor_ <= 0 else "%s_%d" % [location, floor_])
		fog._load(story.flag(fog.key, ""))
	else:
		return null
	arena.set_meta(&"map_fog", fog)
	return fog


## La que ya preparó la región en este lugar (null si no hay niebla aquí).
static func cached(arena: ArenaBuilder) -> MapFog:
	return arena.get_meta(&"map_fog") if arena and arena.has_meta(&"map_fog") else null


static func forget(arena: ArenaBuilder) -> void:
	if arena and arena.has_meta(&"map_fog"):
		arena.remove_meta(&"map_fog")


## La textura al día (en el templo cambia con las salas vistas: `refresh()`).
func get_texture() -> ImageTexture:
	if _dirty_texture or texture == null:
		_bake()
	return texture


## Vuelve a mirar las salas vistas (templo) en el próximo dibujo. v0.83.0: sólo si cambiaron
## (el director lo llama cada 0,35 s y cada rehecho recorría la rejilla entera).
var _rule_signature := ""


func refresh(signature: String = "") -> void:
	if signature != "" and signature == _rule_signature:
		return
	_rule_signature = signature
	_dirty_texture = true
	_dirty_pixels = true


## ¿Está descubierto este punto del mundo?
func is_revealed(point: Vector3) -> bool:
	if _alpha_rule.is_valid():
		return float(_alpha_rule.call(point)) < 0.75
	var cell := _cell_of(Vector2(point.x, point.z))
	if cell.x < 0 or cell.y < 0 or cell.x >= width or cell.y >= height:
		return true
	return _has_bit(cell.x, cell.y)


## Descubre un círculo. Devuelve true si algo cambió (y se guarda en la historia).
func reveal(point: Vector3, radius: float, story: StoryProgress) -> bool:
	if _alpha_rule.is_valid():
		return false
	var center := Vector2(point.x, point.z)
	var from := _cell_of(center - Vector2.ONE * radius)
	var to := _cell_of(center + Vector2.ONE * radius)
	var changed := false
	var r2 := radius * radius
	for j in range(maxi(0, from.y), mini(height, to.y + 1)):
		for i in range(maxi(0, from.x), mini(width, to.x + 1)):
			if _has_bit(i, j):
				continue
			var cell_center := origin + (Vector2(i, j) + Vector2(0.5, 0.5)) * _cell_size
			if cell_center.distance_squared_to(center) <= r2:
				_set_bit(i, j)
				_clear_pixel(i, j)
				changed = true
				if not _walk.is_empty() and _walk[j * width + i] == 1:
					_walk_seen += 1
	if changed:
		_dirty_texture = true
		if story and key != "":
			# Sin `set_flag`: no hace falta avisar a nadie (refrescaría la región entera).
			story.profile.story["flags"][key] = Marshalls.raw_to_base64(_bits)
			if _walk_total > 0:
				story.profile.story["flags"][key + SEEN_SUFFIX] = seen_percent()
			GameSession.mark_dirty()
	return changed


## Parte pisable vista (0–100). Sin rejilla de pisables, 0.
func seen_percent() -> int:
	return floori(100.0 * _walk_seen / _walk_total) if _walk_total > 0 else 0


## Lugares que cuentan para el «Mapa» del Diario (bosque, cueva y su piso hondo).
const DIARY_KEYS: Array[String] = ["map_fog_forest", "map_fog_cave", "map_fog_cave_1"]
const SEEN_SUFFIX := "_seen"
## Con esta parte pisable vista, el lugar cuenta entero (siempre quedan rincones tras
## rocas o en bordes que no se pisan).
const FULL_AT := 85


## 0–100: cuánto llevas del mapa de la región 1 (media de los lugares, cada uno lleno al
## llegar a FULL_AT). Sólo lee la historia: sirve sin cargar el lugar.
static func explored_percent(story: StoryProgress) -> int:
	var sum := 0.0
	for key: String in DIARY_KEYS:
		sum += minf(1.0, float(story.flag(key + SEEN_SUFFIX, 0)) / FULL_AT)
	return floori(100.0 * sum / DIARY_KEYS.size())


## Parte descubierta (0–1): para el Diario o los tests.
func revealed_ratio() -> float:
	var count := 0
	for j in height:
		for i in width:
			if _has_bit(i, j):
				count += 1
	return float(count) / float(width * height)


func _fit(terrain: MapTerrain, cell: float) -> void:
	setup_grid(terrain.origin, Vector2(terrain.width, terrain.height) * terrain.meters_per_px, cell)


## Rejilla vacía (todo cubierto) sobre un rectángulo del mundo (XZ). La usan los tests.
func setup_grid(origin_: Vector2, size: Vector2, cell: float) -> void:
	origin = origin_
	width = ceili(size.x / cell)
	height = ceili(size.y / cell)
	# La textura cubre justo el rectángulo del terreno: el último trozo de celda sobra.
	_cell_size = cell
	_world_size = size
	_bits.resize(ceili(width * height / 8.0))
	_bits.fill(0)
	_dirty_pixels = true
	_dirty_texture = true


## Marca las celdas cuyo centro se puede pisar (antes de `_load`).
func _mark_walkable(terrain: MapTerrain) -> void:
	_walk.resize(width * height)
	_walk.fill(0)
	_walk_total = 0
	for j in height:
		for i in width:
			var center := origin + (Vector2(i, j) + Vector2(0.5, 0.5)) * _cell_size
			if MapTerrain.walkable(terrain.cell_at(center)):
				_walk[j * width + i] = 1
				_walk_total += 1


## Para los tests: una rejilla de pisables a mano (1 = se pisa).
func set_walkable(mask: PackedByteArray) -> void:
	_walk = mask
	_walk_total = mask.count(1)
	_recount()


func _recount() -> void:
	_walk_seen = 0
	if _walk.is_empty():
		return
	for index in _walk.size():
		if _walk[index] == 1 and _has_bit(index % width, index / width):
			_walk_seen += 1


var _cell_size := CELL
var _world_size := Vector2.ONE


func _load(saved: Variant) -> void:
	if not saved is String or (saved as String).is_empty():
		return
	var raw := Marshalls.base64_to_raw(saved)
	if raw.size() == _bits.size():
		_bits = raw
	_dirty_pixels = true
	_dirty_texture = true
	_recount()


func _cell_of(point: Vector2) -> Vector2i:
	return Vector2i(floori((point.x - origin.x) / _cell_size), floori((point.y - origin.y) / _cell_size))


func _has_bit(i: int, j: int) -> bool:
	var index := j * width + i
	return (_bits[index >> 3] & (1 << (index & 7))) != 0


func _set_bit(i: int, j: int) -> void:
	var index := j * width + i
	_bits[index >> 3] = _bits[index >> 3] | (1 << (index & 7))


## Una celda por píxel; con filtro lineal el borde de la niebla sale suave. El alfa cubre
## el rectángulo del terreno: la imagen mide lo mismo en metros (sobra lo de fuera).
func _bake() -> void:
	_dirty_texture = false
	if _dirty_pixels or _pixels.size() != width * height * 4:
		_fill_pixels()
	var image := Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, _pixels)
	if texture and texture.get_width() == width and texture.get_height() == height:
		texture.update(image)
	else:
		texture = ImageTexture.create_from_image(image)


func _fill_pixels() -> void:
	_dirty_pixels = false
	_pixels.resize(width * height * 4)
	var fog_r := int(FOG.r * 255.0)
	var fog_g := int(FOG.g * 255.0)
	var fog_b := int(FOG.b * 255.0)
	for j in height:
		for i in width:
			var alpha := 0.0
			if _alpha_rule.is_valid():
				var center := origin + (Vector2(i, j) + Vector2(0.5, 0.5)) * _cell_size
				alpha = float(_alpha_rule.call(Vector3(center.x, 0, center.y)))
			else:
				alpha = 0.0 if _has_bit(i, j) else 1.0
			var index := (j * width + i) * 4
			_pixels[index] = fog_r
			_pixels[index + 1] = fog_g
			_pixels[index + 2] = fog_b
			_pixels[index + 3] = int(alpha * FOG_ALPHA * 255.0)


func _clear_pixel(i: int, j: int) -> void:
	var index := (j * width + i) * 4 + 3
	if not _dirty_pixels and index < _pixels.size():
		_pixels[index] = 0


## UV de la niebla para un punto del mundo (la rejilla puede pasarse un poco del terreno).
func uv(point: Vector3) -> Vector2:
	return Vector2((point.x - origin.x) / (width * _cell_size), (point.z - origin.y) / (height * _cell_size))
