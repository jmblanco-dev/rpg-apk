class_name DunesBuilder
extends ArenaBuilder
## Dunas Doradas · la llegada (fase D, región 2, docs/STORY.md §6.1 cap. 2). De momento
## sólo la entrada de la región: un valle de arena entre dunas y mesas de roca, el portal
## de vuelta a la Plaza, el oasis seco y la caravana de Tamsa atascada en la arena. El
## capítulo (tormenta gris, oasis, Escarabajo Eclipse) llegará en otra versión.
##
## Reutiliza el suelo, los límites y el reparto del borde de ArenaBuilder con otra paleta:
## las piezas de árbol y mata del borde se cambian por mesas de roca, palmeras secas y
## dunas. La Penumbra apaga el color en el sombreador (como en el claro del prólogo), un
## poco menos que allí: el sol frío aún deja ver que la arena es dorada.

const SAND := Color(0.95, 0.8, 0.55)
const SAND_LIGHT := Color(0.99, 0.88, 0.66)
const SANDSTONE := Color(0.88, 0.6, 0.4)
const SANDSTONE_DARK := Color(0.7, 0.46, 0.32)
const PALM := Color(0.62, 0.5, 0.36)
const FROND := Color(0.6, 0.66, 0.36)
const CANVAS := Color(0.96, 0.9, 0.78)
const CANVAS_STRIPE := Color(0.2, 0.68, 0.7)
const CART_WOOD := Color(0.66, 0.44, 0.28)
## Cuánto apaga la Penumbra (el claro del prólogo usa 1).
const GLOOM := 0.55

const PORTAL_POSITION := Vector3(-9.5, 0.0, -9.5)
const CARAVAN := Vector3(5.0, 0.0, -3.5)
const NPC_POSITION := Vector3(2.8, 0.0, -0.9)
const OASIS := Vector3(-5.5, 0.0, 6.5)
const DUNES_PATHS: Array = [
	[Vector2(-9.5, -9.5), Vector2(-2.0, -3.0)],
	[Vector2(-2.0, -3.0), Vector2(3.5, -1.5)],
	[Vector2(-2.0, -3.0), Vector2(-5.5, 6.5)],
	[Vector2(3.5, -1.5), Vector2(10.0, 9.0)],
]
## id de la caravanera para las misiones (QuestObjective TALK).
const CARAVAN_NPC := &"tamsa"
## Lo que dice Tamsa cuando ya te lo ha contado todo (la región sigue en otra versión).
const WAITING_LINE := "La tormenta gris no amaina, farolito. Mis camellos no dan un paso. Cuando el viento lo permita, iremos juntos hacia el oasis grande."

## Portal de vuelta a la Plaza (lo conecta main.gd).
var exit_portal: PortalArch
## Hablar con Tamsa (lo conecta main.gd).
var caravan: Interactable
var npc_model: DunesNpcModel
var _tinted: Array[ShaderMaterial] = []
var _tint_cache: Dictionary = {}


func build() -> void:
	# (Main cambia el guion del nodo Arena: los valores se fijan aquí, no en la escena.)
	# v1.0.1: valle pequeño, como la Plaza: las sombras del decorado, en una malla y no una por
	# lote y celda (eran 78 llamadas de sombra en la llegada).
	_batch.shadow_cell = PLAZA_SHADOW
	half_size = 16.0
	layout_seed = 23
	_rng.seed = layout_seed
	_noise.seed = layout_seed
	_noise.frequency = 0.05
	_body = StaticBody3D.new()
	_body.name = "Collision"
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	_build_ground()
	_build_bounds()
	_build_portal()
	_build_caravan()
	_build_oasis()
	_build_inner_dunes()
	_build_border_decor()
	_build_scatter()
	_batch.commit(self)
	_build_dust()


func player_start() -> Vector3:
	return PORTAL_POSITION + Vector3(2.2, 0.0, 2.2)


## Apagados del desierto: bestias de la región 1 (los apagados se parecen en todas
## partes) a los niveles de las Dunas. Lejos del portal y de la caravana.
func camp_layout() -> Array:
	return [
		{"at": Vector3(10.0, 0, 10.0), "members": [&"beetle", &"beetle"]},
		{"at": Vector3(-12.0, 0, 11.5), "members": [&"wolf", &"wolf", &"spore"]},
		{"at": Vector3(12.5, 0, -11.0), "members": [&"slime", &"spore", &"slime"]},
		{"at": Vector3(-0.5, 0, 12.5), "members": [&"shroom", &"beetle"]},
	]


