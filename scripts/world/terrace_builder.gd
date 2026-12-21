class_name TerraceBuilder
extends RefCounted
## Construye una loma (Terrace, v0.85.0): el bloque con su borde, los peldaños de cada
## escalera con sus pretiles, los toboganes de tierra con sus bordes, y las colisiones:
## el borde (capa 1, mundo) y la barrera de enemigos al pie de cada rampa (capa 6). Las piezas se funden por material (ModelMerger):
## una loma con su escalera son unas pocas llamadas de dibujo.
##
## `style`: {"top", "side", "step", "slide", "rocks", "grass"} (colores; "rocks" = piedras
## medio enterradas en el talud y "grass" = matas arriba, para las lomas de tierra).

const WALL_THICKNESS := 0.4
## Lo que sube el borde por encima de la loma (no se salta).
const WALL_EXTRA := 1.4

const EARTH := {
	"top": Color(0.42, 0.6, 0.34), "side": Color(0.5, 0.4, 0.3), "step": Color(0.62, 0.6, 0.55),
	"slide": Color(0.66, 0.52, 0.36), "rocks": Color(0.5, 0.5, 0.48), "grass": Color(0.36, 0.56, 0.28),
}
const CAVE := {
	"top": Color(0.5, 0.45, 0.39), "side": Color(0.3, 0.27, 0.27), "step": Color(0.46, 0.42, 0.38),
	"slide": Color(0.46, 0.36, 0.28), "rocks": Color(0.34, 0.31, 0.31),
}
const TEMPLE := {
	"top": Color(0.66, 0.66, 0.62), "side": Color(0.5, 0.51, 0.48), "step": Color(0.7, 0.7, 0.66),
	"slide": Color(0.5, 0.42, 0.34),
}


## Monta la loma bajo `parent` (posiciones del mundo: `parent` debe estar en el origen) y la
## registra en Ground. Devuelve el nodo con todo.
static func build(parent: Node3D, terrace: Terrace, style: Dictionary = EARTH, rng_seed: int = 0) -> Node3D:
	var root := Node3D.new()
	root.name = "Terrace"
	parent.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed if rng_seed != 0 else hash(terrace.rect)
	var meshes: Array[MeshInstance3D] = []
	var h := terrace.height
	var area := terrace.rect
	var center := Vector3(area.get_center().x, 0, area.get_center().y)
	var side_mat := ToonMaterials.toon(style["side"], 0.25, true)
	var top_mat := ToonMaterials.toon(style["top"], 0.3, true)
	var step_mat := ToonMaterials.toon(style["step"], 0.3, true)
	var step_dark := ToonMaterials.toon((style["step"] as Color).darkened(0.12), 0.3, true)
	var slide_mat := ToonMaterials.toon(style["slide"], 0.25, true)
	# El bloque y su tapa (un poco más ancha: se lee el borde de hierba o de losa).
	meshes.append(_box(root, center + Vector3(0, h * 0.5, 0), Vector3(area.size.x, h, area.size.y), side_mat))
	meshes.append(_box(root, center + Vector3(0, h + 0.04, 0), Vector3(area.size.x + 0.12, 0.1, area.size.y + 0.12), top_mat))
	for ramp in terrace.ramps:
		if ramp["slide"]:
			meshes.append_array(_slide(root, terrace, ramp, slide_mat, side_mat))
		else:
			meshes.append_array(_stairs(root, terrace, ramp, step_mat, step_dark, side_mat))
	if style.has("rocks"):
		var rock_mat := ToonMaterials.toon(style["rocks"], 0.3, true)
		for i in int((area.size.x + area.size.y) * 1.2):
			var at := _edge_point(terrace, rng)
			if at == Vector3.INF:
				continue
			var rock := MeshInstance3D.new()
			rock.mesh = PropFactory.blob_lite(i % 4, 0.25)
			rock.material_override = rock_mat
			# Medio enterradas en el talud: la loma no parece una caja.
			rock.position = at + Vector3(0, rng.randf_range(0.1, h * 0.35), 0)
			var size := rng.randf_range(0.45, 0.85)
			rock.scale = Vector3(size, size * rng.randf_range(0.6, 0.9), size)
			rock.rotation.y = rng.randf() * TAU
			rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(rock)
			meshes.append(rock)
	if style.has("grass"):
		# Matas de hierba arriba, en lote (una pieza).
		var grass_mat := ToonMaterials.toon(style["grass"], 0.2, false)
		for i in int(area.size.x * area.size.y * 0.35):
			var tuft := MeshInstance3D.new()
			tuft.mesh = PropFactory.grass_tuft()
			tuft.material_override = grass_mat
			tuft.position = Vector3(rng.randf_range(area.position.x + 0.3, area.end.x - 0.3), h + 0.08, rng.randf_range(area.position.y + 0.3, area.end.y - 0.3))
			tuft.scale = Vector3.ONE * rng.randf_range(0.7, 1.1)
			tuft.rotation.y = rng.randf() * TAU
			tuft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(tuft)
			meshes.append(tuft)
	ModelMerger.merge(meshes)
	_build_colliders(root, terrace)
	Ground.add(terrace)
	return root


