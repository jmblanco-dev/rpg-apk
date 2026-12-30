class_name ForestBuilder
extends ClearingBuilder
## Región 1 — Bosque sin color, el exterior (prompt 4, docs/REGION1.md). Rehecho
## desde cero: sustituye al Bosque Esmeralda de las tres hogueras.
##
## v0.52.0: un mapa de 240 × 200 m que se carga por trozos (ChunkStreamer + ForestDecor:
## suelo, árboles, hierba, rocas de acantilado y bordes). Aquí se construye lo fijo, que
## está siempre: aldea, fogatas, higueras, cascada y su puzzle, puertas, recinto de espinas,
## nido, el río con su puente y sus vados, y las colisiones del trazado (ForestLayout:
## acantilados, raíces gigantes y zarzas). RegionOne guarda las posiciones.
## Siete subzonas: Aldea de Rama (base, junto al portal), Bosque marchito (centro), Cascada
## gris (norte), Claro de la higuera (oeste), Hondonada húmeda (sur), Cresta de ceniza (este,
## en alto, al otro lado del río) y Ciénaga de raíces (noroeste, la Raíz Apagada). Puertas:
## la cueva (acantilado del oeste) y el templo (esquina del noroeste, sellado por raíces hasta
## despertar las tres higueras).
## Lo alto (acantilados, cascada, templo) va en los lados lejanos (-X/-Z).
##
## Color: cada higuera despierta abre un foco de color (restore_spots 0–2); el cristal,
## al volver, el cuarto y quita la Penumbra (restore_forest). Los trozos usan los mismos
## materiales apagables (tint_material), así que el color les llega igual.
## Lo que depende de la partida (esquirlas, cofres, semillas, focos, alimañas) lo pone
## RegionDirector; el decorado deja libre su sitio (ForestLayout.reserved_points).

const FIG_TIME := 3.2
const HUT_ROOF := Color(0.5, 0.42, 0.4)
const CLIFF := Color(0.55, 0.54, 0.58)
## Lo que multiplica a la hierba en cada paraje (en lineal) y qué parte de las flores queda:
## ceniza pajiza, ciénaga oliva y apagada, Hondonada fría, claro dorado… La aldea, sin tocar.
const ZONE_GRASS := {
	&"ridge": Vector4(1.55, 0.72, 1.35, 0.25),
	&"marsh": Vector4(0.8, 0.66, 0.9, 0.35),
	&"hollow": Vector4(0.6, 0.86, 2.1, 0.8),
	&"fig_glade": Vector4(1.32, 1.04, 0.8, 1.0),
	&"waterfall": Vector4(0.82, 1.0, 1.5, 1.0),
	&"withered": Vector4(1.3, 0.88, 1.0, 0.7),
}
## Tinte de los riscos (`PropFactory.crag` ya trae su gris en los vértices).
const CRAG_TINT := Color(0.95, 0.95, 0.95)
const WATER_GRAY := Color(0.62, 0.66, 0.72, 0.75)
const WATER_LIVE := Color(0.45, 0.72, 0.95, 0.8)
## Lecho del río y orilla mojada (v0.61.0).
## Agua animada (v0.50.3): un solo material para estanque, canal y cascada.
enum Water { POOL, CHANNEL, FALL, RIVER }
const HEART_VEIL := Color(1.0, 0.86, 0.45)
const ROOT_WOOD := Color(0.42, 0.31, 0.36)
const BRIDGE_WOOD := Color(0.62, 0.46, 0.32)

## Portal de vuelta a la Plaza (siempre encendido).
var exit_portal: PortalArch
var rama: Interactable
var rama_model: RamaModel
var sefi: Interactable
## v0.75.0: vecinos de la aldea (RegionVillagers): id → Interactable para hablar.
var villagers := {}
## v0.76.0: sus modelos (id → ForestNpcModel), para la fiesta del final del capítulo.
var villager_models := {}
var sefi_model: ForestNpcModel
var set_stone: Interactable
## Fogatas de este mapa {id: RegionCampfire} (las enciende RegionDirector).
var campfires: Dictionary = {}
var figs: Array[FigTree] = []
var cave_door: PortalArch
## Boca de la gruta de la cascada (v1.0): tras la cortina, lleva al interior (GROTTO).
var grotto_door: PortalArch
var temple_door: PortalArch
## v0.82.0: la boca de la Hondonada del Draco (RegionOne.LAIR_DOOR). La cierran raíces
## vivas hasta «El latido bajo el templo» (open_lair).
var lair_door: PortalArch
var _lair_roots: Node3D
var _lair_root_shape: CollisionShape3D
var _temple_seal: Node3D
## v0.73.0: el sello de raíces se abre a mano al final de «El sello de raíces».
var seal_interactable: Interactable
## Techo de roca de la gruta tras la cascada: se aclara con el héroe dentro.
var _grotto_fade := 0.0
## v0.85.0: la cortina de la cascada (ancha y alta: ella sola oculta el hueco), lo que se
## aclara con el héroe dentro, y la poza que queda al vaciar el estanque (se vadea).
const CURTAIN_WIDTH := 8.4
const CURTAIN_HEIGHT := 7.6
const CURTAIN_GHOST_ALPHA := 0.16
const SHALLOW_POOL := 0.9
const SHALLOW_ALPHA := 0.5
var _water_live := false
## Rocas del lado de la cámara que se quitan con el héroe tras la cascada.
var _grotto_occluders: Node3D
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
## Trozos del mapa (se enganchan alrededor del héroe) y su generador.
var streamer: ChunkStreamer
var decor: ForestDecor
## Cajas sólidas de `_collider` (casas, muros…): también cuentan para `is_free`.
var _solid_boxes: Array[CollisionShape3D] = []
var _river_water: Array[MeshInstance3D] = []
## v1.0: agua que sólo cambia de color con la región (el arroyo de la poza, el manantial de
## la Peña): aparte del río, cuyos tramos reciben sus obstáculos por índice.
var _still_water: Array[MeshInstance3D] = []
## Piedras y postes metidos en el río: x, z, radio (espuma y estela, v0.63.0).
var _water_obstacles: Array[Vector3] = []
## ¿Estaba el héroe en el agua? Y cuánto falta para su siguiente onda.
var _hero_wet := false
var _mill_dust: CPUParticles3D
## Rocío de los vados y bruma de la cascada (se apagan con la calidad gráfica Baja).
var _water_spray: Array[CPUParticles3D] = []
var _wade_wait := 0.0
## Partículas de ambiente que siguen al héroe (el mapa es demasiado grande para llenarlo).
var _followers: Array[Node3D] = []
## Atajos (v0.54.0): id → ShortcutGate. RegionDirector los abre y guarda.
var shortcuts: Dictionary = {}
## Pasos del Cántaro de savia (v0.59.0, SapSpots): id del semillero → Seedbed y su paso
## (TempleDoor fuera del templo). El SapJug los riega y abre.
## Piezas de las secundarias de la v0.60.0 (canal, miradores y círculo de la Penumbra).
var side: SideProps.Built
## Piezas que se mueven, a la espera de `_merge_moving`.
var _moving: Array[MeshInstance3D] = []
var sap_beds: Dictionary = {}
var sap_gates: Dictionary = {}


## Lado de las celdas en que se funden los lotes pequeños de decorado quieto (v1.0,
## MeshBatcher.bake_cell): la cascada bajó de 156 a 134 llamadas de dibujo. Sólo en el
## bosque: en la cueva, con pocas piezas, subían los triángulos más que bajaban las llamadas.
const BAKE_CELL := 20.0
## v1.0.1: también los trozos de lotes partidos con estas piezas o menos (MeshBatcher.bake_split).
const BAKE_SPLIT := 24
## Lado de las celdas de las mallas «sólo sombra» del decorado colocado (v1.0,
## MeshBatcher.shadow_cell). Las sombras llegan a 36 m de la cámara: con celdas de 40 m
## entran 3–4 en vez de 7 con las de 20.
const SHADOW_CELL := 40.0


## v1.0.2: lo que cae en una meseta (ForestLayout.PLATEAUS) va arriba. Las piezas de los
## lotes suben al añadirse; los nodos sueltos (fogatas, cofres, PNJ, carteles), al entrar.
static func _plateau_lift(at: Vector3) -> float:
	return ForestLayout.plateau_at(Vector2(at.x, at.z))


func _lift_node(node: Node) -> void:
	var body := node as Node3D
	if body == null or body is CharacterBody3D or not body.is_inside_tree() or body.has_meta(&"lifted"):
		return
	var at := body.global_position
	var up := _plateau_lift(at)
	# Lo que ya viene a su altura (lo coloca quien sabe de Ground) se queda.
	if up > 0.0 and at.y < Ground.height_at(at) - 0.3:
		body.set_meta(&"lifted", true)
		body.global_position.y = at.y + up


func build() -> void:
	for batch: MeshBatcher in [_batch, _bloom_batch, _gloom_batch]:
		batch.lift = _plateau_lift
	child_entered_tree.connect(func(node: Node) -> void: _lift_node.call_deferred(node))
	_batch.bake_cell = BAKE_CELL
	_batch.bake_split = BAKE_SPLIT
	_batch.shadow_cell = SHADOW_CELL
	var half := RegionOne.HALF_EXTENTS
	half_size = maxf(half.x, half.y)
	ground_extent = half_size + ForestDecor.OUTER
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
	_build_corner_bounds()
	_build_exit()
	_build_village()
	_build_campfires()
	_build_figs()
	_build_waterfall()
	_build_cave_door()
	_build_temple_door()
	for hill in ForestLayout.hills():
		# La meseta de la Cresta no lleva capa de hierba: su tapa es el suelo del bosque, levantado.
		_dim_tree(TerraceBuilder.build(self, hill, ForestLayout.hill_style(hill), 0, null if ForestLayout.is_plateau(hill.rect) else _turf_material()))
	_build_lair_door()
	_build_thorn_pocket()
	_build_vermin_nest()
	_build_stump_ring()
	_build_landmarks()
	_build_river()
	_build_barriers()
	side = SideProps.build(self)
	_merge_moving()
	ForestDressing.build(self)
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
	_ambient_fireflies.position = Vector3(0, 1.4, 0)
	_ambient_fireflies.gravity = Vector3(0, 0.05, 0)
	_ambient_fireflies.emitting = false
	add_child(_ambient_fireflies)
	# Ceniza y luciérnagas van con el héroe, en una caja a su alrededor.
	_ash.emission_box_extents = Vector3(FOLLOW_REACH, 1.5, FOLLOW_REACH)
	_fireflies.emission_box_extents = Vector3(FOLLOW_REACH, 0.6, FOLLOW_REACH)
	_ambient_fireflies.emission_box_extents = Vector3(FOLLOW_REACH, 0.8, FOLLOW_REACH)
	_mist.emission_box_extents = Vector3(FOLLOW_REACH, 0.05, FOLLOW_REACH)
	_followers = [_ash, _fireflies, _ambient_fireflies, _mist]
	_build_hollow_mist()
	_build_streamer()


const FOLLOW_REACH := 18.0


func extents() -> Vector2:
	return RegionOne.HALF_EXTENTS


## Engancha ya los trozos alrededor de `target` (el héroe, tras colocarlo) y los va
## cargando y soltando según se mueve.
func stream_around(target: Node3D) -> void:
	streamer.target = target
	streamer.load_now()
	_follow(target.global_position if target.is_inside_tree() else target.position)
	if is_inside_tree():
		_warm_up(target)


## Precalienta los sombreadores (v0.52.0): con el mapa por trozos casi nada está a la vista
## al entrar, y la primera vez que la cámara veía una pieza (una puerta, las setas, un
## charco) se compilaba su combinación de malla y material en mitad del paseo: tirones de
## 300–550 ms. Durante dos fotogramas se dibuja todo lo fijo (sin recorte) y una copia de
## cada pieza de los trozos con cada material, bajo el suelo junto al héroe.
func _warm_up(target: Node3D) -> void:
	var margins := {}
	for node in find_children("*", "GeometryInstance3D", true, false):
		var geometry := node as GeometryInstance3D
		margins[geometry] = geometry.extra_cull_margin
		geometry.extra_cull_margin = 16384.0
	var samples := decor.warm_up_node()
	add_child(samples)
	samples.global_position = target.global_position + Vector3(0, -3.0, 0)
	for i in 3:
		await get_tree().process_frame
	samples.queue_free()
	# Sin tipo: algo puede haberse liberado en esos fotogramas (y el bucle tipado falla).
	for geometry in margins:
		if is_instance_valid(geometry):
			(geometry as GeometryInstance3D).extra_cull_margin = margins[geometry]


func is_free(point: Vector3, clearance: float) -> bool:
	if not super.is_free(point, clearance):
		return false
	if ForestLayout.blocked(Vector2(point.x, point.z), clearance):
		return false
	if _in_solid_box(point, clearance):
		return false
	if ForestLayout.gate_blocked(Vector2(point.x, point.z), open_shortcuts(), clearance):
		return false
	if ForestLayout.sap_blocked(Vector2(point.x, point.z), grown_sap(), clearance):
		return false
	return not (decor and decor.hits_obstacle(point, clearance))


## Material del decorado sólido fundido por trozo (ForestDecor._merge_solid, v1.0): el de
## «solid» (apagable por la Penumbra, se ve a través si tapa al héroe) con el contorno por
## la tangente, que guarda la dirección de cada pieza.
func _merged_solid_material() -> ShaderMaterial:
	var material := ToonMaterials.vertex_colored(0.25, false).duplicate() as ShaderMaterial
	material.next_pass = ToonMaterials.tangent_outline(ToonMaterials.PROP_OUTLINE).duplicate()
	ToonMaterials.track_cutaway(material)
	_dim(material)
	return material


