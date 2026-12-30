class_name CaveBuilder
extends InteriorBuilder
## Cueva de raíces (región 1, docs/REGION1.md): verticalidad y secretos.
##
## Verticalidad fingida: el héroe y los enemigos viven en el plano y = 0 (player.gd y
## enemy.gd lo fijan), así que la galería alta es una franja del mismo plano rodeada por
## una sima (oscura, sin fondo, con colisión) a la que se sube trepando raíces: un
## fundido y aparece arriba. Su suelo es más claro, tiene borde de acantilado y raíces
## colgando hacia la sima: se lee como un piso superior.
##   - Caverna baja (entrada, fogata, cofre común, rincón con cofre raro y esquirla).
##   - Galería alta (semilla de higuera, esquirla de la cornisa, cofre épico).
##   - Cámara honda tras un paso de espinas (se cruza rodando): esquirla y el cofre
##     legendario del gran secreto, en una grieta al fondo. v0.59.0: y una sima con un
##     semillero (SapSpots.sd_sink): regado con el cántaro, una raíz baja por ella.
##
## Piso 1 (v0.59.0), las Raíces hondas, bajo la sima (`cave_floor` = 1, otra carga):
##   - A (+X+Z): la llegada, con la raíz para subir y la reja del corazón.
##   - B (-X): la sala de las raíces, tras una sima que cruza un puente de raíces
##     (sd_deep_pit). Sala de reto; su semillero (sd_deep_root) trepa por la pared y
##     levanta la reja de A (dos pasos).
##   - C (+X-Z): el corazón de raíz: guardianes, cofre épico y un destello escondido.

const CHASM := Rect2(-9.0, -20.0, 2.0, 40.0)
const ROOT := Color(0.46, 0.36, 0.3)
const GLOW := Color(0.45, 1.0, 0.75)
const VINE_LEAF := Color(0.44, 0.68, 0.38)
## Las raíces que se trepan, más claras que las del decorado: que se vean sobre la sima.
const VINE_ROOT := Color(0.66, 0.46, 0.32)

## Raíces para trepar (abajo) y para bajar (arriba). En las Raíces hondas, `climb_up`
## es la raíz que sube a la cámara honda.
var climb_up: Interactable
var climb_down: Interactable
## Piso: 0 la cueva, 1 las Raíces hondas (lo pone main.gd antes de construir).
var cave_floor := 0
## Pasos del Cántaro de savia de este piso (SapSpots): id → Seedbed y su TempleDoor.
var sap_beds: Dictionary = {}
var sap_gates: Dictionary = {}


func build() -> void:
	# Sala pequeña (v1.0): una sombra por pieza y no por celda (MeshBatcher.shadow_whole).
	_batch.shadow_whole = true
	# v1.0.1: y las del decorado toon, en una sola malla (MeshBatcher.shadow_cell).
	_batch.shadow_cell = 200.0
	half_size = RegionOne.CAVE_HALF
	_place = RegionOne.CAVE
	_floor = cave_floor
	if cave_floor == 1:
		_build_depths()
		return
	floor_colors = [Color(0.3, 0.27, 0.25), Color(0.36, 0.32, 0.29), Color(0.26, 0.23, 0.22), Color(0.16, 0.15, 0.16), Color(0.44, 0.4, 0.35), Color(0.5, 0.45, 0.4), Color(0.34, 0.3, 0.27)]
	moss_color = Color(0.24, 0.33, 0.3)
	wall_color = Color(0.38, 0.34, 0.36)
	shaped = true
	_begin(53)
	_build_chasm()
	_build_climb()
	_build_deep_wall()
	_build_exit(RegionOne.CAVE_ENTRY, "Salir al bosque", Color(0.55, 1.0, 0.6), PI * 0.25, &"exit_cave")
	_build_campfire(&"cave")
	_build_sap_spots()
	# Un repecho de roca pegado a la pared de +Z, con el cofre arriba: se sube por la
	# escalera tallada desde el centro de la caverna y se baja por la rampa de tierra hacia
	# la fogata (que no se sube). v0.85.0; v0.99.0 contra la pared y con talud de roca.
	TerraceBuilder.build(self, ledge(), TerraceBuilder.CAVE)
	_build_decor()
	_shape_outline()
	_batch.commit(self)
	_add_light(Vector3(10, 3.5, 10), Color(1.0, 0.78, 0.5), 0.8, 12.0)
	_add_light(Vector3(-14, 3.0, 0), GLOW, 0.9, 12.0)
	_add_light(Vector3(8, 3.0, -14), GLOW, 0.7, 11.0)
	var motes := _make_particles(int(24 * decor_density), 6.0, Color(0.7, 1.3, 0.9), 0.04)
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(half_size - 2.0, 1.0, half_size - 2.0)
	motes.position = Vector3(0, 1.6, 0)
	motes.gravity = Vector3(0, 0.04, 0)
	add_child(motes)


