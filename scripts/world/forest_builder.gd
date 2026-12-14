class_name ForestBuilder
extends ClearingBuilder
## El Bosque Esmeralda (capítulo 1, docs/STORY.md §6.1 y §8.2), apagado por la
## Penumbra. Más grande que el claro: se llega por un portal desde la Plaza (y
## por él se vuelve), la Abuela Rama espera cerca de la entrada y tres hogueras
## grises, cada una con su guardia de apagados, ahogan el bosque.
##
## Encender una hoguera (`light_bonfire`) devuelve el color a su zona en una onda
## (un foco de `shaders/penumbra.gdshaderinc` por hoguera): la llama se vuelve
## dorada, florece alrededor y salen luciérnagas. El resto del bosque sigue gris
## hasta el santuario (fase C3).
##
## Fase C2: Pip (luciérnagas apagadas que devolverle) y Sefi (el mirador del
## oeste y un atajo cerrado por zarzas de Penumbra hasta el portal).

const FOREST_HALF_SIZE := 24.0
const ENTRY_POSITION := Vector3(-17.0, 0.0, -17.0)
const RAMA_POSITION := Vector3(-9.5, 0.0, -14.0)
const HUB := Vector3(0.0, 0.0, 0.0)
const BONFIRES: Array[Vector3] = [Vector3(-14.0, 0.0, 9.0), Vector3(14.0, 0.0, -11.0), Vector3(11.0, 0.0, 13.0)]
## Radio que recupera el color cada hoguera.
const BONFIRE_REACH := 11.0
const BONFIRE_TIME := 2.8
const GLADE_RADIUS := 3.4
const PIP_POSITION := Vector3(-2.3, 0.0, -1.6)
const SEFI_POSITION := Vector3(1.4, 0.0, -2.6)
const LOOKOUT_POSITION := Vector3(-19.5, 0.0, -2.0)
## Zarzas que cierran el atajo del mirador al portal (las abre la misión de Sefi).
const SHORTCUT_GATE := Vector3(-18.0, 0.0, -8.3)
## Puerta del santuario del Cristal de Vida (fase C3), en el lado lejano.
const SANCTUARY_GATE := Vector3(3.0, 0.0, -19.5)
const FIREFLIES: Array[Vector3] = [Vector3(-6.5, 0, -17.5), Vector3(7.5, 0, -5.5), Vector3(-9.0, 0, 3.5), Vector3(4.5, 0, 8.5), Vector3(19.0, 0, 1.5), Vector3(-4.0, 0, 17.0)]
const FOREST_PATHS: Array = [
	[Vector2(-17, -17), Vector2(-9.5, -11.5)],
	[Vector2(-14, 9), Vector2(-19.5, -2)],
	[Vector2(-19.5, -2), Vector2(-16.5, -14.5)],
	[Vector2(0, 0), Vector2(3.0, -17.8)],
	[Vector2(-9.5, -11.5), Vector2(0, 0)],
	[Vector2(0, 0), Vector2(-14, 9)],
	[Vector2(0, 0), Vector2(14, -11)],
	[Vector2(0, 0), Vector2(11, 13)],
]
const COLD_FLAME := Color(0.6, 0.52, 0.78, 0.8)
const WARM_FLAME := Color(1.6, 1.05, 0.45, 0.9)
## Color del velo del portal hacia la Plaza (la luz del Corazón).
const HEART_VEIL := Color(1.0, 0.86, 0.45)

## Portal de vuelta a la Plaza (siempre encendido).
var exit_portal: PortalArch
## La Abuela Rama: se habla con ella.
var rama: Interactable
var rama_model: RamaModel
## Una por hoguera: se encienden cuando cae su guardia (lo decide main.gd).
var bonfires: Array[Interactable] = []
var _lit: Array[bool] = [false, false, false]
var _flames: Array[MeshInstance3D] = []
var _flame_lights: Array[OmniLight3D] = []
var _embers: Array[CPUParticles3D] = []
var _bonfire_pools: Array[MeshInstance3D] = []
var _bonfire_blooms: Array[Node3D] = []
var _bloom_batches: Array[MeshBatcher] = []
var _glades: Array[Vector3] = []
## Vecinos: se habla con ellos (main.gd decide qué dicen).
var pip: Interactable
var pip_model: ForestNpcModel
var sefi: Interactable
var sefi_model: ForestNpcModel
## Catalejo del mirador y zarzas del atajo (activos sólo cuando la misión los pide).
var lookout: Interactable
var shortcut: Interactable
var shortcut_open := false
var fireflies: Array[ForestFirefly] = []
var _brambles: Node3D
var _bramble_shapes: Array[CollisionShape3D] = []
var _ambient_fireflies: CPUParticles3D
## Arco del santuario: se enciende cuando la misión lo abre.
var sanctuary_gate: PortalArch


