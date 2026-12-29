class_name ArenaBuilder
extends Node3D
## Construye la Plaza del Corazón (la antigua arena): suelo con variaciones,
## caminos, plaza, valla con límites físicos, ruinas (obstáculos), el Corazón
## de Brilloria sobre su santuario, la forja de Bram, el campo de entrenamiento
## (muñecos y piedra del desafío) y decorado. Es determinista (layout_seed).
##
## Regla de composición isométrica: la cámara mira desde +X+Z, así que los
## elementos ALTOS sólo se colocan en los lados lejanos (-X/-Z) para no tapar
## al jugador; en los lados cercanos sólo hay arbustos, rocas y la valla.

@export var half_size: float = 15.0
@export var ground_extent: float = 44.0
@export var layout_seed: int = 7
@export_range(0.2, 2.0) var decor_density: float = 1.0

const GROUND_SHADER := preload("res://shaders/ground.gdshader")
## Píxeles de máscara del suelo por metro.
const MASK_RESOLUTION := 3.0
## Talud tras el borde del mapa (ver _ground_height): empieza, sube y cuánto.
const EDGE_RISE_START := 0.2
const EDGE_RISE_WIDTH := 3.0
const EDGE_RISE := 0.9
## Lado de las celdas en que se parten los lotes de decorado (MeshBatcher, v0.52.0): la
## cámara sólo dibuja las celdas que ve.
const BATCH_CELL := 10.0
## Celdas de la Plaza (v1.0.1): decorado quieto fundido (con 12 m bajaban 13 llamadas más, pero
## subían 16 000 triángulos) y mallas «sólo sombra».
const PLAZA_BAKE := 6.0
const PLAZA_SHADOW := 60.0
## Separación de la hilera de rocas y matas que cierra el borde.
const EDGE_STEP := 1.3

const GRASS_BLADE := Color(0.36, 0.64, 0.24)
const STONE := Color(0.76, 0.75, 0.76)
const STONE_DARK := Color(0.6, 0.6, 0.66)
const WOOD := Color(0.74, 0.5, 0.3)
const PINE := Color(0.22, 0.58, 0.36)
const LEAF := Color(0.42, 0.74, 0.3)
const AUTUMN := Color(0.98, 0.62, 0.26)
const MOSS := Color(0.4, 0.68, 0.28)
const AETHER := Color(0.45, 0.92, 1.0)

const SHRINE_POSITION := Vector3(-10.0, 0.0, -10.0)
## Caminos como segmentos [inicio, fin] en el plano XZ.
const PATHS: Array = [
	[Vector2(0, 0), Vector2(-10, -10)],
	[Vector2(0, 0), Vector2(17, 5.3)],
	[Vector2(0, 0), Vector2(4.2, 17)],
	[Vector2(0, 0), Vector2(-3.0, -10.6)],
]
## Altar de portales (fase D): el arco del viaje entre regiones y un pilar por región.
## Antes era sólo el portal del Bosque, algo más al fondo (-3.4, -12.6): las alas de
## pilares no cabían junto a la valla.
const ALTAR_POSITION := Vector3(-3.0, 0.0, -11.2)
const PLAZA_RADIUS := 4.8
## Forja de Bram (lado lejano: el horno es alto). v0.79.0: apartada del altar de portales
## (estaban pegados y el altar perdía importancia), a la derecha del camino del este.
const FORGE_POSITION := Vector3(8.4, 0.0, -6.4)
const IRON := Color(0.36, 0.36, 0.42)
const EMBER := Color(1.0, 0.5, 0.18)
## Corazón de Brilloria: reparte la luz a los cristales de las regiones.
const HEART := Color(1.0, 0.82, 0.5)
## Campo de entrenamiento (lado izquierdo, lejos de los caminos).
const TRAINING_DUMMIES: Array[Vector3] = [Vector3(-9.6, 0, -4.4), Vector3(-8.2, 0, -1.6), Vector3(-10.6, 0, 0.6)]

## Obstáculos interiores {"position": Vector3, "radius": float}.
var obstacles: Array[Dictionary] = []
## Radio de las esquinas de la valla (v0.80.0; 0 = recinto cuadrado). Sólo la Plaza.
var fence_corner := 0.0
const PLAZA_FENCE_CORNER := 4.5
## Junto al yunque: abre la forja de Bram (lo conecta main.gd).
var forge: Interactable
## Mostrador de la botica, junto a la forja (v0.62.0): pociones y sus mejoras con oro.
var apothecary: Interactable
## Bram junto a su yunque: hablar con él abre la forja.
var bram_model: BramModel
## Altar de portales (sólo en la Plaza; lo enciende y lo conecta main.gd).
var portal_altar: PortalAltar
## Secretos con gemas (sólo los que aún no se han encontrado; los pone main.gd).
const SECRET_SPOTS := {
	&"arena_rocks": Vector3(-12.6, 0.0, 2.2),
	&"arena_pillar": Vector3(-5.4, 0.0, 10.6),
	&"arena_corner": Vector3(12.4, 0.0, -12.2),
}

var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _batch := MeshBatcher.new()
## Mientras es true, lo que se coloca son copas de árbol o arbustos (se mecen con el viento).
var _foliage := false
static var _contact_mesh: PlaneMesh
var _body: StaticBody3D
var _crystal: MeshInstance3D
var _time: float = 0.0


func _ready() -> void:
	_batch.cell_size = BATCH_CELL
	_batch.split_min = 12
	# Calidad gráfica (v0.70.0): menos hierba y adornos en Baja y Media.
	decor_density *= GraphicsSettings.decor_scale()
	build()


func build() -> void:
	# La plaza es pequeña (v1.0): partida en celdas de 10 m quedaban ~260 lotes de 1–6
	# piezas, y cada uno dibujaba su sombra aparte (~120 llamadas sólo de sombras). Con
	# `shadow_whole`, la sombra de cada pieza va en un único lote, como en el templo.
	# v1.0.1: y lo quieto se funde por celdas (MeshBatcher.bake_cell), como en el bosque: eran
	# unas 67 pasadas de piezas sueltas. Las sombras, en una malla por cuadrante.
	_batch.bake_cell = PLAZA_BAKE
	_batch.bake_split = 24
	_batch.shadow_cell = PLAZA_SHADOW
	_rng.seed = layout_seed
	_noise.seed = layout_seed
	_noise.frequency = 0.07
	_body = StaticBody3D.new()
	_body.name = "Collision"
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	_build_ground()
	_build_bounds()
	_build_plaza()
	fence_corner = PLAZA_FENCE_CORNER
	_build_fence()
	_build_ruins()
	_build_shrine()
	_build_forge()
	_build_apothecary()
	_build_training()
	_build_portal_altar()
	_build_landmarks()
	_build_border_decor()
	_build_scatter()
	_batch.commit(self)
	_build_ambient_particles()


func _process(delta: float) -> void:
	if _crystal:
		_time += delta
		_crystal.position.y = 2.3 + sin(_time * 1.6) * 0.18
		_crystal.rotation.y += delta * 0.6


# --- API pública ------------------------------------------------------------

## Punto aleatorio dentro de la arena, lejos de `avoid` y de los obstáculos.
func random_spawn_point(rng: RandomNumberGenerator, avoid: Vector3, min_distance: float) -> Vector3:
	var margin := 2.0
	var best := Vector3.ZERO
	var best_distance := -1.0
	for attempt in 40:
		var half := extents()
		var candidate := Vector3(rng.randf_range(-half.x + margin, half.x - margin), 0.0, rng.randf_range(-half.y + margin, half.y - margin))
		if not is_free(candidate, 1.0):
			continue
		var distance := candidate.distance_to(avoid)
		if distance >= min_distance:
			return candidate
		if distance > best_distance:
			best = candidate
			best_distance = distance
	return best


## Dónde van los muñecos de entrenamiento (vacío: sin campo).
func training_dummy_points() -> Array[Vector3]:
	return TRAINING_DUMMIES


## Campamentos de enemigos del mapa: [{"at": Vector3, "members": [id, …]}].
## Cada grupo tiene su sitio fijo (EnemySpawner). Vacío: sin enemigos de campamento.
func camp_layout() -> Array:
	return []


## Dónde aparece el héroe al entrar.
func player_start() -> Vector3:
	return Vector3.ZERO


## Secretos con gemas de este lugar {id: posición}.
func secret_spots() -> Dictionary:
	return SECRET_SPOTS