## El repecho del cofre de la cueva (v0.85.0): sale de la pared de +Z (su fondo se mete en
## la roca del borde). El tobogán es más corto que la escalera: se baja de un resbalón.
static func ledge() -> Terrace:
	return Terrace.make(Rect2(-1.0, 13.2, 6.0, 6.8), 1.3) \
		.add_stairs(Terrace.Side.NORTH, -1.2, 2.0, 2.6) \
		.add_slide(Terrace.Side.EAST, 0.4, 1.8, 1.8)


func arrival_point() -> Vector3:
	if cave_floor == 1:
		return RegionOne.CAVE_DEPTHS_UP + Vector3(-1.8, 0, -1.8)
	return RegionOne.CAVE_ENTRY + Vector3(-2.2, 0, -2.2)


## Semilleros y pasos del cántaro de este piso.
func _build_sap_spots() -> void:
	for id: StringName in SapSpots.here(RegionOne.CAVE, cave_floor):
		var spot: Dictionary = SapSpots.SPOTS[id]
		var door := TempleDoor.new()
		door.name = "Sap_%s" % id
		# La reja del corazón es una reja antigua con sus pilares; el resto, sin marco.
		door.setup(id, spot["kind"], spot["bed"], spot["kind"] != &"grate")
		door.position = spot["gate"]
		door.rotation.y = spot["yaw"]
		add_child(door)
		sap_gates[id] = door
		var bed := Seedbed.new()
		bed.name = "Seedbed_%s" % id
		bed.setup(id, false)
		bed.position = spot["bed"]
		add_child(bed)
		sap_beds[id] = bed


## ¿Está el punto en la galería alta? (para el mapa y para decidir por dónde se trepa).
static func is_upper(point: Vector3) -> bool:
	return RegionOne.CAVE_UPPER.has_point(Vector2(point.x, point.z))


func paint_map(terrain: MapTerrain) -> void:
	super.paint_map(terrain)
	if cave_floor == 0:
		var upper := RegionOne.CAVE_UPPER
		terrain.paint(func(p: Vector2) -> int:
			if not inside_outline(p):
				return -1
			if CHASM.has_point(p):
				return MapTerrain.Cell.VOID
			return MapTerrain.Cell.HIGH if upper.has_point(p) and terrain.cell_at(p) == MapTerrain.Cell.GROUND else -1)


func _build_chasm() -> void:
	var center := Vector3(CHASM.get_center().x, 0, CHASM.get_center().y)
	var void_ := MeshInstance3D.new()
	var plane := BoxMesh.new()
	plane.size = Vector3(CHASM.size.x, 0.05, CHASM.size.y)
	void_.mesh = plane
	void_.material_override = ToonMaterials.unshaded(Color(0.05, 0.04, 0.08))
	void_.position = center + Vector3(0, 0.02, 0)
	void_.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(void_)
	_box_collider(center, Vector3(CHASM.size.x, 3.0, CHASM.size.y))
	# Borde de acantilado de la galería alta (lado oeste de la sima) y rocas del lado bajo.
	for i in 22:
		var z := CHASM.position.y + 1.0 + i * 1.8
		_put(PropFactory.blob(i % 4, 0.22), Vector3(CHASM.position.x - 0.3, 0.35, z), Vector3(0.9, 0.8, 1.2), _vary(wall_color.lightened(0.08), 0.04), _rng.randf() * TAU)
		_put(PropFactory.blob((i + 2) % 4, 0.22), Vector3(CHASM.end.x + 0.25, 0.12, z + 0.6), Vector3(0.7, 0.25, 0.9), _vary(wall_color.darkened(0.08), 0.04), _rng.randf() * TAU, false)
		if i % 3 == 0:
			_put(PropFactory.trunk(), Vector3(CHASM.position.x + 0.4, 0.05, z), Vector3(0.08, 1.4, 0.08), _vary(ROOT, 0.04), 0.0, false, Vector3(0, 0, 1.2))
	# Niebla fría que sube de la sima.
	var mist := _make_particles(int(16 * decor_density), 3.0, Color(0.55, 0.5, 0.7), 0.14)
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(0.7, 0.1, CHASM.size.y * 0.5)
	mist.position = center
	mist.gravity = Vector3(0, 0.25, 0)
	add_child(mist)