func build() -> void:
	half_size = FOREST_HALF_SIZE
	ground_extent = 66.0
	layout_seed = 21
	_rng.seed = layout_seed
	_noise.seed = layout_seed
	_noise.frequency = 0.06
	_glades = [HUB, ENTRY_POSITION + Vector3(2, 0, 2), RAMA_POSITION + Vector3(0, 0, 2.5), LOOKOUT_POSITION + Vector3(1.0, 0, 0.6), SANCTUARY_GATE + Vector3(0.8, 0, 2.2)]
	_glades.append_array(BONFIRES)
	_body = StaticBody3D.new()
	_body.name = "Collision"
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	_build_ground()
	_build_bounds()
	_build_exit()
	_build_rama()
	for i in BONFIRES.size():
		_build_bonfire(i)
	_build_neighbours()
	_build_sanctuary_gate()
	_build_lookout()
	_build_shortcut()
	_build_fireflies()
	_build_groves()
	_build_border_decor()
	_build_scatter()
	_batch.commit(self)
	# (El claro las usa al restaurarse; en el bosque florece cada hoguera por su cuenta.)
	_blooms = Node3D.new()
	_blooms.visible = false
	add_child(_blooms)
	_gloom = Node3D.new()
	add_child(_gloom)
	for i in BONFIRES.size():
		var blooms := Node3D.new()
		blooms.name = "Blooms%d" % i
		blooms.visible = false
		blooms.scale = Vector3(1, 0.02, 1)
		add_child(blooms)
		_bloom_batches[i].commit(blooms)
		_bonfire_blooms.append(blooms)
	_build_ash()


func player_start() -> Vector3:
	return ENTRY_POSITION + Vector3(2.4, 0.0, 2.4)


## Grupos fijos del bosque (además de la guardia de cada hoguera). Lejos de la
## entrada, del centro con los vecinos y de la Abuela Rama.
func camp_layout() -> Array:
	# Los lobos van en manada; el escarabajo, solo o con poca compañía.
	return [
		{"at": Vector3(-6.0, 0, 7.0), "members": [&"slime", &"slime", &"spore"]},
		{"at": Vector3(7.0, 0, 5.0), "members": [&"shroom", &"shroom", &"spore"]},
		{"at": Vector3(-15.0, 0, -3.0), "members": [&"wolf", &"wolf", &"wolf"]},
		{"at": Vector3(17.0, 0, 1.0), "members": [&"beetle", &"slime"]},
		{"at": Vector3(3.0, 0, 17.0), "members": [&"wraith", &"shroom"]},
		{"at": Vector3(9.0, 0, -15.0), "members": [&"wolf", &"wolf"]},
		{"at": Vector3(-17.0, 0, 17.0), "members": [&"beetle"]},
		{"at": Vector3(-3.0, 0, -9.0), "members": [&"slime", &"spore"]},
		{"at": Vector3(19.0, 0, 18.0), "members": [&"wraith", &"wraith"]},
	]


func boss_point(_boss_id: StringName) -> Vector3:
	return Vector3.INF


func is_lit(index: int) -> bool:
	return _lit[index]


func lit_count() -> int:
	return _lit.count(true)


## La hoguera se puede encender (ha caído su guardia y la misión lo pide).
## Encendida, siempre se puede usar para descansar.
func set_bonfire_ready(index: int, can_light: bool) -> void:
	bonfires[index].enabled = can_light or _lit[index]


