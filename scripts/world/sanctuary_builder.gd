class_name SanctuaryBuilder
extends ClearingBuilder
## El santuario del Cristal de Vida (capítulo 1, docs/STORY.md §6.1 y §9): unas
## ruinas al aire libre en lo hondo del Bosque Esmeralda, apagadas por la Penumbra.
## Tres salas en fila (de cerca de la cámara hacia el fondo), unidas por pasillos:
##
##  1. **Atrio**: dos sellos de piedra que se encienden con el farol; abren la
##     puerta de raíces de Penumbra.
##  2. **Sala del Rey**: el Rey Limo (subjefe). Al caer se abre la segunda puerta.
##  3. **Corazón**: el Ciervo de Ceniza. Cuatro pilares en los que se estrella si
##     esquivas su carga. Al vencerle aparece el Cristal de Vida en su altar.
##
## main.gd decide cuándo se abre cada cosa (según la misión) y lo guarda.

const ENTRY := Vector3(14.5, 0.0, 14.5)
const ATRIUM := Vector3(8.0, 0.0, 8.0)
const KING_HALL := Vector3(-0.5, 0.0, -0.5)
const HEART_ROOM := Vector3(-11.0, 0.0, -11.0)
const ROOMS: Array[Vector3] = [ATRIUM, KING_HALL, HEART_ROOM]
const ROOM_RADII: Array[float] = [4.6, 6.2, 8.2]
const SEALS: Array[Vector3] = [Vector3(5.6, 0.0, 9.9), Vector3(9.9, 0.0, 5.6)]
const ALTAR := Vector3(-14.6, 0.0, -14.6)
const PILLARS: Array[Vector3] = [Vector3(-7.6, 0, -11.8), Vector3(-11.8, 0, -7.6), Vector3(-13.6, 0, -9.4), Vector3(-9.4, 0, -13.6)]
const CORRIDOR_WIDTH := 1.9
const STONE_WALL := Color(0.62, 0.6, 0.64)
const THORN := Color(0.36, 0.26, 0.44)
const LIFE := Color(0.45, 1.0, 0.55)

## Salida al bosque (siempre encendida).
var exit_portal: PortalArch
## Sellos del atrio: se encienden con el farol.
var seals: Array[Interactable] = []
## Cristal de Vida: aparece al vencer al Ciervo.
var crystal: Interactable
var _seal_lit: Array[bool] = [false, false]
var _seal_glows: Array[MeshInstance3D] = []
var _doors: Array[Node3D] = []
var _door_shapes: Array = [[], []]
var _door_open: Array[bool] = [false, false]
var _crystal_node: Node3D
var _crystal_light: OmniLight3D


func build() -> void:
	half_size = 19.0
	ground_extent = 52.0
	layout_seed = 33
	_rng.seed = layout_seed
	_noise.seed = layout_seed
	_noise.frequency = 0.08
	_body = StaticBody3D.new()
	_body.name = "Collision"
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	_build_ground()
	_build_bounds()
	_build_walls()
	_build_exit()
	_build_seals()
	_build_doors()
	_build_heart()
	_build_outside()
	_build_inside_decor()
	_batch.commit(self)
	_blooms = Node3D.new()
	_blooms.visible = false
	add_child(_blooms)
	_gloom = Node3D.new()
	add_child(_gloom)
	_build_ash()
	# Santuario de ceniza: copos que caen y brasas que suben del suelo.
	add_child(AmbientDrift.create(AmbientDrift.Kind.ASH, int(22 * decor_density), PackedColorArray([Color(0.7, 0.68, 0.72), Color(0.55, 0.53, 0.58), Color(0.85, 0.83, 0.86)])))
	add_child(AmbientDrift.create(AmbientDrift.Kind.EMBERS, int(14 * decor_density), PackedColorArray([Color(1.6, 0.7, 0.25), Color(1.4, 0.45, 0.2), Color(1.7, 1.0, 0.4)])))
	# (El claro lo usa al restaurarse; aquí no hay charco de Penumbra.)
	_pool = MeshInstance3D.new()
	_pool.material_override = ToonMaterials.unshaded(Color(0, 0, 0, 0), true).duplicate()
	add_child(_pool)


func player_start() -> Vector3:
	return ENTRY + Vector3(-1.6, 0.0, -1.6)