func _build_streamer() -> void:
	decor = ForestDecor.new()
	decor.world_seed = layout_seed
	decor.density = decor_density
	var ground := _turf_material()
	decor.materials = {
		&"solid": tint_material(ToonMaterials.Sway.NONE, true),
		&"solid_merged": _merged_solid_material(),
		&"foliage": tint_material(ToonMaterials.Sway.FOLIAGE, true),
		&"grass": tint_material(ToonMaterials.Sway.GRASS, false),
		&"flat": tint_material(ToonMaterials.Sway.NONE, false),
		&"contact": ToonMaterials.contact_shadow(),
		&"ground": ground,
		&"puddle": patch_material(true),
	}
	streamer = ChunkStreamer.new()
	streamer.name = "Chunks"
	streamer.chunk_size = ForestDecor.CHUNK
	streamer.load_radius = 2
	streamer.keep_radius = 3
	var coords := decor.coord_range()
	streamer.min_coord = coords.position
	streamer.max_coord = coords.end
	streamer.generator = decor
	# Sin pantalla (pruebas) el renderizador vacío de Godot no admite crear mallas desde
	# otro hilo: salían errores de RID al azar. En el móvil (Mobile/Vulkan) sí lo admite.
	streamer.threaded = not ChunkStreamer.dummy_renderer()
	streamer.chunk_freed.connect(decor.forget)
	add_child(streamer)


var _turf: ShaderMaterial


## El suelo del bosque: lo comparten los trozos y el llano de las lomas (v1.0.1).
func _turf_material() -> ShaderMaterial:
	if _turf:
		return _turf
	var ground := ShaderMaterial.new()
	ground.shader = GROUND_SHADER
	CloudShadows.track(ground)
	ground.set_shader_parameter(&"vertex_mask", true)
	ground.set_shader_parameter(&"rim", 0.0)
	# v0.90.0: flores, trébol, bordes irregulares y guijarros (no en calidad baja).
	ground.set_shader_parameter(&"meadow", 1.0 if GraphicsSettings.decor_scale() >= 0.75 else 0.0)
	# v1.0.1: cada paraje con su verde (antes, el mismo en todo el mapa).
	var zones := PackedVector4Array()
	var tints := PackedVector4Array()
	for id: StringName in ZONE_GRASS:
		var entry: Array = RegionOne.ZONES[id]
		var center: Vector3 = entry[1]
		zones.append(Vector4(center.x, center.z, float(entry[2]) * 0.75, 14.0))
		tints.append(ZONE_GRASS[id])
	ground.set_shader_parameter(&"zones", zones)
	ground.set_shader_parameter(&"zone_tints", tints)
	ground.set_shader_parameter(&"zone_count", zones.size())
	_dim(ground)
	_turf = ground
	return _turf


## Niebla baja en la Hondonada húmeda (un solo emisor).
func _build_hollow_mist() -> void:
	var entry: Array = RegionOne.ZONES[&"hollow"]
	var mist := _make_particles(int(28 * decor_density), 6.0, Color(0.45, 0.8, 1.05), 0.075)
	mist.name = "HollowMist"
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	var reach: float = entry[2]
	mist.emission_box_extents = Vector3(reach * 0.8, 0.3, reach * 0.8)
	mist.position = (entry[1] as Vector3) + Vector3(0, 0.5, 0)
	mist.gravity = Vector3(0.05, 0.02, 0)
	add_child(mist)


func _follow(at: Vector3) -> void:
	# v1.0.2: sobre el suelo que pisa el héroe (en una meseta, arriba con él).
	var ground := Ground.height_at(at)
	for node in _followers:
		if not node.has_meta(&"rise"):
			node.set_meta(&"rise", node.position.y)
		node.position = Vector3(at.x, float(node.get_meta(&"rise")) + ground, at.z)
	# La bruma sólo donde el color no ha vuelto (no dentro del de una higuera).
	_mist.emitting = penumbra_at(at) > 0.5 and GraphicsSettings.decor_scale() >= 0.75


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
	_wave(index, RegionOne.FIG_REACH, FIG_TIME)
	_bloom_moment(center, RegionOne.FIG_REACH, FIG_TIME, 1.0)


## El Cristal de Vida vuelve: el color se extiende desde la Abuela Rama a todo el mapa
## y la Penumbra se va del todo (fin del capítulo).
func restore_forest(animated: bool = true) -> void:
	if restored:
		return
	restored = true
	_ash.emitting = false
	_mist.emitting = false
	_leaves.set_colors(PackedColorArray(LIVE_LEAVES))
	_ambient_fireflies.emitting = true
	_blooms.visible = true
	_show_chunk_blooms()
	_set_water(true)
	_spots[3] = Vector4(RegionOne.RAMA.x, 0.0, RegionOne.RAMA.z, 0.0)
	if not animated:
		_clear_penumbra()
		return
	_wave(3, 130.0, 5.0).tween_callback(_clear_penumbra)
	CombatFX.burst(RegionOne.RAMA + Vector3(0, 2.5, 0), Color(0.7, 1.6, 0.8), 30, 5.0, 0.14, 1.0, 0.0, 180.0)
	CombatFX.shockwave(RegionOne.RAMA, Color(0.6, 1.0, 0.6, 0.9), 6.0, 0.6)
	_bloom_moment(RegionOne.RAMA, 70.0, 5.0, 1.8)


## La vuelta del color (v0.50.6), para que se note: una onda dorada recorre el suelo
## justo en el borde del color que se abre (mismo ritmo que la mancha de color) y llueven
## pétalos alrededor. Un anillo (el material compartido de los marcadores) y un emisor
## de un solo uso que se borra al acabar.
const BLOOM_GOLD := Color(1.0, 0.84, 0.36, 0.55)
## Ancho del frente dorado en metros, sea cual sea el tamaño de la onda (v0.63.1).
const BLOOM_BAND := 1.3
const PETAL_COLORS: Array[Color] = [Color(1.0, 0.78, 0.86), Color(1.0, 0.95, 0.85), Color(1.0, 0.86, 0.5)]
var bloom_count := 0