## Medio ancho (x) y medio alto (z) de la zona jugable. Casi todos los mapas son cuadrados
## (`half_size`); el bosque de la región 1 es un rectángulo (lo sobrescribe).
func extents() -> Vector2:
	return Vector2(half_size, half_size)


## Pinta el terreno del minimapa y del mapa grande (v0.79.0, MapTerrain): dentro del
## recinto hierba o camino (lo mismo que el suelo), fuera lo de fuera y los obstáculos
## grandes como roca. Los lugares con forma propia lo sobrescriben.
func paint_map(terrain: MapTerrain) -> void:
	var half := extents()
	var corner := fence_corner
	terrain.paint(func(p: Vector2) -> int:
		if absf(p.x) > half.x or absf(p.y) > half.y:
			return MapTerrain.Cell.OUT
		if corner > 0.0 and absf(p.x) > half.x - corner and absf(p.y) > half.y - corner \
				and Vector2(absf(p.x) - (half.x - corner), absf(p.y) - (half.y - corner)).length() > corner:
			return MapTerrain.Cell.OUT
		return MapTerrain.Cell.PATH if _path_amount(p.x, p.y) > 0.5 else MapTerrain.Cell.GROUND)
	terrain.stamp_obstacles(obstacles)


## Sitio fijo donde aparece un jefe; Vector3.INF = donde caiga, lejos del jugador.
func boss_point(_boss_id: StringName) -> Vector3:
	return Vector3.INF


func is_free(point: Vector3, clearance: float) -> bool:
	for obstacle in obstacles:
		var center: Vector3 = obstacle["position"]
		if Vector2(point.x - center.x, point.z - center.z).length() < float(obstacle["radius"]) + clearance:
			return false
	return true


# --- Suelo y límites -------------------------------------------------------

func _build_ground() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Rejilla desigual (v0.68.1): 1 m sólo en el talud del borde, donde el suelo se curva;
	# 2 m en el llano de dentro y en las lomas de fuera. Misma forma, un tercio de
	# triángulos (antes 1 m en todo el mapa: unos 15 000).
	var steps := _ground_steps()
	var row := steps.size()
	var cells := row - 1
	for iz in row:
		for ix in row:
			var x: float = steps[ix]
			var z: float = steps[iz]
			tool.add_vertex(Vector3(x, _ground_height(x, z), z))
	for iz in cells:
		for ix in cells:
			var i := iz * row + ix
			tool.add_index(i)
			tool.add_index(i + 1)
			tool.add_index(i + row)
			tool.add_index(i + 1)
			tool.add_index(i + row + 1)
			tool.add_index(i + row)
	tool.generate_normals()
	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	ground.mesh = tool.commit()
	ground.material_override = _ground_material()
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)
	var floor_shape := CollisionShape3D.new()
	var plane := WorldBoundaryShape3D.new()
	floor_shape.shape = plane
	_body.add_child(floor_shape)


## Coordenadas de la rejilla del suelo en un eje (las mismas en x y en z).
func _ground_steps() -> PackedFloat32Array:
	var bank_from := half_size + EDGE_RISE_START - 1.0
	var bank_to := half_size + EDGE_RISE_START + EDGE_RISE_WIDTH + 1.0
	var steps := PackedFloat32Array()
	var at := -ground_extent
	while at < ground_extent - 0.001:
		steps.append(at)
		var away := absf(at)
		var step := 1.0 if away >= bank_from - 0.001 and away <= bank_to + 0.001 else 2.0
		# Sin saltarse el principio o el final del talud.
		var next := at + step
		for edge: float in [-bank_to, -bank_from, bank_from, bank_to]:
			if at < edge - 0.001 and next > edge + 0.001:
				next = edge
		at = minf(next, ground_extent)
	steps.append(ground_extent)
	return steps


## Fuera del área jugable el terreno sube: un talud bajo justo tras el borde (v0.50.3,
## para que se vea que por ahí no se pasa) y luego lomas suaves.
func _ground_height(x: float, z: float) -> float:
	var outside := maxf(absf(x), absf(z)) - (half_size + EDGE_RISE_START)
	if outside <= 0.0:
		return 0.0
	var bank := smoothstep(0.0, EDGE_RISE_WIDTH, outside) * EDGE_RISE
	return bank + clampf((outside - EDGE_RISE_WIDTH) / 10.0, 0.0, 1.0) * (0.6 + _noise.get_noise_2d(x * 1.5, z * 1.5) * 0.8)


## Hornea la máscara del suelo (camino, variación, manchas, exterior) que
## colorea ground.gdshader por píxel. Ver el shader para el significado de
## cada canal.
func _ground_material() -> ShaderMaterial:
	var pixels := int(ground_extent * 2.0 * MASK_RESOLUTION)
	var image := Image.create(pixels, pixels, false, Image.FORMAT_RGBA8)
	var step := 1.0 / MASK_RESOLUTION
	for py in pixels:
		var z := -ground_extent + (py + 0.5) * step
		for px in pixels:
			var x := -ground_extent + (px + 0.5) * step
			var variation := _noise.get_noise_2d(x, z) * 0.5 + 0.5
			var patches := _noise.get_noise_2d(x * 2.2 + 100.0, z * 2.2) * 0.5 + 0.5
			# Fuera del borde la hierba se oscurece pronto: no parece suelo pisable.
			var outside := clampf((maxf(absf(x), absf(z)) - half_size) / 3.5, 0.0, 0.85)
			image.set_pixel(px, py, Color(_path_amount(x, z), variation, patches, outside))
	var material := ShaderMaterial.new()
	material.shader = GROUND_SHADER
	material.set_shader_parameter(&"mask", ImageTexture.create_from_image(image))
	material.set_shader_parameter(&"bounds", Vector4(-ground_extent, -ground_extent, ground_extent * 2.0, ground_extent * 2.0))
	CloudShadows.track(material)
	material.set_shader_parameter(&"rim", 0.0)
	return material


## 0 = hierba, 1 = camino.
func _path_amount(x: float, z: float) -> float:
	var point := Vector2(x, z)
	var wobble := _noise.get_noise_2d(x * 4.0, z * 4.0) * 0.35
	var amount := 1.0 - smoothstep(PLAZA_RADIUS - 0.3, PLAZA_RADIUS + 0.6, point.length() + wobble)
	for path: Array in PATHS:
		var closest := Geometry2D.get_closest_point_to_segment(point, path[0], path[1])
		var distance := point.distance_to(closest) + wobble
		amount = maxf(amount, 1.0 - smoothstep(0.8, 1.5, distance))
	return amount


func _build_bounds() -> void:
	var half := extents()
	var walls := [
		[Vector3(0, 2, -half.y - 0.5), Vector3(half.x * 2.0 + 2.0, 4, 1)],
		[Vector3(0, 2, half.y + 0.5), Vector3(half.x * 2.0 + 2.0, 4, 1)],
		[Vector3(-half.x - 0.5, 2, 0), Vector3(1, 4, half.y * 2.0 + 2.0)],
		[Vector3(half.x + 0.5, 2, 0), Vector3(1, 4, half.y * 2.0 + 2.0)],
	]
	for wall: Array in walls:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = wall[1]
		shape.shape = box
		shape.position = wall[0]
		_body.add_child(shape)


## Oclusión de contacto falsa bajo una pieza (ver ToonMaterials.contact_shadow): todas
## van en un solo MultiMesh transparente, una llamada de dibujo para todo el mapa.
func _contact_shadow(center: Vector3, radius: float) -> void:
	if _contact_mesh == null:
		_contact_mesh = PlaneMesh.new()
		_contact_mesh.size = Vector2.ONE * 2.0
	# Giro y forma salen de la posición, no de `_rng`: así no cambia el reparto del decorado.
	var hash_ := fposmod(sin(center.x * 12.9898 + center.z * 78.233) * 43758.5453, 1.0)
	var basis := Basis(Vector3.UP, hash_ * TAU).scaled(Vector3(radius, 1.0, radius * lerpf(0.85, 1.0, hash_)))
	_batch.add(_contact_mesh, ToonMaterials.contact_shadow(), Transform3D(basis, center + Vector3(0, 0.035, 0)), Color.WHITE, false)


func _add_obstacle(center: Vector3, radius: float, height: float = 3.0) -> void:
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = radius
	cylinder.height = height
	shape.shape = cylinder
	shape.position = center + Vector3(0, height * 0.5, 0)
	_body.add_child(shape)
	obstacles.append({"position": center, "radius": radius})