func secret_spots() -> Dictionary:
	return {}


func training_dummy_points() -> Array[Vector3]:
	return []


## La caravanera puede mostrar la «!».
func set_npc_mark(on: bool) -> void:
	if npc_model:
		npc_model.set_mark(on)


# --- Paleta y Penumbra ------------------------------------------------------------------

func _put(mesh: Mesh, position_: Vector3, scale_: Vector3, color: Color, yaw: float = 0.0, shadow: bool = true, tilt: Vector3 = Vector3.ZERO) -> void:
	var basis := Basis.from_euler(Vector3(tilt.x, yaw, tilt.z)) * Basis.from_scale(scale_)
	_batch.add(mesh, _tint_material(_sway_for(mesh), shadow), Transform3D(basis, position_), color, shadow)


func _tint_material(sway: ToonMaterials.Sway, shadow: bool) -> ShaderMaterial:
	var key := "%s|%d" % [shadow, sway]
	if not _tint_cache.has(key):
		var material := ToonMaterials.vertex_colored_sway(sway, 0.25 if shadow else 0.0, shadow).duplicate() as ShaderMaterial
		if sway == ToonMaterials.Sway.GRASS:
			ToonMaterials.track_push(material)
		elif shadow:
			ToonMaterials.track_cutaway(material)
		_dim(material)
		_tint_cache[key] = material
	return _tint_cache[key]


func _dim(material: ShaderMaterial) -> void:
	material.set_shader_parameter(&"penumbra", GLOOM)
	material.set_shader_parameter(&"restore_spots", PackedVector4Array([Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]))
	_tinted.append(material)


func _ground_material() -> ShaderMaterial:
	var material := super._ground_material()
	material.set_shader_parameter(&"grass_light", SAND_LIGHT)
	material.set_shader_parameter(&"grass_base", SAND)
	material.set_shader_parameter(&"grass_patch", SAND.darkened(0.07))
	material.set_shader_parameter(&"grass_outer", SAND.darkened(0.18))
	material.set_shader_parameter(&"ripples", true)
	# v0.94.0: algún canto suelto en la arena, fuera del camino (no en calidad baja).
	if GraphicsSettings.decor_scale() >= 0.75:
		material.set_shader_parameter(&"floor_detail", 3)
	material.set_shader_parameter(&"sand", Color(0.82, 0.66, 0.46))
	material.set_shader_parameter(&"sand_center", Color(0.86, 0.7, 0.5))
	material.set_shader_parameter(&"sand_edge", Color(0.74, 0.58, 0.4))
	_dim(material)
	return material


## Huellas de la caravana: del portal al cruce y de ahí a la caravana, al oasis y al este.
func _path_amount(x: float, z: float) -> float:
	var point := Vector2(x, z)
	var wobble := _noise.get_noise_2d(x * 4.0, z * 4.0) * 0.35
	var amount := 0.0
	for path: Array in DUNES_PATHS:
		var closest := Geometry2D.get_closest_point_to_segment(point, path[0], path[1])
		amount = maxf(amount, 1.0 - smoothstep(0.7, 1.4, point.distance_to(closest) + wobble))
	return amount


func _gate_positions() -> Array[Vector3]:
	return []


# --- Borde: mesas, palmeras secas y dunas (en lugar de árboles y matas) --------------

## Mesa de arenisca en dos o tres pisos (la pieza alta del borde).
func _add_pine(position_: Vector3, size: float) -> void:
	_contact_shadow(position_, 1.3 * size)
	var height := _rng.randf_range(1.2, 2.2) * size
	_put(PropFactory.prism_column(_rng.randi() % 3), position_ + Vector3(0, height * 0.5, 0), Vector3(1.15, height, 1.05) * Vector3(size, 1, size), _vary(SANDSTONE, 0.04), _rng.randf() * TAU)
	_put(PropFactory.prism_column(_rng.randi() % 3), position_ + Vector3(0, height + 0.12 * size, 0), Vector3(1.3 * size, 0.24 * size, 1.2 * size), _vary(SANDSTONE_DARK, 0.04), _rng.randf() * TAU)
	if _rng.randf() < 0.5:
		_put(PropFactory.prism_column(1), position_ + Vector3(0.2, height + 0.55 * size, -0.1) * Vector3(size, 1, size), Vector3(0.55, 0.7, 0.5) * size, _vary(SANDSTONE, 0.04), _rng.randf() * TAU)