func _bloom_moment(center: Vector3, reach: float, time: float, strength: float) -> void:
	bloom_count += 1
	RestoreWave.play(center, reach, time, strength)
	var ring := CombatFX.create_ground_marker(0.5, BLOOM_GOLD)
	ring.name = "BloomWave"
	add_child(ring)
	ring.global_position = center + Vector3(0, 0.12, 0)
	# Sigue aunque un diálogo pause el juego: antes la onda se quedaba congelada a medio
	# camino, como una franja amarilla fija sobre el mapa (v0.63.1).
	var wave := ring.create_tween().set_parallel(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	wave.tween_method(func(radius: float) -> void:
		ring.scale = Vector3(radius, 1, radius)
		ring.set_instance_shader_parameter(&"band", clampf(BLOOM_BAND / maxf(radius, 0.01), 0.02, 0.35)), 0.5, reach, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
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
	# Si se cambia de lugar antes, los pétalos ya no están: se miran antes de tocarlos.
	get_tree().create_timer(time + 1.0).timeout.connect(func() -> void:
		if is_instance_valid(petals):
			petals.emitting = false)
	get_tree().create_timer(time + 1.0 + petals.lifetime).timeout.connect(func() -> void:
		if is_instance_valid(petals):
			petals.queue_free())


func _show_chunk_blooms() -> void:
	if decor == null:
		return
	decor.blooms_visible = true
	for chunk in streamer.get_children():
		var blooms := chunk.get_node_or_null(^"Blooms") as Node3D
		if blooms:
			blooms.visible = true


func _clear_penumbra() -> void:
	_penumbra_on = false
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
	if _mill_dust:
		_mill_dust.emitting = true
	for lever in levers:
		lever.enabled = false
	_pool_shape.disabled = true
	for shape in _curtain_shapes:
		shape.disabled = true
	if grotto_door:
		grotto_door.interactable.enabled = true
	for spill in _spills:
		spill.emitting = false
	# v0.85.0: el estanque baja hasta una poza que se vadea (ya no se queda en arena seca)
	# y la cortina no se encoge: el agua sigue cayendo delante del hueco y se cruza andando.
	var pond_tint: Color = _pond.get_instance_shader_parameter(&"tint")
	var shallow := SHALLOW_POOL
	if not animated:
		_pond.scale = Vector3(shallow, 1, shallow)
		_pond.set_instance_shader_parameter(&"radius", RegionOne.POOL_RADIUS * shallow)
		_pond.set_instance_shader_parameter(&"tint", Color(pond_tint, SHALLOW_ALPHA))
		return
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_pond, "scale", Vector3(shallow, 1, shallow), 2.4).set_trans(Tween.TRANS_QUAD)
	tween.tween_method(func(k: float) -> void:
		_pond.set_instance_shader_parameter(&"radius", RegionOne.POOL_RADIUS * lerpf(1.0, shallow, k))
		_pond.set_instance_shader_parameter(&"tint", Color(pond_tint, lerpf(pond_tint.a, SHALLOW_ALPHA, k))), 0.0, 1.0, 2.4)
	CombatFX.burst(RegionOne.WATERFALL + Vector3(0, 2.0, 1.0), Color(0.8, 1.2, 1.6), 30, 5.0, 0.12, 0.9, -4.0, 120.0)


func _process(delta: float) -> void:
	if _wheel_spinning and _wheel:
		_wheel.rotation.x += delta * 1.6
	WaterFX.tick(delta)
	var spray_on := not WaterFX.is_low()
	if not _water_spray.is_empty() and _water_spray[0].emitting != spray_on:
		for spray in _water_spray:
			spray.emitting = spray_on
	if streamer and streamer.target and streamer.target.is_inside_tree():
		_wade(streamer.target, delta)
	if _curtain:
		var hero := get_tree().get_first_node_in_group(&"player") as Node3D
		if hero:
			_fade_grotto(hero.global_position, delta)
	if streamer and streamer.target and streamer.target.is_inside_tree():
		_follow(streamer.target.global_position)


# --- Trazado ------------------------------------------------------------------------

func _collect_reserved() -> void:
	_reserved = ForestLayout.reserved_points()


func _path_amount(x: float, z: float) -> float:
	return ForestLayout.path_amount(x, z, _noise.get_noise_2d(x * 4.0, z * 4.0) * 0.35)


## Esquinas redondeadas (v0.79.0): una hilera de cilindros por el arco cierra el paso a
## la punta del rectángulo (las cajas de `_build_bounds` siguen cerrando los lados).
func _build_corner_bounds() -> void:
	var inner := RegionOne.HALF_EXTENTS - Vector2.ONE * ForestLayout.CORNER_RADIUS
	var radius := ForestLayout.CORNER_RADIUS + 1.0
	var steps := ceili(radius * PI * 0.5 / 1.4)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			for k in steps + 1:
				var angle := PI * 0.5 * k / steps
				var at := Vector2(sx * (inner.x + cos(angle) * radius), sz * (inner.y + sin(angle) * radius))
				var shape := CollisionShape3D.new()
				var cylinder := CylinderShape3D.new()
				cylinder.radius = 1.1
				cylinder.height = 4.0
				shape.shape = cylinder
				shape.position = Vector3(at.x, 2.0, at.y)
				_body.add_child(shape)


## Mapa (v0.79.0): caminos y claros, el río (sus cruces se pisan), acantilados y raíces
## como roca, y lo de fuera del borde como bosque cerrado.
func paint_map(terrain: MapTerrain) -> void:
	# Por estampas (líneas y círculos), no píxel a píxel: el bosque es grande y esto se
	# hace al cargar en el móvil.
	terrain.paint(func(p: Vector2) -> int:
		return MapTerrain.Cell.GROUND if ForestLayout.edge_distance(p) < 0.0 else MapTerrain.Cell.OUT)
	var land := [MapTerrain.Cell.GROUND]
	terrain.stamp_line(ForestLayout.river_curve(), ForestLayout.RIVER_WIDTH, MapTerrain.Cell.WATER, land)
	var walk := [MapTerrain.Cell.GROUND, MapTerrain.Cell.WATER]
	for glade: Vector2 in ForestLayout.glades():
		terrain.stamp_circle(glade, ForestLayout.GLADE_RADIUS, MapTerrain.Cell.PATH, land)
	for i in ForestLayout.PATHS.size():
		terrain.stamp_line(ForestLayout.PATHS[i], (ForestLayout.PATH_INNER + ForestLayout.PATH_OUTER) * ForestLayout.PATH_WIDTHS[i], MapTerrain.Cell.PATH, walk)
	# Cruces del río (puentes, vados, troncos, raíces): una franja pisable de orilla a orilla.
	for entry: Array in ForestLayout.crossings():
		var across: Vector2 = (entry[2] as Vector2).orthogonal() * ForestLayout.CROSSING_REACH
		terrain.stamp_line([entry[0] - across, entry[0] + across], float(entry[1]) * 2.0, MapTerrain.Cell.PATH, walk)
	var rock := [MapTerrain.Cell.GROUND, MapTerrain.Cell.PATH]
	for line: Array in ForestLayout.CLIFFS:
		terrain.stamp_line(line, ForestLayout.CLIFF_THICKNESS, MapTerrain.Cell.WALL, rock)
	for root: Array in ForestLayout.ROOTS:
		terrain.stamp_line(root, ForestLayout.ROOT_THICKNESS, MapTerrain.Cell.WALL, rock)
	terrain.stamp_obstacles(obstacles, 1.2)


## Sin suelo de una pieza: cada trozo trae el suyo. Aquí sólo el plano de colisión.
func _build_ground() -> void:
	var floor_shape := CollisionShape3D.new()
	floor_shape.shape = WorldBoundaryShape3D.new()
	_body.add_child(floor_shape)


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
	# Vecinos (v0.75.0): miran hacia el centro de la aldea.
	var kinds := {&"brezo": ForestNpcModel.Who.BREZO, &"tilo": ForestNpcModel.Who.TILO, &"cano": ForestNpcModel.Who.CANO}
	var village_center: Vector3 = RegionOne.ZONES[&"village"][1]
	for id: StringName in RegionVillagers.FOLK:
		var entry: Array = RegionVillagers.FOLK[id]
		var at: Vector3 = entry[1]
		var model := ForestNpcModel.new(kinds[id])
		model.name = String(entry[0]).replace(" ", "")
		model.position = at
		add_child(model)
		var look := village_center - at
		model.rotation.y = atan2(look.x, look.z) if look.length() > 0.5 else PI * 0.25
		_add_obstacle(at, 0.45, 1.4)
		villager_models[id] = model
		villagers[id] = _talk_spot("Talk_%s" % id, "Hablar con %s" % entry[0], at, 2.2)
	# Cabañas bajas (la aldea está del lado de la cámara: nada alto). v1.0.1: cada una con
	# su oficio, el huerto y los banderines (VillageProps).
	for i in RegionOne.VILLAGE_HUTS.size():
		var tone := _rng.randf_range(0.97, 1.03)
		_rng.randf()  # las mismas tiradas que antes: nada más cambia de sitio.
		_contact_shadow(RegionOne.VILLAGE_HUTS[i], 2.1)
		VillageProps.hut(self, RegionOne.VILLAGE_HUTS[i], i as VillageProps.Trade, Color(tone, tone, tone))
		_add_obstacle(RegionOne.VILLAGE_HUTS[i], 1.5, 2.2)
	VillageProps.garden(self)
	VillageProps.bunting(self)
	var smoke := _make_particles(6, 3.2, Color.WHITE, 0.2)
	smoke.name = "KitchenSmoke"
	smoke.position = RegionOne.VILLAGE_HUTS[0] + Basis(Vector3.UP, VillageProps.YAW[0]) * Vector3(-0.75, 3.2, -0.5)
	smoke.gravity = Vector3(0.18, 0.22, 0.05)
	smoke.spread = 12.0
	smoke.initial_velocity_min = 0.25
	smoke.initial_velocity_max = 0.4
	_soft_spray(smoke, 0.75, Color(0.93, 0.92, 0.95, 0.5))
	add_child(smoke)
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
	# (v1.0.1: aquí iba una corona de vallas sueltas, en cruz; se conservan sus tiradas.)
	var center: Vector3 = RegionOne.ZONES[&"village"][1]
	for i in 10:
		var angle := TAU * i / 10.0
		var at := center + Vector3(cos(angle), 0, sin(angle)) * 8.6
		if _path_amount(at.x, at.z) > 0.2 or _near_reserved(at, 2.0):
			continue
		_rng.randf()
		_rng.randf()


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

## Peña de la cascada. v1.0.1: el mismo risco tallado que los acantilados (antes, una
## esfera estirada junto a ellos: dos maneras de dibujar la roca).
func _add_cliff_rock(at: Vector3, size: float) -> void:
	_put(PropFactory.crag(_rng.randi() % 2), at + Vector3(0, -0.15, 0), _cliff_scale(size), _vary(CRAG_TINT, 0.05), _rng.randf() * TAU)


## Como _add_cliff_rock, pero en un lote aparte, para poder esconderla. El material del
## decorado ya se ve a través si tapa al héroe y se apaga con la Penumbra.
func _loose_cliff_rock(batch: MeshBatcher, at: Vector3, size: float) -> void:
	var mesh := PropFactory.crag(_rng.randi() % 2)
	_rng.randf()  # el tono de antes: que las tiradas de después no cambien.
	var basis := Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(_cliff_scale(size))
	batch.add(mesh, tint_material(ToonMaterials.Sway.NONE, true), Transform3D(basis, at + Vector3(0, -0.15, 0)))


func _cliff_scale(size: float) -> Vector3:
	return Vector3(size * 1.05, size * 1.45, size * 1.05)


## Gotas y bruma de la cascada (v0.97.0): discos suaves que miran a la cámara. Antes eran
## esferas de cuatro caras sumando luz, que se veían como cuadrados blancos.
func _soft_spray(particles: CPUParticles3D, size: float, color: Color) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	particles.mesh = quad
	particles.material_override = ToonMaterials.soft_particle(false)
	particles.color = color


## Lámina de la cascada (v1.0): sale del borde hacia delante y cae en curva (como un chorro
## de verdad), algo abombada a lo ancho y con el labio redondeado arriba. Antes, una caja
## plana. UV.x de lado a lado, UV.y de 0 arriba a 1 abajo (el shader del agua, kind 2).
static func _fall_sheet(width: float, height: float) -> ArrayMesh:
	const COLS := 10
	const ROWS := 9
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in ROWS + 1:
		var v := float(row) / ROWS
		# El agua sale casi horizontal y luego cae: adelanto como la raíz de lo que ha bajado.
		var forward := 0.95 * sqrt(v) - 0.12 * (1.0 - smoothstep(0.0, 0.12, v))
		var y := height * (1.0 - v) + 0.12 * (1.0 - smoothstep(0.0, 0.12, v))
		for col in COLS + 1:
			var u := float(col) / COLS
			var bulge := 0.22 * sin(PI * u) * (0.4 + 0.6 * v)
			# Abajo se abre un poco al chocar con la poza.
			# v1.0.1: arriba sale más estrecha, de entre las peñas: la esquina las atravesaba.
			var x := (u - 0.5) * width * (1.0 + 0.1 * v * v) * lerpf(0.55, 1.0, smoothstep(0.0, 0.3, v))
			tool.set_uv(Vector2(u, v))
			tool.set_normal(Vector3(0, 0.3, 1).normalized())
			tool.add_vertex(Vector3(x, y, forward + bulge))
	for row in ROWS:
		for col in COLS:
			var a := row * (COLS + 1) + col
			var b := a + COLS + 1
			tool.add_index(a)
			tool.add_index(b)
			tool.add_index(a + 1)
			tool.add_index(a + 1)
			tool.add_index(b)
			tool.add_index(b + 1)
	return tool.commit()


func _build_waterfall() -> void:
	var fall := RegionOne.WATERFALL
	# Las dos peñas que tapan la gruta se esconden a la vez: una malla (v1.0.1).
	var occluders := MeshBatcher.new()
	occluders.bake_cell = ForestDressing.WHOLE
	occluders.shadow_cell = ForestDressing.WHOLE
	occluders.material_added = _batch.material_added
	# Acantilado de la cascada, más alto, con el salto de agua en medio.
	for side: float in [-1.0, 1.0]:
		for k in 3:
			var rock_at := fall + Vector3(side * (3.0 + k * 1.6), 0, -1.6 - k * 0.3)
			if side > 0.0 and k == 0:
				# v0.85.0: la del lado de la cámara tapaba la gruta y la cortina: se aparta
				# hacia el borde y es más baja.
				_add_cliff_rock(rock_at + Vector3(2.4, 0, -1.4), 2.2)
			elif side > 0.0 and k == 1:
				# Ésta tapa el fondo del hueco desde la cámara: se quita con el héroe dentro.
				_loose_cliff_rock(occluders, rock_at, 3.2 - k * 0.3)
			elif side < 0.0 and k == 2:
				# v1.0.1: tapaba media escalera del molinero (y al héroe en ella).
				_add_cliff_rock(rock_at + Vector3(0.7, 0, 0.3), 1.5)
			else:
				_add_cliff_rock(rock_at, 3.2 - k * 0.3)
	_curtain = MeshInstance3D.new()
	_curtain.name = "Waterfall"
	_curtain.mesh = _fall_sheet(CURTAIN_WIDTH, CURTAIN_HEIGHT)
	_set_water_kind(_curtain, Water.FALL)
	_curtain.set_instance_shader_parameter(&"radius", CURTAIN_HEIGHT)
	_curtain.position = fall + Vector3(0, 0, 0.15)
	_curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_curtain)
	var mist := _make_particles(int(18 * decor_density), 1.4, Color(0.85, 0.88, 0.95), 0.12)
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(CURTAIN_WIDTH * 0.48, 0.2, 0.4)
	mist.position = fall + Vector3(0, 0.4, 1.4)
	mist.gravity = Vector3(0, 0.6, 0)
	_soft_spray(mist, 1.1, Color(0.9, 0.95, 1.0, 0.32))
	add_child(mist)
	_water_spray.append(mist)
	# v0.85.0: donde el agua golpea la poza: gotas que saltan y una franja de espuma.
	var splash := _make_particles(int(26 * decor_density), 0.7, Color(0.92, 0.97, 1.0), 0.07)
	splash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	splash.emission_box_extents = Vector3(CURTAIN_WIDTH * 0.46, 0.05, 0.2)
	splash.position = fall + Vector3(0, 0.1, 1.0)
	splash.direction = Vector3(0, 1, 0.6)
	splash.spread = 35.0
	splash.initial_velocity_min = 1.6
	splash.initial_velocity_max = 2.8
	splash.gravity = Vector3(0, -9.0, 0)
	_soft_spray(splash, 0.18, Color(0.94, 0.98, 1.0, 0.9))
	add_child(splash)
	_water_spray.append(splash)
	for i in 7:
		var x := (i - 3) * CURTAIN_WIDTH / 7.0
		_put(PropFactory.blob_lite(i % 4, 0.3), fall + Vector3(x, 0.06, 1.0 + sin(i * 2.1) * 0.12), Vector3(0.75, 0.07, 0.42), Color(0.88, 0.95, 1.0), i * 0.9, false)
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
	# Donde cae el agua de la cascada, la poza bulle (v0.97.0).
	_pond.set_instance_shader_parameter(&"source", RegionOne.WATERFALL + Vector3(0, 0, 1.0))
	_pond.set_instance_shader_parameter(&"churn", 2.8)
	_pond.position = RegionOne.POOL + Vector3(0, 0.04, 0)
	_pond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pond)
	_build_pool_shore()
	_pool_shape = _collider(RegionOne.POOL, Vector3(RegionOne.POOL_RADIUS * 1.6, 2, RegionOne.POOL_RADIUS * 1.6))
	_build_fall_stream()
	_build_mill_house()
	# El hueco tras la cascada: rocas a los lados y la cortina por delante.
	var hollow := RegionOne.FALL_HOLLOW
	for side: float in [-1.0, 1.0]:
		if side > 0.0:
			_loose_cliff_rock(occluders, hollow + Vector3(side * 4.8, 0, 0.2), 2.0)
		else:
			_add_cliff_rock(hollow + Vector3(side * 4.8, 0, 0.2), 1.8)
		_collider(hollow + Vector3(side * 4.6, 0, 0.6), Vector3(1.6, 3, 2.6))
	_grotto_occluders = Node3D.new()
	_grotto_occluders.name = "GrottoOccluders"
	add_child(_grotto_occluders)
	occluders.commit(_grotto_occluders)
	_curtain_shapes.append(_collider(hollow + Vector3(0, 0, 1.4), Vector3(8.0, 3, 0.6)))
	_build_grotto()
	# Canal de piedra: fuente (al pie del acantilado, al este) → 3 compuertas → rueda.
	var source := RegionOne.SLUICE_SOURCE
	var wheel_at := RegionOne.SLUICE_WHEEL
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
		# v1.0.1: con bordillo, como el canal viejo (era una cinta gris con muescas en cada codo).
		_put(PropFactory.box(), mid + Vector3(0, 0.03, 0), Vector3(1.1, 0.06, length + 0.3), SideProps.CANAL_BED, yaw, false)
		var curb := Vector3(cos(yaw), 0, -sin(yaw)) * 0.6
		for side: float in [-1.0, 1.0]:
			_put(PropFactory.box(), mid + curb * side + Vector3(0, 0.1, 0), Vector3(0.2, 0.2, length + 0.22), _vary(SideProps.CANAL_STONE, 0.03), yaw, false)
		var water := MeshInstance3D.new()
		var strip := BoxMesh.new()
		strip.size = Vector3(length, 0.05, 0.7)
		water.mesh = strip
		_set_water_kind(water, Water.CHANNEL)
		water.set_instance_shader_parameter(&"flow", Vector2(b.x - a.x, b.z - a.z).normalized())
		water.set_instance_shader_parameter(&"origin", mid)
		water.position = mid + Vector3(0, 0.08, 0)
		water.rotation.y = yaw - PI * 0.5
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(water)
		_channel_water.append(water)
		if i == order.size() - 2:
			for k in 3:
				var fish_at := a.lerp(b, 0.25 + 0.25 * k)
				_put(PropFactory.cone(3), fish_at + Vector3(0.75, 0.22, 0), Vector3(0.18, 0.05, 0.32), Color(0.85, 0.78, 0.6), yaw, false)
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
		_soft_spray(spill, 0.16, Color(0.9, 0.96, 1.0, 0.9))
		spill.emitting = false
		add_child(spill)
		_spills.append(spill)
		var lever_at: Vector3 = at + lever_offsets[i]
		_put(PropFactory.blob_lite(i % 4, 0.2), lever_at + Vector3(0, 0.25, 0), Vector3(0.4, 0.4, 0.4), _vary(STONE_DARK, 0.03))
		var arm := Node3D.new()
		arm.position = lever_at + Vector3(0, 0.5, 0)
		add_child(arm)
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
	var slab := BoxMesh.new()
	slab.size = Vector3(1.3, 0.9, 0.22)
	add_moving(slab, STONE.darkened(0.1), _gates, Transform3D(Basis.IDENTITY, Vector3(0, 0.45, 0)))
	add_moving(PropFactory.trunk(), DEAD_WOOD, _lever_arms, Transform3D(Basis.from_scale(Vector3(0.08, 1.0, 0.08)), Vector3(0, 0.45, 0)))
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
	# Eje y palas, una malla (v0.98.0): eran 7 piezas, 21 llamadas con contorno y sombra.
	var pieces: Array[MeshInstance3D] = []
	for child in _wheel.get_children():
		pieces.append(child as MeshInstance3D)
	ModelMerger.merge(pieces)
	_dim_tree(_wheel)
	_add_obstacle(wheel_at, 1.2)