# --- Elementos ------------------------------------------------------------

func _put(mesh: Mesh, position_: Vector3, scale_: Vector3, color: Color, yaw: float = 0.0, shadow: bool = true, tilt: Vector3 = Vector3.ZERO) -> void:
	var basis := Basis.from_euler(Vector3(tilt.x, yaw, tilt.z)) * Basis.from_scale(scale_)
	# Los elementos que proyectan sombra son los "grandes": llevan contorno.
	_batch.add(mesh, ToonMaterials.vertex_colored_sway(_sway_for(mesh), 0.25 if shadow else 0.0, shadow), Transform3D(basis, position_), color, shadow)


## Qué viento le toca a una pieza: hierba y flores siempre; copas si `_foliage`.
func _sway_for(mesh: Mesh) -> ToonMaterials.Sway:
	if mesh == PropFactory.grass_tuft() or mesh == PropFactory.flower():
		return ToonMaterials.Sway.GRASS
	return ToonMaterials.Sway.FOLIAGE if _foliage else ToonMaterials.Sway.NONE


func _vary(color: Color, amount: float = 0.06) -> Color:
	var shift := _rng.randf_range(-amount, amount)
	return Color(color.r + shift, color.g + shift * 0.8, color.b + shift * 0.6)


func _build_plaza() -> void:
	# Plaza de arena con un disco de piedra central y losas redondeadas
	# sueltas en el anillo exterior (desgaste).
	_put(PropFactory.flagstone(), Vector3(0, 0.05, 0), Vector3(1.15, 0.1, 1.15), STONE_DARK, 0.0, false)
	_put(PropFactory.flagstone(), Vector3(0, 0.1, 0), Vector3(0.85, 0.1, 0.85), STONE, 0.0, false)
	for ring in [2.4, 3.7]:
		var count := int(TAU * ring / 1.1)
		for i in count:
			if _rng.randf() < 0.45:
				continue
			var angle := TAU * i / count + _rng.randf_range(-0.12, 0.12)
			var radius := _rng.randf_range(0.3, 0.42)
			var position_ := Vector3(cos(angle) * ring, 0.035, sin(angle) * ring)
			_put(PropFactory.flagstone(), position_, Vector3(radius, 0.07, radius * 0.85), _vary(STONE, 0.05), _rng.randf() * TAU, false)


func _gate_positions() -> Array[Vector3]:
	var gates: Array[Vector3] = []
	for path: Array in PATHS:
		var end: Vector2 = path[1]
		if maxf(absf(end.x), absf(end.y)) > half_size:
			var t := half_size / maxf(absf(end.x), absf(end.y))
			gates.append(Vector3(end.x * t, 0, end.y * t))
	return gates


## Valla de la Plaza (v0.80.0: con las esquinas redondeadas, `fence_corner`): postes cada
## ~1,7 m siguiendo el borde y dos travesaños entre poste y poste, salvo en las puertas.
func _build_fence() -> void:
	var gates := _gate_positions()
	var edge := half_size + 0.2
	var posts := _fence_posts(edge, fence_corner, 1.7)
	for i in posts.size():
		var post: Vector3 = posts[i]
		var next: Vector3 = posts[(i + 1) % posts.size()]
		if not _near_any(post, gates, 1.3):
			_put(PropFactory.box(), post + Vector3(0, 0.42, 0), Vector3(0.16, 0.84, 0.16), _vary(WOOD), _rng.randf_range(-0.1, 0.1))
		var middle := (post + next) * 0.5
		if _near_any(post, gates, 1.3) or _near_any(next, gates, 1.3) or _near_any(middle, gates, 1.3):
			continue
		var run := next - post
		var yaw := atan2(run.z, run.x) * -1.0
		for height in [0.34, 0.66]:
			_put(PropFactory.box(), middle + Vector3(0, height, 0), Vector3(run.length(), 0.08, 0.06), _vary(WOOD, 0.04), yaw)
	# Las puntas del cuadrado quedan fuera de la valla: se cierran con cilindros.
	if fence_corner > 0.0:
		var inner := edge - fence_corner
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				for k in 7:
					var angle := PI * 0.5 * k / 6.0
					var at := Vector3(sx * (inner + cos(angle) * (fence_corner + 0.35)), 0, sz * (inner + sin(angle) * (fence_corner + 0.35)))
					var shape := CollisionShape3D.new()
					var cylinder := CylinderShape3D.new()
					cylinder.radius = 0.45
					cylinder.height = 3.0
					shape.shape = cylinder
					shape.position = at + Vector3(0, 1.5, 0)
					_body.add_child(shape)
	for gate in gates:
		var along := Vector3.BACK if absf(gate.x) > absf(gate.z) else Vector3.RIGHT
		for sign_: float in [-1.0, 1.0]:
			var pillar := gate + along * 1.35 * sign_
			_put(PropFactory.prism_column(), pillar + Vector3(0, 0.75, 0), Vector3(0.32, 1.5, 0.32), _vary(STONE))
			_put(PropFactory.box(), pillar + Vector3(0, 1.58, 0), Vector3(0.55, 0.16, 0.55), STONE_DARK)
		var yaw := atan2(along.x, along.z) + PI * 0.5
		_put(PropFactory.box(), gate + Vector3(0, 0.55, 0), Vector3(2.5, 0.14, 0.14), WOOD, yaw, true, Vector3(0, 0, 0.35))
		_put(PropFactory.box(), gate + Vector3(0, 0.55, 0), Vector3(2.5, 0.14, 0.14), WOOD, yaw, true, Vector3(0, 0, -0.35))


## Postes por el borde de un cuadrado de medio lado `edge` con esquinas de radio `corner`,
## en orden (cerrado), cada `spacing` metros más o menos.
static func _fence_posts(edge: float, corner: float, spacing: float) -> Array[Vector3]:
	var posts: Array[Vector3] = []
	var straight := (edge - corner) * 2.0
	var steps := maxi(1, roundi(straight / spacing))
	var arc_steps := maxi(1, roundi(corner * PI * 0.5 / spacing)) if corner > 0.0 else 0
	# Lado a lado, en sentido horario visto desde arriba: −Z, +X, +Z, −X.
	var sides := [[Vector2(-1, -1), Vector2(1, 0)], [Vector2(1, -1), Vector2(0, 1)], [Vector2(1, 1), Vector2(-1, 0)], [Vector2(-1, 1), Vector2(0, -1)]]
	for side: Array in sides:
		var corner_sign: Vector2 = side[0]
		var direction: Vector2 = side[1]
		# Arranca donde acaba el arco de la esquina anterior.
		var start := Vector2(corner_sign.x * (edge - corner) if direction.x != 0.0 else corner_sign.x * edge, corner_sign.y * (edge - corner) if direction.y != 0.0 else corner_sign.y * edge)
		for k in steps:
			var p := start + direction * (straight * k / steps)
			posts.append(Vector3(p.x, 0, p.y))
		# Arco de la esquina siguiente (centro hacia dentro).
		var end := start + direction * straight
		var center := Vector2(signf(end.x) * (edge - corner), signf(end.y) * (edge - corner))
		var from_angle := (end - center).angle()
		for k in arc_steps:
			var angle := from_angle + PI * 0.5 * k / arc_steps
			var p := center + Vector2(cos(angle), sin(angle)) * corner
			posts.append(Vector3(p.x, 0, p.y))
	return posts


func _near_any(point: Vector3, targets: Array[Vector3], distance: float) -> bool:
	for target in targets:
		if point.distance_to(target) < distance:
			return true
	return false


func _build_ruins() -> void:
	_add_pillar(Vector3(-6.0, 0, 3.0), 1.5, true)
	_add_pillar(Vector3(5.6, 0, 11.6), 2.4, false)
	_add_pillar(Vector3(-4.0, 0, 9.0), 0.9, true)
	_add_rock_cluster(Vector3(8.5, 0, 8.0), 1.4)
	_add_rock_cluster(Vector3(-11.0, 0, 4.0), 1.2)
	_add_rock_cluster(Vector3(10.5, 0, -10.5), 1.0)