# --- Piezas ---------------------------------------------------------------------------

static func _box(parent: Node3D, at: Vector3, size: Vector3, material: Material, basis: Basis = Basis.IDENTITY) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = PropFactory.box()
	mesh.material_override = material
	mesh.transform = Transform3D(basis * Basis.from_scale(size), at)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mesh)
	return mesh


## Punto de la rampa: `t` 0 al pie, 1 arriba; `lateral` en metros desde su eje.
static func ramp_point(terrace: Terrace, ramp: Dictionary, t: float, lateral: float) -> Vector3:
	var area := terrace.ramp_rect(ramp)
	var run: float = ramp["run"]
	var out := Terrace.outward(int(ramp["side"]))
	var across := Vector2(-out.y, out.x)
	var mid := area.get_center()
	var point := mid + out * (run * (0.5 - t)) + across * lateral
	return Vector3(point.x, 0, point.y)


## Base de giro de una pieza de rampa: su Z local va hacia fuera (hacia el pie).
static func _ramp_basis(ramp: Dictionary, pitch: float = 0.0) -> Basis:
	var out := Terrace.outward(int(ramp["side"]))
	var forward := Vector3(out.x, 0, out.y)
	var yawed := Basis.looking_at(-forward, Vector3.UP)
	# Inclinada hacia el pie: el extremo de fuera (+Z local) queda abajo.
	return yawed * Basis(Vector3.RIGHT, pitch)


static func _stairs(root: Node3D, terrace: Terrace, ramp: Dictionary, light: Material, dark: Material, cheek: Material) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	var count := terrace.steps()
	var run: float = ramp["run"]
	var width: float = ramp["width"]
	var h := terrace.height
	var basis := _ramp_basis(ramp)
	for k in range(1, count + 1):
		var t := (k - 0.5) / count
		var rise := h * k / count
		var at := ramp_point(terrace, ramp, t, 0.0) + Vector3(0, rise * 0.5, 0)
		result.append(_box(root, at, Vector3(width, rise, run / count + 0.02), light if k % 2 == 1 else dark, basis))
		# Pretiles a los lados: un poco más altos que el peldaño.
		for side: float in [-1.0, 1.0]:
			var post := ramp_point(terrace, ramp, t, side * (width * 0.5 + 0.17)) + Vector3(0, (rise + 0.3) * 0.5, 0)
			result.append(_box(root, post, Vector3(0.34, rise + 0.3, run / count + 0.02), cheek, basis))
	return result


static func _slide(root: Node3D, terrace: Terrace, ramp: Dictionary, earth: Material, berm: Material) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	var run: float = ramp["run"]
	var width: float = ramp["width"]
	var h := terrace.height
	var pitch := atan2(h, run)
	var length := sqrt(run * run + h * h)
	var basis := _ramp_basis(ramp, pitch)
	var mid := ramp_point(terrace, ramp, 0.5, 0.0) + Vector3(0, h * 0.5 - 0.1, 0)
	result.append(_box(root, mid, Vector3(width, 0.24, length + 0.1), earth, basis))
	# Relleno bajo la rampa (desde fuera no se ve hueco) y los bordes.
	var fill := _ramp_basis(ramp)
	for k in 3:
		var t := (k + 0.5) / 3.0
		var rise := h * t
		result.append(_box(root, ramp_point(terrace, ramp, t, 0.0) + Vector3(0, rise * 0.5 - 0.12, 0), Vector3(width, maxf(0.05, rise - 0.24), run / 3.0), berm, fill))
	for side: float in [-1.0, 1.0]:
		var edge := mid + ramp_point(terrace, ramp, 0.5, side * (width * 0.5 + 0.15)) - ramp_point(terrace, ramp, 0.5, 0.0) + Vector3(0, 0.2, 0)
		result.append(_box(root, edge, Vector3(0.3, 0.5, length), berm, basis))
	return result