## El farol prende la hoguera: llama dorada y el color vuelve en una onda a su zona.
## Sin animar (partida que se retoma): encendida al instante.
func light_bonfire(index: int, animated: bool = true) -> void:
	if _lit[index]:
		return
	_lit[index] = true
	# Encendida pasa a ser un punto de descanso (main.gd: _rest_at_bonfire).
	bonfires[index].prompt = "Descansar"
	bonfires[index].enabled = true
	for child in bonfires[index].get_children():
		if child is MinimapMarker:
			child.queue_free()
	var flame_material := _flames[index].material_override as StandardMaterial3D
	_embers[index].emitting = true
	_bonfire_blooms[index].visible = true
	var center := BONFIRES[index]
	_spots[index] = Vector4(center.x, 0.0, center.z, 0.0)
	if lit_count() == BONFIRES.size():
		_ash.emitting = false
		_leaves.set_colors(PackedColorArray(LIVE_LEAVES))
	if not animated:
		flame_material.albedo_color = WARM_FLAME
		_flame_lights[index].light_energy = 1.6
		_bonfire_blooms[index].scale = Vector3.ONE
		_bonfire_pools[index].visible = false
		_set_spot_radius(index, BONFIRE_REACH)
		return
	var tween := create_tween().set_parallel(true)
	tween.tween_property(flame_material, "albedo_color", WARM_FLAME, 0.6)
	tween.tween_property(_flames[index], "scale", Vector3(0.5, 1.3, 0.5), 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_flame_lights[index], "light_energy", 1.6, 0.8)
	tween.tween_method(func(radius: float) -> void: _set_spot_radius(index, radius), 0.0, BONFIRE_REACH, BONFIRE_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(_bonfire_blooms[index], "scale", Vector3.ONE, 1.2).set_delay(0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_bonfire_pools[index].material_override, "albedo_color:a", 0.0, 1.2)
	CombatFX.burst(center + Vector3(0, 1.0, 0), Color(1.6, 1.3, 0.6), 26, 4.5, 0.12, 0.8, 0.0, 180.0)
	CombatFX.shockwave(center, Color(1.0, 0.86, 0.45, 0.9), 4.0, 0.5)


## Se apartan las zarzas del atajo (se quema la Penumbra) y queda libre el paso.
func open_shortcut(animated: bool = true) -> void:
	if shortcut_open:
		return
	shortcut_open = true
	shortcut.enabled = false
	for shape in _bramble_shapes:
		shape.disabled = true
	if not animated:
		_brambles.visible = false
		return
	CombatFX.burst(SHORTCUT_GATE + Vector3(0, 0.8, 0), Color(1.4, 1.2, 0.6), 22, 4.0, 0.1, 0.7, 0.0, 180.0)
	var tween := create_tween()
	tween.tween_property(_brambles, "scale", Vector3(1.2, 0.02, 1.2), 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void: _brambles.visible = false)


## El Cristal de Vida vuelve al bosque: el color se extiende desde la Abuela Rama
## hasta el último rincón y la Penumbra se va del todo (fin del capítulo 1).
func restore_forest(animated: bool = true) -> void:
	if restored:
		return
	restored = true
	_ash.emitting = false
	_leaves.set_colors(PackedColorArray(LIVE_LEAVES))
	_ambient_fireflies.emitting = true
	for blooms in _bonfire_blooms:
		blooms.visible = true
		blooms.scale = Vector3.ONE
	_spots[3] = Vector4(RAMA_POSITION.x, 0.0, RAMA_POSITION.z, 0.0)
	if not animated:
		_clear_penumbra()
		return
	var tween := create_tween()
	tween.tween_method(func(radius: float) -> void: _set_spot_radius(3, radius), 0.0, 70.0, 4.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(_clear_penumbra)
	CombatFX.burst(RAMA_POSITION + Vector3(0, 2.5, 0), Color(0.7, 1.6, 0.8), 30, 5.0, 0.14, 1.0, 0.0, 180.0)
	CombatFX.shockwave(RAMA_POSITION, Color(0.6, 1.0, 0.6, 0.9), 6.0, 0.6)


func _clear_penumbra() -> void:
	# Sin Penumbra el sombreador se salta todo el cálculo.
	for material in _tinted:
		material.set_shader_parameter(&"penumbra", 0.0)


## Vuelven las luciérnagas al bosque (misión de Pip completada).
func bring_fireflies_back() -> void:
	_ambient_fireflies.emitting = true
	pip_model.light_lantern(false)


# --- Trazado ------------------------------------------------------------------

func _path_amount(x: float, z: float) -> float:
	var point := Vector2(x, z)
	var wobble := _noise.get_noise_2d(x * 4.0, z * 4.0) * 0.35
	var amount := 0.0
	for glade in _glades:
		amount = maxf(amount, 1.0 - smoothstep(GLADE_RADIUS - 0.4, GLADE_RADIUS + 0.6, point.distance_to(Vector2(glade.x, glade.z)) + wobble))
	for path: Array in FOREST_PATHS:
		var closest := Geometry2D.get_closest_point_to_segment(point, path[0], path[1])
		amount = maxf(amount, 1.0 - smoothstep(0.75, 1.4, point.distance_to(closest) + wobble))
	return amount


# --- Elementos ------------------------------------------------------------------

func _build_exit() -> void:
	exit_portal = PortalArch.new()
	exit_portal.name = "ExitPortal"
	exit_portal.position = ENTRY_POSITION
	exit_portal.rotation.y = PI * 0.25
	add_child(exit_portal)
	exit_portal.setup("Volver a la Plaza", HEART_VEIL)
	exit_portal.light(false)
	_add_obstacle(ENTRY_POSITION, 1.2)


func _build_rama() -> void:
	rama_model = RamaModel.new()
	rama_model.name = "Rama"
	rama_model.position = RAMA_POSITION
	rama_model.rotation.y = PI * 0.25
	add_child(rama_model)
	_add_obstacle(RAMA_POSITION, 1.3)
	rama = Interactable.new()
	rama.name = "RamaTalk"
	rama.prompt = "Hablar con la Abuela Rama"
	rama.kind = Interactable.Kind.TALK
	rama.radius = 3.2
	rama.position = RAMA_POSITION + Vector3(0.6, 0, 1.6)
	add_child(rama)
	var marker := MinimapMarker.new()
	marker.kind = MinimapMarker.Kind.NPC
	marker.pin_to_edge = false
	rama.add_child(marker)


## Hoguera gris: anillo de piedras, leños, llama fría y un charco de Penumbra.
func _build_bonfire(index: int) -> void:
	var base := BONFIRES[index]
	for i in 8:
		var angle := TAU * i / 8.0
		_put(PropFactory.blob(i % 4, 0.2), base + Vector3(cos(angle), 0.12, sin(angle)) * Vector3(0.95, 1, 0.95), Vector3(0.28, 0.2, 0.26), _vary(STONE_DARK, 0.05), angle)
	for i in 3:
		var angle := TAU * i / 3.0 + 0.4
		_put(PropFactory.trunk(), base + Vector3(cos(angle) * 0.25, 0.25, sin(angle) * 0.25), Vector3(0.12, 0.9, 0.12), _vary(DEAD_WOOD_DARK, 0.04), angle, true, Vector3(sin(angle) * 0.9, 0, -cos(angle) * 0.9))
	var pool := MeshInstance3D.new()
	pool.name = "BonfirePool%d" % index
	var disc := CylinderMesh.new()
	disc.top_radius = 2.4
	disc.bottom_radius = 2.4
	disc.height = 0.01
	disc.radial_segments = 24
	pool.mesh = disc
	pool.material_override = ToonMaterials.unshaded(Color(0.22, 0.12, 0.3, 0.4), true).duplicate()
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.position = base + Vector3(0, 0.03, 0)
	add_child(pool)
	_bonfire_pools.append(pool)
	var flame := MeshInstance3D.new()
	flame.name = "Flame%d" % index
	flame.mesh = PropFactory.cone(8)
	flame.material_override = ToonMaterials.unshaded(COLD_FLAME, true, true).duplicate()
	flame.scale = Vector3(0.4, 0.8, 0.4)
	flame.position = base + Vector3(0, 0.55, 0)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flame)
	_flames.append(flame)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.72, 0.38)
	light.light_energy = 0.0
	light.omni_range = 5.0
	light.position = base + Vector3(0, 1.4, 0)
	add_child(light)
	_flame_lights.append(light)
	var embers := _make_particles(14, 1.6, Color(1.6, 1.1, 0.5), 0.05)
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	embers.emission_sphere_radius = 0.35
	embers.position = base + Vector3(0, 0.9, 0)
	embers.gravity = Vector3(0, 0.9, 0)
	embers.emitting = false
	add_child(embers)
	_embers.append(embers)
	_add_obstacle(base, 1.1)
	var bonfire := Interactable.new()
	bonfire.name = "Bonfire%d" % index
	bonfire.prompt = "Encender la hoguera"
	bonfire.kind = Interactable.Kind.GENERIC
	bonfire.radius = 2.6
	bonfire.enabled = false
	bonfire.position = base
	add_child(bonfire)
	var marker := MinimapMarker.new()
	marker.kind = MinimapMarker.Kind.POINT_OF_INTEREST
	bonfire.add_child(marker)
	bonfires.append(bonfire)


