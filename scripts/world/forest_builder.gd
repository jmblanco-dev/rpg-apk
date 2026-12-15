class_name ForestBuilder
extends ClearingBuilder
## Región 1 — Bosque sin color, el exterior (prompt 4, docs/REGION1.md). Rehecho
## desde cero: sustituye al Bosque Esmeralda de las tres hogueras.
##
## Un mapa continuo con cuatro subzonas y dos puertas a interiores (RegionOne guarda
## todas las posiciones):
##   - Aldea de Rama (base): la Abuela Rama, Sefi, chozas, la piedra de los sets y el
##     altar de portales (fogata que también lleva a la Plaza). Cerca del portal.
##   - Bosque marchito (centro): arboledas secas, la tercera higuera y sus focos de
##     Penumbra, y el recinto de espinas (se cruza rodando).
##   - Cascada gris (norte): acantilado, cascada, estanque y el puzzle de las
##     compuertas; al resolverlo el estanque se vacía y se abre el hueco tras la cascada.
##   - Claro de la higuera (oeste): la primera higuera.
##   - Puertas: la cueva de raíces (acantilado del oeste) y el templo (esquina del
##     noroeste, sellado por raíces hasta despertar las tres higueras).
## Lo alto (acantilados, cascada, templo) va en los lados lejanos (-X/-Z).
##
## Color: cada higuera despierta abre un foco de color (restore_spots 0–2); el cristal,
## al volver, el cuarto y quita la Penumbra (restore_forest).
## Lo que depende de la partida (esquirlas, cofres, semillas, focos, alimañas) lo pone
## RegionDirector; aquí sólo se reserva su sitio para que no caiga decorado encima.

const GROUND_EXTENT := 54.0
const FIG_TIME := 3.2
const HUT_WALL := Color(0.66, 0.52, 0.38)
const HUT_ROOF := Color(0.5, 0.42, 0.4)
const CLIFF := Color(0.55, 0.54, 0.58)
const WATER_GRAY := Color(0.62, 0.66, 0.72, 0.75)
const WATER_LIVE := Color(0.45, 0.72, 0.95, 0.8)
## Agua animada (v0.50.3): un solo material para estanque, canal y cascada.
const WATER_SHADER := preload("res://shaders/water.gdshader")
enum Water { POOL, CHANNEL, FALL }
static var _water_material: ShaderMaterial
const HEART_VEIL := Color(1.0, 0.86, 0.45)
## Caminos [inicio, fin] en XZ entre subzonas.
const PATHS_R1: Array = [
	[Vector2(29, 27), Vector2(22, 21)],
	[Vector2(22, 21), Vector2(4, 6)],
	[Vector2(4, 6), Vector2(-20, 13)],
	[Vector2(-20, 13), Vector2(-28, 7)],
	[Vector2(-24, 10), Vector2(-31, -13)],
	[Vector2(2, 3), Vector2(13, -22)],
	[Vector2(13, -22), Vector2(19, -23)],
	[Vector2(13, -22), Vector2(-2, -24)],
	[Vector2(0, 0), Vector2(-8, -8)],
	[Vector2(-8, -8), Vector2(-23, -30)],
	[Vector2(-3, -24), Vector2(-14, -27)],
	[Vector2(8, -3), Vector2(16, -8)],
	# v0.50.3: más caminos. Antes casi todo colgaba del Bosque marchito; ahora hay un
	# camino del este (aldea → cascada), un rodeo por el sur (higuera → aldea) y otro
	# del oeste (cueva → templo). No pasan por puzzles ni espinos.
	[Vector2(22, 21), Vector2(30, 6)],
	[Vector2(30, 6), Vector2(25, -10)],
	[Vector2(25, -10), Vector2(19, -21)],
	[Vector2(-20, 13), Vector2(-11, 27)],
	[Vector2(-11, 27), Vector2(8, 28)],
	[Vector2(8, 28), Vector2(17, 24)],
	[Vector2(-31, -13), Vector2(-27, -25)],
	[Vector2(-27, -25), Vector2(-23, -30)],
]

## Portal de vuelta a la Plaza (siempre encendido).
var exit_portal: PortalArch
var rama: Interactable
var rama_model: RamaModel
var sefi: Interactable
var sefi_model: ForestNpcModel
var set_stone: Interactable
## Fogatas de este mapa {id: RegionCampfire} (las enciende RegionDirector).
var campfires: Dictionary = {}
var figs: Array[FigTree] = []
var cave_door: PortalArch
var temple_door: PortalArch
var _temple_seal: Node3D
var _temple_seal_shapes: Array[CollisionShape3D] = []
## Puzzle de la cascada: una palanca por compuerta.
var levers: Array[Interactable] = []
var _lever_arms: Array[Node3D] = []
var _gates: Array[Node3D] = []
## Tramos de agua por los que corre el canal: [0] fuente→c1, [1] c1→c2, [2] c2→c3, [3] c3→rueda.
var _channel_water: Array[MeshInstance3D] = []
var _spills: Array[CPUParticles3D] = []
var _wheel: Node3D
var _wheel_spinning := false
var _pond: MeshInstance3D
var _pool_shape: CollisionShape3D
var _curtain: MeshInstance3D
var _curtain_shapes: Array[CollisionShape3D] = []
var _hollow_open := false
var _ambient_fireflies: CPUParticles3D
## Franjas de espinas (zona de habilidad): {"center": Vector3, "radius": float}.
var thorn_zones: Array[Dictionary] = []
var _reserved: Array[Vector3] = []
var _glades: Array[Vector3] = []


