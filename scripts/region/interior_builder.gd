class_name InteriorBuilder
extends ArenaBuilder
## Base de los interiores de la región 1 (cueva y templo, docs/REGION1.md): cada uno es
## una carga propia del mismo nodo Arena (main.gd cambia el guion según el lugar).
## Suelo de piedra o tierra (los colores del sombreador del suelo, sin hierba), muros
## altos sólo en los lados lejanos (-X/-Z) y bajos en los cercanos, salida y fogata.
## En interiores no hay waypoint en pantalla (decisión del prompt): el mapa sí funciona.

## Colores del suelo: [base, claro, manchas, borde, camino, centro del camino, orilla].
## Detalle pintado del suelo (v0.94.0, ground.gdshader `floor_detail`): 1 losas, 2 cantos
## y musgo. Y el color de ese musgo.
var floor_detail := 2
var moss_color := Color(0.3, 0.38, 0.28)
var floor_colors: Array[Color] = [Color(0.36, 0.33, 0.32), Color(0.42, 0.39, 0.37), Color(0.3, 0.28, 0.28), Color(0.2, 0.19, 0.2), Color(0.55, 0.52, 0.48), Color(0.6, 0.57, 0.52), Color(0.4, 0.37, 0.34)]
var wall_color := Color(0.42, 0.4, 0.44)
## Salida (al bosque o al piso de abajo).
var exit_door: PortalArch
## Fogatas de este interior {id: RegionCampfire}.
var campfires: Dictionary = {}
## Zonas de espinas {"center", "radius"} (RegionDirector hace el daño).
var thorn_zones: Array[Dictionary] = []
var _place := RegionOne.CAVE
var _floor := 0
## v0.79.0: planta irregular (la cueva): en vez del cuadrado, un recinto de esquinas
## redondeadas con el borde ondulado, cerrado por rocas con colisión. Se activa antes de
## `_begin` (`shaped = true`) y se cierra con `_shape_outline()` antes de `_batch.commit`.
var shaped := false
const OUTLINE_CORNER := 8.0
const OUTLINE_WOBBLE := 2.8
## Lo que la pared no puede tapar: el borde no se ondula cerca (puertas, cofres, fogatas…).
var _outline_keep: PackedVector2Array = PackedVector2Array()
var _outline_noise: FastNoiseLite


func player_start() -> Vector3:
	return arrival_point()


func arrival_point() -> Vector3:
	return Vector3.ZERO


func camp_layout() -> Array:
	return RegionOne.camps_for(_place, _floor)


func secret_spots() -> Dictionary:
	return {}


func training_dummy_points() -> Array[Vector3]:
	return []


func _begin(seed_: int) -> void:
	_rng.seed = seed_
	_noise.seed = seed_
	_noise.frequency = 0.09
	ground_extent = half_size + 10.0
	_body = StaticBody3D.new()
	_body.name = "Collision"
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	_build_ground()
	_build_bounds()
	if not shaped:
		_build_outer_walls()


func _ground_material() -> ShaderMaterial:
	var material := super._ground_material()
	var names := [&"grass_base", &"grass_light", &"grass_patch", &"grass_outer", &"sand", &"sand_center", &"sand_edge"]
	for i in names.size():
		material.set_shader_parameter(names[i], floor_colors[i])
	# v0.94.0: losas o cantos con musgo pintados en el suelo (no en calidad baja).
	if GraphicsSettings.decor_scale() >= 0.75:
		material.set_shader_parameter(&"floor_detail", floor_detail)
		material.set_shader_parameter(&"moss_color", moss_color)
	return material


# --- Planta irregular (v0.79.0) --------------------------------------------------------------

## Distancia al borde del recinto (negativa dentro). Cuadrado = siempre la del cuadrado.
func outline_distance(point: Vector2) -> float:
	var h := half_size - 0.4
	if not shaped:
		return maxf(absf(point.x), absf(point.y)) - h
	var corner := Vector2(h - OUTLINE_CORNER, h - OUTLINE_CORNER)
	var q := Vector2(absf(point.x), absf(point.y)) - corner
	var rounded := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - OUTLINE_CORNER
	return rounded + _wobble(point)


## Cuánto entra la roca en este punto del borde: ruido suave, nada cerca de lo importante.
func _wobble(point: Vector2) -> float:
	if _outline_noise == null:
		_outline_noise = FastNoiseLite.new()
		_outline_noise.seed = 4000 + _floor * 17 + (0 if _place == RegionOne.CAVE else 50)
		_outline_noise.frequency = 0.08
	var amount := (_outline_noise.get_noise_2d(point.x, point.y) * 0.5 + 0.5) * OUTLINE_WOBBLE
	var near := INF
	for keep in _outline_keep:
		near = minf(near, keep.distance_squared_to(point))
	return amount * clampf((sqrt(near) - 3.0) / 4.0, 0.0, 1.0)


## Con planta irregular, fuera del borde no hay sitio (enemigos, botín, saltos).
func is_free(point: Vector3, clearance: float) -> bool:
	if Ground.is_raised(point, clearance):
		return false
	if shaped and not inside_outline(Vector2(point.x, point.z), clearance):
		return false
	return super.is_free(point, clearance)


