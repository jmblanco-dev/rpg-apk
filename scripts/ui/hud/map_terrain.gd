class_name MapTerrain
extends RefCounted
## Imagen del terreno de un lugar para el minimapa y el mapa grande (v0.79.0). Antes los
## dos mapas eran un rectángulo verde con el borde dorado y círculos grises: no se veía
## por dónde se puede ir. Ahora, como en los mapas de otros juegos de aventura, se pinta lo
## que se pisa (suelo, caminos, la galería alta), lo que no (agua, paredes, simas) y lo que
## queda fuera, con un trazo oscuro en el borde de lo pisable y una sombra suave hacia
## fuera. Cada constructor pinta su lugar (`ArenaBuilder.paint_map`); se calcula una vez
## por carga y se guarda en el propio constructor.

enum Cell { OUT, GROUND, PATH, WATER, WALL, VOID, HIGH }

## Paletas: exterior (bosque, plaza, dunas) y cueva.
const OUTDOOR := {
	Cell.OUT: Color(0.13, 0.22, 0.15),
	Cell.GROUND: Color(0.42, 0.6, 0.36),
	Cell.PATH: Color(0.86, 0.76, 0.54),
	Cell.WATER: Color(0.38, 0.62, 0.95),
	Cell.WALL: Color(0.5, 0.48, 0.52),
	Cell.VOID: Color(0.05, 0.05, 0.08),
	Cell.HIGH: Color(0.55, 0.7, 0.45),
}
const CAVE := {
	Cell.OUT: Color(0.07, 0.06, 0.09),
	Cell.GROUND: Color(0.4, 0.37, 0.36),
	Cell.PATH: Color(0.5, 0.46, 0.42),
	Cell.WATER: Color(0.3, 0.5, 0.8),
	Cell.WALL: Color(0.24, 0.22, 0.25),
	Cell.VOID: Color(0.02, 0.01, 0.04),
	Cell.HIGH: Color(0.56, 0.52, 0.47),
}
const SAND := {
	Cell.OUT: Color(0.36, 0.26, 0.16),
	Cell.GROUND: Color(0.88, 0.74, 0.48),
	Cell.PATH: Color(0.96, 0.86, 0.62),
	Cell.WATER: Color(0.38, 0.66, 0.9),
	Cell.WALL: Color(0.62, 0.5, 0.38),
	Cell.VOID: Color(0.1, 0.07, 0.05),
	Cell.HIGH: Color(0.95, 0.82, 0.56),
}
## Templo (v0.80.0): losas claras, muros de piedra verdosa.
const TEMPLE := {
	Cell.OUT: Color(0.08, 0.08, 0.1),
	Cell.GROUND: Color(0.62, 0.6, 0.52),
	Cell.PATH: Color(0.72, 0.68, 0.56),
	Cell.WATER: Color(0.3, 0.55, 0.85),
	Cell.WALL: Color(0.3, 0.36, 0.32),
	Cell.VOID: Color(0.03, 0.03, 0.05),
	Cell.HIGH: Color(0.7, 0.66, 0.56),
}
const EDGE := Color(0.08, 0.06, 0.08)

## Esquina (x, z) del mundo del píxel (0, 0), metros por píxel y tamaño.
var origin := Vector2.ZERO
var meters_per_px := 1.0
var width := 1
var height := 1
var texture: ImageTexture
var _cells := PackedByteArray()
var _palette: Dictionary = OUTDOOR


## El del constructor (se calcula la primera vez).
static func of(arena: ArenaBuilder) -> MapTerrain:
	if arena == null:
		return null
	if arena.has_meta(&"map_terrain"):
		return arena.get_meta(&"map_terrain")
	var terrain := MapTerrain.new()
	var half := arena.extents()
	var margin := 6.0
	terrain.meters_per_px = clampf(maxf(half.x, half.y) / 70.0, 0.25, 1.25)
	terrain.origin = -half - Vector2.ONE * margin
	terrain.width = ceili((half.x + margin) * 2.0 / terrain.meters_per_px)
	terrain.height = ceili((half.y + margin) * 2.0 / terrain.meters_per_px)
	terrain._cells.resize(terrain.width * terrain.height)
	terrain._cells.fill(Cell.OUT)
	arena.paint_map(terrain)
	terrain._bake()
	arena.set_meta(&"map_terrain", terrain)
	return terrain


## Borra el guardado (algo del mapa cambió de forma: un paso se abrió…).
static func forget(arena: ArenaBuilder) -> void:
	if arena and arena.has_meta(&"map_terrain"):
		arena.remove_meta(&"map_terrain")


## Color de lo de fuera (el fondo del mapa grande lo usa para que no se note el borde).
func out_color() -> Color:
	return _palette[Cell.OUT]


func use_palette(palette: Dictionary) -> void:
	_palette = palette


## Coordenadas de textura (0–1) de un punto del mundo.
func uv(point: Vector3) -> Vector2:
	return Vector2((point.x - origin.x) / (width * meters_per_px), (point.z - origin.y) / (height * meters_per_px))


## Centro (x, z) del mundo de un píxel.
func world_of(i: int, j: int) -> Vector2:
	return origin + (Vector2(i, j) + Vector2(0.5, 0.5)) * meters_per_px


func cell_at(point: Vector2) -> int:
	var i := int((point.x - origin.x) / meters_per_px)
	var j := int((point.y - origin.y) / meters_per_px)
	if i < 0 or j < 0 or i >= width or j >= height:
		return Cell.OUT
	return _cells[j * width + i]


## ¿Se puede pisar?
static func walkable(cell: int) -> bool:
	return cell == Cell.GROUND or cell == Cell.PATH or cell == Cell.HIGH