## Arboledas dentro del bosque, fuera de caminos y claros. Más densas en los lados
## lejanos (-X/-Z); en los cercanos, árboles bajos y arbustos para no tapar al héroe.
func _build_groves() -> void:
	var limit := half_size - 1.5
	var placed := 0
	for attempt in 600:
		if placed >= int(70 * decor_density):
			break
		var point := Vector3(_rng.randf_range(-limit, limit), 0, _rng.randf_range(-limit, limit))
		if _path_amount(point.x, point.z) > 0.05 or not is_free(point, 1.6):
			continue
		var near_side := point.x + point.z > 6.0
		var size := _rng.randf_range(0.8, 1.15)
		if near_side:
			_add_bush(point, _rng.randf_range(0.9, 1.4))
			_add_obstacle(point, 0.45)
		elif _rng.randf() < 0.55:
			_add_pine(point, size)
			_add_obstacle(point, 0.45 * size)
		else:
			_add_round_tree(point, size)
			_add_obstacle(point, 0.4 * size)
		placed += 1


func _build_scatter() -> void:
	var limit := half_size - 0.6
	for i in int(520 * decor_density):
		var point := Vector3(_rng.randf_range(-limit, limit), 0, _rng.randf_range(-limit, limit))
		if _path_amount(point.x, point.z) > 0.4 or not is_free(point, 0.3):
			continue
		_put(PropFactory.grass_tuft(), point, Vector3.ONE * _rng.randf_range(0.8, 1.4), _vary(ASH_GRASS, 0.04), _rng.randf() * TAU, false)
	for i in int(40 * decor_density):
		var point := Vector3(_rng.randf_range(-limit, limit), 0, _rng.randf_range(-limit, limit))
		if not is_free(point, 0.5):
			continue
		_put(PropFactory.blob(_rng.randi() % 4, 0.22), point + Vector3(0, 0.05, 0), Vector3(0.22, 0.14, 0.2) * _rng.randf_range(0.8, 1.6), _vary(STONE, 0.05), _rng.randf() * TAU, false)
	# Flores y hierba alta alrededor de cada hoguera (aparecen al encenderla).
	var flower_colors := [Color(1, 0.95, 0.9), Color(1, 0.85, 0.3), Color(1, 0.5, 0.65), Color(0.6, 0.7, 1.0)]
	for index in BONFIRES.size():
		var batch := MeshBatcher.new()
		_bloom_batches.append(batch)
		_target_batch = batch
		var base := BONFIRES[index]
		for cluster in int(14 * decor_density):
			var angle := _rng.randf() * TAU
			var center := base + Vector3(cos(angle), 0, sin(angle)) * _rng.randf_range(1.8, BONFIRE_REACH - 2.5)
			var color: Color = flower_colors[_rng.randi() % flower_colors.size()]
			for i in _rng.randi_range(3, 6):
				var point := center + Vector3(_rng.randf_range(-0.8, 0.8), 0, _rng.randf_range(-0.8, 0.8))
				if _path_amount(point.x, point.z) > 0.3 or not is_free(point, 0.2):
					continue
				_put(PropFactory.flower(), point, Vector3.ONE * _rng.randf_range(0.8, 1.25), color, _rng.randf() * TAU, false)
		for i in int(26 * decor_density):
			var angle := _rng.randf() * TAU
			var point := base + Vector3(cos(angle), 0, sin(angle)) * _rng.randf_range(1.5, BONFIRE_REACH - 1.5)
			if _path_amount(point.x, point.z) > 0.4 or not is_free(point, 0.3):
				continue
			_put(PropFactory.grass_tuft(), point, Vector3.ONE * _rng.randf_range(1.0, 1.5), _vary(GRASS_BLADE, 0.05), _rng.randf() * TAU, false)
		_target_batch = null