## Una raíz de `from` a `to`: tramos de tronco que siguen una curva (sale del suelo,
## se arquea sobre la sima y sube a la pared), adelgazando, con hojas y lianas.
func _vine(from: Vector3, to: Vector3, thickness: float, index: int) -> void:
	var steps := 9
	var points: Array[Vector3] = []
	for i in steps + 1:
		points.append(vine_point(from, to, float(i) / steps, index))
	for i in steps:
		var a := points[i]
		var b := points[i + 1]
		var radius := lerpf(thickness, thickness * 0.55, float(i) / steps)
		_segment(a, b, radius, _vary(VINE_ROOT, 0.05))
		if i % 3 == 1:
			_put(PropFactory.blob((i + index) % 4, 0.2), a, Vector3.ONE * radius * 1.6, _vary(VINE_ROOT.darkened(0.12), 0.04), _rng.randf() * TAU, false)
		if i % 2 == 0:
			var leaf := a.lerp(b, 0.5) + Vector3(0, radius * 0.8, (0.12 if i % 4 == 0 else -0.12))
			_put(PropFactory.blob(i % 4, 0.05), leaf, Vector3(0.24, 0.09, 0.17), _vary(VINE_LEAF, 0.06), _rng.randf() * TAU, false, Vector3(0.3, 0, 0.2))
		# Lianas que cuelgan sobre la sima.
		if i >= 3 and i <= 6 and (i + index) % 2 == 0:
			var hang := _rng.randf_range(0.5, 0.95)
			_segment(a, a + Vector3(0.03, -hang, 0.04), 0.035, _vary(VINE_LEAF.darkened(0.15), 0.05), false)
			_put(PropFactory.blob(0, 0.05), a + Vector3(0.03, -hang, 0.04), Vector3(0.07, 0.09, 0.07), _vary(VINE_LEAF, 0.06), 0.0, false)


## Punto de la raíz `index` en `t` (0 abajo, 1 arriba). El héroe trepa por la
## misma curva (RegionDirector._climb), así que pisa la raíz que se ve.
static func vine_point(from: Vector3, to: Vector3, t: float, index: int) -> Vector3:
	var point := from.lerp(to, t)
	point.y = lerpf(0.1, 1.05, t) + sin(PI * t) * (0.4 + 0.12 * index)
	point.z += sin(t * TAU + index * 1.7) * 0.14
	return point


## Extremos de la raíz central (la que se trepa).
static func climb_vine_ends() -> Array[Vector3]:
	return [RegionOne.CAVE_CLIMB_LOW + Vector3(0.3, 0, 0), RegionOne.CAVE_CLIMB_HIGH + Vector3(-0.2, 0, 0)]


## Tramo de tronco entre dos puntos.
func _segment(a: Vector3, b: Vector3, radius: float, color: Color, shadow: bool = true) -> void:
	var axis := b - a
	var up := axis.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	# Base diestra (x × y = z): si no, las caras quedan del revés y la raíz sale negra.
	var basis := Basis(side * radius, axis * 1.08, side.cross(up).normalized() * radius)
	var mesh := _vine_mesh()
	_batch.add(mesh, ToonMaterials.vertex_colored_sway(_sway_for(mesh), 0.25 if shadow else 0.0, shadow), Transform3D(basis, (a + b) * 0.5), color, shadow)