## Una pieza igual en cada nodo de `pivots`, que la mueve: las compuertas y palancas de la
## cascada y del canal viejo. `local`: dónde va respecto a su nodo.
func add_moving(mesh: Mesh, color: Color, pivots: Array[Node3D], local: Transform3D) -> void:
	for pivot in pivots:
		var part := MeshInstance3D.new()
		part.mesh = mesh
		part.material_override = ToonMaterials.toon(color, 0.25, true)
		part.transform = local
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(part)
		_moving.append(part)


## v1.0.1: todas ellas en una malla con un hueso por nodo. Sueltas eran 42 llamadas contando
## contorno y sombra; en cuatro lotes, 12; así son 3.
func _merge_moving() -> void:
	for mesh in ModelMerger.whole(self, _moving):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mesh.lod_bias = 1.0
	_moving.clear()


func _collider(center: Vector3, size: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = center + Vector3(0, size.y * 0.5, 0)
	_body.add_child(shape)
	_solid_boxes.append(shape)
	return shape


## ¿Cae `point` (con `clearance` de margen) dentro de una caja sólida de `_collider`?
## v1.0: antes `is_free` no las veía y el campamento junto al molino salía dentro de la
## casa: pegaba a través de la pared y no se le podía golpear.
func _in_solid_box(point: Vector3, clearance: float) -> bool:
	for shape: CollisionShape3D in _solid_boxes:
		if not is_instance_valid(shape) or shape.disabled or not shape.is_inside_tree():
			continue
		var half: Vector3 = (shape.shape as BoxShape3D).size * 0.5
		var local := shape.global_transform.affine_inverse() * Vector3(point.x, shape.global_position.y, point.z)
		if absf(local.x) < half.x + clearance and absf(local.z) < half.z + clearance:
			return true
	return false


func _set_water(live: bool) -> void:
	var color := WATER_LIVE if live else WATER_GRAY
	for water in _channel_water + _river_water + _still_water:
		water.set_instance_shader_parameter(&"tint", color)
	_water_live = live
	_tint_curtain()
	var pond_alpha: float = (_pond.get_instance_shader_parameter(&"tint") as Color).a
	_pond.set_instance_shader_parameter(&"tint", Color(color, pond_alpha))


## Pone el agua animada (material compartido) a una pieza; el color va por instancia.
func _set_water_kind(mesh: MeshInstance3D, kind: Water) -> void:
	mesh.material_override = WaterFX.material()
	mesh.set_instance_shader_parameter(&"kind", int(kind))
	mesh.set_instance_shader_parameter(&"tint", WATER_GRAY)


func _build_cave_door() -> void:
	cave_door = PortalArch.new()
	cave_door.name = "CaveDoor"
	cave_door.position = RegionOne.CAVE_DOOR
	cave_door.rotation.y = PI * 0.5
	add_child(cave_door)
	cave_door.setup("Entrar en la cueva", Color(0.55, 0.95, 0.6), &"cave")
	cave_door.light(false)
	_add_obstacle(RegionOne.CAVE_DOOR, 1.2)
	_build_cave_mouth()


## La boca de la cueva (v0.61.0): un montículo de peñas con un dintel de roca, colmillos de
## piedra, raíces colgando, musgo, setas de luz a los lados y tierra oscura a la entrada.
## Antes era el arco de piedra de los portales entre dos rocas. Mira hacia +X (el bosque).
func _build_cave_mouth() -> void:
	var door := RegionOne.CAVE_DOOR
	var turn := Basis(Vector3.UP, PI * 0.5)
	var at := func(local: Vector3) -> Vector3: return door + turn * local
	# Peñas del montículo: a los lados de la boca y detrás, más altas al fondo.
	for spot: Array in [[Vector3(-2.5, 0, -0.5), 2.3, 0.4], [Vector3(2.5, 0, -0.5), 2.4, 2.2], [Vector3(-1.4, 0, -2.2), 3.0, 1.1],
			[Vector3(1.5, 0, -2.3), 3.1, 3.4], [Vector3(0.0, 0, -3.4), 3.4, 5.0], [Vector3(-3.6, 0, -2.0), 2.6, 0.7], [Vector3(3.7, 0, -2.0), 2.5, 2.9]]:
		var size: float = spot[1]
		_put(PropFactory.crag(int(spot[2] * 10.0) % 2), at.call(spot[0]) + Vector3(0, -0.15, 0), Vector3(size, size * 1.15, size), _vary(Color.WHITE, 0.04), spot[2])
	for side: float in [-1.0, 1.0]:
		_add_obstacle(at.call(Vector3(side * 2.5, 0, -0.5)), 1.5)
	# Dintel: una losa de roca sobre la boca, con musgo encima.
	_put(PropFactory.blob_lite(2, 0.2), at.call(Vector3(0, 2.75, -0.45)), Vector3(3.6, 0.85, 1.5), _vary(CLIFF.darkened(0.05), 0.03), 0.1)
	for k in 4:
		_put(PropFactory.blob_lite(k % 4, 0.3), at.call(Vector3(-1.2 + k * 0.8, 3.3, -0.4 + (k % 2) * 0.3)), Vector3(0.7, 0.22, 0.6), _vary(MOSS, 0.05), k * 1.3, false)
	# Colmillos de piedra bajo el dintel y raíces que cuelgan.
	for x: float in [-1.05, -0.45, 0.35, 1.0]:
		_put(PropFactory.cone(5), at.call(Vector3(x, 2.4, -0.25)), Vector3(0.22, 0.55 + absf(x) * 0.15, 0.22), _vary(CLIFF.darkened(0.12), 0.03), x, false, Vector3(PI, 0, 0))
	for x: float in [-1.35, -0.75, 0.75, 1.3]:
		var length := 0.9 + absf(sin(x * 3.0)) * 0.6
		_put(PropFactory.trunk(), at.call(Vector3(x, 2.5 - length * 0.5, -0.05)), Vector3(0.05, length, 0.05), DEAD_WOOD_DARK, 0.0, false, Vector3(0.1 * x, 0, 0.12))
	# Setas de luz a los lados (como las de dentro) y piedras sueltas.
	for spot: Array in [[Vector3(-1.9, 0, 0.6), 0.55], [Vector3(-2.3, 0, 1.1), 0.38], [Vector3(2.0, 0, 0.7), 0.5], [Vector3(1.7, 0, 1.3), 0.32]]:
		var size: float = spot[1]
		_put(PropFactory.giant_mushroom(Color(0.42, 0.9, 0.78)), at.call(spot[0]), Vector3.ONE * size, Color.WHITE, size * 7.0, false)
	for spot: Vector3 in [Vector3(-1.3, 0, 1.6), Vector3(1.2, 0, 2.0), Vector3(2.8, 0, 1.0), Vector3(-2.9, 0, 0.8)]:
		_put(PropFactory.blob_lite(int(spot.x * 3.0) & 3, 0.24), at.call(spot) + Vector3(0, 0.12, 0), Vector3(0.45, 0.3, 0.4), _vary(STONE_DARK, 0.05), spot.z, false)
	# Tierra oscura y pisada a la entrada.
	_put(PropFactory.blob_lite(1, 0.05), at.call(Vector3(0, 0.02, 0.6)), Vector3(2.6, 0.02, 1.8), Color(0.32, 0.29, 0.25), 0.0, false)


## La Hondonada del Draco (v0.82.0): una boca oscura bajo dos raíces gigantes que se
## cruzan en arco, en un montículo de peñas con musgo; escamas de musgo sueltas y setas de
## luz a la entrada. Cerrada, una celosía de raíces vivas (con colisión). Mira hacia +Z.
func _build_lair_door() -> void:
	var door := RegionOne.LAIR_DOOR
	var root_wood := Color(0.46, 0.36, 0.28)
	for spot: Array in [[Vector3(-2.7, 0, -0.6), 2.4, 0.6], [Vector3(2.7, 0, -0.6), 2.5, 2.1], [Vector3(-1.5, 0, -2.4), 3.1, 1.3],
			[Vector3(1.6, 0, -2.5), 3.2, 3.6], [Vector3(0.0, 0, -3.6), 3.6, 5.2], [Vector3(-3.9, 0, -2.2), 2.7, 0.9], [Vector3(4.0, 0, -2.2), 2.6, 3.1]]:
		var size: float = spot[1]
		_put(PropFactory.crag(int(spot[2] * 10.0) % 2), door + spot[0] + Vector3(0, -0.15, 0), Vector3(size, size * 1.1, size), _vary(Color.WHITE, 0.04), spot[2])
	for side: float in [-1.0, 1.0]:
		_add_obstacle(door + Vector3(side * 2.7, 0, -0.6), 1.5)
		# Raíz gigante: sube de un lado y se curva sobre la boca hasta el otro.
		for k in 5:
			var t := k / 4.0
			var at := Vector3(side * lerpf(2.2, -0.4, t), 0.4 + sin(t * PI * 0.9) * 3.0, -0.2 + side * 0.15)
			_put(PropFactory.trunk(), door + at, Vector3(0.42 - t * 0.12, 1.5, 0.42 - t * 0.12), _vary(root_wood, 0.04), 0.0, true, Vector3(0, 0, side * lerpf(0.2, 1.4, t)))
	# Musgo encima y escamas verdes sueltas: aquí duerme algo grande.
	for k in 5:
		_put(PropFactory.blob_lite(k % 4, 0.3), door + Vector3(-1.6 + k * 0.8, 3.2 + (k % 2) * 0.25, -0.7), Vector3(0.8, 0.26, 0.7), _vary(MOSS, 0.05), k * 1.3, false)
	for spot: Vector3 in [Vector3(-1.6, 0, 1.4), Vector3(1.1, 0, 1.9), Vector3(2.4, 0, 0.9)]:
		_put(PropFactory.cone(4), door + spot + Vector3(0, 0.05, 0), Vector3(0.28, 0.06, 0.36), Color(0.48, 0.86, 0.46), spot.x * 2.0, false, Vector3(PI * 0.5, 0, 0))
	for spot: Array in [[Vector3(-2.1, 0, 0.7), 0.6], [Vector3(-2.5, 0, 1.3), 0.4], [Vector3(2.1, 0, 0.8), 0.52]]:
		var size: float = spot[1]
		_put(PropFactory.giant_mushroom(Color(0.5, 0.95, 0.55)), door + spot[0], Vector3.ONE * size, Color.WHITE, size * 7.0, false)
	_put(PropFactory.blob_lite(1, 0.05), door + Vector3(0, 0.02, 0.7), Vector3(2.6, 0.02, 1.8), Color(0.3, 0.3, 0.24), 0.0, false)
	lair_door = PortalArch.new()
	lair_door.name = "LairDoor"
	lair_door.position = door
	add_child(lair_door)
	lair_door.setup("Entrar en la Hondonada del Draco", Color(0.5, 1.0, 0.55), &"cave")
	lair_door.light(false)
	_add_obstacle(door, 1.2)
	# Cerrada: una celosía de raíces vivas.
	_lair_roots = Node3D.new()
	_lair_roots.name = "LairRoots"
	_lair_roots.position = door + Vector3(0, 0, 0.6)
	add_child(_lair_roots)
	# v1.0: una sola malla (antes cinco raíces con su contorno: diez llamadas).
	var roots := MergedParts.new(0.3)
	roots.piece_outline = true
	for i in 5:
		roots.add_part(PropFactory.trunk(), Vector3(-1.4 + i * 0.7, 1.1, 0), Vector3(0.2, 2.6, 0.2), root_wood, true, Vector3(0, 0, 0.45 if i % 2 == 0 else -0.45))
	roots.build(_lair_roots)
	_lair_root_shape = _collider(door + Vector3(0, 0, 0.6), Vector3(3.6, 3, 0.8))


## Abre la Hondonada del Draco: las raíces se retiran.
func lair_is_open() -> bool:
	return _lair_roots == null or _lair_root_shape.disabled


func open_lair(animated: bool = true) -> void:
	if lair_is_open():
		return
	_lair_root_shape.disabled = true
	if not animated:
		_lair_roots.visible = false
		return
	CombatFX.burst(RegionOne.LAIR_DOOR + Vector3(0, 1.4, 0.6), Color(0.7, 1.5, 0.6), 22, 3.5, 0.12, 0.8, 0.0, 180.0)
	var tween := create_tween()
	tween.tween_property(_lair_roots, "scale", Vector3(1.3, 0.02, 1.3), 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void: _lair_roots.visible = false)


## El templo: fachada de piedra con columnas y escalinata. Hasta despertar las tres
## higueras lo cierra una maraña de raíces de Penumbra (con colisión).
## v0.85.0: el templo se alza sobre una grada de piedra (Terrace) y se sube por una
## escalinata que se pisa peldaño a peldaño. La fachada, la puerta y el sello van arriba.
const TEMPLE_LIFT := 1.2


## La grada del templo: abarca la fachada y sus alas; la escalinata baja al camino.
static func temple_plinth() -> Terrace:
	var door := RegionOne.TEMPLE_DOOR
	var plinth := Terrace.make(Rect2(door.x - 7.2, door.z - 3.0, 14.4, 5.4), TEMPLE_LIFT).add_stairs(Terrace.Side.SOUTH, 0.0, 5.0, 2.6)
	# v1.0.2: sobre la primera grada (ForestLayout.TEMPLE_GRADE): es la segunda.
	plinth.base = ForestLayout.plateau_at(Vector2(door.x, door.z))
	return plinth


func _build_temple_door() -> void:
	var ground := RegionOne.TEMPLE_DOOR
	var door := ground + Vector3(0, TEMPLE_LIFT, 0)
	_dim_tree(TerraceBuilder.build(self, temple_plinth(), TerraceBuilder.TEMPLE))
	_put(PropFactory.box(), door + Vector3(0, 2.6, -1.4), Vector3(9.0, 5.2, 1.6), _vary(STONE_DARK, 0.03))
	for x: float in [-3.6, -1.9, 1.9, 3.6]:
		_put(PropFactory.prism_column(int(x) % 3), door + Vector3(x, 1.8, -0.2), Vector3(0.36, 3.6, 0.36), _vary(STONE, 0.04))
	_collider(ground + Vector3(0, 0, -1.4), Vector3(9.0, 4 + TEMPLE_LIFT, 1.6))
	_build_temple_facade(door)
	# Frontón a dos aguas con alero, sobre el muro de la fachada (antes, un triángulo plano).
	_gable_roof(door + Vector3(0, 5.2, -1.0), 10.6, 3.6, 2.1, STONE, STONE_DARK.darkened(0.1))
	# v0.78.0: puerta honda en la fachada (Doorway) en vez del arco de los portales.
	temple_door = Doorway.new()
	temple_door.name = "TempleDoor"
	temple_door.position = door
	add_child(temple_door)
	temple_door.setup("Entrar en el templo", Color(0.55, 1.0, 0.65), &"temple_gate")
	_add_obstacle(ground, 1.2)
	_temple_seal = Node3D.new()
	_temple_seal.name = "RootSeal"
	_temple_seal.position = door + Vector3(0, 0, 1.0)
	add_child(_temple_seal)
	# v1.0: una sola malla con su sombra (antes seis raíces: unas 18 llamadas).
	var seal_roots := MergedParts.new(0.35)
	seal_roots.piece_outline = true
	for i in 6:
		seal_roots.add_part(PropFactory.trunk(), Vector3(-2.0 + i * 0.8, 1.4, 0), Vector3(0.22, 3.2, 0.22), Color(0.36, 0.26, 0.44), true, Vector3(0, 0, 0.5 if i % 2 == 0 else -0.5))
	for part in seal_roots.build(_temple_seal):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_temple_seal_shapes.append(_collider(ground + Vector3(0, 0, 1.0), Vector3(5.0, 3 + TEMPLE_LIFT, 1.0)))
	seal_interactable = Interactable.new()
	seal_interactable.name = "Seal"
	seal_interactable.prompt = "Abrir el sello de raíces"
	seal_interactable.radius = 3.2
	seal_interactable.glint = true
	seal_interactable.glint_radius = 1.6
	seal_interactable.enabled = false
	seal_interactable.position = Vector3(0, 0, 1.4)
	_temple_seal.add_child(seal_interactable)
	_build_temple_body(ground)


## Tejado a dos aguas (v0.85.0): el frontón (un prisma), dos faldones de losa con alero que
## sobresalen, la cumbrera y un remate. `at` es el centro de la base; la cumbrera va en Z.
func _gable_roof(at: Vector3, width: float, depth: float, rise: float, color: Color, tiles: Color) -> void:
	_put(PropFactory.gable(), at, Vector3(width, rise, depth), _vary(color, 0.02))
	var half := width * 0.5
	var slope := atan2(rise, half)
	var length := sqrt(half * half + rise * rise) + 0.35
	for side: float in [-1.0, 1.0]:
		var mid := at + Vector3(side * half * 0.5, rise * 0.5 + 0.14, 0)
		_put(PropFactory.box(), mid, Vector3(length, 0.24, depth + 0.6), _vary(tiles, 0.02), 0.0, true, Vector3(0, 0, -side * slope))
	_put(PropFactory.box(), at + Vector3(0, rise + 0.22, 0), Vector3(0.36, 0.3, depth + 0.7), _vary(STONE.lightened(0.06), 0.02))
	# Tímpano un poco hundido y más oscuro, con la hoja de cristal en medio.
	_put(PropFactory.gable(), at + Vector3(0, 0.18, depth * 0.5 + 0.02), Vector3(width * 0.62, rise * 0.62, 0.06), STONE_DARK.darkened(0.15), 0.0, false)
	_put(PropFactory.crystal(), at + Vector3(0, rise * 0.4, depth * 0.5 + 0.1), Vector3(0.3, 0.55, 0.14), Color(0.5, 1.0, 0.62), 0.0, false, Vector3(0, 0, PI * 0.25))


## El cuerpo del templo (v0.73.0): antes la fachada era un muro con nada detrás y se podía
## rodear. Ahora detrás hay una nave escalonada con tejado, dos torres con sus llamas y
## contrafuertes, todo con colisión hasta el borde del mapa; y obeliscos a lo largo del
## camino de entrada para anunciarlo de lejos.
func _build_temple_body(door: Vector3) -> void:
	var trim := STONE.lightened(0.06)
	var hall := door + Vector3(0, 0, -7.2)
	# Nave: tres cuerpos que se estrechan hacia arriba.
	for k in 3:
		var width := 12.0 - k * 2.6
		var depth := 10.0 - k * 2.0
		var height := 2.4
		_put(PropFactory.box(), hall + Vector3(0, k * height + height * 0.5, 0), Vector3(width, height, depth), _vary(STONE_DARK if k % 2 == 0 else STONE, 0.03))
		_put(PropFactory.box(), hall + Vector3(0, (k + 1) * height + 0.1, 0), Vector3(width + 0.4, 0.2, depth + 0.4), _vary(trim, 0.02), 0.0, false)
	# Remate: un tejado a dos aguas y la hoja de cristal en lo alto.
	_put(PropFactory.cone(4), hall + Vector3(0, 8.4, 0), Vector3(5.2, 2.2, 4.2), _vary(STONE, 0.03), PI * 0.25)
	_put(PropFactory.crystal(), hall + Vector3(0, 10.2, 0), Vector3(0.5, 1.1, 0.3), Color(0.5, 1.0, 0.62), 0.0, false)
	_collider(hall, Vector3(12.0, 6, 10.0))
	# Torres a los lados, con su cuenco de llama verde.
	for side: float in [-1.0, 1.0]:
		var tower := door + Vector3(side * 8.2, 0, -3.4)
		_put(PropFactory.prism_column(1), tower + Vector3(0, 3.4, 0), Vector3(1.5, 6.8, 1.5), _vary(STONE, 0.03))
		_put(PropFactory.box(), tower + Vector3(0, 6.95, 0), Vector3(2.2, 0.3, 2.2), _vary(trim, 0.02))
		_put(PropFactory.cone(8), tower + Vector3(0, 7.45, 0), Vector3(1.1, 0.7, 1.1), _vary(STONE_DARK, 0.03), 0.0, true, Vector3(PI, 0, 0))
		_put(PropFactory.crystal(), tower + Vector3(0, 7.9, 0), Vector3(0.45, 0.9, 0.45), Color(0.5, 1.0, 0.62), side, false)
		_collider(tower, Vector3(2.0, 7, 2.0))
		# Muralla de la torre a la nave (cierra el paso por detrás de la fachada).
		_put(PropFactory.box(), door + Vector3(side * 7.4, 1.6, -7.2), Vector3(2.2, 3.2, 9.0), _vary(STONE_DARK, 0.03))
		_collider(door + Vector3(side * 7.4, 0, -7.2), Vector3(2.2, 4, 9.0))
		# Obeliscos a los lados de la entrada (fuera de los dos caminos que llegan).
		for k in 2:
			var post := door + Vector3(side * (5.6 - k * 1.0), 0, 3.5 + k * 2.6)
			var tall := 3.2 - k * 0.6
			_put(PropFactory.box(), post + Vector3(0, 0.15, 0), Vector3(1.0, 0.3, 1.0), _vary(STONE_DARK, 0.03))
			_put(PropFactory.prism_column(k % 3), post + Vector3(0, 0.3 + tall * 0.5, 0), Vector3(0.42, tall, 0.42), _vary(STONE, 0.04))
			_put(PropFactory.crystal(), post + Vector3(0, 0.45 + tall, 0), Vector3(0.18, 0.34, 0.18), Color(0.5, 1.0, 0.62), k, false)
			_add_obstacle(post, 0.5)
	# Losas de la calzada hasta los obeliscos.
	for k in 3:
		_put(PropFactory.flagstone(), door + Vector3(_rng.randf_range(-0.4, 0.4), 0.04, 9.4 + k * 2.0), Vector3(1.3, 0.08, 1.0), _vary(STONE, 0.04), _rng.randf() * 0.4, false)


## Hueco tras la cascada. v1.0: es sólo la boca de la gruta (RegionOne.GROTTO, un interior
## propio con el cofre del canal, la llama de Ondra y una esquirla). Antes la gruta era
## este hueco y su fondo no tenía colisión: se salía por detrás hasta el río. Ahora el
## fondo y los lados están cerrados y al fondo espera la boca oscura que lleva dentro.
## v1.0: tras la cortina ya no hay hueco que pisar: una pared de roca con la boca de la
## gruta (GROTTO, un interior aparte) justo detrás del agua. Antes se veía (y se andaba)
## un rellano oscuro abierto hasta lo alto.
func _build_grotto() -> void:
	var area := RegionOne.FALL_GROTTO
	for i in 6:
		var x := area.position.x + 0.4 + i * (area.size.x - 0.8) / 5.0
		# Bien detrás de la lámina (que sale hacia delante desde z −86): si no, la tapan.
		_add_cliff_rock(Vector3(x, 0, -88.5 - (i % 2) * 0.3), 2.6 + (i % 3) * 0.2)
	_collider(Vector3(40.0, 0, -87.5), Vector3(10.4, 3, 2.9))
	grotto_door = PortalArch.new()
	grotto_door.name = "GrottoDoor"
	grotto_door.position = RegionOne.GROTTO_DOOR
	add_child(grotto_door)
	grotto_door.setup("Entrar en la gruta", Color(0.6, 0.88, 1.0), &"cave")
	grotto_door.light(false)
	# Sólo con el agua apartada (el puzzle del caz); hasta entonces la poza no deja pasar.
	grotto_door.interactable.enabled = _hollow_open
	# Losas mojadas al pie de la cortina: el paso hasta la boca.
	for i in 3:
		_put(PropFactory.flagstone(), Vector3(38.6 + i * 1.4, 0.05, -85.3 + (i % 2) * 0.2), Vector3(0.7, 0.02, 0.45), Color(0.32, 0.42, 0.52), i * 0.7, false)


## v1.0: la orilla de la poza, menos de regla: rocas grandes junto al acantilado, cantos de
## varios tamaños, sin piedras bajo la cortina (ahí cae el agua) ni en la salida del
## arroyo (al este), y juncos.
func _build_pool_shore() -> void:
	var pool := RegionOne.POOL
	var radius := RegionOne.POOL_RADIUS
	var outlet := atan2(RegionOne.FALL_STREAM[0].y - pool.z, RegionOne.FALL_STREAM[0].x - pool.x)
	var count := 16
	for i in count:
		var angle := TAU * i / count + _rng.randf_range(-0.12, 0.12)
		if absf(wrapf(angle - outlet, -PI, PI)) < 0.42:
			continue
		if absf(wrapf(angle + PI * 0.5, -PI, PI)) < 0.95:
			continue
		var big := absf(wrapf(angle + PI * 0.5, -PI, PI)) < 1.6
		var size := _rng.randf_range(0.55, 0.85) if big else _rng.randf_range(0.3, 0.55)
		var at := pool + Vector3(cos(angle), 0, sin(angle)) * (radius + size * 0.35)
		_put(PropFactory.boulder(i % 2), at + Vector3(0, size * 0.32, 0), Vector3(size, size * 0.6, size * 0.85), _vary(STONE_DARK, 0.05), _rng.randf() * TAU)
		if i % 3 == 0:
			var pebble := at + Vector3(cos(angle + 0.3), 0, sin(angle + 0.3)) * 0.6
			_put(PropFactory.pebble(i % 3), pebble + Vector3(0, 0.05, 0), Vector3.ONE * 0.22, _vary(STONE, 0.05), angle, false)
	for spot: Vector3 in [pool + Vector3(-radius - 0.6, 0, 1.4), pool + Vector3(-1.6, 0, radius + 0.5), pool + Vector3(radius + 0.3, 0, 1.9)]:
		_put(PropFactory.reeds(), spot, Vector3.ONE * 0.9, Color(0.46, 0.62, 0.32), _rng.randf() * TAU, false)


## v1.0: el arroyo que sale de la poza y desemboca en el río (antes la poza era un charco
## cerrado). Cinta de agua de río (sigue su curva) y cantos en las orillas; el
## lecho de arena lo pinta el suelo (ForestDecor._ground, v1.0.1).
## Se vadea por cualquier sitio (sin colisión; ondas al pisar: `_wade`).
func _build_fall_stream() -> void:
	var line := RegionOne.FALL_STREAM
	var samples: Array = []
	var travelled := 0.0
	var last := Vector2.INF
	for i in line.size() - 1:
		var p0: Vector2 = line[maxi(i - 1, 0)]
		var p1: Vector2 = line[i]
		var p2: Vector2 = line[i + 1]
		var p3: Vector2 = line[mini(i + 2, line.size() - 1)]
		var steps := maxi(2, ceili(p1.distance_to(p2) / 0.8))
		for k in range(0 if i == 0 else 1, steps + 1):
			var t := float(k) / steps
			var point := ForestLayout._catmull(p0, p1, p2, p3, t)
			var ahead := ForestLayout._catmull(p0, p1, p2, p3, minf(t + 0.02, 1.0)) - ForestLayout._catmull(p0, p1, p2, p3, maxf(t - 0.02, 0.0))
			if last != Vector2.INF:
				travelled += last.distance_to(point)
			last = point
			# Más ancho al salir de la poza y al llegar al río.
			var half := RegionOne.FALL_STREAM_WIDTH * 0.5 + 0.12 * sin(travelled * 0.9)
			samples.append([point, ahead.normalized(), half, 0, travelled])
	# v1.0.1: las dos bocas se funden con la poza y con el río (antes, dos cortes rectos).
	for sample: Array in samples:
		var from_pool: float = (sample[0] as Vector2).distance_to(Vector2(RegionOne.POOL.x, RegionOne.POOL.z)) - RegionOne.POOL_RADIUS
		var to_river := ForestLayout.river_distance(sample[0]) - ForestLayout.RIVER_WIDTH * 0.5
		sample.append(smoothstep(-0.8, 0.35, from_pool) * smoothstep(-0.9, 0.4, to_river))
	var water := MeshInstance3D.new()
	water.name = "FallStream"
	water.mesh = _river_strip(samples)
	_set_water_kind(water, Water.RIVER)
	water.position = Vector3(0, 0.06, 0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	_still_water.append(water)
	for k in range(0, samples.size(), 2):
		var sample: Array = samples[k]
		var center: Vector2 = sample[0]
		var side: Vector2 = (sample[1] as Vector2).orthogonal()
		var half: float = sample[2]
		for s_: float in [-1.0, 1.0]:
			if (k / 2 + int(s_ > 0.0)) % 3 == 0:
				continue
			var at := center + side * (half + 0.15) * s_ + Vector2(_rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.3, 0.3))
			_put(PropFactory.pebble(k % 3), Vector3(at.x, 0.06, at.y), Vector3.ONE * _rng.randf_range(0.2, 0.34), _vary(STONE_DARK, 0.06), _rng.randf() * TAU, false)


## v1.0: casa del molino. Antes la rueda estaba suelta en la hierba; ahora gira contra la
## pared de una casita de piedra y tablas con su tejado, sacos de grano y una muela.
## Con el caz abierto sale polvo de harina por la puerta.
func _build_mill_house() -> void:
	var at := RegionOne.MILL_HOUSE
	var size := RegionOne.MILL_SIZE
	var wood := Color(0.56, 0.42, 0.3)
	_contact_shadow(at, 2.6)
	_put(PropFactory.box(), at + Vector3(0, 0.3, 0), Vector3(size.x + 0.3, 0.6, size.y + 0.3), _vary(STONE, 0.03), 0.0)
	_put(PropFactory.box(), at + Vector3(0, 1.5, 0), Vector3(size.x, 1.9, size.y), _vary(wood, 0.03), 0.0)
	for corner: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		_put(PropFactory.box(), at + Vector3(corner.x * size.x * 0.5, 1.5, corner.y * size.y * 0.5), Vector3(0.26, 1.95, 0.26), Color(0.36, 0.26, 0.2), 0.0, false)
	_put(PropFactory.gable(), at + Vector3(0, 2.45, 0), Vector3(size.x + 0.6, 1.5, size.y + 0.5), _vary(HUT_ROOF, 0.03), 0.0)
	# Puerta (al este, hacia la poza) y ventanuco al sur.
	_put(PropFactory.box(), at + Vector3(size.x * 0.5 + 0.02, 1.15, -0.4), Vector3(0.06, 1.3, 0.85), Color(0.3, 0.21, 0.16), 0.0, false)
	_put(PropFactory.box(), at + Vector3(-1.0, 1.75, size.y * 0.5 + 0.02), Vector3(0.6, 0.5, 0.06), Color(0.16, 0.13, 0.14), 0.0, false)
	# El eje de la rueda entra en la casa.
	var wheel := RegionOne.SLUICE_WHEEL
	_put(PropFactory.box(), Vector3(wheel.x, 1.2, (wheel.z + at.z + size.y * 0.5) * 0.5), Vector3(0.18, 0.18, absf(at.z + size.y * 0.5 - wheel.z) + 0.3), Color(0.36, 0.26, 0.2), 0.0, false)
	# Sacos de grano junto a la puerta y una muela vieja apoyada en la pared.
	for i in 3:
		# v1.2: apartados de la puerta, que ahora baja al Molino hundido (RegionOne.MILL_DOOR).
		var sack := at + Vector3(size.x * 0.5 + 0.55, 0.0, -1.78 + i * 0.44)
		_put(PropFactory.blob_lite(i % 4, 0.1), sack + Vector3(0, 0.32, 0), Vector3(0.5, 0.64, 0.46), Color(0.86, 0.78, 0.6), i * 0.8)
	_put(PropFactory.trunk(), at + Vector3(-size.x * 0.5 - 0.25, 0.6, 0.8), Vector3(1.1, 0.2, 1.1), _vary(STONE_DARK, 0.03), 0.0, true, Vector3(0, 0, 1.3))
	# v1.0.1: el camino de la Ciénaga acaba en el cargadero del molino (antes, en un borde
	# redondo en medio de la hierba): una carretilla con sacos y dos cajas.
	var dock := Vector3(32.6, 0, -71.4)
	_put(PropFactory.box(), dock + Vector3(0, 0.5, 0), Vector3(1.0, 0.14, 1.7), _vary(wood, 0.03), 0.5)
	for side: float in [-1.0, 1.0]:
		_put(PropFactory.trunk(), dock + Basis(Vector3.UP, 0.5) * Vector3(side * 0.6, 0.34, -0.3), Vector3(0.34, 0.1, 0.34), Color(0.36, 0.26, 0.2), 0.5, true, Vector3(0, 0, PI * 0.5))
	for i in 2:
		_put(PropFactory.blob_lite(i, 0.1), dock + Basis(Vector3.UP, 0.5) * Vector3(0.05, 0.82, -0.4 + i * 0.75), Vector3(0.48, 0.36, 0.42), Color(0.86, 0.78, 0.6), i * 0.8)
	_put(PropFactory.box(), dock + Vector3(1.5, 0.3, 0.3), Vector3(0.6, 0.6, 0.6), _vary(wood, 0.03), 0.9)
	_add_obstacle(dock, 0.9, 2.0)
	_add_obstacle(dock + Vector3(1.5, 0, 0.3), 0.45, 2.0)
	_collider(at, Vector3(size.x + 0.3, 3.0, size.y + 0.3))
	_mill_dust = _make_particles(10, 1.6, Color(0.96, 0.93, 0.85), 0.08)
	_mill_dust.position = at + Vector3(size.x * 0.5 + 0.3, 0.6, -0.4)
	_mill_dust.direction = Vector3(1, 0.6, 0)
	_mill_dust.spread = 30.0
	_mill_dust.gravity = Vector3(0, 0.2, 0)
	_mill_dust.initial_velocity_min = 0.3
	_mill_dust.initial_velocity_max = 0.7
	_mill_dust.emitting = false
	add_child(_mill_dust)


## v0.85.0: con el héroe tras la cascada, la cortina se aclara (se ve dentro) y vuelve
## a cerrarse al salir.
func _fade_grotto(hero: Vector3, delta: float) -> void:
	var inside := RegionOne.FALL_GROTTO.grow(0.3).has_point(Vector2(hero.x, hero.z))
	var goal := 1.0 if inside else 0.0
	if is_equal_approx(_grotto_fade, goal):
		return
	_grotto_fade = move_toward(_grotto_fade, goal, delta * 3.0)
	_tint_curtain()
	_grotto_occluders.visible = _grotto_fade < 0.5


func _tint_curtain() -> void:
	var color := WATER_LIVE if _water_live else WATER_GRAY
	_curtain.set_instance_shader_parameter(&"tint", Color(color, lerpf(color.a, CURTAIN_GHOST_ALPHA, _grotto_fade)))


## Más templo en la fachada (v0.61.0): el hueco oscuro de la puerta, basas y capiteles,
## entablamento y cornisa, alas a los lados, el emblema de la hoja sobre la puerta, dos
## pebeteros con llama verde, hiedra que cuelga, una columna rota y losas hasta el camino.
func _build_temple_facade(door: Vector3) -> void:
	var trim := STONE.lightened(0.06)
	_put(PropFactory.box(), door + Vector3(0, 1.75, -0.58), Vector3(3.5, 3.5, 0.1), Color(0.17, 0.16, 0.19), 0.0, false)
	for x: float in [-3.6, -1.9, 1.9, 3.6]:
		_put(PropFactory.box(), door + Vector3(x, 0.14, -0.2), Vector3(0.7, 0.28, 0.7), _vary(trim, 0.03))
		_put(PropFactory.box(), door + Vector3(x, 3.6, -0.2), Vector3(0.66, 0.26, 0.66), _vary(trim, 0.03))
	_put(PropFactory.box(), door + Vector3(0, 3.95, -0.6), Vector3(9.6, 0.46, 2.2), _vary(STONE, 0.02))
	_put(PropFactory.box(), door + Vector3(0, 4.25, -0.65), Vector3(10.1, 0.18, 2.5), _vary(trim, 0.02), 0.0, false)
	for side: float in [-1.0, 1.0]:
		var wing := door + Vector3(side * 5.7, 0, -2.0)
		_put(PropFactory.box(), wing + Vector3(0, 1.8, 0), Vector3(2.6, 3.6, 1.6), _vary(STONE_DARK, 0.03))
		_put(PropFactory.box(), wing + Vector3(0, 3.7, 0.05), Vector3(2.8, 0.22, 1.8), _vary(trim, 0.02), 0.0, false)
		_collider(Vector3(wing.x, 0, wing.z), Vector3(2.6, 4 + TEMPLE_LIFT, 1.6))
		# Pebetero a lo alto de la escalinata: pie de piedra, cuenco y llama verde.
		var brazier := door + Vector3(side * 3.6, 0, 1.9)
		_put(PropFactory.prism_column(1), brazier + Vector3(0, 0.45, 0), Vector3(0.28, 0.9, 0.28), _vary(STONE, 0.03))
		_put(PropFactory.cone(8), brazier + Vector3(0, 1.22, 0), Vector3(0.5, 0.36, 0.5), _vary(STONE_DARK, 0.03), 0.0, true, Vector3(PI, 0, 0))
		_put(PropFactory.crystal(), brazier + Vector3(0, 1.3, 0), Vector3(0.22, 0.42, 0.22), Color(0.5, 1.0, 0.62), side, false)
		_add_obstacle(brazier, 0.4)
		# Hiedra que cuelga de la cornisa y musgo en las esquinas.
		for k in 3:
			var x := side * (2.7 + k * 0.55)
			var length := 1.0 + k * 0.45
			_put(PropFactory.trunk(), door + Vector3(x, 4.1 - length * 0.5, 0.48), Vector3(0.06, length, 0.06), _vary(MOSS.darkened(0.15), 0.04), 0.0, false)
			_put(PropFactory.blob_lite(k, 0.3), door + Vector3(x, 4.1 - length, 0.5), Vector3(0.26, 0.2, 0.18), _vary(LEAF, 0.05), k, false)
		_put(PropFactory.blob_lite(2, 0.3), door + Vector3(side * 4.4, 4.4, -0.3), Vector3(1.1, 0.3, 0.9), _vary(MOSS, 0.05), side, false)
	# El emblema: una hoja de cristal sobre la puerta.
	_put(PropFactory.crystal(), door + Vector3(0, 4.7, 0.25), Vector3(0.34, 0.62, 0.16), Color(0.5, 1.0, 0.62), 0.0, false, Vector3(0, 0, PI * 0.25))
	# Columna rota a un lado y su tambor caído.
	_put(PropFactory.prism_column(2), door + Vector3(-6.6, 0.7, 1.0), Vector3(0.36, 1.4, 0.36), _vary(STONE, 0.04))
	_put(PropFactory.prism_column(2), door + Vector3(-5.4, 0.3, 1.6), Vector3(0.36, 1.1, 0.36), _vary(STONE, 0.04), 0.6, true, Vector3(0, 0, PI * 0.5))
	_add_obstacle(door + Vector3(-6.6, 0, 1.0), 0.45)
	# Losas que llevan del pie de la escalinata al camino (en el suelo, no en la grada).
	for k in 4:
		var z := 5.5 + k * 0.95
		for x: float in [-0.75, 0.75]:
			_put(PropFactory.flagstone(), door + Vector3(x + sin(k * 1.7 + x) * 0.15, 0.03 - TEMPLE_LIFT, z), Vector3(0.62, 0.05, 0.42), _vary(STONE, 0.05), k * 0.4 + x, false)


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
		_put(PropFactory.boulder(i % 2), at + Vector3(0, 0.7, 0), Vector3(1.2, 1.4, 1.1), _vary(STONE_DARK, 0.05), angle)
		_collider(at, Vector3(1.6, 2.5, 1.6))
	var gap := center + Vector3(cos(gap_angle), 0, sin(gap_angle)) * 3.2
	_add_thorns(gap, 1.4)


## Espinas de Penumbra: hacen daño al andar entre ellas; rodando no (RegionDirector).
func _add_thorns(at: Vector3, radius: float) -> void:
	thorn_zones.append({"center": at, "radius": radius})
	# v1.0: las nueve matas y sus púas eran 18 mallas sueltas, cada una con su sombra (y
	# las matas con su contorno): unas 45 llamadas de dibujo por zona. Fundidas son dos
	# mallas (matas con contorno, púas sin él) con el mismo aspecto.
	var clumps := MergedParts.new(0.35)
	clumps.piece_outline = true
	var spikes := MergedParts.new(0.4)
	for i in 9:
		var angle := TAU * i / 9.0
		var spot := at + Vector3(cos(angle), 0, sin(angle)) * radius * 0.6 * (0.4 + 0.6 * float(i % 3) / 2.0)
		clumps.add_part(PropFactory.blob_lite(i % 4, 0.25), spot + Vector3(0, 0.12, 0), Vector3(0.35, 0.25, 0.35), Color(0.36, 0.26, 0.44), true)
		spikes.add_part(PropFactory.cone(5), spot + Vector3(0, 0.4, 0), Vector3(0.07, 0.5, 0.07), Color(0.58, 0.42, 0.72), false, Vector3(sin(angle) * 0.4, 0, cos(angle) * 0.4))
	for part in clumps.build(self) + spikes.build(self):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## Nido de alimañas bajo la segunda higuera: tierra removida y huesos.
func _build_vermin_nest() -> void:
	# v1.0: era un disco marrón oscuro que se leía como un agujero. Ahora es una charca de
	# barro con juncos donde las alimañas hacen sus madrigueras: el borde de tierra
	# removida, un anillo de ramitas y paja, tres bocas de madriguera y huesos roídos.
	var nest := RegionOne.VERMIN_NEST
	var mud := Color(0.5, 0.4, 0.3)
	_put(PropFactory.blob_lite(2, 0.3), nest + Vector3(0, -0.02, 0), Vector3(2.6, 0.12, 2.2), mud.lightened(0.1), 0.4, false)
	_put_patch(true, nest + Vector3(0, 0.1, 0), Vector3(2.1, 1.0, 1.8), Color(1.0, 0.92, 0.8), 0.4)
	for i in 11:
		var angle := TAU * i / 11.0 + 0.2
		var reach := 2.35 + 0.2 * sin(i * 2.3)
		var at := nest + Vector3(cos(angle) * reach, 0.12, sin(angle) * reach * 0.85)
		# Ramitas cruzadas y matas de paja seca.
		_put(PropFactory.trunk(), at, Vector3(0.05, 0.9, 0.05), Color(0.48, 0.38, 0.28), angle + PI * 0.5, false, Vector3(PI * 0.5, 0, 0.3 * (i % 2 * 2 - 1)))
		if i % 2 == 0:
			_put(PropFactory.blob_lite(i % 4, 0.35), at + Vector3(0, 0.02, 0), Vector3(0.42, 0.18, 0.34), Color(0.78, 0.68, 0.42), angle, false)
		if i % 3 == 1:
			_put(PropFactory.reeds(), at + Vector3(cos(angle) * 0.4, -0.12, sin(angle) * 0.4), Vector3.ONE * 1.1, Color.WHITE, angle, false)
	# Bocas de madriguera: tierra amontonada con un hueco oscuro de cara a la charca.
	for burrow: Array in [[2.9, 0.4], [3.1, 2.5], [2.8, 4.4]]:
		var angle: float = burrow[1]
		var at: Vector3 = nest + Vector3(cos(angle), 0, sin(angle)) * float(burrow[0])
		_put(PropFactory.blob_lite(1, 0.3), at + Vector3(0, 0.05, 0), Vector3(0.75, 0.38, 0.65), mud, angle, true)
		_put(PropFactory.blob_lite(0, 0.05), at - Vector3(cos(angle), 0, sin(angle)) * 0.45 + Vector3(0, 0.2, 0), Vector3(0.3, 0.2, 0.12), Color(0.13, 0.1, 0.08), -angle + PI * 0.5, false)
	# Huesos roídos.
	for i in 4:
		var angle := TAU * i / 4.0 + 0.8
		_put(PropFactory.trunk(), nest + Vector3(cos(angle) * 1.5, 0.1, sin(angle) * 1.2), Vector3(0.05, 0.45, 0.05), Color(0.92, 0.9, 0.82), angle, false, Vector3(PI * 0.5, 0, 0))


# --- Arboledas y suelo -------------------------------------------------------------

## Corro de tocones (una esquirla a la vista en medio). El resto del bosque sale de los
## trozos (ForestDecor).
func _build_stump_ring() -> void:
	var ring: Vector3 = RegionOne.SHARDS[&"shard_stumps"][2]
	for i in 6:
		var angle := TAU * i / 6.0
		_add_stump(ring + Vector3(cos(angle), 0, sin(angle)) * 2.2, 0.8)


# --- Lugares de referencia (v0.91.0) ------------------------------------------------

## El Gran Seco y el Hito de ceniza: siluetas que se reconocen de lejos en los dos
## parajes que no tenían nada propio (el resto ya tenía higuera, cascada, aldea o puerta).
func _build_landmarks() -> void:
	_build_great_deadwood(RegionOne.GREAT_DEADWOOD)
	_build_ash_cairn(RegionOne.ASH_CAIRN)


## Árbol muerto enorme (unos 6 m: más alto se sale por arriba de la vista cenital) con raíces que asoman. Al volver el color florece: una
## copa rosada y verde que va en el lote de lo que florece.
func _build_great_deadwood(at: Vector3) -> void:
	const SIZE := 2.2
	_contact_shadow(at, 2.4)
	_put(PropFactory.dead_tree(1), at, Vector3.ONE * SIZE, Color(0.92, 0.9, 0.9), 0.7)
	for i in 6:
		var angle := TAU * i / 6.0 + 0.3
		var out := Vector3(cos(angle), 0, sin(angle))
		_put(PropFactory.root_arc(), at + out * 1.5, Vector3(1.0, 0.9, 1.0) * 1.4, DEAD_WOOD_DARK, -angle)
	_add_obstacle(at, 1.0)
	_target_batch = _bloom_batch
	_foliage = true
	var crowns := [[Vector3(0.0, 6.3, 0.0), 1.8, Color(0.98, 0.72, 0.8)], [Vector3(1.4, 5.0, 0.5), 1.4, Color(0.6, 0.82, 0.4)],
		[Vector3(-1.2, 5.2, -0.7), 1.5, Color(0.95, 0.66, 0.76)], [Vector3(-0.3, 4.6, 1.4), 1.25, Color(0.56, 0.8, 0.38)]]
	for crown: Array in crowns:
		var size: float = crown[1]
		_put(PropFactory.crown(int(size * 10) % 2), at + (crown[0] as Vector3), Vector3(1.0, 0.8, 1.0) * size, crown[2], size)
	_foliage = false
	_target_batch = null


## Tres piedras altas inclinadas hacia dentro con una losa encima, sobre un anillo de cantos.
func _build_ash_cairn(at: Vector3) -> void:
	var stone := Color(0.6, 0.57, 0.58)
	_contact_shadow(at, 2.4)
	for i in 3:
		var angle := TAU * i / 3.0 + 0.5
		var out := Vector3(cos(angle), 0, sin(angle))
		# Inclinación hacia el centro: gira sobre el eje perpendicular a `out`.
		var tilt := Vector3(out.z, 0, -out.x) * -0.12
		_put(PropFactory.box(), at + out * 1.05 + Vector3(0, 1.5, 0), Vector3(0.75, 3.0, 0.5), stone.darkened(0.05 * i), -angle + PI * 0.5, true, tilt)
		_add_obstacle(at + out * 1.05, 0.5)
	_put(PropFactory.flagstone(), at + Vector3(0, 3.05, 0), Vector3(1.75, 0.32, 1.6), stone.lightened(0.12), 0.4)
	for i in 9:
		var angle := TAU * i / 9.0
		_put(PropFactory.pebble(i % 4), at + Vector3(cos(angle), 0.06, sin(angle)) * 2.2, Vector3(0.3, 0.2, 0.28), _vary(STONE_DARK, 0.04), angle, false)


# --- Río, puente y vados ------------------------------------------------------------

## Agua del río por tramos (cada uno se recorta por separado), colisión salvo en los
## cruces, el puente (tablero sin colisión con barandillas que sí la tienen) y piedras
## pasaderas en los vados.
func _build_river() -> void:
	var line: Array = ForestLayout.RIVER
	# v0.63.1: el agua es una cinta continua que sigue la curva del cauce (antes, una caja
	# recta por tramo que se solapaba en cada junta), con el ancho que varía un poco. Un
	# trozo por tramo de RIVER, para que cada uno lleve sólo sus obstáculos.
	# v1.0.1: sin lecho de barro aparte: su canto recto se veía bajo el agua poco honda. El
	# fondo es la arena del suelo y la hondura la pinta el agua.
	var samples := ForestLayout.river_samples()
	for i in line.size() - 1:
		var piece: Array = []
		for k in samples.size():
			var sample: Array = samples[k]
			if int(sample[3]) == i:
				if piece.is_empty() and k > 0:
					piece.append(samples[k - 1])
				piece.append(sample)
		var water := MeshInstance3D.new()
		water.name = "River%d" % i
		water.mesh = _river_strip(piece)
		_set_water_kind(water, Water.RIVER)
		# Boca del arroyo de la cascada: el río se abre y hace espuma ahí (v1.0.1).
		water.set_instance_shader_parameter(&"source", _stream_mouth(samples))
		water.set_instance_shader_parameter(&"churn", RegionOne.FALL_STREAM_WIDTH * 1.1)
		water.position = Vector3(0, 0.085, 0)
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(water)
		_river_water.append(water)
	for run: Array in ForestLayout.river_collision_runs():
		_exact_box(run[0], run[1], ForestLayout.RIVER_WIDTH - 0.4, 3.0)
	for spot: Vector2 in ForestLayout.BRIDGES:
		_build_bridge(spot)
	for spot: Vector2 in ForestLayout.FORDS:
		_build_ford(spot)
	_build_river_rocks()
	# v0.63.0: cada tramo de río recibe los obstáculos que tiene cerca (espuma y estela).
	var segments: Array = []
	for i in line.size() - 1:
		segments.append([line[i], line[i + 1]])
	var ranges := WaterFX.set_obstacles(_water_obstacles, segments)
	for i in mini(_river_water.size(), ranges.size()):
		_river_water[i].set_instance_shader_parameter(&"obs_from", int(ranges[i][0]))
		_river_water[i].set_instance_shader_parameter(&"obs_count", int(ranges[i][1]))


## Punto de la orilla del río donde entra el arroyo de la cascada.
func _stream_mouth(samples: Array) -> Vector3:
	var line := RegionOne.FALL_STREAM
	var end: Vector2 = line[line.size() - 1]
	var from: Vector2 = line[line.size() - 2]
	var best := end
	for k in 24:
		var point := from.lerp(end, k / 12.0)
		var half := INF
		var near := INF
		for sample: Array in samples:
			var d := point.distance_to(sample[0])
			if d < near:
				near = d
				half = sample[2]
		if near <= half:
			best = point
			break
	return Vector3(best.x, 0.0, best.y)


## Cinta de agua sobre las muestras del cauce. UV.x: 0 a 1 de orilla a orilla; UV.y: metros
## desde el nacimiento (la corriente sigue la curva sin costuras entre trozos). COLOR: la
## dirección de la corriente (rg) y el ancho entre 10 (b).
func _river_strip(piece: Array) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sample: Array in piece:
		var center: Vector2 = sample[0]
		var dir: Vector2 = sample[1]
		var side := dir.orthogonal()
		var half: float = sample[2]
		for s_: float in [-1.0, 1.0]:
			var at := center + side * half * s_
			tool.set_uv(Vector2(0.5 + s_ * 0.5, float(sample[4])))
			tool.set_color(Color(dir.x * 0.5 + 0.5, dir.y * 0.5 + 0.5, half * 0.2, float(sample[5]) if sample.size() > 5 else 1.0))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(at.x, 0.0, at.y))
	for k in piece.size() - 1:
		var i := k * 2
		tool.add_index(i)
		tool.add_index(i + 1)
		tool.add_index(i + 2)
		tool.add_index(i + 1)
		tool.add_index(i + 3)
		tool.add_index(i + 2)
	return tool.commit()