func build() -> void:
	half_size = RegionOne.HALF_SIZE
	ground_extent = GROUND_EXTENT
	layout_seed = 31
	_rng.seed = layout_seed
	_noise.seed = layout_seed
	_noise.frequency = 0.05
	_collect_reserved()
	_body = StaticBody3D.new()
	_body.name = "Collision"
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	_build_ground()
	_build_bounds()
	_build_exit()
	_build_village()
	_build_campfires()
	_build_figs()
	_build_cliffs()
	_build_waterfall()
	_build_cave_door()
	_build_temple_door()
	_build_thorn_pocket()
	_build_vermin_nest()
	_build_groves()
	_build_border_decor()
	_build_scatter()
	_batch.commit(self)
	_blooms = Node3D.new()
	_blooms.name = "Blooms"
	_blooms.visible = false
	add_child(_blooms)
	_bloom_batch.commit(_blooms)
	_gloom = Node3D.new()
	add_child(_gloom)
	_build_ash()
	_ambient_fireflies = _make_particles(int(30 * decor_density), 5.0, Color(1.3, 1.45, 0.55), 0.06)
	_ambient_fireflies.name = "LiveFireflies"
	_ambient_fireflies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_ambient_fireflies.emission_box_extents = Vector3(half_size - 3.0, 0.8, half_size - 3.0)
	_ambient_fireflies.position = Vector3(0, 1.4, 0)
	_ambient_fireflies.gravity = Vector3(0, 0.05, 0)
	_ambient_fireflies.emitting = false
	add_child(_ambient_fireflies)


func player_start() -> Vector3:
	return RegionOne.ENTRY


func camp_layout() -> Array:
	return RegionOne.camps_for(RegionOne.FOREST, 0)


func secret_spots() -> Dictionary:
	return {}


func training_dummy_points() -> Array[Vector3]:
	return []


func boss_point(boss_id: StringName) -> Vector3:
	return RegionOne.ROOT_LAIR if boss_id == &"withered_root" else Vector3.INF


# --- Color de la región -----------------------------------------------------------