func boss_point(boss_id: StringName) -> Vector3:
	match boss_id:
		&"slime_king":
			return KING_HALL + Vector3(-2.4, 0.0, -2.4)
		&"ash_stag":
			return HEART_ROOM + Vector3(-2.0, 0.0, -2.0)
	return Vector3.INF


## Sala (0, 1 o 2) en la que está un punto, o -1.
func room_at(point: Vector3) -> int:
	for i in ROOMS.size():
		if Vector2(point.x - ROOMS[i].x, point.z - ROOMS[i].z).length() <= ROOM_RADII[i] - 0.8:
			return i
	return -1


func is_seal_lit(index: int) -> bool:
	return _seal_lit[index]


func seals_lit() -> int:
	return _seal_lit.count(true)


func light_seal(index: int, animated: bool = true) -> void:
	if _seal_lit[index]:
		return
	_seal_lit[index] = true
	seals[index].enabled = false
	var material := _seal_glows[index].material_override as StandardMaterial3D
	var lit := Color(1.4, 1.15, 0.55, 0.95)
	if not animated:
		material.albedo_color = lit
		return
	create_tween().tween_property(material, "albedo_color", lit, 0.6)
	CombatFX.burst(SEALS[index] + Vector3(0, 1.4, 0), Color(1.6, 1.3, 0.6), 18, 3.5, 0.1, 0.7, 0.0, 180.0)


func is_door_open(index: int) -> bool:
	return _door_open[index]


## Se queman las raíces de Penumbra de una puerta (0: atrio → Rey, 1: Rey → Corazón).
func open_door(index: int, animated: bool = true) -> void:
	if _door_open[index]:
		return
	_door_open[index] = true
	for shape: CollisionShape3D in _door_shapes[index]:
		shape.disabled = true
	var door := _doors[index]
	if not animated:
		door.visible = false
		return
	CombatFX.burst(door.position + Vector3(0, 1.0, 0), Color(1.4, 1.2, 0.6), 24, 4.0, 0.12, 0.8, 0.0, 180.0)
	var tween := create_tween()
	tween.tween_property(door, "scale", Vector3(1.2, 0.02, 1.2), 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void: door.visible = false)


## El Cristal de Vida sube de su altar (tras vencer al Ciervo).
func reveal_crystal(animated: bool = true) -> void:
	if _crystal_node.visible:
		return
	_crystal_node.visible = true
	crystal.enabled = true
	if not animated:
		_crystal_light.light_energy = 2.0
		return
	_crystal_node.scale = Vector3(0.01, 0.01, 0.01)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_crystal_node, "scale", Vector3.ONE, 1.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_crystal_light, "light_energy", 2.0, 1.0)
	CombatFX.burst(ALTAR + Vector3(0, 1.8, 0), Color(0.7, 1.6, 0.8), 26, 4.0, 0.12, 0.9, 0.0, 180.0)


## Se lleva el cristal: desaparece del altar.
func take_crystal() -> void:
	crystal.enabled = false
	var tween := create_tween()
	tween.tween_property(_crystal_node, "position:y", 3.5, 0.8).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(_crystal_node, "scale", Vector3(0.2, 0.2, 0.2), 0.8)
	tween.tween_callback(func() -> void: _crystal_node.visible = false)


func _process(delta: float) -> void:
	super._process(delta)
	if _crystal_node and _crystal_node.visible:
		_crystal_node.rotation.y += delta * 0.8


# --- Trazado ------------------------------------------------------------------

## Suelo de losas (camino) dentro de salas y pasillos; fuera, hierba gris.
func _path_amount(x: float, z: float) -> float:
	var point := Vector2(x, z)
	var wobble := _noise.get_noise_2d(x * 4.0, z * 4.0) * 0.3
	var amount := 0.0
	for i in ROOMS.size():
		var d := point.distance_to(Vector2(ROOMS[i].x, ROOMS[i].z))
		amount = maxf(amount, 1.0 - smoothstep(ROOM_RADII[i] - 0.4, ROOM_RADII[i] + 0.3, d + wobble))
	var chain := [ENTRY] + ROOMS
	for i in chain.size() - 1:
		var a: Vector3 = chain[i]
		var b: Vector3 = chain[i + 1]
		var closest := Geometry2D.get_closest_point_to_segment(point, Vector2(a.x, a.z), Vector2(b.x, b.z))
		amount = maxf(amount, 1.0 - smoothstep(CORRIDOR_WIDTH - 0.2, CORRIDOR_WIDTH + 0.4, point.distance_to(closest) + wobble))
	return amount