## Palmera seca: tronco curvo en tres trozos y una copa de hojas caídas.
func _add_round_tree(position_: Vector3, size: float) -> void:
	_add_palm(position_, size, true)


func _add_palm(position_: Vector3, size: float, dry: bool) -> void:
	_contact_shadow(position_, 0.8 * size)
	var lean := _rng.randf_range(0.12, 0.3)
	var yaw := _rng.randf() * TAU
	var direction := Vector3(sin(yaw), 0, cos(yaw))
	var top := position_
	for i in 3:
		var bend := lean * (1.0 + i * 0.6)
		var segment := direction * sin(bend) * 0.9 * size + Vector3(0, cos(bend) * 0.9 * size, 0)
		var middle := top + segment * 0.5
		var tilt_axis := Vector3.UP.cross(direction).normalized()
		var basis := Basis(tilt_axis, bend) * Basis.from_scale(Vector3(0.16 - i * 0.02, 0.95, 0.16 - i * 0.02) * size)
		_batch.add(PropFactory.trunk(), _tint_material(ToonMaterials.Sway.NONE, true), Transform3D(basis, middle), _vary(PALM, 0.04), true)
		top += segment
	_foliage = true
	var frond := _vary(FROND.lerp(PALM, 0.55) if dry else FROND, 0.04)
	for i in 6:
		var angle := TAU * i / 6.0 + _rng.randf() * 0.3
		var out := Vector3(cos(angle), 0, sin(angle))
		_put(PropFactory.cone(6), top + out * 0.45 * size + Vector3(0, -0.12 * size, 0), Vector3(0.22, 0.85, 0.08) * size, frond, -angle + PI * 0.5, true, Vector3(0, 0, 1.15 if dry else 0.95))
	_foliage = false


## Duna baja de arena (la pieza baja del borde). Sin contorno: con él parecía un cráter;
## sin él se funde con el suelo como un montón de arena.
func _add_bush(position_: Vector3, size: float, _simple: bool = false) -> void:
	_put(PropFactory.mound(_rng.randi() % 4, 0.1), position_ + Vector3(0, 0.05 * size, 0), Vector3(1.6, 0.8, 1.25) * size, _vary(SAND_LIGHT, 0.03), _rng.randf() * TAU, false)


func _add_rock(position_: Vector3, size: float) -> void:
	_contact_shadow(position_, 1.6 * size)
	_put(PropFactory.blob_lite(_rng.randi() % 4, 0.22), position_ + Vector3(0, size * 0.25, 0), Vector3(size, size * 0.7, size * 0.85), _vary(SANDSTONE_DARK, 0.05), _rng.randf() * TAU)


# --- Elementos ---------------------------------------------------------------------------

func _build_portal() -> void:
	exit_portal = PortalArch.new()
	exit_portal.name = "ExitPortal"
	exit_portal.position = PORTAL_POSITION
	exit_portal.rotation.y = PI * 0.25
	add_child(exit_portal)
	exit_portal.setup("Volver a la Plaza del Corazón", Color(1.0, 0.86, 0.5))
	_add_obstacle(PORTAL_POSITION, 1.2)