## Tramo recto (sin estrechar, a diferencia de PropFactory.trunk): así los tramos
## encadenados no dejan juntas a la vista y la raíz no parece una caña de bambú.
static var _vine_cache: Mesh
static func _vine_mesh() -> Mesh:
	if _vine_cache == null:
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 1.0
		cylinder.bottom_radius = 1.0
		cylinder.height = 1.0
		cylinder.radial_segments = 7
		cylinder.rings = 1
		_vine_cache = PropFactory.smooth(cylinder, 0.04, 23)
	return _vine_cache


func _build_climb() -> void:
	# Raíces que cruzan la sima (v0.50.3: antes eran tres cilindros rectos que parecían
	# tuberías). Ahora salen del suelo de la galería baja como una maraña, se arquean
	# sobre la sima y se clavan en la pared de la alta, cada vez más finas, con nudos,
	# hojas y lianas colgando. Todo va al lote de mallas: no cuesta luces ni partículas.
	var low := RegionOne.CAVE_CLIMB_LOW
	var high := RegionOne.CAVE_CLIMB_HIGH
	for k in 3:
		_vine(low + Vector3(0.3, 0, -0.55 + k * 0.55), high + Vector3(-0.2, 0, -0.45 + k * 0.45), 0.27 - k * 0.04, k)
	# Cepellón de raíces a cada lado.
	for end: Vector3 in [low + Vector3(0.5, 0, 0), high + Vector3(-0.4, 0, 0)]:
		for i in 4:
			var angle := TAU * i / 4.0 + 0.4
			_put(PropFactory.blob(i % 4, 0.25), end + Vector3(cos(angle) * 0.45, 0.15, sin(angle) * 0.6), Vector3(0.42, 0.28, 0.36), _vary(VINE_ROOT.darkened(0.15), 0.05), angle)
		_put(PropFactory.grass_tuft(), end + Vector3(0.2, 0, 0.7), Vector3.ONE * 1.1, _vary(VINE_LEAF, 0.05), 0.0, false)
	climb_up = Interactable.new()
	climb_up.name = "ClimbUp"
	climb_up.prompt = "Trepar por las raíces"
	climb_up.glint = true
	climb_up.radius = 2.0
	climb_up.position = low
	add_child(climb_up)
	climb_down = Interactable.new()
	climb_down.name = "ClimbDown"
	climb_down.prompt = "Bajar por las raíces"
	climb_down.glint = true
	climb_down.radius = 2.0
	climb_down.position = high
	add_child(climb_down)
	for spot in [low, high]:
		var marker := MinimapMarker.new()
		marker.kind = MinimapMarker.Kind.POINT_OF_INTEREST
		marker.pin_to_edge = false
		marker.position = spot
		add_child(marker)


## Muro entre la caverna baja y la cámara honda, con el paso de espinas.
func _build_deep_wall() -> void:
	var z := RegionOne.CAVE_LOWER.position.y - 0.5
	var thorns := Vector3(RegionOne.CAVE_THORNS.get_center().x, 0, RegionOne.CAVE_THORNS.get_center().y)
	_low_wall(Vector3(CHASM.end.x, 0, z), Vector3(half_size, 0, z), [Vector3(thorns.x, 0, z)], 3.2)
	_add_thorns(Vector3(thorns.x, 0, z), 1.8)
	# La grieta del gran secreto: rocas que dejan un pasillo estrecho al fondo.
	var secret: Vector3 = RegionOne.CHESTS[&"l_secret"][2]
	for side: float in [-1.0, 1.0]:
		_put(PropFactory.blob(1, 0.22), secret + Vector3(side * 1.8, 0.8, 0.5), Vector3(1.2, 1.8, 1.6), _vary(wall_color, 0.04))
		_add_obstacle(secret + Vector3(side * 1.8, 0, 0.5), 0.9)
	_put(PropFactory.blob(2, 0.22), secret + Vector3(0, 0.5, 3.2), Vector3(2.6, 1.1, 0.9), _vary(wall_color, 0.04))
	_box_collider(secret + Vector3(-0.4, 0, 3.2), Vector3(2.4, 3.0, 0.9))