func _add_pillar(base: Vector3, height: float, broken: bool) -> void:
	_contact_shadow(base, 2.1)
	_put(PropFactory.box(), base + Vector3(0, 0.15, 0), Vector3(1.4, 0.3, 1.4), _vary(STONE_DARK), _rng.randf_range(-0.2, 0.2))
	_put(PropFactory.prism_column(_rng.randi() % 3), base + Vector3(0, 0.3 + height * 0.5, 0), Vector3(0.5, height, 0.5), _vary(STONE))
	if broken:
		var chunk := base + Vector3(_rng.randf_range(1.0, 1.5), 0.3, _rng.randf_range(-1.0, 1.0))
		_put(PropFactory.prism_column(1), chunk, Vector3(0.45, 1.1, 0.45), _vary(STONE), _rng.randf() * TAU, true, Vector3(PI * 0.5, 0, 0))
	else:
		_put(PropFactory.box(), base + Vector3(0, 0.42 + height, 0), Vector3(1.2, 0.25, 1.2), _vary(STONE_DARK))
	for i in 3:
		var moss := base + Vector3(_rng.randf_range(-0.8, 0.8), 0.05, _rng.randf_range(-0.8, 0.8))
		_put(PropFactory.blob_lite(i), moss, Vector3(0.35, 0.12, 0.3), _vary(MOSS), _rng.randf() * TAU, false)
	_add_obstacle(base, 0.8)


func _add_rock_cluster(center: Vector3, size: float) -> void:
	_contact_shadow(center, 1.9 * size)
	_put(PropFactory.blob_lite(_rng.randi() % 4, 0.2), center + Vector3(0, size * 0.35, 0), Vector3(size, size * 0.8, size * 0.9), _vary(STONE_DARK, 0.05), _rng.randf() * TAU)
	for i in 3:
		var offset := Vector3(_rng.randf_range(-1.3, 1.3), 0, _rng.randf_range(-1.3, 1.3)) * size
		var small := size * _rng.randf_range(0.3, 0.5)
		# v0.80.0: las piedras pequeñas sin contorno (la grande lo lleva): media Plaza menos.
		_put(PropFactory.blob_lite(_rng.randi() % 4, 0.2), center + offset + Vector3(0, small * 0.3, 0), Vector3(small, small * 0.7, small), _vary(STONE, 0.05), _rng.randf() * TAU, false)
	_add_obstacle(center, size * 0.95)


func _build_shrine() -> void:
	var base := SHRINE_POSITION
	_put(PropFactory.prism_column(2), base + Vector3(0, 0.1, 0), Vector3(2.2, 0.2, 2.2), STONE_DARK)
	_put(PropFactory.prism_column(1), base + Vector3(0, 0.35, 0), Vector3(1.7, 0.3, 1.7), STONE)
	for i in 3:
		var angle := TAU * i / 3.0 + 0.4
		var pillar := base + Vector3(cos(angle) * 1.4, 0, sin(angle) * 1.4)
		_put(PropFactory.prism_column(i), pillar + Vector3(0, 0.95, 0), Vector3(0.22, 1.3, 0.22), _vary(STONE))
		_put(PropFactory.crystal(), pillar + Vector3(0, 1.75, 0), Vector3(0.12, 0.2, 0.12), HEART, angle, false)
	_crystal = MeshInstance3D.new()
	_crystal.name = "HeartCrystal"
	_crystal.mesh = PropFactory.crystal()
	_crystal.material_override = ToonMaterials.toon(Color(1.0, 0.9, 0.7), 0.6, false, HEART, 2.2)
	_crystal.scale = Vector3(0.6, 1.1, 0.6)
	_crystal.position = base + Vector3(0, 2.3, 0)
	_crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_crystal)
	_crystal.position = Vector3(base.x, 2.3, base.z)
	var glow := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 2.6
	disc.bottom_radius = 2.6
	disc.height = 0.01
	glow.mesh = disc
	glow.material_override = ToonMaterials.unshaded(Color(1.0, 0.8, 0.45, 0.2), true, true)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.position = base + Vector3(0, 0.52, 0)
	add_child(glow)
	var sparkles := _make_particles(18, 3.0, Color(1.5, 1.25, 0.7), 0.05)
	sparkles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparkles.emission_sphere_radius = 1.2
	sparkles.position = base + Vector3(0, 1.8, 0)
	sparkles.gravity = Vector3(0, 0.25, 0)
	add_child(sparkles)
	_add_obstacle(base, 2.0)


func _build_forge() -> void:
	var base := FORGE_POSITION
	# Suelo de losas del taller.
	_put(PropFactory.flagstone(), base + Vector3(0.2, 0.04, -0.2), Vector3(2.6, 0.08, 2.2), _vary(STONE_DARK, 0.03), 0.3, false)
	# Horno: cuerpo de piedra, boca encendida mirando a la cámara y chimenea.
	var furnace := base + Vector3(-0.9, 0, -1.0)
	_put(PropFactory.box(), furnace + Vector3(0, 0.12, 0), Vector3(1.9, 0.24, 1.5), STONE_DARK)
	_put(PropFactory.box(), furnace + Vector3(0, 0.85, 0), Vector3(1.5, 1.3, 1.15), Color(0.62, 0.42, 0.36))
	_put(PropFactory.box(), furnace + Vector3(0, 1.56, 0), Vector3(1.65, 0.14, 1.3), STONE_DARK)
	_put(PropFactory.prism_column(2), furnace + Vector3(0.3, 2.0, -0.15), Vector3(0.38, 1.3, 0.38), _vary(STONE_DARK))
	var mouth := MeshInstance3D.new()
	mouth.name = "ForgeFire"
	mouth.mesh = PropFactory.box()
	mouth.material_override = ToonMaterials.unshaded(Color(1.0, 0.62, 0.2), false, false)
	mouth.scale = Vector3(0.75, 0.5, 0.08)
	mouth.position = furnace + Vector3(0, 0.62, 0.58)
	mouth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mouth)
	var light := OmniLight3D.new()
	light.light_color = EMBER
	light.light_energy = 0.9
	light.omni_range = 3.2
	light.position = furnace + Vector3(0.6, 0.8, 1.5)
	add_child(light)
	var sparks := _make_particles(14, 1.4, Color(1.6, 0.8, 0.3), 0.05)
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 0.2
	sparks.position = furnace + Vector3(0.3, 2.7, -0.15)
	sparks.gravity = Vector3(0, 0.8, 0)
	add_child(sparks)
	# Yunque sobre un tocón, delante del horno.
	var anvil := base + Vector3(0.4, 0, 0.5)
	_put(PropFactory.trunk(), anvil + Vector3(0, 0.25, 0), Vector3(0.45, 0.5, 0.45), WOOD)
	_put(PropFactory.box(), anvil + Vector3(0, 0.62, 0), Vector3(0.32, 0.25, 0.26), IRON)
	_put(PropFactory.box(), anvil + Vector3(0, 0.82, 0), Vector3(0.85, 0.16, 0.34), IRON.lightened(0.15), 0.25)
	_put(PropFactory.cone(), anvil + Vector3(0.52, 0.82, 0.13), Vector3(0.12, 0.3, 0.12), IRON.lightened(0.15), 0.25, true, Vector3(0, 0, -PI * 0.5))
	_add_obstacle(furnace, 1.0)
	_add_obstacle(anvil, 0.45, 1.0)
	# Bram (v0.79.0): fuera del tejadillo, a la derecha del yunque y de cara a la cámara
	# y a la plaza. Antes estaba detrás del yunque, bajo el techo, y desde arriba no se veía.
	bram_model = BramModel.new()
	bram_model.name = "Bram"
	bram_model.position = base + Vector3(1.75, 0, 1.35)
	bram_model.rotation.y = -0.35
	bram_model.scale = Vector3.ONE * 1.3
	add_child(bram_model)
	_add_obstacle(bram_model.position, 0.55, 1.8)
	forge = Interactable.new()
	forge.name = "Forge"
	forge.prompt = "Hablar con Bram"
	forge.kind = Interactable.Kind.FORGE
	forge.radius = 2.6
	forge.position = anvil + Vector3(0.6, 0, 0.5)
	add_child(forge)
	var marker := MinimapMarker.new()
	marker.kind = MinimapMarker.Kind.NPC
	marker.pin_to_edge = false
	forge.add_child(marker)


## Botica (v0.62.0): un mostrador de madera con una estantería de frascos rojos (vida) y
## azules (maná), un alambique de cobre y un letrero. v0.79.0: la atiende Malva, la
## boticaria (vende pociones y sus mejoras), y está apartada de la forja, junto al camino
## del este, mirando a la plaza.
const APOTHECARY_POSITION := Vector3(10.6, 0.0, 0.4)
const APOTHECARY_YAW := 0.1
## La boticaria delante de su mostrador.
var apothecary_model: ForestNpcModel
const COPPER := Color(0.86, 0.5, 0.3)