## ¿Está en un pasillo (entre dos salas o desde la entrada)?
func _in_corridor(point: Vector3, margin: float) -> bool:
	var chain := [ENTRY] + ROOMS
	for i in chain.size() - 1:
		var a: Vector3 = chain[i]
		var b: Vector3 = chain[i + 1]
		var closest := Geometry2D.get_closest_point_to_segment(Vector2(point.x, point.z), Vector2(a.x, a.z), Vector2(b.x, b.z))
		if Vector2(point.x, point.z).distance_to(closest) < CORRIDOR_WIDTH + margin:
			return true
	return false


func _inside(point: Vector3, margin: float) -> bool:
	for i in ROOMS.size():
		if Vector2(point.x - ROOMS[i].x, point.z - ROOMS[i].z).length() < ROOM_RADII[i] + margin:
			return true
	return _in_corridor(point, margin)


# --- Muros ----------------------------------------------------------------------

## Bloques de piedra y raíces alrededor de cada sala y a los lados de los pasillos.
func _build_walls() -> void:
	var spacing := 1.25
	for i in ROOMS.size():
		var radius := ROOM_RADII[i] + 0.7
		var count := int(TAU * radius / spacing)
		for k in count:
			var angle := TAU * k / count
			var point := ROOMS[i] + Vector3(cos(angle), 0, sin(angle)) * radius
			if _in_corridor(point, 0.2):
				continue
			# Del lado de la cámara (+X+Z), muros bajos que no tapan la sala.
			_wall_block(point, angle, cos(angle) + sin(angle) > 0.4)
	var chain := [ENTRY] + ROOMS
	for i in chain.size() - 1:
		var a: Vector3 = chain[i]
		var b: Vector3 = chain[i + 1]
		var along := (b - a).normalized()
		var across := Vector3(-along.z, 0, along.x)
		var length := a.distance_to(b)
		var steps := int(length / spacing)
		for k in steps + 1:
			for side: float in [-1.0, 1.0]:
				var point := a + along * (k * spacing) + across * side * (CORRIDOR_WIDTH + 0.7)
				# Dentro de una sala no (allí ya está su muro); la entrada queda abierta detrás.
				var in_room := false
				for r in ROOMS.size():
					if Vector2(point.x - ROOMS[r].x, point.z - ROOMS[r].z).length() < ROOM_RADII[r] + 0.6:
						in_room = true
				if not in_room:
					_wall_block(point, atan2(along.x, along.z), true)
	# Tras la entrada, un cierre para que no se salga por detrás.
	var behind := ENTRY + Vector3(1.6, 0, 1.6)
	for k in 5:
		var offset := Vector3(1, 0, -1).normalized() * (k - 2) * 1.2
		_wall_block(behind + offset, PI * 0.25, true)


func _wall_block(point: Vector3, yaw: float, low: bool = false) -> void:
	var height := _rng.randf_range(0.7, 1.1) if low else _rng.randf_range(1.6, 2.4)
	if _rng.randf() < 0.75:
		_put(PropFactory.prism_column(_rng.randi() % 3), point + Vector3(0, height * 0.5, 0), Vector3(0.75, height, 0.7), _vary(STONE_WALL, 0.05), yaw + _rng.randf_range(-0.2, 0.2))
		if _rng.randf() < 0.5:
			_put(PropFactory.blob(_rng.randi() % 4, 0.1), point + Vector3(0, height + 0.05, 0), Vector3(0.55, 0.16, 0.5), _vary(MOSS.darkened(0.2), 0.05), yaw, false)
	else:
		# Raíz gruesa enroscada en lugar de piedra.
		_put(PropFactory.blob(_rng.randi() % 4, 0.2), point + Vector3(0, 0.7, 0), Vector3(0.8, 0.9, 0.75), _vary(DEAD_WOOD_DARK, 0.04), yaw)
	_add_obstacle(point, 0.72, 3.0)


# --- Elementos ------------------------------------------------------------------

func _build_exit() -> void:
	exit_portal = PortalArch.new()
	exit_portal.name = "ExitPortal"
	exit_portal.position = ENTRY
	exit_portal.rotation.y = PI * 0.25
	add_child(exit_portal)
	exit_portal.setup("Salir al bosque", FOREST_VEIL)
	exit_portal.light(false)
	_add_obstacle(ENTRY, 1.0)


