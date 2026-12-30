class_name ClearingBuilder
extends ArenaBuilder
## El claro del portal (prólogo, docs/STORY.md §6.1): un claro del Bosque
## Esmeralda apagado por la Penumbra. Hierba de ceniza, árboles secos, el
## portal de piedra por el que llega el Viajero (lado lejano) y la guarida de
## la Raíz Apagada. Reutiliza el suelo, los límites y el decorado de
## ArenaBuilder con otra paleta y otro trazado.
##
## Al vencer a la Raíz, `restore()` devuelve el color en una onda desde la
## guarida (docs/STORY.md §7) y `light_portal()` reaviva el portal hacia la Plaza.
##
## El decorado se construye con sus colores de verdad; la Penumbra los apaga en
## el sombreador (`shaders/penumbra.gdshaderinc`) con materiales propios del
## claro, así que la arena y los personajes no se ven afectados.

signal restoration_finished

const ASH_GRASS := Color(0.42, 0.66, 0.27)
const DEAD_WOOD := Color(0.6, 0.45, 0.33)
const DEAD_WOOD_DARK := Color(0.44, 0.33, 0.26)
const ASH_PINE := Color(0.24, 0.56, 0.36)
const ASH_LEAF := Color(0.44, 0.72, 0.32)
## Hasta dónde llega la onda de color (cubre el claro y el bosque de alrededor).
const RESTORE_REACH := 46.0
const RESTORE_TIME := 4.2
const PENUMBRA := Color(0.68, 0.42, 1.0)
## Luz del portal reavivado (la del Corazón).
const HEART_LIGHT := Color(1.0, 0.86, 0.45)

const PORTAL_POSITION := Vector3(-8.5, 0.0, -8.5)
const LAIR_POSITION := Vector3(5.0, 0.0, -4.0)
const CLEARING_PATHS: Array = [
	[Vector2(-8.5, -8.5), Vector2(-1.5, -1.0)],
	[Vector2(-1.5, -1.0), Vector2(5.0, -4.0)],
	[Vector2(-1.5, -1.0), Vector2(3.0, 9.0)],
]
const CLEARING_RADIUS := 3.2

## Portal de vuelta (se enciende al acabar el prólogo).
var portal: Interactable
var _portal_glow: MeshInstance3D
var _portal_light: OmniLight3D
var _portal_sparks: CPUParticles3D
## Ya ha vuelto el color (o está volviendo).
var restored := false
## Bruma baja de la Penumbra (v0.92.0).
var _mist: CPUParticles3D
## La Penumbra sigue puesta en los materiales (se quita al terminar de restaurar).
var _penumbra_on := true
## Materiales que apaga la Penumbra (suelo y decorado del claro).
var _tinted: Array[ShaderMaterial] = []
var _tint_cache: Dictionary = {}
## Focos de color del sombreador (xyz centro, w radio; 0 = sin usar).
var _spots := PackedVector4Array([Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO])
## Franja dorada de cada foco: sólo mientras su onda avanza (penumbra.gdshaderinc).
var _fronts := Vector4.ZERO
## Lo que sólo existe con el claro restaurado (flores) y su lote.
var _blooms: Node3D
var _bloom_batch := MeshBatcher.new()
## Lo que sólo existe con la Penumbra (brotes de la guarida).
var _gloom: Node3D
var _gloom_batch := MeshBatcher.new()
var _target_batch: MeshBatcher
var _pool: MeshInstance3D
var _ash: CPUParticles3D
## Hojas que caen: secas mientras la zona está marchita, verdes al restaurarla.
var _leaves: AmbientDrift
const DRY_LEAVES := [Color(0.55, 0.47, 0.38), Color(0.62, 0.55, 0.45), Color(0.45, 0.4, 0.36)]
const LIVE_LEAVES := [Color(0.42, 0.68, 0.3), Color(0.55, 0.78, 0.34), Color(0.95, 0.62, 0.3)]
var _fireflies: CPUParticles3D


func _init() -> void:
	# Las copias de material de los lotes fundidos (MeshBatcher.bake_cell) también se
	# apagan. Aquí y no en build(): el bosque lo sobrescribe sin llamar al de la clase.
	for batch: MeshBatcher in [_batch, _bloom_batch, _gloom_batch]:
		batch.material_added = _track_baked