func _build_decor() -> void:
	# Raíces colgantes, setas que brillan y piedras. Nada alto en los lados cercanos.
	var glow := ToonMaterials.toon(GLOW, 0.4, false, GLOW, 0.9)
	for i in int(70 * decor_density):
		var at := Vector3(_rng.randf_range(-half_size + 1, half_size - 1), 0, _rng.randf_range(-half_size + 1, half_size - 1))
		if CHASM.grow(0.8).has_point(Vector2(at.x, at.z)) or not _clear_of_points(at, 2.4):
			continue
		var roll := _rng.randf()
		if roll < 0.35:
			for k in 3:
				var cap := MeshInstance3D.new()
				cap.mesh = PropFactory.blob(k, 0.05)
				cap.material_override = glow
				cap.scale = Vector3(0.22, 0.12, 0.22) * (1.0 - k * 0.2)
				cap.position = at + Vector3(k * 0.3, 0.18 + k * 0.05, k * 0.2)
				cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(cap)
		elif roll < 0.7:
			_put(PropFactory.blob(_rng.randi() % 4, 0.22), at + Vector3(0, 0.15, 0), Vector3(0.5, 0.35, 0.45) * _rng.randf_range(0.7, 1.4), _vary(wall_color, 0.05), _rng.randf() * TAU, false)
		elif at.x + at.z < 0.0:
			_put(PropFactory.trunk(), at + Vector3(0, 0.6, 0), Vector3(0.12, 1.2, 0.12), _vary(ROOT, 0.04), _rng.randf() * TAU, true, Vector3(_rng.randf_range(-0.4, 0.4), 0, _rng.randf_range(-0.4, 0.4)))


func _clear_of_points(at: Vector3, distance: float) -> bool:
	var points: Array[Vector3] = [RegionOne.CAVE_ENTRY, RegionOne.CAVE_CLIMB_LOW, RegionOne.CAVE_CLIMB_HIGH, RegionOne.waypoint_position(&"cave")]
	for table: Dictionary in [RegionOne.SHARDS, RegionOne.CHESTS, RegionOne.SEEDS]:
		for id: StringName in RegionOne.here(table, RegionOne.CAVE, 0):
			points.append(table[id][2])
	for id: StringName in SapSpots.here(RegionOne.CAVE, 0):
		points.append(SapSpots.SPOTS[id]["bed"])
		points.append(SapSpots.SPOTS[id]["gate"])
	for camp: Dictionary in camp_layout():
		points.append(camp["at"])
	for point in points:
		if Vector2(at.x - point.x, at.z - point.z).length() < distance:
			return false
	return absf(at.z - (RegionOne.CAVE_LOWER.position.y - 0.5)) > 1.2


# --- Raíces hondas (v0.59.0, piso 1) ----------------------------------------------------

const ROOT_HEART_GLOW := Color(0.55, 1.0, 0.5)
const DEEP_ROOT := Color(0.42, 0.32, 0.28)


func _build_depths() -> void:
	floor_colors = [Color(0.31, 0.3, 0.26), Color(0.38, 0.37, 0.31), Color(0.27, 0.26, 0.23), Color(0.17, 0.16, 0.16), Color(0.46, 0.43, 0.36), Color(0.52, 0.49, 0.41), Color(0.36, 0.33, 0.28)]
	moss_color = Color(0.26, 0.34, 0.28)
	wall_color = Color(0.4, 0.37, 0.38)
	shaped = true
	_begin(71)
	# Crestas de roca entre las salas (bajas: no tapan al héroe desde la cámara).
	var pit: Vector3 = SapSpots.SPOTS[&"sd_deep_pit"]["gate"]
	var grate: Vector3 = SapSpots.SPOTS[&"sd_deep_root"]["gate"]
	_rock_ridge(Vector3(0, 0, -half_size), Vector3(0, 0, half_size), [pit], TempleDoor.PIT_SIZE.x)
	_rock_ridge(Vector3(0.8, 0, 0), Vector3(half_size, 0, 0), [grate], TempleDoor.WIDTH + 0.2)
	_build_sap_spots()
	_build_depths_climb()
	_build_root_heart()
	_build_depths_decor()
	_shape_outline()
	_batch.commit(self)
	# Cuatro luces (móvil): la llegada, las dos mitades de la sala de las raíces y el corazón.
	_add_light(Vector3(11, 3.5, 11), Color(1.0, 0.82, 0.58), 1.2, 15.0)
	_add_light(Vector3(-10, 3.5, 9), GLOW, 1.1, 15.0)
	_add_light(Vector3(-10, 3.5, -9), GLOW, 1.0, 14.0)
	_add_light(RegionOne.ROOT_HEART + Vector3(0, 2.6, 0), ROOT_HEART_GLOW, 1.4, 14.0)
	var motes := _make_particles(int(18 * decor_density), 6.0, Color(0.8, 1.4, 0.8), 0.04)
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(half_size - 2.0, 1.0, half_size - 2.0)
	motes.position = Vector3(0, 1.6, 0)
	motes.gravity = Vector3(0, 0.04, 0)
	add_child(motes)