## La higuera despierta: el color vuelve a su alrededor (color parcial del bosque).
func restore_fig(index: int, animated: bool = true) -> void:
	if index < 0 or index >= figs.size() or figs[index].restored:
		return
	figs[index].restore(animated)
	var center := RegionOne.FIGS[index]
	_spots[index] = Vector4(center.x, 0.0, center.z, 0.0)
	if not animated:
		_set_spot_radius(index, RegionOne.FIG_REACH)
		return
	create_tween().tween_method(func(radius: float) -> void: _set_spot_radius(index, radius), 0.0, RegionOne.FIG_REACH, FIG_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_bloom_moment(center, RegionOne.FIG_REACH, FIG_TIME, 1.0)


## El Cristal de Vida vuelve: el color se extiende desde la Abuela Rama a todo el mapa
## y la Penumbra se va del todo (fin del capítulo).
func restore_forest(animated: bool = true) -> void:
	if restored:
		return
	restored = true
	_ash.emitting = false
	_leaves.set_colors(PackedColorArray(LIVE_LEAVES))
	_ambient_fireflies.emitting = true
	_blooms.visible = true
	_set_water(true)
	_spots[3] = Vector4(RegionOne.RAMA.x, 0.0, RegionOne.RAMA.z, 0.0)
	if not animated:
		_clear_penumbra()
		return
	var tween := create_tween()
	tween.tween_method(func(radius: float) -> void: _set_spot_radius(3, radius), 0.0, 130.0, 5.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(_clear_penumbra)
	CombatFX.burst(RegionOne.RAMA + Vector3(0, 2.5, 0), Color(0.7, 1.6, 0.8), 30, 5.0, 0.14, 1.0, 0.0, 180.0)
	CombatFX.shockwave(RegionOne.RAMA, Color(0.6, 1.0, 0.6, 0.9), 6.0, 0.6)
	_bloom_moment(RegionOne.RAMA, 70.0, 5.0, 1.8)


## La vuelta del color (v0.50.6), para que se note: una onda dorada recorre el suelo
## justo en el borde del color que se abre (mismo ritmo que la mancha de color) y llueven
## pétalos alrededor. Un anillo (el material compartido de los marcadores) y un emisor
## de un solo uso que se borra al acabar.
const BLOOM_GOLD := Color(1.0, 0.84, 0.36, 0.85)
const PETAL_COLORS: Array[Color] = [Color(1.0, 0.78, 0.86), Color(1.0, 0.95, 0.85), Color(1.0, 0.86, 0.5)]
var bloom_count := 0


func _bloom_moment(center: Vector3, reach: float, time: float, strength: float) -> void:
	bloom_count += 1
	var ring := CombatFX.create_ground_marker(0.5, BLOOM_GOLD)
	ring.name = "BloomWave"
	add_child(ring)
	ring.global_position = center + Vector3(0, 0.12, 0)
	var wave := ring.create_tween().set_parallel(true)
	wave.tween_property(ring, "scale", Vector3(reach, 1, reach), time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	wave.tween_method(func(alpha: float) -> void: ring.set_instance_shader_parameter(&"tint", Color(BLOOM_GOLD, alpha)), BLOOM_GOLD.a, 0.0, time * 0.4).set_delay(time * 0.6)
	wave.chain().tween_callback(ring.queue_free)
	var petals := CPUParticles3D.new()
	petals.name = "Petals"
	petals.mesh = CombatFX.particle_mesh()
	petals.material_override = CombatFX.particle_material()
	petals.amount = int(48 * strength)
	petals.lifetime = 3.6
	petals.one_shot = false
	petals.explosiveness = 0.0
	petals.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	petals.emission_sphere_radius = 6.0 * strength
	petals.direction = Vector3(0.3, -1, 0.2)
	petals.spread = 35.0
	petals.initial_velocity_min = 0.3
	petals.initial_velocity_max = 0.9
	petals.gravity = Vector3(0.25, -0.55, 0.1)
	petals.angular_velocity_min = -180.0
	petals.angular_velocity_max = 180.0
	petals.scale_amount_min = 0.13
	petals.scale_amount_max = 0.2
	petals.scale_amount_curve = CombatFX.shrink_curve()
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	gradient.colors = PackedColorArray(PETAL_COLORS)
	petals.color_initial_ramp = gradient
	add_child(petals)
	petals.global_position = center + Vector3(0, 5.0, 0)
	petals.emitting = true
	get_tree().create_timer(time + 1.0).timeout.connect(func() -> void: petals.emitting = false)
	get_tree().create_timer(time + 1.0 + petals.lifetime).timeout.connect(petals.queue_free)


func _clear_penumbra() -> void:
	for material in _tinted:
		material.set_shader_parameter(&"penumbra", 0.0)


# --- Templo y cascada -----------------------------------------------------------------

## Las raíces que sellan el templo se retiran (historia secundaria terminada).
func open_temple(animated: bool = true) -> void:
	if temple_door.lit:
		return
	temple_door.light(animated)
	for shape in _temple_seal_shapes:
		shape.disabled = true
	if not animated:
		_temple_seal.visible = false
		return
	CombatFX.burst(RegionOne.TEMPLE_DOOR + Vector3(0, 1.4, 0), Color(0.8, 1.6, 0.7), 26, 4.0, 0.12, 0.8, 0.0, 180.0)
	var tween := create_tween()
	tween.tween_property(_temple_seal, "scale", Vector3(1.2, 0.02, 1.2), 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void: _temple_seal.visible = false)


## Dibuja el agua del canal según el puzzle: corre hasta la primera compuerta cerrada y
## allí se derrama. Las palancas muestran su posición.
func show_sluice(puzzle: RegionPuzzles.SluicePuzzle, animated: bool = true) -> void:
	var reach := puzzle.reach()
	for i in _channel_water.size():
		var on := i <= reach
		var water := _channel_water[i]
		if animated and on != water.visible:
			water.visible = true
			water.scale.x = 0.02 if on else 1.0
			create_tween().tween_property(water, "scale:x", 1.0 if on else 0.02, 0.5).finished.connect(func() -> void: water.visible = on)
		else:
			water.visible = on
	for i in _spills.size():
		_spills[i].emitting = i == reach and not puzzle.is_solved()
	for i in _gates.size():
		var target := 1.1 if puzzle.open[i] else 0.0
		if animated:
			create_tween().tween_property(_gates[i], "position:y", target, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			_gates[i].position.y = target
	for i in _lever_arms.size():
		_lever_arms[i].rotation.z = -0.6 if i < puzzle.LEVERS.size() and puzzle.open[puzzle.LEVERS[i][0]] else 0.6


## El molino gira, el estanque se vacía y la cortina de agua se abre: se puede pasar al
## hueco tras la cascada.
func open_hollow(animated: bool = true) -> void:
	if _hollow_open:
		return
	_hollow_open = true
	_wheel_spinning = true
	for lever in levers:
		lever.enabled = false
	_pool_shape.disabled = true
	for shape in _curtain_shapes:
		shape.disabled = true
	for spill in _spills:
		spill.emitting = false
	var pond_tint: Color = _pond.get_instance_shader_parameter(&"tint")
	if not animated:
		_pond.scale = Vector3(0.15, 1, 0.15)
		_pond.set_instance_shader_parameter(&"radius", RegionOne.POOL_RADIUS * 0.15)
		_pond.set_instance_shader_parameter(&"tint", Color(pond_tint, 0.35))
		_curtain.scale.x = 0.25
		return
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_pond, "scale", Vector3(0.15, 1, 0.15), 2.4).set_trans(Tween.TRANS_QUAD)
	tween.tween_method(func(k: float) -> void:
		_pond.set_instance_shader_parameter(&"radius", RegionOne.POOL_RADIUS * lerpf(1.0, 0.15, k))
		_pond.set_instance_shader_parameter(&"tint", Color(pond_tint, lerpf(pond_tint.a, 0.35, k))), 0.0, 1.0, 2.4)
	tween.tween_property(_curtain, "scale:x", 0.25, 2.0).set_delay(0.6)
	CombatFX.burst(RegionOne.WATERFALL + Vector3(0, 2.0, 1.0), Color(0.8, 1.2, 1.6), 30, 5.0, 0.12, 0.9, -4.0, 120.0)


func _process(delta: float) -> void:
	if _wheel_spinning and _wheel:
		_wheel.rotation.x += delta * 1.6


# --- Trazado ------------------------------------------------------------------------

func _collect_reserved() -> void:
	_glades = []
	for id: StringName in RegionOne.ZONES:
		_glades.append(RegionOne.ZONES[id][1])
	for id: StringName in RegionOne.WAYPOINTS:
		if RegionOne.WAYPOINTS[id][0] == RegionOne.FOREST:
			_glades.append(RegionOne.WAYPOINTS[id][1])
	_glades.append_array(RegionOne.FIGS)
	_glades.append(RegionOne.ROOT_LAIR)
	_reserved = []
	for table: Dictionary in [RegionOne.SHARDS, RegionOne.CHESTS, RegionOne.SEEDS]:
		for id: StringName in RegionOne.here(table, RegionOne.FOREST, 0):
			_reserved.append(table[id][2])
	_reserved.append_array(RegionOne.CORRUPTION)
	_reserved.append(RegionOne.ROOT_LAIR)
	_reserved.append_array(RegionOne.SLUICE_GATES)
	_reserved.append_array([RegionOne.RAMA, RegionOne.SEFI, RegionOne.SET_STONE, RegionOne.VERMIN_NEST, RegionOne.CAVE_DOOR, RegionOne.TEMPLE_DOOR, RegionOne.THORN_POCKET, RegionOne.PLAZA_PORTAL])
	for camp: Dictionary in RegionOne.camps_for(RegionOne.FOREST, 0):
		_reserved.append(camp["at"])


func _path_amount(x: float, z: float) -> float:
	var point := Vector2(x, z)
	var wobble := _noise.get_noise_2d(x * 4.0, z * 4.0) * 0.35
	var amount := 0.0
	for glade in _glades:
		amount = maxf(amount, 1.0 - smoothstep(GLADE_RADIUS - 0.4, GLADE_RADIUS + 0.6, point.distance_to(Vector2(glade.x, glade.z)) + wobble))
	for path: Array in PATHS_R1:
		var closest := Geometry2D.get_closest_point_to_segment(point, path[0], path[1])
		amount = maxf(amount, 1.0 - smoothstep(0.8, 1.5, point.distance_to(closest) + wobble))
	return amount


const GLADE_RADIUS := 3.4


func _near_reserved(point: Vector3, distance: float) -> bool:
	for spot in _reserved:
		if Vector2(point.x - spot.x, point.z - spot.z).length() < distance:
			return true
	return false


# --- Aldea ---------------------------------------------------------------------------

func _build_exit() -> void:
	exit_portal = PortalArch.new()
	exit_portal.name = "ExitPortal"
	exit_portal.position = RegionOne.PLAZA_PORTAL
	exit_portal.rotation.y = PI * 0.25
	add_child(exit_portal)
	exit_portal.setup("Volver a la Plaza", HEART_VEIL)
	exit_portal.light(false)
	_add_obstacle(RegionOne.PLAZA_PORTAL, 1.2)


func _build_village() -> void:
	rama_model = RamaModel.new()
	rama_model.name = "Rama"
	rama_model.position = RegionOne.RAMA
	rama_model.rotation.y = PI * 0.25
	add_child(rama_model)
	_add_obstacle(RegionOne.RAMA, 1.3)
	rama = _talk_spot("RamaTalk", "Hablar con la Abuela Rama", RegionOne.RAMA + Vector3(0.6, 0, 1.6), 3.2)
	sefi_model = ForestNpcModel.new(ForestNpcModel.Who.SEFI)
	sefi_model.name = "Sefi"
	sefi_model.position = RegionOne.SEFI
	sefi_model.rotation.y = PI * 0.25
	add_child(sefi_model)
	_add_obstacle(RegionOne.SEFI, 0.5, 1.6)
	sefi = _talk_spot("SefiTalk", "Hablar con Sefi", RegionOne.SEFI, 2.4)
	# Chozas bajas (la aldea está del lado de la cámara: nada alto).
	for i in RegionOne.VILLAGE_HUTS.size():
		_add_hut(RegionOne.VILLAGE_HUTS[i], 0.4 + i * 1.1)
	# Piedra de los sets: un menhir con tres marcas.
	var stone := RegionOne.SET_STONE
	_put(PropFactory.prism_column(1), stone + Vector3(0, 0.7, 0), Vector3(0.5, 1.4, 0.4), _vary(STONE, 0.04), 0.3)
	for k in 3:
		_put(PropFactory.box(), stone + Vector3(0.16, 0.5 + k * 0.32, 0.18), Vector3(0.18, 0.06, 0.04), Color(0.95, 0.82, 0.4), 0.3, false)
	_add_obstacle(stone, 0.5)
	set_stone = Interactable.new()
	set_stone.name = "SetStone"
	set_stone.prompt = "Piedra de los sets"
	set_stone.radius = 2.2
	set_stone.position = stone
	add_child(set_stone)
	var marker := MinimapMarker.new()
	marker.kind = MinimapMarker.Kind.POINT_OF_INTEREST
	marker.pin_to_edge = false
	set_stone.add_child(marker)
	# Vallas bajas y faroles apagados alrededor de la aldea.
	var center: Vector3 = RegionOne.ZONES[&"village"][1]
	for i in 10:
		var angle := TAU * i / 10.0
		var at := center + Vector3(cos(angle), 0, sin(angle)) * 8.6
		if _path_amount(at.x, at.z) > 0.2 or _near_reserved(at, 2.0):
			continue
		_put(PropFactory.box(), at + Vector3(0, 0.35, 0), Vector3(0.1, 0.7, 0.1), _vary(DEAD_WOOD), angle)
		_put(PropFactory.box(), at + Vector3(0, 0.55, 0), Vector3(0.06, 0.06, 1.2), _vary(DEAD_WOOD_DARK), -angle)


func _add_hut(at: Vector3, yaw: float) -> void:
	_contact_shadow(at, 1.9)
	_put(PropFactory.box(), at + Vector3(0, 0.75, 0), Vector3(2.4, 1.5, 2.0), _vary(HUT_WALL, 0.04), yaw)
	_put(PropFactory.cone(4), at + Vector3(0, 2.0, 0), Vector3(2.2, 1.1, 1.9), _vary(HUT_ROOF, 0.04), yaw + PI * 0.25)
	_put(PropFactory.box(), at + Vector3(sin(yaw) * 1.01, 0.55, cos(yaw) * 1.01), Vector3(0.6, 1.0, 0.05), Color(0.36, 0.27, 0.22), yaw, false)
	_add_obstacle(at, 1.5, 2.2)


func _talk_spot(node_name: String, prompt: String, at: Vector3, radius: float) -> Interactable:
	var spot := Interactable.new()
	spot.name = node_name
	spot.prompt = prompt
	spot.kind = Interactable.Kind.TALK
	spot.radius = radius
	spot.position = at
	add_child(spot)
	var marker := MinimapMarker.new()
	marker.kind = MinimapMarker.Kind.NPC
	marker.pin_to_edge = false
	spot.add_child(marker)
	return spot


func _build_campfires() -> void:
	for id: StringName in RegionOne.WAYPOINTS:
		if RegionOne.waypoint_location(id) != RegionOne.FOREST:
			continue
		var fire := RegionCampfire.new()
		fire.name = "Campfire_%s" % id
		fire.setup(id, id == RegionOne.VILLAGE_WAYPOINT)
		fire.position = RegionOne.waypoint_position(id)
		add_child(fire)
		campfires[id] = fire
		_add_obstacle(fire.position, 1.1)


func _build_figs() -> void:
	for i in RegionOne.FIGS.size():
		var fig := FigTree.new()
		fig.name = "Fig%d" % i
		fig.index = i
		fig.position = RegionOne.FIGS[i]
		fig.rotation.y = PI * 0.25
		add_child(fig)
		figs.append(fig)
		_add_obstacle(RegionOne.FIGS[i], 1.6)


# --- Acantilados, cascada y puertas ------------------------------------------------

## Acantilados en los bordes lejanos (norte y oeste): la cascada, la cueva y el templo
## se apoyan en ellos.
func _build_cliffs() -> void:
	var limit := half_size + 0.6
	for i in 34:
		var x := -limit + i * (limit * 2.0 / 33.0)
		if absf(x - RegionOne.WATERFALL.x) < 4.5:
			continue
		_add_cliff_rock(Vector3(x, 0, -limit - _rng.randf_range(0.0, 1.5)), _rng.randf_range(2.2, 3.4))
	for i in 30:
		var z := -limit + i * (limit * 1.6 / 29.0)
		if absf(z - RegionOne.CAVE_DOOR.z) < 3.0:
			continue
		_add_cliff_rock(Vector3(-limit - _rng.randf_range(0.0, 1.5), 0, z), _rng.randf_range(2.0, 3.2))


func _add_cliff_rock(at: Vector3, size: float) -> void:
	_put(PropFactory.blob(_rng.randi() % 4, 0.24), at + Vector3(0, size * 0.9, 0), Vector3(size, size * 2.0, size * 0.9), _vary(CLIFF, 0.05), _rng.randf() * TAU)


func _build_waterfall() -> void:
	var fall := RegionOne.WATERFALL
	# Acantilado de la cascada, más alto, con el salto de agua en medio.
	for side: float in [-1.0, 1.0]:
		for k in 3:
			_add_cliff_rock(fall + Vector3(side * (3.0 + k * 1.6), 0, -1.6 - k * 0.3), 3.2 - k * 0.3)
	_curtain = MeshInstance3D.new()
	_curtain.name = "Waterfall"
	var sheet := BoxMesh.new()
	sheet.size = Vector3(4.6, 7.0, 0.3)
	_curtain.mesh = sheet
	_set_water_kind(_curtain, Water.FALL)
	_curtain.position = fall + Vector3(0, 3.5, 0.6)
	_curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_curtain)
	var mist := _make_particles(int(18 * decor_density), 1.4, Color(0.85, 0.88, 0.95), 0.12)
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(2.2, 0.2, 0.4)
	mist.position = fall + Vector3(0, 0.4, 1.4)
	mist.gravity = Vector3(0, 0.6, 0)
	add_child(mist)
	# Estanque (obstáculo hasta que se vacía) y cortina que cierra el hueco.
	_pond = MeshInstance3D.new()
	_pond.name = "Pool"
	var disc := CylinderMesh.new()
	disc.top_radius = RegionOne.POOL_RADIUS
	disc.bottom_radius = RegionOne.POOL_RADIUS
	disc.height = 0.02
	disc.radial_segments = 28
	_pond.mesh = disc
	_set_water_kind(_pond, Water.POOL)
	_pond.set_instance_shader_parameter(&"origin", RegionOne.POOL)
	_pond.set_instance_shader_parameter(&"radius", RegionOne.POOL_RADIUS)
	_pond.position = RegionOne.POOL + Vector3(0, 0.04, 0)
	_pond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pond)
	for i in 12:
		var angle := TAU * i / 12.0
		_put(PropFactory.blob(i % 4, 0.2), RegionOne.POOL + Vector3(cos(angle), 0, sin(angle)) * (RegionOne.POOL_RADIUS + 0.3) + Vector3(0, 0.12, 0), Vector3(0.45, 0.25, 0.4), _vary(STONE_DARK, 0.04), angle)
	_pool_shape = _collider(RegionOne.POOL, Vector3(RegionOne.POOL_RADIUS * 1.6, 2, RegionOne.POOL_RADIUS * 1.6))
	# El hueco tras la cascada: rocas a los lados y la cortina por delante.
	var hollow := RegionOne.FALL_HOLLOW
	for side: float in [-1.0, 1.0]:
		_add_cliff_rock(hollow + Vector3(side * 4.6, 0, 0.2), 1.6)
		_collider(hollow + Vector3(side * 4.6, 0, 0.6), Vector3(1.6, 3, 2.6))
	_curtain_shapes.append(_collider(hollow + Vector3(0, 0, 1.4), Vector3(8.0, 3, 0.6)))
	# Canal de piedra: fuente (al pie del acantilado, al este) → 3 compuertas → rueda.
	var source := Vector3(24.0, 0, -36.0)
	var wheel_at := Vector3(4.0, 0, -27.0)
	var order: Array[Vector3] = [source]
	order.append_array(RegionOne.SLUICE_GATES)
	order.append(wheel_at)
	for i in order.size() - 1:
		var a := order[i]
		var b := order[i + 1]
		var mid := (a + b) * 0.5
		var length := a.distance_to(b)
		var yaw := atan2(b.x - a.x, b.z - a.z)
		# Lecho del canal con peces tallados en el último tramo (la pista).
		_put(PropFactory.box(), mid + Vector3(0, 0.03, 0), Vector3(1.1, 0.06, length), _vary(STONE_DARK, 0.03), yaw, false)
		var water := MeshInstance3D.new()
		var strip := BoxMesh.new()
		strip.size = Vector3(length, 0.05, 0.7)
		water.mesh = strip
		_set_water_kind(water, Water.CHANNEL)
		water.set_instance_shader_parameter(&"flow", Vector2(b.x - a.x, b.z - a.z).normalized())
		water.position = mid + Vector3(0, 0.08, 0)
		water.rotation.y = yaw - PI * 0.5
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(water)
		_channel_water.append(water)
		if i == order.size() - 2:
			for k in 3:
				var fish_at := a.lerp(b, 0.25 + 0.25 * k)
				_put(PropFactory.cone(3), fish_at + Vector3(0.75, 0.08, 0), Vector3(0.18, 0.05, 0.32), Color(0.85, 0.78, 0.6), yaw, false)
	# Compuertas (losas que suben y bajan), palancas y derrames.
	var lever_offsets := [Vector3(1.6, 0, 1.0), Vector3(1.6, 0, 1.0), Vector3(1.6, 0, 1.0)]
	for i in RegionOne.SLUICE_GATES.size():
		var at := RegionOne.SLUICE_GATES[i]
		var gate := Node3D.new()
		gate.position = Vector3(0, 0, 0)
		var holder := Node3D.new()
		holder.position = at
		add_child(holder)
		holder.add_child(gate)
		var slab := MeshInstance3D.new()
		var slab_mesh := BoxMesh.new()
		slab_mesh.size = Vector3(1.3, 0.9, 0.22)
		slab.mesh = slab_mesh
		slab.material_override = ToonMaterials.toon(STONE.darkened(0.1), 0.25, true)
		slab.position = Vector3(0, 0.45, 0)
		gate.add_child(slab)
		for side: float in [-1.0, 1.0]:
			_put(PropFactory.prism_column(i % 3), at + Vector3(side * 0.8, 0.8, 0), Vector3(0.22, 1.6, 0.22), _vary(STONE, 0.04))
		_gates.append(gate)
		var spill := _make_particles(16, 0.9, Color(0.8, 0.85, 0.95), 0.09)
		spill.preprocess = 0.0
		spill.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		spill.emission_box_extents = Vector3(0.6, 0.1, 0.2)
		spill.position = at + Vector3(0, 0.5, 0)
		spill.direction = Vector3(1, 1, 0)
		spill.spread = 50.0
		spill.gravity = Vector3(0, -6, 0)
		spill.initial_velocity_min = 1.5
		spill.initial_velocity_max = 2.5
		spill.emitting = false
		add_child(spill)
		_spills.append(spill)
		var lever_at: Vector3 = at + lever_offsets[i]
		_put(PropFactory.blob(i % 4, 0.2), lever_at + Vector3(0, 0.25, 0), Vector3(0.4, 0.4, 0.4), _vary(STONE_DARK, 0.03))
		var arm := Node3D.new()
		arm.position = lever_at + Vector3(0, 0.5, 0)
		add_child(arm)
		var stick := MeshInstance3D.new()
		stick.mesh = PropFactory.trunk()
		stick.material_override = ToonMaterials.toon(DEAD_WOOD, 0.25, true)
		stick.scale = Vector3(0.08, 1.0, 0.08)
		stick.position = Vector3(0, 0.45, 0)
		arm.add_child(stick)
		_lever_arms.append(arm)
		_add_obstacle(lever_at, 0.4, 1.2)
		var lever := Interactable.new()
		lever.name = "Lever%d" % i
		lever.prompt = "Mover la palanca"
		lever.glint = true
		lever.radius = 1.9
		lever.position = lever_at
		add_child(lever)
		levers.append(lever)
	# Rueda del molino viejo.
	_wheel = Node3D.new()
	_wheel.position = wheel_at + Vector3(0, 1.2, 0)
	_wheel.rotation.y = PI * 0.5
	add_child(_wheel)
	var wood := ToonMaterials.toon(DEAD_WOOD, 0.25, true)
	var hub := MeshInstance3D.new()
	hub.mesh = PropFactory.trunk()
	hub.material_override = wood
	hub.scale = Vector3(0.25, 0.7, 0.25)
	hub.rotation.z = PI * 0.5
	_wheel.add_child(hub)
	for k in 6:
		var paddle := MeshInstance3D.new()
		var paddle_mesh := BoxMesh.new()
		paddle_mesh.size = Vector3(0.5, 1.0, 0.12)
		paddle.mesh = paddle_mesh
		paddle.material_override = wood
		var angle := TAU * k / 6.0
		paddle.position = Vector3(0, sin(angle) * 0.75, cos(angle) * 0.75)
		paddle.rotation.x = -angle
		_wheel.add_child(paddle)
	_add_obstacle(wheel_at, 1.2)


func _collider(center: Vector3, size: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = center + Vector3(0, size.y * 0.5, 0)
	_body.add_child(shape)
	return shape


func _set_water(live: bool) -> void:
	var color := WATER_LIVE if live else WATER_GRAY
	for water in _channel_water:
		water.set_instance_shader_parameter(&"tint", color)
	_curtain.set_instance_shader_parameter(&"tint", color)
	var pond_alpha: float = (_pond.get_instance_shader_parameter(&"tint") as Color).a
	_pond.set_instance_shader_parameter(&"tint", Color(color, pond_alpha))


## Pone el agua animada (material compartido) a una pieza; el color va por instancia.
func _set_water_kind(mesh: MeshInstance3D, kind: Water) -> void:
	if _water_material == null:
		_water_material = ShaderMaterial.new()
		_water_material.shader = WATER_SHADER
	mesh.material_override = _water_material
	mesh.set_instance_shader_parameter(&"kind", int(kind))
	mesh.set_instance_shader_parameter(&"tint", WATER_GRAY)


func _build_cave_door() -> void:
	cave_door = PortalArch.new()
	cave_door.name = "CaveDoor"
	cave_door.position = RegionOne.CAVE_DOOR
	cave_door.rotation.y = PI * 0.5
	add_child(cave_door)
	cave_door.setup("Entrar en la cueva", Color(0.55, 0.95, 0.6))
	cave_door.light(false)
	_add_obstacle(RegionOne.CAVE_DOOR, 1.2)
	for side: float in [-1.0, 1.0]:
		_add_cliff_rock(RegionOne.CAVE_DOOR + Vector3(-0.8, 0, side * 2.6), 2.4)


## El templo: fachada de piedra con columnas y escalinata. Hasta despertar las tres
## higueras lo cierra una maraña de raíces de Penumbra (con colisión).
func _build_temple_door() -> void:
	var door := RegionOne.TEMPLE_DOOR
	for k in 3:
		_put(PropFactory.box(), door + Vector3(0, 0.12 + k * 0.24, 1.6 - k * 0.5), Vector3(6.0 - k * 0.8, 0.24, 1.2), _vary(STONE, 0.03), 0.0, false)
	_put(PropFactory.box(), door + Vector3(0, 2.6, -1.4), Vector3(9.0, 5.2, 1.6), _vary(STONE_DARK, 0.03))
	_put(PropFactory.cone(4), door + Vector3(0, 6.0, -1.4), Vector3(6.2, 2.0, 1.6), _vary(STONE, 0.03), PI * 0.25)
	for x: float in [-3.6, -1.9, 1.9, 3.6]:
		_put(PropFactory.prism_column(int(x) % 3), door + Vector3(x, 1.8, -0.2), Vector3(0.36, 3.6, 0.36), _vary(STONE, 0.04))
	_collider(door + Vector3(0, 0, -1.4), Vector3(9.0, 4, 1.6))
	temple_door = PortalArch.new()
	temple_door.name = "TempleDoor"
	temple_door.position = door
	add_child(temple_door)
	temple_door.setup("Entrar en el templo", Color(0.55, 1.0, 0.65))
	_add_obstacle(door, 1.2)
	_temple_seal = Node3D.new()
	_temple_seal.name = "RootSeal"
	_temple_seal.position = door + Vector3(0, 0, 1.0)
	add_child(_temple_seal)
	var thorn := ToonMaterials.toon(Color(0.36, 0.26, 0.44), 0.35, true)
	for i in 6:
		var root := MeshInstance3D.new()
		root.mesh = PropFactory.trunk()
		root.material_override = thorn
		root.scale = Vector3(0.22, 3.2, 0.22)
		root.position = Vector3(-2.0 + i * 0.8, 1.4, 0)
		root.rotation.z = 0.5 if i % 2 == 0 else -0.5
		_temple_seal.add_child(root)
	_temple_seal_shapes.append(_collider(door + Vector3(0, 0, 1.0), Vector3(5.0, 3, 1.0)))


## Recinto de rocas con una sola entrada cubierta de espinas (zona de habilidad).
func _build_thorn_pocket() -> void:
	var center := RegionOne.THORN_POCKET
	# Entrada mirando al camino que llega del bosque marchito.
	var gap_angle := atan2(6.0, -9.0)
	for i in 12:
		var angle := TAU * i / 12.0
		if absf(wrapf(angle - gap_angle, -PI, PI)) < 0.4:
			continue
		var at := center + Vector3(cos(angle), 0, sin(angle)) * 3.2
		_put(PropFactory.blob(i % 4, 0.24), at + Vector3(0, 0.7, 0), Vector3(1.2, 1.4, 1.1), _vary(STONE_DARK, 0.05), angle)
		_collider(at, Vector3(1.6, 2.5, 1.6))
	var gap := center + Vector3(cos(gap_angle), 0, sin(gap_angle)) * 3.2
	_add_thorns(gap, 1.4)


## Espinas de Penumbra: hacen daño al andar entre ellas; rodando no (RegionDirector).
func _add_thorns(at: Vector3, radius: float) -> void:
	thorn_zones.append({"center": at, "radius": radius})
	var spike := ToonMaterials.toon(Color(0.58, 0.42, 0.72), 0.4)
	var clump := ToonMaterials.toon(Color(0.36, 0.26, 0.44), 0.35, true)
	for i in 9:
		var angle := TAU * i / 9.0
		var spot := at + Vector3(cos(angle), 0, sin(angle)) * radius * 0.6 * (0.4 + 0.6 * float(i % 3) / 2.0)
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


## Nido de alimañas bajo la segunda higuera: tierra removida y huesos.
func _build_vermin_nest() -> void:
	var nest := RegionOne.VERMIN_NEST
	_put(PropFactory.blob(2, 0.3), nest + Vector3(0, 0.15, 0), Vector3(2.2, 0.35, 1.9), Color(0.42, 0.36, 0.3), 0.4, false)
	for i in 5:
		var angle := TAU * i / 5.0
		_put(PropFactory.trunk(), nest + Vector3(cos(angle) * 1.3, 0.1, sin(angle) * 1.1), Vector3(0.06, 0.5, 0.06), Color(0.9, 0.88, 0.8), angle, false, Vector3(PI * 0.5, 0, 0))


# --- Arboledas y suelo -------------------------------------------------------------

## Arboledas: densas en los lados lejanos (-X/-Z); en los cercanos, arbustos.
func _build_groves() -> void:
	var limit := half_size - 2.0
	var placed := 0
	for attempt in 2400:
		if placed >= int(240 * decor_density):
			break
		var point := Vector3(_rng.randf_range(-limit, limit), 0, _rng.randf_range(-limit, limit))
		if _path_amount(point.x, point.z) > 0.05 or not is_free(point, 1.6) or _near_reserved(point, 3.2):
			continue
		if RegionOne.in_village(point) or point.distance_to(RegionOne.POOL) < 7.0:
			continue
		var near_side := point.x + point.z > 30.0
		var size := _rng.randf_range(0.85, 1.25)
		if near_side:
			_add_bush(point, _rng.randf_range(0.9, 1.4))
			_add_obstacle(point, 0.45)
		elif _rng.randf() < 0.55:
			_add_pine(point, size)
			_add_obstacle(point, 0.45 * size)
		elif _rng.randf() < 0.3:
			_add_stump(point, _rng.randf_range(0.8, 1.2))
		else:
			_add_round_tree(point, size)
			_add_obstacle(point, 0.4 * size)
		placed += 1
	# Corro de tocones (una esquirla a la vista en medio).
	var ring: Vector3 = RegionOne.SHARDS[&"shard_stumps"][2]
	for i in 6:
		var angle := TAU * i / 6.0
		_add_stump(ring + Vector3(cos(angle), 0, sin(angle)) * 2.2, 0.8)


func _build_scatter() -> void:
	var limit := half_size - 0.6
	for i in int(1100 * decor_density):
		var point := Vector3(_rng.randf_range(-limit, limit), 0, _rng.randf_range(-limit, limit))
		if _path_amount(point.x, point.z) > 0.4 or not is_free(point, 0.3):
			continue
		_put(PropFactory.grass_tuft(), point, Vector3.ONE * _rng.randf_range(0.8, 1.4), _vary(ASH_GRASS, 0.04), _rng.randf() * TAU, false)
	for i in int(80 * decor_density):
		var point := Vector3(_rng.randf_range(-limit, limit), 0, _rng.randf_range(-limit, limit))
		if not is_free(point, 0.5) or _near_reserved(point, 1.5):
			continue
		_put(PropFactory.blob(_rng.randi() % 4, 0.22), point + Vector3(0, 0.05, 0), Vector3(0.22, 0.14, 0.2) * _rng.randf_range(0.8, 1.6), _vary(STONE, 0.05), _rng.randf() * TAU, false)
	# Flores que aparecen con el color, alrededor de las higueras y en la aldea.
	_target_batch = _bloom_batch
	var flower_colors := [Color(1, 0.95, 0.9), Color(1, 0.85, 0.3), Color(1, 0.5, 0.65), Color(0.6, 0.7, 1.0)]
	var centers: Array[Vector3] = RegionOne.FIGS.duplicate()
	centers.append(RegionOne.ZONES[&"village"][1])
	for base in centers:
		for cluster in int(16 * decor_density):
			var angle := _rng.randf() * TAU
			var center := base + Vector3(cos(angle), 0, sin(angle)) * _rng.randf_range(2.5, 9.0)
			var color: Color = flower_colors[_rng.randi() % flower_colors.size()]
			for k in _rng.randi_range(3, 6):
				var point := center + Vector3(_rng.randf_range(-0.8, 0.8), 0, _rng.randf_range(-0.8, 0.8))
				if _path_amount(point.x, point.z) > 0.3 or not is_free(point, 0.2):
					continue
				_put(PropFactory.flower(), point, Vector3.ONE * _rng.randf_range(0.8, 1.25), color, _rng.randf() * TAU, false)
	_target_batch = null