## Sellos: un pedestal con una piedra gris que se enciende con el farol.
func _build_seals() -> void:
	for i in SEALS.size():
		var base := SEALS[i]
		_put(PropFactory.prism_column(1), base + Vector3(0, 0.12, 0), Vector3(0.75, 0.24, 0.75), _vary(STONE_DARK, 0.04))
		_put(PropFactory.prism_column(2), base + Vector3(0, 0.6, 0), Vector3(0.38, 0.85, 0.38), _vary(STONE_WALL, 0.04), 0.3)
		var glow := MeshInstance3D.new()
		glow.name = "SealGlow%d" % i
		glow.mesh = PropFactory.crystal()
		glow.material_override = ToonMaterials.unshaded(Color(0.6, 0.55, 0.7, 0.9), true, true).duplicate()
		glow.scale = Vector3(0.24, 0.36, 0.24)
		glow.position = base + Vector3(0, 1.35, 0)
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(glow)
		_seal_glows.append(glow)
		_add_obstacle(base, 0.45, 1.4)
		var seal := Interactable.new()
		seal.name = "Seal%d" % i
		seal.prompt = "Encender el sello"
		seal.kind = Interactable.Kind.GENERIC
		seal.radius = 2.2
		seal.enabled = false
		seal.position = base
		add_child(seal)
		var marker := MinimapMarker.new()
		marker.kind = MinimapMarker.Kind.POINT_OF_INTEREST
		marker.pin_to_edge = false
		seal.add_child(marker)
		seals.append(seal)


## Puertas de raíces de Penumbra entre salas (cruzan el pasillo).
func _build_doors() -> void:
	var gates := [[ATRIUM, KING_HALL], [KING_HALL, HEART_ROOM]]
	var thorn := ToonMaterials.toon(THORN, 0.35, true)
	var spike := ToonMaterials.toon(Color(0.58, 0.42, 0.72), 0.4)
	for i in gates.size():
		var a: Vector3 = gates[i][0]
		var b: Vector3 = gates[i][1]
		var along := (b - a).normalized()
		var across := Vector3(-along.z, 0, along.x)
		# A la salida de la primera sala.
		var center := a + along * (ROOM_RADII[ROOMS.find(a)] + 1.0)
		var door := Node3D.new()
		door.name = "Door%d" % i
		door.position = center
		add_child(door)
		for k in 5:
			var offset := across * (-1.6 + k * 0.8)
			var clump := MeshInstance3D.new()
			clump.mesh = PropFactory.blob(k % 4, 0.25)
			clump.material_override = thorn
			clump.position = offset + Vector3(0, 0.55, 0)
			clump.scale = Vector3(0.6, 1.0, 0.55) * _rng.randf_range(0.9, 1.15)
			door.add_child(clump)
			for s in 2:
				var tip := MeshInstance3D.new()
				tip.mesh = PropFactory.cone(5)
				tip.material_override = spike
				tip.position = offset + Vector3(_rng.randf_range(-0.25, 0.25), _rng.randf_range(0.7, 1.3), _rng.randf_range(-0.25, 0.25))
				tip.scale = Vector3(0.06, 0.3, 0.06)
				tip.rotation = Vector3(_rng.randf_range(-1.0, 1.0), 0, _rng.randf_range(-1.0, 1.0))
				door.add_child(tip)
		for k in 3:
			var shape := CollisionShape3D.new()
			var cylinder := CylinderShape3D.new()
			cylinder.radius = 0.9
			cylinder.height = 3.0
			shape.shape = cylinder
			shape.position = center + across * (k - 1) * 1.2 + Vector3(0, 1.5, 0)
			_body.add_child(shape)
			_door_shapes[i].append(shape)
		_doors.append(door)