func _build_apothecary() -> void:
	var base := APOTHECARY_POSITION
	var yaw := APOTHECARY_YAW
	var turn := Basis(Vector3.UP, yaw)
	var at := func(local: Vector3) -> Vector3: return base + turn * local
	# Mostrador: tablero, frente y zócalo.
	_put(PropFactory.box(), at.call(Vector3(0, 0.5, 0.2)), Vector3(2.2, 1.0, 0.7), _vary(WOOD.darkened(0.15)), yaw)
	_put(PropFactory.box(), at.call(Vector3(0, 1.04, 0.2)), Vector3(2.4, 0.1, 0.85), _vary(WOOD), yaw)
	_put(PropFactory.box(), at.call(Vector3(0, 0.55, 0.57)), Vector3(1.6, 0.5, 0.04), Color(0.55, 0.3, 0.36), yaw, false)
	# Estantería detrás, con dos baldas de frascos.
	_put(PropFactory.box(), at.call(Vector3(0, 1.1, -0.55)), Vector3(2.2, 2.2, 0.32), _vary(WOOD.darkened(0.3)), yaw)
	for shelf: float in [0.95, 1.6]:
		_put(PropFactory.box(), at.call(Vector3(0, shelf, -0.33)), Vector3(2.1, 0.06, 0.3), _vary(WOOD), yaw, false)
		for i in 6:
			var red := (i + int(shelf * 10.0)) % 2 == 0
			var tint := Color(1.0, 0.32, 0.4) if red else Color(0.36, 0.58, 1.0)
			_put(PropFactory.crystal(), at.call(Vector3(-0.85 + i * 0.34, shelf + 0.16, -0.32)), Vector3(0.13, 0.26, 0.13), tint, i * 0.7, false)
	# Frascos sobre el mostrador y el alambique de cobre.
	for spot: Array in [[Vector3(-0.75, 1.2, 0.25), Color(1.0, 0.32, 0.4)], [Vector3(-0.45, 1.2, 0.35), Color(0.36, 0.58, 1.0)], [Vector3(-0.6, 1.18, 0.05), Color(1.0, 0.32, 0.4)]]:
		_put(PropFactory.crystal(), at.call(spot[0]), Vector3(0.16, 0.3, 0.16), spot[1], 0.4, false)
	_put(PropFactory.blob_lite(0, 0.04), at.call(Vector3(0.6, 1.33, 0.15)), Vector3(0.46, 0.4, 0.46), COPPER, 0.0)
	_put(PropFactory.prism_column(1), at.call(Vector3(0.6, 1.62, 0.15)), Vector3(0.08, 0.32, 0.08), COPPER.darkened(0.1), 0.0, false)
	_put(PropFactory.trunk(), at.call(Vector3(0.82, 1.66, 0.15)), Vector3(0.04, 0.5, 0.04), COPPER.darkened(0.1), 0.0, false, Vector3(0, 0, -1.1))
	# Letrero con una gota roja, colgado de un poste.
	_put(PropFactory.prism_column(0), at.call(Vector3(1.35, 1.2, 0.4)), Vector3(0.1, 2.4, 0.1), _vary(WOOD.darkened(0.2)), yaw)
	_put(PropFactory.box(), at.call(Vector3(1.35, 2.15, 0.62)), Vector3(0.7, 0.5, 0.06), _vary(WOOD.lightened(0.1)), yaw, false)
	_put(PropFactory.crystal(), at.call(Vector3(1.35, 2.15, 0.67)), Vector3(0.16, 0.28, 0.05), Color(1.0, 0.32, 0.4), yaw, false)
	_add_obstacle(at.call(Vector3(-0.55, 0, 0.0)), 0.75, 1.1)
	_add_obstacle(at.call(Vector3(0.55, 0, 0.0)), 0.75, 1.1)
	_add_obstacle(at.call(Vector3(1.35, 0, 0.4)), 0.2, 2.4)
	apothecary_model = ForestNpcModel.new(ForestNpcModel.Who.MALVA)
	apothecary_model.name = "Malva"
	apothecary_model.position = at.call(Vector3(0.35, 0, 1.15))
	apothecary_model.rotation.y = yaw - 0.3
	apothecary_model.scale = Vector3.ONE * 1.25
	add_child(apothecary_model)
	_add_obstacle(apothecary_model.position, 0.5, 1.6)
	apothecary = Interactable.new()
	apothecary.name = "Apothecary"
	apothecary.prompt = "Hablar con Malva (botica)"
	apothecary.kind = Interactable.Kind.FORGE
	apothecary.radius = 2.6
	apothecary.position = at.call(Vector3(0.35, 0, 1.9))
	add_child(apothecary)
	var marker := MinimapMarker.new()
	marker.kind = MinimapMarker.Kind.NPC
	marker.pin_to_edge = false
	apothecary.add_child(marker)


## Altar de portales en el lado lejano (es alto), mirando a la plaza.
func _build_portal_altar() -> void:
	portal_altar = PortalAltar.new()
	portal_altar.name = "PortalAltar"
	portal_altar.position = ALTAR_POSITION
	# De cara a la cámara (que mira desde +X+Z), como el del claro.
	portal_altar.rotation.y = PI * 0.25
	add_child(portal_altar)
	_add_obstacle(ALTAR_POSITION, 1.2)
	var facing := Basis(Vector3.UP, PI * 0.25)
	for point in PortalAltar.pylon_points():
		var at := ALTAR_POSITION + facing * point
		_contact_shadow(at, 0.6)
		_add_obstacle(at, 0.4, 2.0)


# --- Lugares importantes de la Plaza (v0.73.0) ---------------------------------------------
# La Plaza se veía como un cruce de caminos: el altar de portales, la forja de Bram y la
# botica quedaban en el borde sin nada que los anunciara. Ahora el centro es una rosa de
# los vientos con faroles, cada sitio tiene su cartel flotante y algo que lo hace notar de
# lejos: el altar sobre un estrado con estandartes y faroles en su camino, la forja con
# tejadillo, humo y su enseña del martillo, y la botica con toldo a rayas y un caldero.

const SIGN_PORTAL := Color(0.55, 0.92, 1.0)
const SIGN_FORGE := Color(1.0, 0.66, 0.32)
const SIGN_POTION := Color(1.0, 0.45, 0.55)
const SIGN_HEART := Color(1.0, 0.85, 0.5)


func _build_landmarks() -> void:
	_build_compass()
	_build_altar_dais()
	_build_forge_extras()
	_build_apothecary_extras()
	_sign(ALTAR_POSITION + Vector3(0, 4.3, 0), "Altar de portales", SIGN_PORTAL)
	_sign(FORGE_POSITION + Vector3(0.0, 3.7, -0.6), "Forja de Bram", SIGN_FORGE)
	_sign(APOTHECARY_POSITION + Vector3(0, 4.3, 0), "Botica de Malva", SIGN_POTION)
	_sign(SHRINE_POSITION + Vector3(0, 3.6, 0), "Corazón de Brilloria", SIGN_HEART)
	_build_lantern_glow()


## Cartel flotante (nombre del sitio), siempre de cara a la cámara.
func _sign(at: Vector3, text: String, color: Color) -> void:
	var label := Label3D.new()
	label.name = "Sign_%s" % text.replace(" ", "_")
	label.text = text
	label.font = UiStyle.font()
	label.font_size = 48
	label.outline_size = 16
	label.modulate = color.lightened(0.15)
	label.outline_modulate = UiStyle.INK
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.014
	label.position = at
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(label)


## Centro: rosa de los vientos de piedra con puntas doradas hacia los tres sitios y cuatro
## faroles entre los caminos.
func _build_compass() -> void:
	var gold := Color(1.0, 0.8, 0.38)
	_put(PropFactory.prism_column(2), Vector3(0, 0.12, 0), Vector3(1.7, 0.08, 1.7), STONE.lightened(0.05), 0.0, false)
	# Ocho tachones dorados en anillo y una losa dorada en medio.
	for i in 8:
		var angle := TAU * i / 8.0
		_put(PropFactory.flagstone(), Vector3(cos(angle) * 1.15, 0.17, sin(angle) * 1.15), Vector3(0.16, 0.04, 0.16), gold, angle, false)
	_put(PropFactory.prism_column(0), Vector3(0, 0.18, 0), Vector3(0.55, 0.04, 0.55), gold, 0.0, false)
	# Faroles entre los caminos (que salen a 17°, 76°, −106° y −135°).
	for angle_deg: float in [46.0, 150.0, -45.0]:
		var angle := deg_to_rad(angle_deg)
		var post := Vector3(cos(angle), 0, sin(angle)) * 3.6
		_lantern(post, 2.0)