## Mapa (v0.79.0): suelo dentro del borde, la roca de la pared en una franja y lo de
## fuera oscuro; luego las piezas grandes (crestas, columnas) como roca.
func paint_map(terrain: MapTerrain) -> void:
	terrain.use_palette(MapTerrain.CAVE)
	terrain.paint(func(p: Vector2) -> int:
		var d := outline_distance(p)
		if d < 0.0:
			return MapTerrain.Cell.GROUND
		return MapTerrain.Cell.WALL if d < 3.0 else MapTerrain.Cell.OUT)
	terrain.stamp_obstacles(obstacles)


## ¿Se puede pisar (dentro del recinto)?
func inside_outline(point: Vector2, margin: float = 0.0) -> bool:
	return outline_distance(point) < -margin


## Lo que el borde respeta: cofres, esquirlas, fogatas, campamentos, pasos del cántaro,
## la entrada y todo lo que se puede tocar (Interactable) de este piso.
func _collect_outline_keep() -> void:
	var keep := PackedVector2Array()
	for table: Dictionary in [RegionOne.CHESTS, RegionOne.SHARDS]:
		for id: StringName in RegionOne.here(table, _place, _floor):
			var at: Vector3 = table[id][2]
			keep.append(Vector2(at.x, at.z))
	for camp: Dictionary in RegionOne.camps_for(_place, _floor):
		var at: Vector3 = camp["at"]
		keep.append(Vector2(at.x, at.z))
	for id: StringName in SapSpots.here(_place, _floor):
		for key: String in ["bed", "gate", "inside"]:
			if SapSpots.SPOTS[id].has(key):
				var at: Vector3 = SapSpots.SPOTS[id][key]
				keep.append(Vector2(at.x, at.z))
	# Entradas y subidas de la cueva (aunque su nodo aún no exista).
	if _place == RegionOne.CAVE:
		for at: Vector3 in ([RegionOne.CAVE_ENTRY, RegionOne.CAVE_CLIMB_LOW, RegionOne.CAVE_CLIMB_HIGH] if _floor == 0 else [RegionOne.CAVE_DEPTHS_UP]):
			keep.append(Vector2(at.x, at.z))
	for node in find_children("*", "Interactable", true, false):
		var at := (node as Node3D).global_position if is_inside_tree() else (node as Node3D).position
		keep.append(Vector2(at.x, at.z))
	_outline_keep = keep


## Cierra el recinto por su borde: rocas con colisión en la franja de fuera, altas en los
## lados lejanos (−X/−Z) y bajas en los cercanos (no tapan al héroe), y roca maciza más
## allá hasta el cuadrado (sin colisión: no se llega).
func _shape_outline() -> void:
	_collect_outline_keep()
	var reach := half_size + 1.4
	var step := 1.3
	var count := int(reach * 2.0 / step) + 1
	for i in count:
		for j in count:
			var at := Vector2(-reach + i * step, -reach + j * step)
			at += Vector2(_rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.3, 0.3))
			var d := outline_distance(at)
			if d < 0.2 or d > 4.5:
				continue
			var far := (at.x + at.y) < 0.0
			var spot := Vector3(at.x, 0, at.y)
			if d < 1.8:
				# La franja que cierra el paso: colisión.
				var shape := CollisionShape3D.new()
				var cylinder := CylinderShape3D.new()
				cylinder.radius = 0.95
				cylinder.height = 3.0
				shape.shape = cylinder
				shape.position = spot + Vector3(0, 1.5, 0)
				_body.add_child(shape)
				obstacles.append({"position": spot, "radius": 0.9})
				if far:
					_put(PropFactory.blob_lite(_rng.randi() % 2, 0.24), spot + Vector3(0, 1.1, 0), Vector3(1.25, _rng.randf_range(2.2, 3.2), 1.15), _vary(wall_color, 0.05), _rng.randf() * TAU)
				else:
					_put(PropFactory.blob_lite(_rng.randi() % 2, 0.24), spot + Vector3(0, 0.3, 0), Vector3(1.15, 0.75, 1.05), _vary(wall_color.darkened(0.08), 0.05), _rng.randf() * TAU)
			elif (i + j) % 2 == 0:
				# Roca maciza de relleno (más alta lejos, baja cerca).
				var height := _rng.randf_range(2.6, 3.8) if far else _rng.randf_range(0.6, 1.0)
				_put(PropFactory.blob_lite(_rng.randi() % 2, 0.24), spot + Vector3(0, height * 0.4, 0), Vector3(1.6, height, 1.5), _vary(wall_color.darkened(0.12), 0.05), _rng.randf() * TAU, false)


## Paredes del recinto: roca alta en los lados lejanos y baja en los cercanos.
func _build_outer_walls() -> void:
	var edge := half_size + 0.8
	var step := 1.7
	var count := int(half_size * 2.0 / step) + 2
	for i in count:
		var t := -edge + i * step
		_wall_rock(Vector3(t, 0, -edge - _rng.randf_range(0.0, 0.6)), _rng.randf_range(2.4, 3.4))
		_wall_rock(Vector3(-edge - _rng.randf_range(0.0, 0.6), 0, t), _rng.randf_range(2.4, 3.4))
		_low_rock(Vector3(t, 0, edge + _rng.randf_range(0.0, 0.4)))
		_low_rock(Vector3(edge + _rng.randf_range(0.0, 0.4), 0, t))