## Rocas que asoman en medio de la corriente (v0.63.0) y piedras del fondo que se ven
## por transparencia junto a las orillas. Nunca cerca de un cruce. Van en el lote.
func _build_river_rocks() -> void:
	var line: Array = ForestLayout.RIVER
	var samples := ForestLayout.river_samples()
	var rng := RandomNumberGenerator.new()
	rng.seed = 6300
	for i in line.size() - 1:
		var own: Array = samples.filter(func(sample: Array) -> bool: return int(sample[3]) == i)
		if own.size() < 3:
			continue
		# Piedras del fondo, junto a las dos orillas (sobre la curva del cauce).
		for k in 5:
			var sample: Array = own[rng.randi_range(1, own.size() - 2)]
			var spot: Vector2 = sample[0] + (sample[1] as Vector2).orthogonal() * float(sample[2]) * rng.randf_range(0.5, 0.85) * (1.0 if k % 2 == 0 else -1.0)
			if ForestLayout.at_crossing(spot, 1.5):
				continue
			_put(PropFactory.blob_lite(rng.randi() % 4, 0.16), Vector3(spot.x, 0.0, spot.y), Vector3(rng.randf_range(0.35, 0.6), 0.06, rng.randf_range(0.3, 0.5)), _vary(STONE, 0.05), rng.randf() * TAU, false)
		# Una roca que asoma, en tramos alternos.
		if i % 2 == 1:
			var sample: Array = own[own.size() / 2 + rng.randi_range(-2, 2)]
			var at: Vector2 = sample[0] + (sample[1] as Vector2).orthogonal() * rng.randf_range(0.6, 1.4) * (1.0 if rng.randf() < 0.5 else -1.0)
			if ForestLayout.at_crossing(at, 4.0):
				continue
			var size := rng.randf_range(0.5, 0.75)
			# Variante propia (v1.0.1): sumadas a las de los riscos, el lote pasaba de
			# MeshBatcher.split_min y dejaba de fundirse (seis llamadas más en la cascada).
			_put(PropFactory.boulder(6 + rng.randi() % 2), Vector3(at.x, 0.12, at.y), Vector3(size, 0.42, size * 0.85), _vary(STONE, 0.05), rng.randf() * TAU, true)
			_water_obstacles.append(Vector3(at.x, at.y, size * 0.5))