# --- Fase C2: vecinos, mirador, atajo y luciérnagas -------------------------------

func _build_neighbours() -> void:
	pip_model = ForestNpcModel.new(ForestNpcModel.Who.PIP)
	pip_model.name = "Pip"
	pip_model.position = PIP_POSITION
	pip_model.rotation.y = PI * 0.25
	pip_model.scale = Vector3.ONE * 1.35
	add_child(pip_model)
	_add_obstacle(PIP_POSITION, 0.4, 1.0)
	pip = _talk_spot("PipTalk", "Hablar con Pip", PIP_POSITION, 2.4)
	sefi_model = ForestNpcModel.new(ForestNpcModel.Who.SEFI)
	sefi_model.name = "Sefi"
	sefi_model.position = SEFI_POSITION
	sefi_model.rotation.y = PI * 0.25
	add_child(sefi_model)
	_add_obstacle(SEFI_POSITION, 0.5, 1.6)
	sefi = _talk_spot("SefiTalk", "Hablar con Sefi", SEFI_POSITION, 2.4)


## Arco de piedra cubierto de raíces: lleva al santuario (lo enciende main.gd).
func _build_sanctuary_gate() -> void:
	sanctuary_gate = PortalArch.new()
	sanctuary_gate.name = "SanctuaryGate"
	sanctuary_gate.position = SANCTUARY_GATE
	sanctuary_gate.rotation.y = PI * 0.25
	add_child(sanctuary_gate)
	sanctuary_gate.setup("Entrar en el santuario", FOREST_VEIL)
	_add_obstacle(SANCTUARY_GATE, 1.2)
	# Raíces viejas a los lados del arco.
	for side: float in [-1.0, 1.0]:
		var at := SANCTUARY_GATE + Vector3(1, 0, -1).normalized() * side * 2.3
		_put(PropFactory.blob(1, 0.2), at + Vector3(0, 0.5, 0), Vector3(0.9, 0.7, 0.8), _vary(DEAD_WOOD_DARK, 0.04))
		_add_obstacle(at, 0.8)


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