## Cresta de rocas de `from` a `to` con colisión, salvo en los huecos (`gaps`).
func _rock_ridge(from: Vector3, to: Vector3, gaps: Array, gap_width: float) -> void:
	var length := from.distance_to(to)
	var direction := (to - from).normalized()
	var yaw := atan2(direction.x, direction.z)
	var pieces := ceili(length / 1.3)
	var run_start := -1.0
	for i in pieces + 1:
		var t := (float(i) / pieces) * length
		var at := from + direction * t
		var in_gap := false
		for gap: Vector3 in gaps:
			if Vector2(at.x - gap.x, at.z - gap.z).length() < gap_width * 0.5 + 0.45:
				in_gap = true
		if not in_gap and i < pieces:
			_put(PropFactory.blob(_rng.randi() % 4, 0.24), at + Vector3(0, 0.45, 0), Vector3(1.4, _rng.randf_range(0.9, 1.3), 1.2), _vary(wall_color, 0.05), _rng.randf() * TAU)
	# Colisión por tramos entre huecos (justo hasta el borde del hueco).
	var cuts: Array[float] = [0.0]
	for gap: Vector3 in gaps:
		var along := (gap - from).dot(direction)
		cuts.append(along - gap_width * 0.5)
		cuts.append(along + gap_width * 0.5)
	cuts.append(length)
	for k in range(0, cuts.size(), 2):
		var a := cuts[k]
		var b := cuts[k + 1]
		if b - a < 0.1:
			continue
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.2, 3.0, b - a)
		shape.shape = box
		shape.position = from + direction * (a + b) * 0.5 + Vector3(0, 1.5, 0)
		shape.rotation.y = yaw
		_body.add_child(shape)


## La raíz por la que se sube a la cámara honda: baja del techo en espiral.
func _build_depths_climb() -> void:
	var at := RegionOne.CAVE_DEPTHS_UP
	for k in 3:
		var angle := TAU * k / 3.0
		var foot := at + Vector3(cos(angle), 0, sin(angle)) * 0.7
		_segment(foot, at + Vector3(cos(angle + 0.8) * 0.4, 2.2, sin(angle + 0.8) * 0.4), 0.2 - k * 0.03, _vary(VINE_ROOT, 0.05))
		_segment(at + Vector3(cos(angle + 0.8) * 0.4, 2.2, sin(angle + 0.8) * 0.4), at + Vector3(0, 4.5, 0), 0.15 - k * 0.02, _vary(VINE_ROOT, 0.05))
		_put(PropFactory.blob(k, 0.25), foot + Vector3(0, 0.12, 0), Vector3(0.45, 0.25, 0.4), _vary(VINE_ROOT.darkened(0.15), 0.05), angle)
	# Luz de la sima de arriba: un disco claro en el suelo.
	var shaft := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.6
	disc.bottom_radius = 1.6
	disc.height = 0.02
	disc.radial_segments = 16
	shaft.mesh = disc
	shaft.material_override = ToonMaterials.unshaded(Color(0.42, 0.48, 0.4, 1.0))
	shaft.position = at + Vector3(0, 0.02, 0)
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shaft)
	_add_obstacle(at, 0.6)
	climb_up = Interactable.new()
	climb_up.name = "ClimbUp"
	climb_up.prompt = "Trepar a la cámara honda"
	climb_up.glint = true
	climb_up.radius = 2.2
	climb_up.position = at
	add_child(climb_up)
	var marker := MinimapMarker.new()
	marker.kind = MinimapMarker.Kind.POINT_OF_INTEREST
	marker.pin_to_edge = false
	marker.position = at
	add_child(marker)