func _river_direction(at: Vector2) -> Vector2:
	return ForestLayout.river_direction(at)


func _build_bridge(at: Vector2) -> void:
	# Cruza perpendicular al río.
	var across := _river_direction(at).orthogonal()
	var yaw := atan2(across.x, across.y)
	var center := Vector3(at.x, 0, at.y)
	var length := ForestLayout.RIVER_WIDTH + 3.0
	_put(PropFactory.box(), center + Vector3(0, 0.14, 0), Vector3(2.6, 0.16, length), _vary(BRIDGE_WOOD, 0.03), yaw)
	for k in 7:
		var offset := Vector3(across.x, 0, across.y) * (-length * 0.5 + 0.6 + k * (length - 1.2) / 6.0)
		_put(PropFactory.box(), center + offset + Vector3(0, 0.24, 0), Vector3(2.7, 0.05, 0.3), _vary(DEAD_WOOD, 0.04), yaw, false)
	var side := Vector3(-across.y, 0, across.x)
	for s_: float in [-1.0, 1.0]:
		var rail := center + side * 1.35 * s_
		_put(PropFactory.box(), rail + Vector3(0, 0.75, 0), Vector3(0.12, 0.1, length), _vary(DEAD_WOOD_DARK, 0.03), yaw)
		for k in 4:
			var post := rail + Vector3(across.x, 0, across.y) * (-length * 0.5 + k * length / 3.0)
			_put(PropFactory.box(), post + Vector3(0, 0.4, 0), Vector3(0.16, 0.8, 0.16), _vary(DEAD_WOOD_DARK, 0.03), yaw)
			if absf(Vector2(post.x - at.x, post.z - at.y).dot(across)) < ForestLayout.RIVER_WIDTH * 0.5:
				_water_obstacles.append(Vector3(post.x, post.z, 0.14))
		var from := Vector2(rail.x, rail.z) - across * length * 0.5
		var to := Vector2(rail.x, rail.z) + across * length * 0.5
		_box(from, to, 0.3, 1.2)