## Mirador del oeste: losas, barandilla de madera y el catalejo de Sefi.
func _build_lookout() -> void:
	var base := LOOKOUT_POSITION
	for i in 7:
		var angle := TAU * i / 7.0
		_put(PropFactory.flagstone(), base + Vector3(cos(angle) * 1.3, 0.03, sin(angle) * 1.3), Vector3(0.7, 0.05, 0.7), _vary(STONE, 0.05), angle, false)
	_put(PropFactory.flagstone(), base + Vector3(0, 0.04, 0), Vector3(0.9, 0.06, 0.9), _vary(STONE_DARK, 0.04), 0.3, false)
	# Barandilla hacia el borde (lado -X).
	for i in 5:
		var angle := PI * 0.6 + PI * 0.8 * i / 4.0
		_put(PropFactory.box(), base + Vector3(cos(angle) * 2.3, 0.45, sin(angle) * 2.3), Vector3(0.12, 0.9, 0.12), _vary(DEAD_WOOD))
	for i in 4:
		var a0 := PI * 0.6 + PI * 0.8 * i / 4.0
		var a1 := PI * 0.6 + PI * 0.8 * (i + 1) / 4.0
		var mid := (a0 + a1) * 0.5
		_put(PropFactory.box(), base + Vector3(cos(mid) * 2.25, 0.8, sin(mid) * 2.25), Vector3(0.07, 0.07, 1.45), _vary(DEAD_WOOD_DARK), -mid)
	_add_obstacle(base + Vector3(-2.3, 0, 0), 0.6, 1.2)
	# Catalejo de latón sobre un trípode, mirando al bosque.
	var scope := base + Vector3(-0.9, 0, -0.5)
	for i in 3:
		var angle := TAU * i / 3.0
		_put(PropFactory.box(), scope + Vector3(cos(angle) * 0.22, 0.45, sin(angle) * 0.22), Vector3(0.05, 0.95, 0.05), DEAD_WOOD_DARK, angle, true, Vector3(sin(angle) * 0.22, 0, -cos(angle) * 0.22))
	_put(PropFactory.trunk(), scope + Vector3(0, 1.02, 0), Vector3(0.13, 0.75, 0.13), Color(0.86, 0.66, 0.3), 0.0, true, Vector3(0, 0, 1.25))
	_add_obstacle(scope, 0.35, 1.2)
	lookout = Interactable.new()
	lookout.name = "Lookout"
	lookout.prompt = "Mirar por el catalejo"
	lookout.kind = Interactable.Kind.GENERIC
	lookout.radius = 2.4
	lookout.enabled = false
	lookout.position = scope
	add_child(lookout)
	var marker := MinimapMarker.new()
	marker.kind = MinimapMarker.Kind.POINT_OF_INTEREST
	marker.pin_to_edge = false
	lookout.add_child(marker)