## Farol de pie: poste de hierro, caperuza y una luz cálida que brilla sola (las luces
## van todas en una sola malla: _build_lantern_glow).
var _lantern_heads: Array[Vector3] = []


func _lantern(at: Vector3, height: float) -> void:
	_put(PropFactory.box(), at + Vector3(0, 0.08, 0), Vector3(0.36, 0.16, 0.36), STONE_DARK)
	_put(PropFactory.box(), at + Vector3(0, height * 0.5, 0), Vector3(0.1, height, 0.1), IRON)
	_put(PropFactory.box(), at + Vector3(0, height + 0.5, 0), Vector3(0.2, 0.08, 0.2), IRON.lightened(0.1))
	_lantern_heads.append(at + Vector3(0, height + 0.24, 0))
	_add_obstacle(at, 0.25, height)


func _build_lantern_glow() -> void:
	if _lantern_heads.is_empty():
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = PropFactory.box()
	multimesh.instance_count = _lantern_heads.size()
	for i in _lantern_heads.size():
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(0.3, 0.44, 0.3)), _lantern_heads[i]))
	var glow := MultiMeshInstance3D.new()
	glow.name = "LanternGlow"
	glow.multimesh = multimesh
	glow.material_override = ToonMaterials.unshaded(Color(1.0, 0.88, 0.55))
	# v1.0.1: el cristal proyecta sombra; sin él, la del farol queda partida en dos.
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(glow)


## Estrado del altar de portales: dos gradas redondas, cuatro estandartes con el color de
## las regiones y faroles a los lados del camino que llega desde el centro.
func _build_altar_dais() -> void:
	var base := ALTAR_POSITION
	_put(PropFactory.prism_column(2), base + Vector3(0, 0.04, 0), Vector3(4.6, 0.08, 4.6), STONE_DARK, 0.0, false)
	_put(PropFactory.prism_column(2), base + Vector3(0, 0.1, 0), Vector3(3.6, 0.08, 3.6), STONE.darkened(0.05), 0.0, false)
	var facing := Basis(Vector3.UP, PI * 0.25)
	var colors := [Color(0.45, 0.85, 0.4), Color(1.0, 0.78, 0.35), Color(0.55, 0.75, 1.0), Color(0.85, 0.5, 1.0)]
	for i in 4:
		var side := -1.0 if i % 2 == 0 else 1.0
		var row := float(i / 2)
		var pole := base + facing * Vector3(side * (4.1 + row * 0.6), 0, -0.9 - row * 1.2)
		_put(PropFactory.box(), pole + Vector3(0, 1.5, 0), Vector3(0.12, 3.0, 0.12), WOOD.darkened(0.25))
		_put(PropFactory.box(), pole + Vector3(0, 3.02, 0), Vector3(0.9, 0.08, 0.08), WOOD.darkened(0.25), PI * 0.25)
		_put(PropFactory.box(), pole + Vector3(0, 2.25, 0), Vector3(0.78, 1.4, 0.05), colors[i], PI * 0.25)
		_put(PropFactory.crystal(), pole + Vector3(0, 2.1, 0.06), Vector3(0.14, 0.24, 0.04), Color(1.0, 0.95, 0.8), PI * 0.25, false)
		_add_obstacle(pole, 0.2, 3.0)
	# Camino de faroles desde el centro.
	var to_altar := Vector3(base.x, 0, base.z).normalized()
	var across := to_altar.cross(Vector3.UP)
	for t: float in [0.42, 0.68]:
		for side: float in [-1.0, 1.0]:
			_lantern(base * t + across * 1.7 * side, 1.5)


func _build_forge_extras() -> void:
	var base := FORGE_POSITION
	# Tejadillo sobre el horno y el yunque (Bram queda fuera, a la vista).
	var roof_center := base + Vector3(-0.25, 0, -0.35)
	for corner: Vector3 in [Vector3(-1.4, 0, -1.1), Vector3(1.4, 0, -1.1), Vector3(-1.4, 0, 1.1), Vector3(1.4, 0, 1.1)]:
		_put(PropFactory.box(), roof_center + corner + Vector3(0, 1.3, 0), Vector3(0.14, 2.6, 0.14), WOOD.darkened(0.2))
	_put(PropFactory.box(), roof_center + Vector3(0, 2.7, 0), Vector3(3.2, 0.12, 2.6), Color(0.55, 0.32, 0.26), 0.0, true, Vector3(-0.22, 0, 0))
	# La enseña: un martillo de hierro colgado del tejadillo.
	var sign_at := roof_center + Vector3(0.9, 2.15, 1.35)
	_put(PropFactory.box(), sign_at, Vector3(0.9, 0.5, 0.06), WOOD.lightened(0.05), 0.0, false)
	_put(PropFactory.box(), sign_at + Vector3(0, 0, 0.05), Vector3(0.1, 0.36, 0.04), WOOD.darkened(0.3), 0.0, false)
	_put(PropFactory.box(), sign_at + Vector3(0, 0.12, 0.06), Vector3(0.34, 0.14, 0.05), IRON.lightened(0.2), 0.0, false)
	# Un tonel con espadas a un lado.
	var barrel := base + Vector3(-2.3, 0, 0.7)
	_put(PropFactory.trunk(), barrel + Vector3(0, 0.4, 0), Vector3(0.5, 0.8, 0.5), WOOD.darkened(0.1))
	for i in 3:
		_put(PropFactory.box(), barrel + Vector3(-0.15 + i * 0.15, 1.0, 0), Vector3(0.05, 0.8, 0.05), IRON.lightened(0.3), 0.0, false, Vector3(0, 0, -0.15 + i * 0.15))
	_add_obstacle(barrel, 0.35, 1.0)
	# Armero con un escudo y dos hachas, y una piedra de afilar.
	var rack := base + Vector3(1.9, 0, -1.2)
	for side: float in [-0.55, 0.55]:
		_put(PropFactory.box(), rack + Vector3(side, 0.7, 0), Vector3(0.12, 1.4, 0.12), WOOD.darkened(0.15))
	_put(PropFactory.box(), rack + Vector3(0, 1.3, 0), Vector3(1.3, 0.1, 0.12), WOOD.darkened(0.15))
	_put(PropFactory.prism_column(2), rack + Vector3(-0.25, 0.85, 0.1), Vector3(0.36, 0.06, 0.36), Color(0.5, 0.62, 0.85), 0.0, true, Vector3(PI * 0.5, 0, 0))
	_put(PropFactory.prism_column(0), rack + Vector3(-0.25, 0.85, 0.14), Vector3(0.12, 0.03, 0.12), Color(1.0, 0.78, 0.3), 0.0, false, Vector3(PI * 0.5, 0, 0))
	_put(PropFactory.box(), rack + Vector3(0.3, 0.85, 0.06), Vector3(0.06, 0.8, 0.06), WOOD, 0.0, false, Vector3(0, 0, 0.15))
	_put(PropFactory.box(), rack + Vector3(0.38, 1.12, 0.06), Vector3(0.24, 0.18, 0.04), IRON.lightened(0.3), 0.0, false, Vector3(0, 0, 0.15))
	_add_obstacle(rack, 0.6, 1.4)
	var grind := base + Vector3(-0.6, 0, 1.6)
	_put(PropFactory.box(), grind + Vector3(0, 0.3, 0), Vector3(0.7, 0.6, 0.3), WOOD.darkened(0.1))
	_put(PropFactory.prism_column(2), grind + Vector3(0, 0.75, 0), Vector3(0.5, 0.14, 0.5), STONE.darkened(0.1), 0.0, true, Vector3(0, 0, PI * 0.5))
	_add_obstacle(grind, 0.4, 1.0)
	# Humo de la chimenea.
	var smoke := _make_particles(8, 3.0, Color(0.55, 0.55, 0.58, 0.5), 0.22)
	smoke.position = base + Vector3(-0.6, 3.0, -1.15)
	smoke.gravity = Vector3(0.2, 0.7, 0)
	smoke.scale_amount_max = 2.0
	add_child(smoke)