## Corazón del santuario: cuatro pilares sólidos y el altar del Cristal de Vida.
func _build_heart() -> void:
	for pillar in PILLARS:
		_put(PropFactory.box(), pillar + Vector3(0, 0.15, 0), Vector3(1.5, 0.3, 1.5), _vary(STONE_DARK, 0.04), _rng.randf_range(-0.2, 0.2))
		_put(PropFactory.prism_column(_rng.randi() % 3), pillar + Vector3(0, 1.6, 0), Vector3(0.62, 2.9, 0.62), _vary(STONE_WALL, 0.04))
		_put(PropFactory.blob(_rng.randi() % 4, 0.1), pillar + Vector3(0.3, 0.2, 0.3), Vector3(0.5, 0.18, 0.4), _vary(MOSS.darkened(0.2), 0.05), 0.0, false)
		_add_obstacle(pillar, 0.75, 3.5)
	# Altar: escalones y la base del cristal.
	_put(PropFactory.prism_column(1), ALTAR + Vector3(0, 0.12, 0), Vector3(1.9, 0.24, 1.9), _vary(STONE_DARK, 0.03))
	_put(PropFactory.prism_column(1), ALTAR + Vector3(0, 0.38, 0), Vector3(1.3, 0.3, 1.3), _vary(STONE_WALL, 0.03))
	_add_obstacle(ALTAR, 1.0, 1.0)
	_crystal_node = Node3D.new()
	_crystal_node.name = "LifeCrystal"
	_crystal_node.position = ALTAR + Vector3(0, 1.65, 0)
	_crystal_node.visible = false
	add_child(_crystal_node)
	var gem := MeshInstance3D.new()
	gem.mesh = PropFactory.crystal()
	gem.material_override = ToonMaterials.toon(LIFE, 0.6, true, LIFE, 1.8)
	gem.scale = Vector3(0.45, 0.8, 0.45)
	gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crystal_node.add_child(gem)
	var halo := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.9
	sphere.height = 1.8
	sphere.radial_segments = 12
	sphere.rings = 6
	halo.mesh = sphere
	halo.material_override = ToonMaterials.unshaded(Color(0.5, 1.0, 0.6, 0.16), true, true)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crystal_node.add_child(halo)
	_crystal_light = OmniLight3D.new()
	_crystal_light.light_color = LIFE
	_crystal_light.light_energy = 0.0
	_crystal_light.omni_range = 7.0
	_crystal_light.position = ALTAR + Vector3(0, 2.0, 0)
	add_child(_crystal_light)
	crystal = Interactable.new()
	crystal.name = "Crystal"
	crystal.prompt = "Tomar el Cristal de Vida"
	crystal.kind = Interactable.Kind.GENERIC
	crystal.radius = 2.8
	crystal.enabled = false
	crystal.position = ALTAR + Vector3(1.0, 0, 1.0)
	add_child(crystal)
	var marker := MinimapMarker.new()
	marker.kind = MinimapMarker.Kind.OBJECTIVE
	marker.pin_to_edge = false
	crystal.add_child(marker)


## Fuera de los muros: bosque espeso y seco, rocas.
func _build_outside() -> void:
	var limit := half_size - 0.5
	var placed := 0
	for attempt in 900:
		if placed >= int(110 * decor_density):
			break
		var point := Vector3(_rng.randf_range(-limit, limit), 0, _rng.randf_range(-limit, limit))
		if _inside(point, 1.6):
			continue
		var size := _rng.randf_range(0.8, 1.25)
		# Del lado de la cámara, bajos (no tapan las salas).
		if point.x + point.z > 4.0 and _rng.randf() < 0.7:
			_add_bush(point, _rng.randf_range(1.0, 1.6))
		elif _rng.randf() < 0.6:
			_add_pine(point, size)
		else:
			_add_round_tree(point, size)
		placed += 1


## Losas sueltas, hierba de ceniza y restos de columnas dentro de las salas.
func _build_inside_decor() -> void:
	for i in int(90 * decor_density):
		var point := Vector3(_rng.randf_range(-half_size, half_size), 0, _rng.randf_range(-half_size, half_size))
		if not _inside(point, -0.6) or not is_free(point, 0.4):
			continue
		_put(PropFactory.flagstone(), point + Vector3(0, 0.02, 0), Vector3(0.6, 0.04, 0.6) * _rng.randf_range(0.7, 1.2), _vary(STONE, 0.05), _rng.randf() * TAU, false)
	for i in int(160 * decor_density):
		var point := Vector3(_rng.randf_range(-half_size, half_size), 0, _rng.randf_range(-half_size, half_size))
		if not is_free(point, 0.3):
			continue
		_put(PropFactory.grass_tuft(), point, Vector3.ONE * _rng.randf_range(0.8, 1.3), _vary(ASH_GRASS, 0.04), _rng.randf() * TAU, false)