## El corazón de raíz: un nudo de raíces gruesas alrededor de un fruto de savia que brilla.
func _build_root_heart() -> void:
	var at := RegionOne.ROOT_HEART
	for k in 7:
		var angle := TAU * k / 7.0 + 0.2
		var foot := at + Vector3(cos(angle), 0, sin(angle)) * 2.3
		var knee := at + Vector3(cos(angle + 0.35), 0, sin(angle + 0.35)) * 1.3 + Vector3(0, 1.4 + 0.2 * (k % 3), 0)
		_segment(foot, knee, 0.3 - 0.03 * (k % 3), _vary(DEEP_ROOT, 0.04))
		_segment(knee, at + Vector3(0, 2.9, 0), 0.2, _vary(DEEP_ROOT, 0.04))
		_put(PropFactory.blob(k % 4, 0.25), foot + Vector3(0, 0.15, 0), Vector3(0.6, 0.35, 0.55), _vary(DEEP_ROOT.darkened(0.1), 0.04), angle)
	var fruit := MeshInstance3D.new()
	fruit.name = "HeartFruit"
	fruit.mesh = PropFactory.blob(1, 0.1)
	fruit.material_override = ToonMaterials.toon(ROOT_HEART_GLOW, 0.5, true, ROOT_HEART_GLOW, 1.3, 0.7)
	fruit.scale = Vector3(0.75, 0.9, 0.75)
	fruit.position = at + Vector3(0, 1.6, 0)
	fruit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fruit)
	_add_obstacle(at, 2.0)


func _build_depths_decor() -> void:
	var glow := ToonMaterials.toon(GLOW, 0.4, false, GLOW, 0.9)
	var keep: Array[Vector3] = [RegionOne.CAVE_DEPTHS_UP, RegionOne.ROOT_HEART]
	for id: StringName in SapSpots.here(RegionOne.CAVE, 1):
		keep.append(SapSpots.SPOTS[id]["bed"])
		keep.append(SapSpots.SPOTS[id]["gate"])
	for table: Dictionary in [RegionOne.CHESTS]:
		for id: StringName in RegionOne.here(table, RegionOne.CAVE, 1):
			keep.append(table[id][2])
	for camp: Dictionary in camp_layout():
		keep.append(camp["at"])
	for i in int(60 * decor_density):
		var at := Vector3(_rng.randf_range(-half_size + 1, half_size - 1), 0, _rng.randf_range(-half_size + 1, half_size - 1))
		if absf(at.x) < 1.6 or (at.x > 0.0 and absf(at.z) < 1.6):
			continue
		var clear := true
		for point in keep:
			if Vector2(at.x - point.x, at.z - point.z).length() < (4.0 if point == RegionOne.ROOT_HEART else 2.6):
				clear = false
		if not clear or (RegionOne.CAVE_DEPTHS_B.has_point(Vector2(at.x, at.z)) and Vector2(at.x + 10, at.z).length() < 7.0):
			continue
		var roll := _rng.randf()
		if roll < 0.3:
			# Setas que brillan, al lote (una llamada para todas).
			for k in 3:
				var size := Vector3(0.22, 0.12, 0.22) * (1.0 - k * 0.2)
				_batch.add(PropFactory.blob(k, 0.05), glow, Transform3D(Basis.from_scale(size), at + Vector3(k * 0.3, 0.18 + k * 0.05, k * 0.2)), Color.WHITE, false)
		elif roll < 0.65:
			_put(PropFactory.blob(_rng.randi() % 4, 0.22), at + Vector3(0, 0.15, 0), Vector3(0.5, 0.35, 0.45) * _rng.randf_range(0.7, 1.4), _vary(wall_color, 0.05), _rng.randf() * TAU, false)
		elif at.x + at.z < 0.0:
			_put(PropFactory.trunk(), at + Vector3(0, 0.6, 0), Vector3(0.12, 1.2, 0.12), _vary(DEEP_ROOT, 0.04), _rng.randf() * TAU, true, Vector3(_rng.randf_range(-0.4, 0.4), 0, _rng.randf_range(-0.4, 0.4)))