func _build_apothecary_extras() -> void:
	var base := APOTHECARY_POSITION
	var yaw := APOTHECARY_YAW
	var turn := Basis(Vector3.UP, yaw)
	var at := func(local: Vector3) -> Vector3: return base + turn * local
	# Toldo a rayas rojas y crema sobre el mostrador.
	for side: float in [-1.15, 1.15]:
		_put(PropFactory.box(), at.call(Vector3(side, 1.2, 0.75)), Vector3(0.1, 2.4, 0.1), WOOD.darkened(0.2), yaw)
	for i in 6:
		var stripe := Color(0.92, 0.32, 0.38) if i % 2 == 0 else Color(0.98, 0.92, 0.8)
		_put(PropFactory.box(), at.call(Vector3(-1.0 + i * 0.4, 2.42, 0.15)), Vector3(0.4, 0.06, 1.5), stripe, yaw, false, Vector3(0.28, 0, 0))
	# Caldero de cobre sobre tres patas, con un hervor verde.
	var pot: Vector3 = at.call(Vector3(-1.9, 0, 0.5))
	for k in 3:
		var angle := TAU * k / 3.0
		_put(PropFactory.box(), pot + Vector3(cos(angle) * 0.32, 0.3, sin(angle) * 0.32), Vector3(0.06, 0.6, 0.06), IRON, 0.0, false, Vector3(0, 0, 0.2))
	_put(PropFactory.blob_lite(1, 0.04), pot + Vector3(0, 0.55, 0), Vector3(0.62, 0.42, 0.62), COPPER.darkened(0.15))
	_put(PropFactory.prism_column(2), pot + Vector3(0, 0.74, 0), Vector3(0.46, 0.04, 0.46), Color(0.45, 1.0, 0.5), 0.0, false)
	var bubbles := _make_particles(6, 1.2, Color(0.6, 1.4, 0.6), 0.07)
	bubbles.position = pot + Vector3(0, 0.8, 0)
	bubbles.gravity = Vector3(0, 0.9, 0)
	add_child(bubbles)
	_add_obstacle(pot, 0.45, 1.0)


## Campo de entrenamiento: suelo de tierra batida, balas de paja y un armero. Sólo
## muñecos para probar combos y daño (los pone main.gd); aquí no salen enemigos.
func _build_training() -> void:
	for point in TRAINING_DUMMIES:
		_put(PropFactory.flagstone(), point + Vector3(0, 0.03, 0), Vector3(0.75, 0.05, 0.75), _vary(Color(0.74, 0.62, 0.46), 0.04), _rng.randf() * TAU, false)
		# (Sin colisión propia: el muñeco ya la tiene. Sólo para que nada aparezca encima.)
		obstacles.append({"position": point, "radius": 0.7})
	for at: Vector3 in [Vector3(-11.8, 0, -2.4), Vector3(-7.0, 0, -5.8)]:
		var yaw := _rng.randf() * TAU
		_put(PropFactory.blob_lite(3, 0.06), at + Vector3(0, 0.32, 0), Vector3(0.62, 0.36, 0.44), Color(0.93, 0.78, 0.42), yaw)
		_put(PropFactory.box(), at + Vector3(0, 0.33, 0), Vector3(0.06, 0.74, 0.92), Color(0.55, 0.4, 0.28), yaw, false)
		_add_obstacle(at, 0.55, 1.0)
	# Armero: dos postes y un travesaño con mangos.
	var rack := Vector3(-11.6, 0, -6.2)
	for side: float in [-0.6, 0.6]:
		_put(PropFactory.box(), rack + Vector3(side, 0.55, 0), Vector3(0.12, 1.1, 0.12), WOOD)
	_put(PropFactory.box(), rack + Vector3(0, 0.95, 0), Vector3(1.4, 0.08, 0.1), WOOD)
	for i in 3:
		_put(PropFactory.box(), rack + Vector3(-0.35 + i * 0.35, 0.55, 0.08), Vector3(0.05, 0.9, 0.05), IRON.lightened(0.2), 0.0, true, Vector3(0, 0, 0.12))
	_add_obstacle(rack, 0.7, 1.2)


func _add_pine(position_: Vector3, size: float) -> void:
	_contact_shadow(position_, 1.1 * size)
	_put(PropFactory.trunk(), position_ + Vector3(0, 0.45 * size, 0), Vector3(0.22, 0.9, 0.22) * size, _vary(WOOD))
	_foliage = true
	var color := _vary(PINE, 0.05)
	var tiers := [[1.25, 1.3, 1.25], [0.98, 1.1, 2.0], [0.68, 0.95, 2.7]]
	for tier: Array in tiers:
		var radius: float = tier[0] * size
		var height: float = tier[1] * size
		_put(PropFactory.cone(10), position_ + Vector3(0, tier[2] * size, 0), Vector3(radius, height, radius), color, _rng.randf() * TAU)
		color = color.lightened(0.06)
	_foliage = false


func _add_round_tree(position_: Vector3, size: float) -> void:
	_contact_shadow(position_, 0.95 * size)
	_put(PropFactory.trunk(), position_ + Vector3(0, 0.6 * size, 0), Vector3(0.2, 1.2, 0.2) * size, _vary(WOOD))
	_foliage = true
	var color := AUTUMN if _rng.randf() < 0.18 else LEAF
	color = _vary(color, 0.05)
	_put(PropFactory.blob_lite(_rng.randi() % 4), position_ + Vector3(0, 1.75 * size, 0), Vector3(1.05, 0.9, 1.05) * size, color, _rng.randf() * TAU)
	_put(PropFactory.blob_lite(_rng.randi() % 4), position_ + Vector3(0.45, 2.35, 0.2) * size, Vector3(0.7, 0.62, 0.7) * size, color.lightened(0.08), _rng.randf() * TAU)
	_foliage = false


## `simple`: una sola bola (la fila de atrás del borde, medio tapada por la de delante:
## la segunda bola no se veía y costaba otros 220 triángulos con su contorno). Sus tiradas
## de `_rng` se hacen igual: el resto del decorado sale en el mismo sitio.
func _add_bush(position_: Vector3, size: float, simple: bool = false) -> void:
	_contact_shadow(position_, 0.85 * size)
	_foliage = true
	var color := _vary(LEAF.darkened(0.1), 0.05)
	var big_variant := _rng.randi() % 4
	var small_variant := _rng.randi() % 4
	_put(PropFactory.blob_lite(big_variant), position_ + Vector3(0, 0.3 * size, 0), Vector3(0.7, 0.5, 0.65) * size, color, _rng.randf() * TAU)
	var small_yaw := _rng.randf() * TAU
	if not simple:
		_put(PropFactory.blob_lite(small_variant), position_ + Vector3(0.35, 0.25, 0.25) * size, Vector3(0.45, 0.38, 0.45) * size, color.lightened(0.07), small_yaw)
	if _rng.randf() < 0.4:
		_put(PropFactory.flower(), position_ + Vector3(0.1, 0.42, 0.1) * size, Vector3.ONE * 1.4, Color(1.0, 0.45, 0.5), _rng.randf() * TAU, false)
	_foliage = false


func _add_rock(position_: Vector3, size: float) -> void:
	_contact_shadow(position_, 1.6 * size)
	_put(PropFactory.blob_lite(_rng.randi() % 4, 0.22), position_ + Vector3(0, size * 0.25, 0), Vector3(size, size * 0.7, size * 0.85), _vary(STONE_DARK, 0.06), _rng.randf() * TAU)


func _build_border_decor() -> void:
	_build_edge_wall()
	var placed: Array[Vector2] = []
	var attempts := int(1400 * decor_density)
	var reach := half_size + 12.0
	for attempt in attempts:
		var point := Vector2(_rng.randf_range(-reach, reach), _rng.randf_range(-reach, reach))
		var outside := maxf(absf(point.x), absf(point.y)) - half_size
		if outside < 0.9 or _path_amount(point.x, point.y) > 0.3:
			continue
		var spacing := 1.5 if outside < 4.0 else 2.1
		var too_close := false
		for other in placed:
			if other.distance_to(point) < spacing:
				too_close = true
				break
		if too_close:
			continue
		placed.append(point)
		var position_ := Vector3(point.x, _ground_height(point.x, point.y), point.y)
		# Cuánto se acerca a la cámara (proyección sobre la diagonal +X+Z).
		var toward_camera := (point.x + point.y) * 0.7071
		var tall_allowed := toward_camera < half_size * 0.55 or outside > 8.0
		var roll := _rng.randf()
		if tall_allowed and roll < 0.72:
			if _rng.randf() < 0.55:
				_add_pine(position_, _rng.randf_range(0.9, 1.5))
			else:
				_add_round_tree(position_, _rng.randf_range(0.9, 1.35))
		elif roll < 0.85:
			_add_bush(position_, _rng.randf_range(0.8, 1.4))
		else:
			_add_rock(position_, _rng.randf_range(0.5, 1.2))