# --- Pintar (lo usan los constructores) ------------------------------------------------------

## Cada píxel según una función del punto (x, z) del mundo → Cell (−1 = no tocar).
func paint(rule: Callable) -> void:
	for j in height:
		for i in width:
			var cell: int = rule.call(world_of(i, j))
			if cell >= 0:
				_cells[j * width + i] = cell


## Rectángulo del mundo (x, z, ancho, alto).
func fill_rect(rect: Rect2, cell: int) -> void:
	var from := _pixel(rect.position)
	var to := _pixel(rect.end)
	for j in range(maxi(0, from.y), mini(height, to.y + 1)):
		for i in range(maxi(0, from.x), mini(width, to.x + 1)):
			_cells[j * width + i] = cell


## Círculo del mundo. `over`: sólo sobre esas celdas (vacío = sobre todo).
func stamp_circle(center: Vector2, radius: float, cell: int, over: Array = []) -> void:
	var from := _pixel(center - Vector2.ONE * radius)
	var to := _pixel(center + Vector2.ONE * radius)
	var r2 := radius * radius
	for j in range(maxi(0, from.y), mini(height, to.y + 1)):
		for i in range(maxi(0, from.x), mini(width, to.x + 1)):
			if world_of(i, j).distance_squared_to(center) <= r2:
				_put_cell(i, j, cell, over)


## Polilínea del mundo con su ancho total.
func stamp_line(points: Array, line_width: float, cell: int, over: Array = []) -> void:
	var half := line_width * 0.5
	for k in points.size() - 1:
		var a: Vector2 = points[k]
		var b: Vector2 = points[k + 1]
		var from := _pixel(Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * half)
		var to := _pixel(Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE * half)
		for j in range(maxi(0, from.y), mini(height, to.y + 1)):
			for i in range(maxi(0, from.x), mini(width, to.x + 1)):
				var p := world_of(i, j)
				if p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) <= half:
					_put_cell(i, j, cell, over)


## Lo de fuera de un rectángulo centrado (medio ancho, medio alto) queda fuera.
func clear_outside(half: Vector2) -> void:
	for j in height:
		for i in width:
			var p := world_of(i, j)
			if absf(p.x) > half.x or absf(p.y) > half.y:
				_cells[j * width + i] = Cell.OUT


## Los obstáculos del constructor (los pequeños, como faroles, no).
func stamp_obstacles(obstacles: Array, min_radius: float = 0.45) -> void:
	for obstacle: Dictionary in obstacles:
		var radius := float(obstacle["radius"])
		if radius < min_radius:
			continue
		var at: Vector3 = obstacle["position"]
		stamp_circle(Vector2(at.x, at.z), radius, Cell.WALL, [Cell.GROUND, Cell.PATH, Cell.HIGH])


func _pixel(point: Vector2) -> Vector2i:
	return Vector2i(int((point.x - origin.x) / meters_per_px), int((point.y - origin.y) / meters_per_px))


func _put_cell(i: int, j: int, cell: int, over: Array) -> void:
	var index := j * width + i
	if over.is_empty() or _cells[index] in over:
		_cells[index] = cell


# --- Imagen ---------------------------------------------------------------------------------

## Colores, trazo en el borde de lo pisable, sombra hacia fuera y un poco de grano. Con
## arrays empaquetados (sin set_pixel): se hace al cargar.
func _bake() -> void:
	var count := width * height
	var walk := PackedByteArray()
	walk.resize(count)
	for index in count:
		walk[index] = 1 if walkable(_cells[index]) else 0
	# Distancia (1, 2 o 3 = lejos) a una celda de la otra clase, con 4 vecinos.
	var edge := PackedByteArray()
	edge.resize(count)
	edge.fill(3)
	for j in height:
		var row := j * width
		for i in width:
			var index := row + i
			var here := walk[index]
			if (i > 0 and walk[index - 1] != here) or (i < width - 1 and walk[index + 1] != here) \
					or (j > 0 and walk[index - width] != here) or (j < height - 1 and walk[index + width] != here):
				edge[index] = 1
	for j in height:
		var row := j * width
		for i in width:
			var index := row + i
			if edge[index] != 3:
				continue
			if (i > 0 and edge[index - 1] == 1 and walk[index - 1] == walk[index]) or (i < width - 1 and edge[index + 1] == 1 and walk[index + 1] == walk[index]) \
					or (j > 0 and edge[index - width] == 1 and walk[index - width] == walk[index]) or (j < height - 1 and edge[index + width] == 1 and walk[index + width] == walk[index]):
				edge[index] = 2
	var colors: Array[Color] = []
	for cell in Cell.size():
		colors.append(_palette[cell])
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.18
	var data := PackedByteArray()
	data.resize(count * 4)
	for j in height:
		var row := j * width
		for i in width:
			var index := row + i
			var color := colors[_cells[index]]
			var near := edge[index]
			if walk[index] == 1:
				if near == 1:
					color = EDGE
				elif near == 2:
					color = color.lerp(Color.WHITE, 0.14)
			elif near < 3:
				color = color.darkened(0.35 - 0.1 * near)
			var grain := noise.get_noise_2d(i, j) * 0.07
			data[index * 4] = clampi(int((color.r + grain) * 255.0), 0, 255)
			data[index * 4 + 1] = clampi(int((color.g + grain) * 255.0), 0, 255)
			data[index * 4 + 2] = clampi(int((color.b + grain) * 255.0), 0, 255)
			data[index * 4 + 3] = 255
	texture = ImageTexture.create_from_image(Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, data))
