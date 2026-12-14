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
##     legendario del gran secreto, en una grieta al fondo.

const CHASM := Rect2(-9.0, -20.0, 2.0, 40.0)
const ROOT := Color(0.46, 0.36, 0.3)
const GLOW := Color(0.45, 1.0, 0.75)

## Raíces para trepar (abajo) y para bajar (arriba).
var climb_up: Interactable
var climb_down: Interactable


func build() -> void:
	half_size = RegionOne.CAVE_HALF
	_place = RegionOne.CAVE
	_floor = 0
	floor_colors = [Color(0.3, 0.27, 0.25), Color(0.36, 0.32, 0.29), Color(0.26, 0.23, 0.22), Color(0.16, 0.15, 0.16), Color(0.44, 0.4, 0.35), Color(0.5, 0.45, 0.4), Color(0.34, 0.3, 0.27)]
	wall_color = Color(0.38, 0.34, 0.36)
	_begin(53)
	_build_chasm()
	_build_climb()
	_build_deep_wall()
	_build_exit(RegionOne.CAVE_ENTRY, "Salir al bosque", Color(0.55, 1.0, 0.6))
	_build_campfire(&"cave")
	_build_decor()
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


func arrival_point() -> Vector3:
	return RegionOne.CAVE_ENTRY + Vector3(-2.2, 0, -2.2)


## ¿Está el punto en la galería alta? (para el mapa y para decidir por dónde se trepa).
static func is_upper(point: Vector3) -> bool:
	return RegionOne.CAVE_UPPER.has_point(Vector2(point.x, point.z))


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


func _build_climb() -> void:
	# Raíces gruesas que cruzan la sima a la altura de las dos plataformas.
	var low := RegionOne.CAVE_CLIMB_LOW
	var high := RegionOne.CAVE_CLIMB_HIGH
	for k in 3:
		var offset := Vector3(0, 0, -0.6 + k * 0.6)
		_put(PropFactory.trunk(), (low + high) * 0.5 + offset + Vector3(0, 0.25 + k * 0.15, 0), Vector3(0.18, high.distance_to(low) + 0.6, 0.18), _vary(ROOT, 0.04), 0.0, true, Vector3(0, 0, PI * 0.5))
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
	for camp: Dictionary in camp_layout():
		points.append(camp["at"])
	for point in points:
		if Vector2(at.x - point.x, at.z - point.z).length() < distance:
			return false
	return absf(at.z - (RegionOne.CAVE_LOWER.position.y - 0.5)) > 1.2