## Un punto al pie del borde, fuera de las rampas (o INF si cae en una).
static func _edge_point(terrace: Terrace, rng: RandomNumberGenerator) -> Vector3:
	var area := terrace.rect
	var perimeter := 2.0 * (area.size.x + area.size.y)
	var d := rng.randf() * perimeter
	var point: Vector2
	if d < area.size.x:
		point = Vector2(area.position.x + d, area.end.y + 0.15)
	elif d < area.size.x * 2.0:
		point = Vector2(area.position.x + d - area.size.x, area.position.y - 0.15)
	elif d < area.size.x * 2.0 + area.size.y:
		point = Vector2(area.end.x + 0.15, area.position.y + d - area.size.x * 2.0)
	else:
		point = Vector2(area.position.x - 0.15, area.position.y + d - area.size.x * 2.0 - area.size.y)
	for ramp in terrace.ramps:
		if terrace.ramp_rect(ramp).grow(0.6).has_point(point):
			return Vector3.INF
	return Vector3(point.x, 0, point.y)


# --- Colisiones -----------------------------------------------------------------------

static func _body(root: Node3D, name: String, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = name
	body.collision_layer = 1 << (layer - 1)
	body.collision_mask = 0
	root.add_child(body)
	return body


static func _shape(body: StaticBody3D, center: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = center + Vector3(0, size.y * 0.5, 0)
	body.add_child(shape)


static func _build_colliders(root: Node3D, terrace: Terrace) -> void:
	var walls := _body(root, "Edge", 1)
	var barrier := _body(root, "EnemyBarrier", Ground.ENEMY_BARRIER_LAYER)
	var area := terrace.rect
	var tall := terrace.height + WALL_EXTRA
	# Cada lado del rectángulo, con los huecos de sus rampas.
	for side in [Terrace.Side.SOUTH, Terrace.Side.NORTH, Terrace.Side.EAST, Terrace.Side.WEST]:
		var horizontal: bool = side == Terrace.Side.SOUTH or side == Terrace.Side.NORTH
		var start := area.position.x if horizontal else area.position.y
		var end := area.end.x if horizontal else area.end.y
		var middle := area.get_center().x if horizontal else area.get_center().y
		var gaps: Array = []
		for ramp in terrace.ramps:
			if int(ramp["side"]) == side:
				gaps.append([middle + float(ramp["offset"]) - float(ramp["width"]) * 0.5, middle + float(ramp["offset"]) + float(ramp["width"]) * 0.5])
		gaps.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var cursor := start
		var pieces: Array = []
		for gap: Array in gaps:
			if gap[0] > cursor:
				pieces.append([cursor, gap[0]])
			cursor = maxf(cursor, gap[1])
		if cursor < end:
			pieces.append([cursor, end])
		var line: float
		match side:
			Terrace.Side.SOUTH:
				line = area.end.y + WALL_THICKNESS * 0.25
			Terrace.Side.NORTH:
				line = area.position.y - WALL_THICKNESS * 0.25
			Terrace.Side.EAST:
				line = area.end.x + WALL_THICKNESS * 0.25
			_:
				line = area.position.x - WALL_THICKNESS * 0.25
		for piece: Array in pieces:
			var length: float = piece[1] - piece[0]
			var mid: float = (piece[0] + piece[1]) * 0.5
			if horizontal:
				_shape(walls, Vector3(mid, 0, line), Vector3(length + WALL_THICKNESS, tall, WALL_THICKNESS))
			else:
				_shape(walls, Vector3(line, 0, mid), Vector3(WALL_THICKNESS, tall, length + WALL_THICKNESS))
	for ramp in terrace.ramps:
		var run: float = ramp["run"]
		var width: float = ramp["width"]
		var horizontal_ramp: bool = int(ramp["side"]) == Terrace.Side.SOUTH or int(ramp["side"]) == Terrace.Side.NORTH
		# Lados de la rampa (no se sube ni se baja por el costado).
		for lateral: float in [-1.0, 1.0]:
			var at := ramp_point(terrace, ramp, 0.5, lateral * (width * 0.5 + 0.2))
			_shape(walls, at, Vector3(WALL_THICKNESS, tall, run) if horizontal_ramp else Vector3(run, tall, WALL_THICKNESS))
		var foot := ramp_point(terrace, ramp, 0.06, 0.0)
		var across := Vector3(width, tall, 0.3) if horizontal_ramp else Vector3(0.3, tall, width)
		# Los enemigos no suben por ninguna. El héroe no puede subir el tobogán porque lo
		# empuja hacia abajo más deprisa de lo que anda (Player, Ground.SLIDE_SPEED).
		_shape(barrier, foot, across)