## La caravana atascada: dos carros con toldo a rayas, uno hundido en la arena, cajas,
## barriles y la caravanera junto a ellos.
func _build_caravan() -> void:
	_add_cart(CARAVAN, 0.35, 0.0)
	_add_cart(CARAVAN + Vector3(3.2, 0, -2.6), -0.25, 0.22)
	for crate: Vector3 in [Vector3(-1.4, 0, 1.6), Vector3(-0.6, 0, 2.2), Vector3(2.0, 0, 1.0)]:
		var at := CARAVAN + crate
		_put(PropFactory.box(), at + Vector3(0, 0.25, 0), Vector3(0.55, 0.5, 0.55), _vary(CART_WOOD, 0.05), _rng.randf() * TAU)
	_put(PropFactory.box(), CARAVAN + Vector3(-0.6, 0.72, 2.2), Vector3(0.42, 0.42, 0.42), _vary(CART_WOOD.lightened(0.1), 0.04), 0.5)
	for barrel: Vector3 in [Vector3(2.6, 0, 0.2), Vector3(2.9, 0, 0.8)]:
		_put(PropFactory.prism_column(1), CARAVAN + barrel + Vector3(0, 0.3, 0), Vector3(0.28, 0.6, 0.28), _vary(CART_WOOD, 0.04))
		_put(PropFactory.prism_column(1), CARAVAN + barrel + Vector3(0, 0.3, 0), Vector3(0.3, 0.06, 0.3), Color(0.5, 0.5, 0.56))
	_add_obstacle(CARAVAN + Vector3(-1.0, 0, 1.9), 0.8, 1.2)
	_add_obstacle(CARAVAN + Vector3(2.75, 0, 0.5), 0.6, 1.2)
	npc_model = DunesNpcModel.new()
	npc_model.name = "Tamsa"
	npc_model.position = NPC_POSITION
	npc_model.rotation.y = PI * 0.25
	add_child(npc_model)
	_add_obstacle(NPC_POSITION, 0.45, 1.6)
	caravan = Interactable.new()
	caravan.name = "Tamsa"
	caravan.prompt = "Hablar con Tamsa"
	caravan.kind = Interactable.Kind.TALK
	caravan.radius = 2.4
	caravan.position = NPC_POSITION
	add_child(caravan)
	var marker := MinimapMarker.new()
	marker.kind = MinimapMarker.Kind.NPC
	marker.pin_to_edge = false
	caravan.add_child(marker)


## Un carro con toldo de lona a rayas. `sink`: cuánto se hunde en la arena (de lado).
func _add_cart(at: Vector3, yaw: float, sink: float) -> void:
	_contact_shadow(at, 1.9)
	var facing := Basis(Vector3.UP, yaw)
	var tilt := Vector3(0, 0, sink)
	_put(PropFactory.box(), at + Vector3(0, 0.62 - sink * 0.6, 0), Vector3(1.4, 0.5, 2.4), _vary(CART_WOOD, 0.03), yaw, true, tilt)
	# Toldo: media barra de lona con dos franjas turquesa.
	_put(PropFactory.blob_lite(1, 0.04), at + Vector3(0, 1.05 - sink * 0.6, 0), Vector3(0.78, 0.62, 1.2), CANVAS, yaw, true, tilt)
	# Dos franjas turquesa que abrazan la lona (un corte un poco más ancho de la misma forma).
	for stripe: float in [-0.55, 0.55]:
		_put(PropFactory.blob_lite(1, 0.04), at + facing * Vector3(0, 1.05 - sink * 0.6, stripe), Vector3(0.81, 0.645, 0.2), CANVAS_STRIPE, yaw, false, tilt)
	for side: float in [-1.0, 1.0]:
		for end: float in [-0.75, 0.75]:
			var wheel := at + facing * Vector3(side * 0.78, 0.38 - (sink * 0.7 if side > 0 else 0.0), end)
			_put(PropFactory.prism_column(1), wheel, Vector3(0.38, 0.08, 0.38), CART_WOOD.darkened(0.25), yaw, true, Vector3(0, 0, PI * 0.5))
	# Lanza del carro, caída en la arena.
	_put(PropFactory.box(), at + facing * Vector3(0, 0.25, -1.8), Vector3(0.1, 0.1, 1.4), CART_WOOD, yaw, false, Vector3(-0.25, 0, 0))
	_add_obstacle(at, 1.3, 1.8)