func _build_ford(at: Vector2) -> void:
	# v0.62.1: un camino de piedras planas y juntas, de orilla a orilla, del ancho del paso
	# seco (CROSSING_HALF del vado): dos piedras por fila, al tresbolillo.
	var across := _river_direction(at).orthogonal()
	var along := across.orthogonal()
	var span := ForestLayout.RIVER_WIDTH + 1.4
	var rows := 8
	for k in rows:
		var offset := across * (-span * 0.5 + k * span / (rows - 1))
		var stagger := 0.16 if k % 2 == 0 else -0.16
		for s_: float in [-0.5, 0.5]:
			var spot := at + offset + along * (s_ + stagger) + Vector2(_rng.randf_range(-0.06, 0.06), _rng.randf_range(-0.06, 0.06))
			# Con contorno (sombra activada): cada piedra se ve suelta.
			_put(PropFactory.boulder(4 + _rng.randi() % 2), Vector3(spot.x, 0.07, spot.y), Vector3(0.56, 0.24, 0.5), _vary(STONE, 0.05), _rng.randf() * TAU, true)
			if absf((spot - at).dot(across)) < ForestLayout.RIVER_WIDTH * 0.5:
				_water_obstacles.append(Vector3(spot.x, spot.y, 0.28))
	# v0.63.0: rocío fino donde el agua choca con las piedras, río abajo (6 gotas; con la
	# calidad gráfica Baja no sale).
	var flow := _river_direction(at)
	var spray := _make_particles(6, 0.7, Color(0.9, 0.96, 1.0), 0.05)
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spray.emission_box_extents = Vector3(ForestLayout.RIVER_WIDTH * 0.4, 0.05, 0.15)
	spray.position = Vector3(at.x + flow.x * 0.7, 0.15, at.y + flow.y * 0.7)
	spray.rotation.y = atan2(across.x, across.y) - PI * 0.5
	spray.direction = Vector3(0, 1, 0)
	spray.spread = 25.0
	spray.gravity = Vector3(0, -4.0, 0)
	spray.initial_velocity_min = 0.8
	spray.initial_velocity_max = 1.4
	spray.emitting = not WaterFX.is_low()
	add_child(spray)
	_water_spray.append(spray)