## Zarzas de Penumbra (moradas, con espinas) y un tronco caído cruzando el atajo.
func _build_shortcut() -> void:
	_brambles = Node3D.new()
	_brambles.name = "Brambles"
	_brambles.position = SHORTCUT_GATE
	add_child(_brambles)
	# Perpendicular al atajo (que baja del mirador hacia el portal).
	var along := Vector3(3.0, 0, -12.5).normalized()
	var across := Vector3(-along.z, 0, along.x)
	var thorn := ToonMaterials.toon(Color(0.36, 0.26, 0.44), 0.35, true)
	var spike := ToonMaterials.toon(Color(0.58, 0.42, 0.72), 0.4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 7:
		var offset := across * (-1.8 + i * 0.6) + along * rng.randf_range(-0.3, 0.3)
		var clump := _bramble_part(PropFactory.blob(i % 4, 0.25), offset + Vector3(0, 0.45, 0), Vector3(0.75, 0.9, 0.7) * rng.randf_range(0.85, 1.15), thorn)
		clump.rotation.y = rng.randf() * TAU
		for k in 3:
			var tip := _bramble_part(PropFactory.cone(5), offset + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.5, 1.0), rng.randf_range(-0.3, 0.3)), Vector3(0.06, 0.32, 0.06), spike)
			tip.rotation = Vector3(rng.randf_range(-1.0, 1.0), 0, rng.randf_range(-1.0, 1.0))
	var log_ := _bramble_part(PropFactory.trunk(), Vector3(0, 0.3, 0) - along * 0.4, Vector3(0.32, 3.8, 0.32), ToonMaterials.toon(DEAD_WOOD_DARK, 0.25, true))
	# Tumbado a lo largo de `across`.
	log_.rotation = Vector3(0, atan2(-across.z, across.x), PI * 0.5)
	for i in 3:
		var shape := CollisionShape3D.new()
		var cylinder := CylinderShape3D.new()
		cylinder.radius = 1.0
		cylinder.height = 3.0
		shape.shape = cylinder
		shape.position = SHORTCUT_GATE + across * (i - 1) * 1.35 + Vector3(0, 1.5, 0)
		_body.add_child(shape)
		_bramble_shapes.append(shape)
	obstacles.append({"position": SHORTCUT_GATE, "radius": 2.2})
	shortcut = Interactable.new()
	shortcut.name = "Shortcut"
	shortcut.prompt = "Apartar las zarzas"
	shortcut.kind = Interactable.Kind.GENERIC
	shortcut.radius = 3.0
	shortcut.enabled = false
	shortcut.position = SHORTCUT_GATE
	add_child(shortcut)


func _bramble_part(mesh: Mesh, at: Vector3, scale_: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.scale = scale_
	_brambles.add_child(instance)
	return instance


## Seis luciérnagas apagadas repartidas por el bosque (se reservan su sitio) y un
## enjambre de luciérnagas vivas que vuelve al terminar la misión de Pip.
func _build_fireflies() -> void:
	for i in FIREFLIES.size():
		var firefly := ForestFirefly.new()
		firefly.name = "Firefly%d" % i
		firefly.index = i
		firefly.position = FIREFLIES[i]
		add_child(firefly)
		fireflies.append(firefly)
		obstacles.append({"position": FIREFLIES[i], "radius": 1.1})
	_ambient_fireflies = _make_particles(28, 5.0, Color(1.3, 1.45, 0.55), 0.06)
	_ambient_fireflies.name = "LiveFireflies"
	_ambient_fireflies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_ambient_fireflies.emission_box_extents = Vector3(half_size - 3.0, 0.8, half_size - 3.0)
	_ambient_fireflies.position = Vector3(0, 1.4, 0)
	_ambient_fireflies.gravity = Vector3(0, 0.05, 0)
	_ambient_fireflies.initial_velocity_min = 0.1
	_ambient_fireflies.initial_velocity_max = 0.35
	_ambient_fireflies.emitting = false
	add_child(_ambient_fireflies)