func _wall_rock(at: Vector3, height: float) -> void:
	_put(PropFactory.blob(_rng.randi() % 4, 0.24), at + Vector3(0, height * 0.45, 0), Vector3(1.5, height, 1.3), _vary(wall_color, 0.05), _rng.randf() * TAU)


func _low_rock(at: Vector3) -> void:
	_put(PropFactory.blob(_rng.randi() % 4, 0.24), at + Vector3(0, 0.3, 0), Vector3(1.3, 0.7, 1.2), _vary(wall_color.darkened(0.1), 0.05), _rng.randf() * TAU)


## Muro bajo de piedra entre dos puntos (con colisión alta), con huecos opcionales.
## `gaps`: puntos del muro donde se deja una abertura de `gap_width`.
func _low_wall(from: Vector3, to: Vector3, gaps: Array = [], gap_width: float = 2.6, color: Color = Color(0, 0, 0, 0)) -> void:
	var tint := wall_color if color.a == 0.0 else color
	var length := from.distance_to(to)
	var direction := (to - from).normalized()
	var pieces := int(ceil(length / 1.0))
	for i in pieces:
		var at := from + direction * (i + 0.5) * (length / pieces)
		var blocked := false
		for gap: Vector3 in gaps:
			if Vector2(at.x - gap.x, at.z - gap.z).length() < gap_width * 0.5:
				blocked = true
		if blocked:
			continue
		_put(PropFactory.box(), at + Vector3(0, 0.55, 0), Vector3(1.05, 1.1, 0.7), _vary(tint, 0.03), atan2(direction.x, direction.z) + PI * 0.5)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.05, 3.0, 0.8)
		shape.shape = box
		shape.position = at + Vector3(0, 1.5, 0)
		shape.rotation.y = atan2(direction.x, direction.z) + PI * 0.5
		_body.add_child(shape)


func _box_collider(center: Vector3, size: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = center + Vector3(0, size.y * 0.5, 0)
	_body.add_child(shape)
	return shape


## v0.78.0: `style` de Doorway: &"exit_temple", &"exit_cave" o &"stairs_down".
func _build_exit(at: Vector3, prompt: String, color: Color, yaw: float = PI * 0.25, style: StringName = &"exit_temple") -> void:
	exit_door = Doorway.new()
	exit_door.name = "ExitDoor"
	exit_door.position = at
	exit_door.rotation.y = yaw
	add_child(exit_door)
	exit_door.setup(prompt, color, style)
	exit_door.light(false)
	_add_obstacle(at, 1.1)


func _build_campfire(id: StringName) -> void:
	var fire := RegionCampfire.new()
	fire.name = "Campfire_%s" % id
	fire.setup(id)
	fire.indoors = true
	fire.position = RegionOne.waypoint_position(id)
	add_child(fire)
	campfires[id] = fire
	_add_obstacle(fire.position, 1.1)


## Espinas de Penumbra (se cruzan rodando): mismo aspecto que en el exterior.
func _add_thorns(at: Vector3, radius: float) -> void:
	thorn_zones.append({"center": at, "radius": radius})
	var spike := ToonMaterials.toon(Color(0.58, 0.42, 0.72), 0.4)
	var clump := ToonMaterials.toon(Color(0.36, 0.26, 0.44), 0.35, true)
	for i in 12:
		var angle := TAU * i / 12.0
		var spot := at + Vector3(cos(angle), 0, sin(angle)) * radius * (0.3 + 0.6 * float(i % 3) / 2.0)
		var base := MeshInstance3D.new()
		base.mesh = PropFactory.blob(i % 4, 0.25)
		base.material_override = clump
		base.scale = Vector3(0.35, 0.25, 0.35)
		base.position = spot + Vector3(0, 0.12, 0)
		add_child(base)
		var tip := MeshInstance3D.new()
		tip.mesh = PropFactory.cone(5)
		tip.material_override = spike
		tip.scale = Vector3(0.07, 0.5, 0.07)
		tip.position = spot + Vector3(0, 0.4, 0)
		tip.rotation = Vector3(sin(angle) * 0.4, 0, cos(angle) * 0.4)
		add_child(tip)


## Luz cálida de un punto (pocas: móvil). Dentro son la luz de relleno de la sala: no se
## quedan en el 70 % de las luces puntuales del exterior (toon_light, v0.61.0).
func _add_light(at: Vector3, color: Color, energy: float = 1.0, range_: float = 7.0) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy / 0.7
	light.omni_range = range_
	light.position = at
	add_child(light)
	return light


func _path_amount(x: float, z: float) -> float:
	# Interior: casi todo es suelo pisado; el ruido deja manchas.
	return clampf(0.55 + _noise.get_noise_2d(x * 1.3, z * 1.3) * 0.6, 0.0, 1.0)