# --- Acantilados, raíces y zarzas (ForestLayout) ---------------------------------------

## Colisiones de los acantilados (sus rocas las pone el decorado de cada trozo), raíces
## gigantes con su colisión y las zarzas de Penumbra.
func _build_barriers() -> void:
	for line: Array in ForestLayout.CLIFFS:
		for i in line.size() - 1:
			_box(line[i], line[i + 1], ForestLayout.CLIFF_THICKNESS, 4.0)
	for root: Array in ForestLayout.ROOTS:
		_add_giant_root(root[0], root[1])
	for bramble: Array in ForestLayout.BRAMBLES:
		var at: Vector2 = bramble[0]
		_add_thorns(Vector3(at.x, 0, at.y), bramble[1])
	# v1.2: las espinas del Santuario de la senda (Shrines.THORNS).
	for patch: Array in Shrines.THORNS:
		_add_thorns(patch[0], patch[1])
	for id: StringName in ForestLayout.SHORTCUTS:
		var gate := ShortcutGate.new()
		gate.name = "Shortcut_%s" % id
		gate.setup(id, tint_material(ToonMaterials.Sway.NONE, true))
		add_child(gate)
		shortcuts[id] = gate
	for id: StringName in SapSpots.here(RegionOne.FOREST, 0):
		var spot: Dictionary = SapSpots.SPOTS[id]
		var door := TempleDoor.new()
		door.name = "Sap_%s" % id
		door.setup(id, spot["kind"], spot["bed"], true)
		# La reja de la alberca (v0.60.0) la sube el agua del canal, no una raíz.
		door.lift = not SapSpots.has_bed(id)
		door.position = spot["gate"]
		door.rotation.y = spot["yaw"]
		add_child(door)
		sap_gates[id] = door
		if door.lift:
			continue
		var bed := Seedbed.new()
		bed.name = "Seedbed_%s" % id
		bed.setup(id, false)
		bed.position = spot["bed"]
		add_child(bed)
		sap_beds[id] = bed


## Semilleros del cántaro ya regados (sus pasos están abiertos).
func grown_sap() -> Array:
	var list: Array = []
	for id: StringName in sap_gates:
		if (sap_gates[id] as TempleDoor).is_open:
			list.append(id)
	return list


## Ids de los atajos ya abiertos.
func open_shortcuts() -> Array:
	var list: Array = []
	for id: StringName in shortcuts:
		if (shortcuts[id] as ShortcutGate).is_open:
			list.append(id)
	return list


## Raíz caída: tronco tumbado con dos arcos que se hunden en el suelo.
func _add_giant_root(a: Vector2, b: Vector2) -> void:
	var length := a.distance_to(b)
	var yaw := atan2(b.x - a.x, b.y - a.y)
	var mid := (a + b) * 0.5
	var center := Vector3(mid.x, 0.55, mid.y)
	_put(PropFactory.trunk(), center, Vector3(0.95, length + 0.6, 0.95), _vary(ROOT_WOOD, 0.03), yaw, true, Vector3(PI * 0.5, 0, 0))
	var direction := Vector3(b.x - a.x, 0, b.y - a.y).normalized()
	for t: float in [0.2, 0.75]:
		var at := Vector3(a.x, 0, a.y) + direction * length * t
		_put(PropFactory.trunk(), at + Vector3(0, 0.9, 0), Vector3(0.45, 2.0, 0.45), _vary(ROOT_WOOD.darkened(0.1), 0.03), yaw, true, Vector3(PI * 0.5, 0, 0.7))
	for end: Vector2 in [a, b]:
		_contact_shadow(Vector3(end.x, 0, end.y), 1.2)
	_box(a, b, ForestLayout.ROOT_THICKNESS, 2.2)


## Caja de colisión a lo largo de un tramo (de `a` a `b`, con `width` de ancho).
## Caja de colisión de a a b, sin alargar los extremos (el río: ver river_collision_runs).
func _exact_box(a: Vector2, b: Vector2, width: float, height: float) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, height, a.distance_to(b))
	shape.shape = box
	var mid := (a + b) * 0.5
	shape.position = Vector3(mid.x, height * 0.5, mid.y)
	shape.rotation.y = atan2(b.x - a.x, b.y - a.y)
	_body.add_child(shape)
	return shape


func _box(a: Vector2, b: Vector2, width: float, height: float) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, height, a.distance_to(b) + width * 0.5)
	shape.shape = box
	var mid := (a + b) * 0.5
	shape.position = Vector3(mid.x, height * 0.5, mid.y)
	shape.rotation.y = atan2(b.x - a.x, b.y - a.y)
	_body.add_child(shape)
	return shape


# --- El héroe en el agua (v0.63.0) ------------------------------------------------------

## Ondas al andar por el agua de un vado o de la orilla, y una salpicadura al entrar y al
## salir. Lo mismo valdría para enemigos u objetos: basta con llamar a WaterFX.ripple.
## La poza que queda al abrir el hueco, y la franja bajo la cortina (v0.85.0).
func _in_pool(point: Vector2) -> bool:
	var pool := Vector2(RegionOne.POOL.x, RegionOne.POOL.z)
	if point.distance_to(pool) < RegionOne.POOL_RADIUS * SHALLOW_POOL:
		return true
	var fall := RegionOne.WATERFALL
	return absf(point.x - fall.x) < CURTAIN_WIDTH * 0.5 and point.y > fall.z + 0.2 and point.y < fall.z + 1.4


## Agua que salta: casi blanca, para que se lea sobre el azul.
const SPRAY := Color(0.86, 0.96, 1.05)


## v1.0.1: vadeando, las ondas y la salpicadura de cada paso salen del pie que se apoya
## (antes, del centro del héroe y con un reloj de 0,32 s que no casaba con la carrera).
func _watch_feet(body: Node3D, wet: bool) -> void:
	var hero := body as Player
	if hero == null or hero.animator == null:
		return
	hero.animator.wading = wet
	if wet and not hero.animator.foot_down.is_connected(_on_foot_down):
		hero.animator.foot_down.connect(_on_foot_down)


func _on_foot_down(at: Vector3) -> void:
	WaterFX.ripple(at, 0.7)
	if not WaterFX.is_low():
		# Alta y abierta: en vertical la tapa el propio héroe, y rasante se hunde enseguida.
		CombatFX.burst(at + Vector3(0, 0.15, 0), SPRAY, 7, 4.2, 0.12, 0.5, -11.0, 48.0)


func _wade(body: Node3D, delta: float) -> void:
	var at := body.global_position
	var flat := Vector2(at.x, at.z)
	var wet := at.y < 0.4 and (ForestLayout.wading(flat) or ForestLayout.in_fall_stream(flat) or (_hollow_open and _in_pool(flat)))
	if wet != _hero_wet:
		_hero_wet = wet
		WaterFX.ripple(at, 1.0)
		if not WaterFX.is_low():
			CombatFX.burst(at + Vector3(0, 0.15, 0), SPRAY, 16, 5.0, 0.14, 0.55, -11.0, 50.0)
		_watch_feet(body, wet)
	if not wet:
		return
	_wade_wait -= delta
	var moving := body is CharacterBody3D and Vector2((body as CharacterBody3D).velocity.x, (body as CharacterBody3D).velocity.z).length() > 0.8
	if moving:
		_wade_wait = 0.0
	elif _wade_wait <= -0.9:
		_wade_wait = 0.0
		WaterFX.ripple(at, 0.35)