func build() -> void:
	_bloom_batch.cell_size = BATCH_CELL
	_gloom_batch.cell_size = BATCH_CELL
	# v1.0.1: claro pequeño, como la Plaza: las sombras de cada grupo de decorado, en una malla
	# (eran 77 llamadas de sombra en el prólogo).
	for batch: MeshBatcher in [_batch, _bloom_batch, _gloom_batch]:
		batch.shadow_cell = PLAZA_SHADOW
	# (Main cambia el guion del nodo Arena: los valores se fijan aquí, no en la escena.)
	half_size = 13.0
	layout_seed = 11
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
	_build_clearing_ruins()
	_build_portal()
	_build_lair()
	_build_border_decor()
	_build_scatter()
	_batch.commit(self)
	_blooms = Node3D.new()
	_blooms.name = "Blooms"
	_blooms.visible = false
	_blooms.scale = Vector3(1, 0.02, 1)
	add_child(_blooms)
	_bloom_batch.commit(_blooms)
	_gloom = Node3D.new()
	_gloom.name = "Gloom"
	add_child(_gloom)
	_gloom_batch.commit(_gloom)
	_build_ash()


func player_start() -> Vector3:
	return PORTAL_POSITION + Vector3(2.0, 0.0, 2.0)


## Prólogo: grupos pequeños camino de la guarida (sin los nuevos tipos del bosque).
## v0.84.0: en orden de salida (EnemySpawner.staged): de cerca del portal hacia fuera, y
## los dos primeros grupos sin esporas (primero se aprende a pegar y a rodar).
func camp_layout() -> Array:
	return [
		{"at": Vector3(-1.5, 0, -6.5), "members": [&"slime", &"slime"]},
		{"at": Vector3(-6.0, 0, 3.5), "members": [&"slime", &"slime"]},
		{"at": Vector3(2.5, 0, 4.0), "members": [&"slime", &"slime", &"spore"]},
		{"at": Vector3(-8.0, 0, 9.0), "members": [&"slime", &"spore"]},
		{"at": Vector3(8.5, 0, 7.5), "members": [&"spore", &"slime"]},
	]


func secret_spots() -> Dictionary:
	return {}


func training_dummy_points() -> Array[Vector3]:
	return []


func boss_point(boss_id: StringName) -> Vector3:
	match boss_id:
		&"withered_root":
			return LAIR_POSITION
		&"gel_guard":
			return Vector3(0.5, 0.0, 1.5)
	return Vector3.INF


## El portal recupera la luz: se puede volver a cruzar.
func light_portal(animated: bool = true) -> void:
	if portal.enabled:
		return
	portal.enabled = true
	_portal_sparks.emitting = true
	var marker := MinimapMarker.new()
	marker.kind = MinimapMarker.Kind.OBJECTIVE
	portal.add_child(marker)
	var glow_material := _portal_glow.material_override as StandardMaterial3D
	var lit := Color(HEART_LIGHT.r, HEART_LIGHT.g, HEART_LIGHT.b, 0.75)
	if not animated:
		glow_material.albedo_color = lit
		_portal_light.light_energy = 1.4
		return
	var tween := create_tween().set_parallel(true)
	tween.tween_property(glow_material, "albedo_color", lit, 1.2)
	tween.tween_property(_portal_light, "light_energy", 1.4, 1.2)
	CombatFX.burst(PORTAL_POSITION + Vector3(0, 1.6, 0), Color(1.6, 1.4, 0.7), 24, 4.0, 0.12, 0.8, 0.0, 180.0)