## El oasis seco: un cuenco de barro agrietado, piedras alrededor y dos palmeras secas.
func _build_oasis() -> void:
	_put(PropFactory.flagstone(), OASIS + Vector3(0, 0.02, 0), Vector3(2.6, 0.04, 2.1), Color(0.62, 0.5, 0.4), 0.3, false)
	_put(PropFactory.flagstone(), OASIS + Vector3(0.2, 0.04, -0.1), Vector3(1.6, 0.04, 1.3), Color(0.52, 0.42, 0.34), 0.8, false)
	for i in 7:
		var angle := TAU * i / 7.0 + 0.2
		_add_rock(OASIS + Vector3(cos(angle) * 2.9, 0, sin(angle) * 2.4), _rng.randf_range(0.35, 0.55))
	_add_palm(OASIS + Vector3(-2.6, 0, -1.8), 1.3, true)
	_add_palm(OASIS + Vector3(2.4, 0, 1.9), 1.1, true)
	_add_obstacle(OASIS + Vector3(-2.6, 0, -1.8), 0.35)
	_add_obstacle(OASIS + Vector3(2.4, 0, 1.9), 0.35)


## Dunas y rocas sueltas dentro del valle (dan forma sin tapar los caminos).
func _build_inner_dunes() -> void:
	var spots := [Vector3(-12.0, 0, -3.0), Vector3(7.5, 0, 4.5), Vector3(-1.0, 0, -11.0), Vector3(12.5, 0, 2.0), Vector3(-10.5, 0, 11.0), Vector3(5.0, 0, 13.0)]
	for spot: Vector3 in spots:
		if _path_amount(spot.x, spot.z) > 0.2:
			continue
		_add_bush(spot, _rng.randf_range(1.3, 1.9))
	for spot: Vector3 in [Vector3(-3.5, 0, -12.5), Vector3(13.0, 0, -5.0), Vector3(-13.0, 0, 7.0)]:
		_add_pine(spot, _rng.randf_range(0.8, 1.0))
		_add_obstacle(spot, 1.1)


## Matas secas, piedrecitas y algún cactus redondo.
func _build_scatter() -> void:
	var limit := half_size - 0.6
	for i in int(420 * decor_density):
		var point := Vector3(_rng.randf_range(-limit, limit), 0, _rng.randf_range(-limit, limit))
		if _rng.randf() > PropFactory.meadow(point.x, point.z):
			continue
		if _path_amount(point.x, point.z) > 0.4 or not is_free(point, 0.3):
			continue
		_put(PropFactory.grass_tuft(), point, Vector3.ONE * _rng.randf_range(0.7, 1.2), _vary(Color(0.78, 0.72, 0.46), 0.05), _rng.randf() * TAU, false)
	for i in int(40 * decor_density):
		var point := Vector3(_rng.randf_range(-limit, limit), 0, _rng.randf_range(-limit, limit))
		if not is_free(point, 0.4):
			continue
		_put(PropFactory.pebble(_rng.randi() % 4), point + Vector3(0, 0.05, 0), Vector3(0.2, 0.12, 0.18) * _rng.randf_range(0.8, 1.6), _vary(SANDSTONE, 0.06), _rng.randf() * TAU, false)
	for i in int(9 * decor_density):
		var point := Vector3(_rng.randf_range(-limit, limit), 0, _rng.randf_range(-limit, limit))
		if _path_amount(point.x, point.z) > 0.2 or not is_free(point, 0.8):
			continue
		var size := _rng.randf_range(0.7, 1.1)
		_put(PropFactory.blob_lite(0, 0.06), point + Vector3(0, 0.3 * size, 0), Vector3(0.32, 0.36, 0.32) * size, _vary(Color(0.42, 0.62, 0.4), 0.04), 0.0)
		_put(PropFactory.blob_lite(1, 0.06), point + Vector3(0.28, 0.32, 0.05) * size, Vector3(0.14, 0.2, 0.14) * size, _vary(Color(0.42, 0.62, 0.4), 0.04), 0.0)
		_add_obstacle(point, 0.35 * size, 1.0)


## Polvo gris de la tormenta: motas que flotan y ceniza que arrastra el viento.
func _build_dust() -> void:
	var motes := _make_particles(int(40 * decor_density), 6.0, Color(0.86, 0.82, 0.78), 0.04)
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(half_size, 1.2, half_size)
	motes.position = Vector3(0, 1.2, 0)
	motes.gravity = Vector3(0.4, 0.02, 0.2)
	add_child(motes)
	add_child(AmbientDrift.create(AmbientDrift.Kind.ASH, int(26 * decor_density), PackedColorArray([Color(0.78, 0.74, 0.7), Color(0.66, 0.62, 0.6), Color(0.9, 0.84, 0.72)])))
