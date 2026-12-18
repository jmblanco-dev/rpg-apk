class_name InteriorBuilder
extends ArenaBuilder
## Base de los interiores de la región 1 (cueva y templo, docs/REGION1.md): cada uno es
## una carga propia del mismo nodo Arena (main.gd cambia el guion según el lugar).
## Suelo de piedra o tierra (los colores del sombreador del suelo, sin hierba), muros
## altos sólo en los lados lejanos (-X/-Z) y bajos en los cercanos, salida y fogata.
## En interiores no hay waypoint en pantalla (decisión del prompt): el mapa sí funciona.

## Colores del suelo: [base, claro, manchas, borde, camino, centro del camino, orilla].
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
	_build_outer_walls()


func _ground_material() -> ShaderMaterial:
	var material := super._ground_material()
	var names := [&"grass_base", &"grass_light", &"grass_patch", &"grass_outer", &"sand", &"sand_center", &"sand_edge"]
	for i in names.size():
		material.set_shader_parameter(names[i], floor_colors[i])
	return material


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