## Hilera continua justo tras el muro invisible (v0.50.3). Antes el borde sólo tenía
## árboles y matas sueltos con huecos, y en los lados de la cámara (+X, +Z) sólo cosas
## bajas: se llegaba al borde y parecía que se podía seguir. Ahora, a lo largo de los
## cuatro lados, rocas y matas pegadas (sin huecos) sobre el talud; en los lados de la
## cámara, rocas bajas que cierran sin tapar al héroe. Usa su propio estado de `_rng` y
## lo devuelve: el resto del decorado sale igual que antes.
func _build_edge_wall() -> void:
	var saved := _rng.state
	_rng.seed = layout_seed * 7919 + 17
	var reach := half_size + 1.0
	for side in 4:
		# Hacia fuera y a lo largo del lado (x, z).
		var normal: Vector2 = [Vector2(0, 1), Vector2(1, 0), Vector2(0, -1), Vector2(-1, 0)][side]
		var tangent := Vector2(normal.y, normal.x)
		var along := -reach
		while along <= reach:
			var point := tangent * along + normal * (half_size + _rng.randf_range(0.5, 1.0))
			var at := Vector3(point.x, _ground_height(point.x, point.y), point.y)
			var near_camera := side < 2
			if near_camera or _rng.randf() < 0.55:
				_add_rock(at, _rng.randf_range(0.75, 1.1))
			else:
				_add_bush(at, _rng.randf_range(1.1, 1.5))
			# Segunda fila, un poco más atrás y desplazada: tapa los huecos.
			var back := point + normal * 1.4 + tangent * EDGE_STEP * 0.5
			var back_at := Vector3(back.x, _ground_height(back.x, back.y), back.y)
			_add_bush(back_at, _rng.randf_range(1.0, 1.4) if near_camera else _rng.randf_range(1.2, 1.7), true)
			along += EDGE_STEP * _rng.randf_range(0.85, 1.1)
	_rng.state = saved


func _build_scatter() -> void:
	var limit := half_size - 0.6
	# v0.73.0: algo menos de hierba suelta para dejar sitio (triángulos) a los faroles,
	# estandartes y toldos de la Plaza.
	for i in int(720 * decor_density):
		var point := Vector3(_rng.randf_range(-limit, limit), 0, _rng.randf_range(-limit, limit))
		if _rng.randf() > PropFactory.meadow(point.x, point.z):
			continue
		if _path_amount(point.x, point.z) > 0.4 or not is_free(point, 0.3):
			continue
		var tint := _vary(GRASS_BLADE, 0.05)
		_put(PropFactory.grass_tuft(), point, Vector3.ONE * _rng.randf_range(0.9, 1.6), tint, _rng.randf() * TAU, false)
	# Borde de los caminos (v0.68.0): una orla de hierba y piedrecitas donde la hierba
	# se encuentra con la arena.
	for i in int(1000 * decor_density):
		var point := Vector3(_rng.randf_range(-limit, limit), 0, _rng.randf_range(-limit, limit))
		var amount := _path_amount(point.x, point.z)
		if amount < 0.3 or amount > 0.44 or not is_free(point, 0.25):
			continue
		if _rng.randf() < 0.65:
			_put(PropFactory.grass_tuft(), point, Vector3.ONE * _rng.randf_range(0.7, 1.15), _vary(GRASS_BLADE, 0.05), _rng.randf() * TAU, false)
		else:
			_put(PropFactory.pebble(_rng.randi() % 4), point + Vector3(0, 0.03, 0), Vector3(0.13, 0.08, 0.12) * _rng.randf_range(0.7, 1.4), _vary(STONE, 0.07), _rng.randf() * TAU, false)
	var flower_colors := [Color(1, 0.95, 0.9), Color(1, 0.85, 0.3), Color(1, 0.5, 0.65), Color(0.6, 0.7, 1.0)]
	# Manchas de flores (v0.70.0): menos y más llenas, con un color principal y otro
	# salpicado, más apretadas en el centro.
	for cluster in int(28 * decor_density):
		var center := Vector3(_rng.randf_range(-limit, limit), 0, _rng.randf_range(-limit, limit))
		var main_color: Color = flower_colors[_rng.randi() % flower_colors.size()]
		var accent: Color = flower_colors[_rng.randi() % flower_colors.size()]
		for i in _rng.randi_range(6, 12):
			var color := accent if _rng.randf() < 0.25 else main_color
			var spread := _rng.randf()
			var angle := _rng.randf() * TAU
			var point := center + Vector3(cos(angle), 0, sin(angle)) * spread * spread * 1.4
			if _path_amount(point.x, point.z) > 0.3 or not is_free(point, 0.2):
				continue
			_put(PropFactory.flower(), point, Vector3.ONE * _rng.randf_range(1.0, 1.4), color, _rng.randf() * TAU, false)
	for i in int(22 * decor_density):
		var point := Vector3(_rng.randf_range(-limit, limit), 0, _rng.randf_range(-limit, limit))
		if point.length() < PLAZA_RADIUS + 0.5 or not is_free(point, 0.5):
			continue
		_put(PropFactory.pebble(_rng.randi() % 4), point + Vector3(0, 0.05, 0), Vector3(0.22, 0.14, 0.2) * _rng.randf_range(0.8, 1.6), _vary(STONE, 0.06), _rng.randf() * TAU, false)
	for i in 10:
		var side := _rng.randf_range(-limit, limit)
		var point := Vector3(side, 0, -limit + _rng.randf_range(0, 1.5)) if i % 2 == 0 else Vector3(-limit + _rng.randf_range(0, 1.5), 0, side)
		if not is_free(point, 0.3):
			continue
		var size := _rng.randf_range(0.7, 1.2)
		_put(PropFactory.trunk(), point + Vector3(0, 0.12 * size, 0), Vector3(0.07, 0.24, 0.07) * size, Color(0.95, 0.9, 0.82), 0.0, false)
		_put(PropFactory.blob_lite(i % 4, 0.05), point + Vector3(0, 0.26 * size, 0), Vector3(0.2, 0.11, 0.2) * size, Color(0.88, 0.25, 0.22), 0.0, false)


# --- Ambiente --------------------------------------------------------------

func _make_particles(amount: int, lifetime: float, color: Color, size: float) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = lifetime
	particles.preprocess = lifetime
	# v1.0.1: mota redonda y suave que mira a la cámara. Eran esferas de cuatro lados, que
	# desde arriba se veían como cuadrados blancos.
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE * size * 3.4
	particles.mesh = mesh
	particles.material_override = ToonMaterials.soft_particle(true)
	particles.color = color
	particles.direction = Vector3.UP
	particles.spread = 180.0
	particles.initial_velocity_min = 0.05
	particles.initial_velocity_max = 0.25
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fade := Curve.new()
	fade.add_point(Vector2(0.0, 0.0))
	fade.add_point(Vector2(0.2, 1.0))
	fade.add_point(Vector2(0.8, 1.0))
	fade.add_point(Vector2(1.0, 0.0))
	particles.scale_amount_curve = fade
	return particles


func _build_ambient_particles() -> void:
	var motes := _make_particles(int(50 * decor_density), 7.0, Color(1.3, 1.15, 0.6), 0.035)
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(half_size, 1.2, half_size)
	motes.position = Vector3(0, 1.4, 0)
	motes.gravity = Vector3(0, 0.04, 0)
	add_child(motes)
	# Hojas que caen de los árboles de alrededor: claras y otoñales, para que se lean sobre la hierba.
	add_child(AmbientDrift.create(AmbientDrift.Kind.LEAVES, int(24 * decor_density), PackedColorArray([LEAF.lightened(0.35), Color(0.95, 0.85, 0.35), AUTUMN, AUTUMN.lightened(0.15), Color(0.9, 0.45, 0.25)])))