## El color vuelve en una onda desde `origin`; florece el claro y salen luciérnagas.
## Sin animar (partida que se retoma): todo restaurado al instante.
func restore(origin: Vector3, animated: bool = true) -> void:
	if restored:
		return
	restored = true
	_spots[0] = Vector4(origin.x, origin.y, origin.z, 0.0)
	_ash.emitting = false
	_mist.emitting = false
	_leaves.set_colors(PackedColorArray(LIVE_LEAVES))
	_fireflies.emitting = true
	_blooms.visible = true
	if not animated:
		_finish_restore()
		return
	RestoreWave.play(origin, RESTORE_REACH, RESTORE_TIME, 1.2)
	var tween := create_tween().set_parallel(true)
	_set_front(0, 1.0)
	tween.tween_method(_set_restore_radius, 0.0, RESTORE_REACH, RESTORE_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(_blooms, "scale", Vector3.ONE, 1.4).set_delay(1.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var pool_material := _pool.material_override as StandardMaterial3D
	tween.tween_property(pool_material, "albedo_color:a", 0.0, 1.5)
	tween.tween_property(_gloom, "scale", Vector3(1, 0.02, 1), 0.8)
	tween.chain().tween_callback(_finish_restore)


func _set_restore_radius(radius: float) -> void:
	_set_spot_radius(0, radius)


## Radio de un foco de color (y se pasa a todos los materiales apagables).
func _set_spot_radius(index: int, radius: float) -> void:
	_spots[index].w = radius
	for material in _tinted:
		material.set_shader_parameter(&"restore_spots", _spots)


## Enciende o apaga la franja dorada de un foco.
func _set_front(index: int, value: float) -> void:
	_fronts[index] = value
	for material in _tinted:
		material.set_shader_parameter(&"restore_fronts", _fronts)


## Onda de color animada de un foco: la franja se enciende, el radio crece hasta `reach`
## y al llegar la franja se apaga en medio segundo. Devuelve el tween (para encadenar).
## Cuánta Penumbra hay en un punto (1 = gris del todo, 0 = color de vuelta), como la
## calcula penumbra.gdshaderinc. La usa ZoneLight (v0.92.0) para la luz de la Penumbra.
func penumbra_at(point: Vector3) -> float:
	if not _penumbra_on:
		return 0.0
	var restored_amount := 0.0
	for spot in _spots:
		if spot.w <= 0.0:
			continue
		var distance := Vector2(point.x - spot.x, point.z - spot.z).length()
		restored_amount = maxf(restored_amount, 1.0 - smoothstep(spot.w - 2.5, spot.w, distance))
	return 1.0 - restored_amount


func _wave(index: int, reach: float, time: float) -> Tween:
	_set_front(index, 1.0)
	var tween := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_method(func(radius: float) -> void: _set_spot_radius(index, radius), 0.0, reach, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_method(func(value: float) -> void: _set_front(index, value), 1.0, 0.0, 0.5)
	return tween


func _finish_restore() -> void:
	_set_front(0, 0.0)
	_penumbra_on = false
	# Sin Penumbra el sombreador se salta todo el cálculo.
	for material in _tinted:
		material.set_shader_parameter(&"penumbra", 0.0)
	_blooms.scale = Vector3.ONE
	_pool.visible = false
	_gloom.visible = false
	restoration_finished.emit()


## Decorado del claro: material propio (apagable) en el lote que toque.
func _put(mesh: Mesh, position_: Vector3, scale_: Vector3, color: Color, yaw: float = 0.0, shadow: bool = true, tilt: Vector3 = Vector3.ZERO) -> void:
	var basis := Basis.from_euler(Vector3(tilt.x, yaw, tilt.z)) * Basis.from_scale(scale_)
	var batch := _target_batch if _target_batch else _batch
	batch.add(mesh, tint_material(_sway_for(mesh), shadow), Transform3D(basis, position_), color, shadow)


## Material de decorado apagable por la Penumbra (uno por combinación, compartido; también
## lo usan los trozos del bosque).
func tint_material(sway: ToonMaterials.Sway, shadow: bool) -> ShaderMaterial:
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


## Material de las manchas de suelo (charco o ceniza), apagable por la Penumbra.
func patch_material(wet: bool) -> ShaderMaterial:
	var key := "patch|%s" % wet
	if not _tint_cache.has(key):
		var material := ToonMaterials.ground_patch(wet).duplicate() as ShaderMaterial
		_dim(material)
		_tint_cache[key] = material
	return _tint_cache[key]


## Una mancha de suelo (`tint` sólo aclara u oscurece).
func _put_patch(wet: bool, at: Vector3, scale_: Vector3, tint: Color = Color.WHITE, yaw: float = 0.0) -> void:
	var batch := _target_batch if _target_batch else _batch
	batch.add(PropFactory.ground_patch(), patch_material(wet), Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(scale_), at), tint, false)


## Una copia hecha por la fusión del lote: sigue los focos de color como su original (la
## copia ya trae sus valores; si la Penumbra está apagada, no hace falta apuntarla).
func _track_baked(material: ShaderMaterial) -> void:
	if float(material.get_shader_parameter(&"penumbra")) > 0.0:
		_tinted.append(material)


## Pasa a la Penumbra una pieza montada con materiales compartidos (v1.0.1: las lomas se
## quedaban verdes en el bosque gris). Cada material compartido tiene una sola copia.
func _dim_tree(root: Node) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var piece := node as MeshInstance3D
		if piece.material_override is ShaderMaterial:
			piece.material_override = _dim_copy(piece.material_override as ShaderMaterial)
			continue
		for i in piece.get_surface_override_material_count():
			var material := piece.get_active_material(i) as ShaderMaterial
			if material:
				piece.set_surface_override_material(i, _dim_copy(material))


func _dim_copy(material: ShaderMaterial) -> ShaderMaterial:
	if material.shader != ToonMaterials.TOON_SHADER:
		return material
	var key := "own|%d" % material.get_instance_id()
	if not _tint_cache.has(key):
		var copy := material.duplicate() as ShaderMaterial
		_dim(copy)
		_tint_cache[key] = copy
	return _tint_cache[key]


func _dim(material: ShaderMaterial) -> void:
	material.set_shader_parameter(&"penumbra", 1.0)
	material.set_shader_parameter(&"restore_spots", _spots)
	material.set_shader_parameter(&"restore_fronts", _fronts)
	_tinted.append(material)


# --- Trazado ------------------------------------------------------------------

func _path_amount(x: float, z: float) -> float:
	var point := Vector2(x, z)
	var wobble := _noise.get_noise_2d(x * 4.0, z * 4.0) * 0.35
	var amount := 1.0 - smoothstep(CLEARING_RADIUS - 0.3, CLEARING_RADIUS + 0.6, point.distance_to(Vector2(-1.5, -1.0)) + wobble)
	for path: Array in CLEARING_PATHS:
		var closest := Geometry2D.get_closest_point_to_segment(point, path[0], path[1])
		amount = maxf(amount, 1.0 - smoothstep(0.7, 1.35, point.distance_to(closest) + wobble))
	return amount


func _gate_positions() -> Array[Vector3]:
	return []


func _ground_material() -> ShaderMaterial:
	var material := super._ground_material()
	# v0.90.0: pradera con flores, trébol y guijarros (no en calidad baja).
	material.set_shader_parameter(&"meadow", 1.0 if GraphicsSettings.decor_scale() >= 0.75 else 0.0)
	_dim(material)
	return material


# --- Elementos ------------------------------------------------------------------

func _build_clearing_ruins() -> void:
	_add_stump(Vector3(-4.5, 0, 4.0), 0.9)
	_add_stump(Vector3(6.5, 0, 5.5), 0.7)
	_add_rock_cluster(Vector3(-9.0, 0, 3.5), 1.1)
	_add_rock_cluster(Vector3(8.5, 0, -9.5), 1.0)
	_add_dead_tree(Vector3(-2.5, 0, -7.5), 1.1, true)
	_add_dead_tree(Vector3(9.5, 0, -2.0), 0.9, true)


## Arco de piedra en anillo, de cara a la cámara, con el velo del portal dentro.
func _build_portal() -> void:
	var base := PORTAL_POSITION
	var yaw := PI * 0.25
	var facing := Basis(Vector3.UP, yaw)
	# Peana alargada bajo el arco y dos losas delante (por donde salió el Viajero).
	_put(PropFactory.box(), base + Vector3(0, 0.1, 0), Vector3(4.0, 0.2, 1.0), STONE_DARK, yaw)
	for step in [1.0, 1.8]:
		_put(PropFactory.flagstone(), base + facing * Vector3(0, 0.04, step), Vector3(0.7, 0.06, 0.5), _vary(STONE, 0.04), yaw, false)
	var radius := 1.55
	var stones := 11
	for i in stones:
		var angle := PI * i / (stones - 1)
		var local := Vector3(cos(angle) * radius, 0.25 + sin(angle) * radius * 1.15, 0)
		var at := base + facing * local
		_put(PropFactory.box(), at, Vector3(0.5, 0.42, 0.5), _vary(STONE, 0.05), yaw, true, Vector3(0, 0, angle - PI * 0.5))
	for side: float in [-1.0, 1.0]:
		_put(PropFactory.prism_column(1), base + facing * Vector3(side * radius, 0.3, 0), Vector3(0.42, 0.6, 0.42), STONE_DARK, yaw)
	# Velo: disco vertical, apagado (gris violáceo) hasta que vuelve la luz.
	_portal_glow = MeshInstance3D.new()
	_portal_glow.name = "PortalVeil"
	var disc := CylinderMesh.new()
	disc.top_radius = radius - 0.25
	disc.bottom_radius = radius - 0.25
	disc.height = 0.02
	disc.radial_segments = 24
	_portal_glow.mesh = disc
	_portal_glow.material_override = ToonMaterials.unshaded(Color(0.55, 0.45, 0.7, 0.35), true, true).duplicate()
	_portal_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_portal_glow.transform = Transform3D(facing * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(1, 1, 1.15)), base + Vector3(0, 0.25 + radius * 0.55, 0))
	add_child(_portal_glow)
	_portal_light = OmniLight3D.new()
	_portal_light.light_color = HEART_LIGHT
	_portal_light.light_energy = 0.0
	_portal_light.omni_range = 4.0
	_portal_light.position = base + Vector3(0.8, 1.5, 0.8)
	add_child(_portal_light)
	_portal_sparks = _make_particles(16, 2.0, Color(1.6, 1.35, 0.7), 0.05)
	_portal_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_portal_sparks.emission_sphere_radius = 1.0
	_portal_sparks.position = base + Vector3(0, 1.4, 0)
	_portal_sparks.gravity = Vector3(0, 0.3, 0)
	_portal_sparks.emitting = false
	add_child(_portal_sparks)
	_add_obstacle(base, 1.2)
	portal = Interactable.new()
	portal.name = "Portal"
	portal.prompt = "Cruzar el portal"
	portal.kind = Interactable.Kind.DOOR
	portal.radius = 2.8
	portal.enabled = false
	portal.position = base
	add_child(portal)


## Guarida de la Raíz: charco de Penumbra, raíces muertas que asoman y brotes violetas.
func _build_lair() -> void:
	var base := LAIR_POSITION
	var pool := MeshInstance3D.new()
	_pool = pool
	pool.name = "PenumbraPool"
	var disc := CylinderMesh.new()
	disc.top_radius = 2.6
	disc.bottom_radius = 2.6
	disc.height = 0.01
	disc.radial_segments = 28
	pool.mesh = disc
	pool.material_override = ToonMaterials.unshaded(Color(0.22, 0.12, 0.3, 0.45), true).duplicate()
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.position = base + Vector3(0, 0.03, 0)
	add_child(pool)
	for i in 9:
		var angle := TAU * i / 9.0 + _rng.randf_range(-0.2, 0.2)
		var at := base + Vector3(cos(angle), 0, sin(angle)) * _rng.randf_range(2.6, 3.4)
		var tilt := Vector3(sin(angle) * 0.6, 0, -cos(angle) * 0.6)
		_put(PropFactory.cone(6), at + Vector3(0, 0.35, 0), Vector3(0.16, 0.9, 0.16) * _rng.randf_range(0.8, 1.3), _vary(DEAD_WOOD_DARK, 0.04), angle, true, tilt)
	_target_batch = _gloom_batch
	for i in 4:
		var angle := TAU * i / 4.0 + 0.7
		_put(PropFactory.blob_lite(i), base + Vector3(cos(angle), 0, sin(angle)) * 3.0 + Vector3(0, 0.12, 0), Vector3.ONE * 0.12, PENUMBRA, 0.0, false)
	_target_batch = null


func _add_stump(base: Vector3, size: float) -> void:
	_contact_shadow(base, 0.9 * size)
	_put(PropFactory.trunk(), base + Vector3(0, 0.3 * size, 0), Vector3(0.55, 0.6, 0.55) * size, _vary(DEAD_WOOD))
	_put(PropFactory.flagstone(), base + Vector3(0, 0.61 * size, 0), Vector3(0.48, 0.05, 0.48) * size, Color(0.66, 0.6, 0.52), 0.0, false)
	_add_obstacle(base, 0.6 * size)


## Árbol seco: tronco gris y ramas desnudas.
func _add_dead_tree(base: Vector3, size: float, solid: bool = false) -> void:
	_contact_shadow(base, 0.8 * size)
	var height := 2.6 * size
	_put(PropFactory.trunk(), base + Vector3(0, height * 0.5, 0), Vector3(0.24, height, 0.24) * Vector3(size, 1, size), _vary(DEAD_WOOD))
	for i in 4:
		var angle := TAU * i / 4.0 + _rng.randf_range(-0.4, 0.4)
		var up := height * _rng.randf_range(0.55, 0.9)
		var length := _rng.randf_range(0.8, 1.3) * size
		var direction := Vector3(cos(angle), 0, sin(angle))
		var tilt := Vector3(sin(angle), 0, -cos(angle)) * -0.9
		_put(PropFactory.trunk(), base + Vector3(0, up, 0) + direction * length * 0.4 + Vector3(0, length * 0.3, 0), Vector3(0.07, length, 0.07) * Vector3(size, 1, size), _vary(DEAD_WOOD_DARK), 0.0, true, tilt)
	if solid:
		_add_obstacle(base, 0.4 * size)


func _add_pine(position_: Vector3, size: float) -> void:
	# Casi la mitad del bosque está seco; el resto, gris.
	if _rng.randf() < 0.45:
		_add_dead_tree(position_, size)
		return
	_contact_shadow(position_, 1.1 * size)
	_put(PropFactory.trunk(), position_ + Vector3(0, 0.45 * size, 0), Vector3(0.22, 0.9, 0.22) * size, _vary(DEAD_WOOD))
	_foliage = true
	var color := _vary(ASH_PINE, 0.04)
	var tiers := [[1.25, 1.3, 1.25], [0.98, 1.1, 2.0], [0.68, 0.95, 2.7]]
	for tier: Array in tiers:
		_put(PropFactory.cone(10), position_ + Vector3(0, tier[2] * size, 0), Vector3(tier[0], tier[1], tier[0]) * size, color, _rng.randf() * TAU)
		color = color.lightened(0.05)
	_foliage = false


func _add_round_tree(position_: Vector3, size: float) -> void:
	_contact_shadow(position_, 0.95 * size)
	_put(PropFactory.trunk(), position_ + Vector3(0, 0.6 * size, 0), Vector3(0.2, 1.2, 0.2) * size, _vary(DEAD_WOOD))
	_foliage = true
	var color := _vary(ASH_LEAF, 0.04)
	_put(PropFactory.blob_lite(_rng.randi() % 4), position_ + Vector3(0, 1.75 * size, 0), Vector3(1.0, 0.82, 1.0) * size, color, _rng.randf() * TAU)
	_foliage = false


func _add_bush(position_: Vector3, size: float, _simple: bool = false) -> void:
	_contact_shadow(position_, 0.85 * size)
	_foliage = true
	var color := _vary(ASH_LEAF.darkened(0.12), 0.04)
	_put(PropFactory.blob_lite(_rng.randi() % 4), position_ + Vector3(0, 0.3 * size, 0), Vector3(0.7, 0.45, 0.65) * size, color, _rng.randf() * TAU)
	_foliage = false


func _build_scatter() -> void:
	var limit := half_size - 0.6
	for i in int(900 * decor_density):
		var point := Vector3(_rng.randf_range(-limit, limit), 0, _rng.randf_range(-limit, limit))
		if _rng.randf() > PropFactory.meadow(point.x, point.z):
			continue
		if _path_amount(point.x, point.z) > 0.4 or not is_free(point, 0.3) or point.distance_to(LAIR_POSITION) < 2.8:
			continue
		_put(PropFactory.grass_tuft(), point, Vector3.ONE * _rng.randf_range(0.8, 1.4), _vary(ASH_GRASS, 0.04), _rng.randf() * TAU, false)
	for i in int(24 * decor_density):
		var point := Vector3(_rng.randf_range(-limit, limit), 0, _rng.randf_range(-limit, limit))
		if not is_free(point, 0.5):
			continue
		_put(PropFactory.pebble(_rng.randi() % 4), point + Vector3(0, 0.05, 0), Vector3(0.22, 0.14, 0.2) * _rng.randf_range(0.8, 1.6), _vary(STONE, 0.05), _rng.randf() * TAU, false)
	# Lo que florece al volver el color (también donde estaba la guarida).
	_target_batch = _bloom_batch
	var flower_colors := [Color(1, 0.95, 0.9), Color(1, 0.85, 0.3), Color(1, 0.5, 0.65), Color(0.6, 0.7, 1.0)]
	# Manchas de flores (v0.70.0): menos y más llenas, con un color principal y otro
	# salpicado, más apretadas en el centro.
	for cluster in int(22 * decor_density):
		var center := Vector3(_rng.randf_range(-limit, limit), 0, _rng.randf_range(-limit, limit))
		if cluster < 6:
			center = LAIR_POSITION + Vector3(_rng.randf_range(-2.2, 2.2), 0, _rng.randf_range(-2.2, 2.2))
		var main_color: Color = flower_colors[_rng.randi() % flower_colors.size()]
		var accent: Color = flower_colors[_rng.randi() % flower_colors.size()]
		for i in _rng.randi_range(6, 12):
			var color := accent if _rng.randf() < 0.25 else main_color
			var spread := _rng.randf()
			var angle := _rng.randf() * TAU
			var point := center + Vector3(cos(angle), 0, sin(angle)) * spread * spread * 1.4
			if _path_amount(point.x, point.z) > 0.3 or not is_free(point, 0.2):
				continue
			_put(PropFactory.flower(), point, Vector3.ONE * _rng.randf_range(0.8, 1.25), color, _rng.randf() * TAU, false)
	for i in int(60 * decor_density):
		var point := Vector3(_rng.randf_range(-limit, limit), 0, _rng.randf_range(-limit, limit))
		if _path_amount(point.x, point.z) > 0.4 or not is_free(point, 0.3):
			continue
		_put(PropFactory.grass_tuft(), point, Vector3.ONE * _rng.randf_range(1.0, 1.5), _vary(GRASS_BLADE, 0.05), _rng.randf() * TAU, false)
	_target_batch = null


## Bruma de la Penumbra (v0.92.0): nubes planas, lilas y muy transparentes que se
## arrastran a ras de suelo con el viento. Pocas y grandes (una docena); en calidad baja,
## ninguna (es transparencia que cubre mucha pantalla).
func _make_gloom_mist() -> CPUParticles3D:
	var mist := CPUParticles3D.new()
	mist.name = "GloomMist"
	mist.amount = maxi(int(14 * decor_density), 1)
	mist.emitting = GraphicsSettings.decor_scale() >= 0.75
	mist.lifetime = 9.0
	mist.preprocess = mist.lifetime
	mist.local_coords = false
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.position = Vector3(0, 0.35, 0)
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	quad.orientation = PlaneMesh.FACE_Y
	mist.mesh = quad
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 64
	texture.height = 64
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = texture
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mist.material_override = material
	mist.color = Color(0.74, 0.72, 0.88, 0.32)
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	mist.color_ramp = fade
	mist.direction = Vector3(0.93, 0, 0.37)
	mist.spread = 25.0
	mist.flatness = 1.0
	mist.gravity = Vector3.ZERO
	mist.initial_velocity_min = 0.25
	mist.initial_velocity_max = 0.5
	mist.angle_min = 0.0
	mist.angle_max = 360.0
	mist.particle_flag_rotate_y = true
	mist.scale_amount_min = 3.0
	mist.scale_amount_max = 5.5
	return mist


## Ceniza que cae despacio en lugar de las motas doradas.
func _build_ash() -> void:
	var ash := _make_particles(int(40 * decor_density), 8.0, Color(0.75, 0.72, 0.78), 0.03)
	ash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ash.emission_box_extents = Vector3(half_size, 1.5, half_size)
	ash.position = Vector3(0, 2.5, 0)
	ash.gravity = Vector3(0, -0.12, 0)
	add_child(ash)
	_ash = ash
	_leaves = AmbientDrift.create(AmbientDrift.Kind.LEAVES, int(18 * decor_density), PackedColorArray(DRY_LEAVES))
	add_child(_leaves)
	_mist = _make_gloom_mist()
	_mist.emission_box_extents = Vector3(half_size, 0.05, half_size)
	add_child(_mist)
	# Luciérnagas: vuelven con el color.
	_fireflies = _make_particles(int(26 * decor_density), 4.0, Color(1.3, 1.5, 0.5), 0.045)
	_fireflies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_fireflies.emission_box_extents = Vector3(half_size, 0.6, half_size)
	_fireflies.position = Vector3(0, 0.9, 0)
	_fireflies.gravity = Vector3(0, 0.05, 0)
	_fireflies.initial_velocity_max = 0.5
	_fireflies.emitting = false
	add_child(_fireflies)
