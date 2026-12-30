class_name TempleBuilder
extends InteriorBuilder
## Templo del Bosque (región 1, docs/REGION1.md): tres pisos, uno por carga
## (`temple_floor`, lo fija main.gd antes de construir). Desde la v0.55.0 cada piso es una
## mazmorra de 3 × 3 salas (TempleLayout) con puertas abiertas, con candado, del jefe y
## selladas (TempleDoor). Cada piso tiene su puzzle (RegionPuzzles) en una sala, y su sello
## abre el camino:
##   1. Antorchas en orden: el mural del muro oeste cuenta una historia en cuatro
##      símbolos; cada pebetero lleva tallado uno. Fallar las apaga todas. Abre la sala
##      de la escalera (cofre épico y esquirla).
##   2. Bloques de presión: tres bloques a tres placas; el pesado (con bandas de hierro
##      y musgo) sólo se mueve rodando contra él. Una palanca los devuelve si se
##      atascan. Abre la sala del Rey Limo, que guarda la llave de la escalera.
##   3. Raíces de luz: un haz entra por el tragaluz; los discos-espejo se giran para
##      llevarlo al receptor. Pista: surcos de raíz en el suelo por donde corría la luz.
##      Abre la sala del corazón: el Ciervo de Ceniza y el Cristal de Vida en el altar.
## Los muros interiores son bajos (cámara desde +X+Z). Este nodo sólo dibuja y avisa;
## la lógica (llaves, retos, jefes) y los avisos a la historia los lleva RegionDirector.

const STONE_TEMPLE := Color(0.62, 0.64, 0.6)
const MOSS_TEMPLE := Color(0.42, 0.56, 0.36)
const FLAME := Color(1.6, 1.05, 0.45)
const LIGHT_BEAM := Color(1.6, 1.45, 0.9)
const SYMBOL_COLORS := {&"sun": Color(1.0, 0.8, 0.3), &"leaf": Color(0.4, 0.78, 0.35), &"stone": Color(0.62, 0.62, 0.66), &"drop": Color(0.4, 0.66, 1.0)}

var temple_floor := 1
## Dónde hay una columna caída sólida (pisos 2 y 3, `_build_ruins`).
var fallen_columns: Array[Vector3] = []
## Escalera al piso de arriba (pisos 1 y 2).
var stairs_up: Interactable
var _stairs_arch: Doorway
## Puertas del piso: id → TempleDoor (TempleLayout.DOORS).
var doors: Dictionary = {}
## Semilleros del piso (v0.56.0): id → Seedbed.
var seedbeds: Dictionary = {}
## Pedestal del Cántaro de savia (piso 2, sala del Rey): lo enseña RegionDirector cuando el
## Rey ha caído y aún no se ha cogido.
var jug_stand: Node3D
var jug_pickup: Interactable
## Sello del puzzle del piso abierto.
var seal_open := false
## v1.1: el mecanismo de la savia de este piso (TempleSap).
var works: TempleWorks
## Lo que pinta el mapa del templo (lo pone RegionDirector): salas pisadas, mapa, brújula,
## llaves. {"seen": {celda: true}, "map": bool, "compass": bool, "keys": int, "big": bool}
var map_state := {"seen": {}, "map": false, "compass": false, "keys": 0, "big": false, "sap": TempleSap.FULL}
# Piso 1
var torches: Array[Interactable] = []
var _torch_flames: Array[MeshInstance3D] = []
var _torch_light: OmniLight3D
## Luz de cada sala sin foco (v0.99.16): celda → OmniLight3D.
var room_lights: Dictionary = {}
const ROOM_LIGHT_COOL := Color(0.62, 0.78, 1.0)
const ROOM_LIGHT_SAP := Color(0.55, 1.0, 0.6)
# Piso 2
var block_nodes: Array[Node3D] = []
var _plate_marks: Array[MeshInstance3D] = []
var reset_lever: Interactable
# Piso 3
var discs: Array[Interactable] = []
var _disc_mirrors: Array[Node3D] = []
var _beam: Node3D
var _receptor_glow: MeshInstance3D
var crystal: Interactable
var _crystal_mesh: MeshInstance3D



func build() -> void:
	# Un piso son 54 m: la sombra de cada pieza va en un solo lote (MeshBatcher.shadow_whole).
	_batch.shadow_whole = true
	# v1.0.1: y las del decorado toon, en una sola malla (MeshBatcher.shadow_cell).
	_batch.shadow_cell = 200.0
	half_size = RegionOne.TEMPLE_HALF
	_place = RegionOne.TEMPLE
	_floor = clampi(temple_floor, 1, RegionOne.TEMPLE_FLOORS)
	floor_colors = [Color(0.5, 0.52, 0.48), Color(0.56, 0.58, 0.53), Color(0.4, 0.48, 0.36), Color(0.3, 0.32, 0.3), Color(0.64, 0.64, 0.6), Color(0.7, 0.7, 0.65), Color(0.52, 0.53, 0.5)]
	floor_detail = 1
	moss_color = Color(0.36, 0.46, 0.3)
	wall_color = STONE_TEMPLE
	_begin(70 + _floor)
	_build_halls()
	_build_wall_tops()
	_build_veils()
	if _floor == 1:
		_build_exit(RegionOne.TEMPLE_ARRIVAL + Vector3(1.8, 0, 1.8), "Salir al bosque", Color(0.55, 1.0, 0.6))
		_build_campfire(&"temple")
		_build_torches()
	else:
		_build_exit(RegionOne.TEMPLE_ARRIVAL + Vector3(1.8, 0, 1.8), "Bajar al piso %d" % (_floor - 1), Color(0.95, 0.85, 0.55), PI * 0.25, &"stairs_down")
	if _floor < RegionOne.TEMPLE_FLOORS:
		_build_stairs()
	if _floor == 2:
		_build_blocks()
	if _floor == 3:
		_build_beam()
		_build_altar()
	_build_doors()
	_build_seedbeds()
	works = TempleWorks.new()
	add_child(works)
	works.build(_floor)
	for id: StringName in works.sprouts:
		seedbeds[id] = works.sprouts[id]
	if _floor == 2:
		_build_jug_stand()
		_build_drain()
	if _floor == 1:
		_build_pool()
	if _floor == 3:
		_build_crank()
	_build_decor()
	_batch.commit(self)
	# v1.0.1: las mismas tres luces, más juntas y cálidas: un foco en la llegada, en la sala
	# central y en la del fondo (antes tan anchas y flojas que no se veía ninguna).
	var far := RegionOne.TEMPLE_STAIRS + Vector3(2.5, 0, 2.5) if _floor < RegionOne.TEMPLE_FLOORS else TempleLayout.center(Vector2i(0, 0))
	var lit: Array[Vector2i] = []
	for spot: Vector3 in [arrival_point(), TempleLayout.center(Vector2i(1, 1)), far]:
		_add_light(spot + Vector3(0, 3.0, 0), Color(1.0, 0.7, 0.4), 2.8, 8.5)
		lit.append(TempleLayout.cell_at(spot))
	# v0.99.16 (LVL-08): las otras seis salas, con su luz, más floja que los tres focos para
	# que el camino principal siga mandando. Verde sobre un estanque de savia; si no, la luz
	# fría de las grietas del techo. Cada una se queda en su sala (18 m): no se pisan.
	var sappy: Array[Vector2i] = []
	for id in TempleSap.tanks_of(_floor):
		var rect: Rect2 = TempleSap.TANKS[id]["rect"]
		sappy.append(TempleLayout.cell_at(Vector3(rect.get_center().x, 0, rect.get_center().y)))
	for cell: Vector2i in TempleLayout.ROOMS[_floor]:
		if cell in lit:
			continue
		var tone := ROOM_LIGHT_SAP if cell in sappy else ROOM_LIGHT_COOL
		room_lights[cell] = _add_light(TempleLayout.center(cell) + Vector3(0, 3.2, 0), tone, 1.5, 8.0)


## v1.0.1: cada sala tiene su centro: la losa pisada y clara en medio, y el musgo y la sombra
## hacia los muros. Antes el suelo era el mismo gris de pared a pared en las nueve salas, y
## sólo las tres con foco de luz tenían un punto al que mirar. No cuesta nada: es la máscara
## del suelo.
func _path_amount(x: float, z: float) -> float:
	var center := TempleLayout.center(TempleLayout.cell_at(Vector3(x, 0.0, z)))
	var away := Vector2(x - center.x, z - center.z).length() / (TempleLayout.ROOM * 0.5)
	return clampf(1.0 - away * 0.85 + _noise.get_noise_2d(x * 1.3, z * 1.3) * 0.35, 0.0, 1.0)


func arrival_point() -> Vector3:
	return RegionOne.TEMPLE_ARRIVAL


## Los jefes aparecen en su sala (el Rey Limo en el piso 2, el Ciervo en el 3).
func boss_point(boss_id: StringName) -> Vector3:
	match boss_id:
		&"slime_king":
			return RegionOne.KING_HALL
		&"ash_stag":
			return RegionOne.HEART_ROOM
	return Vector3.INF


func _process(delta: float) -> void:
	_time += delta
	if _crystal_mesh and _crystal_mesh.visible:
		_crystal_mesh.position.y = 1.6 + sin(_time * 1.6) * 0.12
		_crystal_mesh.rotation.y += delta * 0.7


## Sala del templo en la que está un punto.
static func room_of(point: Vector3) -> Vector2i:
	return TempleLayout.cell_at(point)


# --- Salas -------------------------------------------------------------------------

## Muros bajos entre salas vecinas, con el hueco de su puerta si la hay.
const DOOR_GAP := 4.0


func _build_halls() -> void:
	var edge := half_size
	var room := TempleLayout.ROOM
	for k in TempleLayout.GRID - 1:
		var line := -edge + room * (k + 1)
		for r in TempleLayout.GRID:
			var from := -edge + room * r
			# Muro x = line, entre las columnas k y k + 1.
			var gaps: Array = []
			if TempleLayout.door_between(_floor, Vector2i(k, r), Vector2i(k + 1, r)) != &"":
				gaps.append(Vector3(line, 0, from + room * 0.5))
			_low_wall(Vector3(line, 0, from), Vector3(line, 0, from + room), gaps, DOOR_GAP)
			# Muro z = line, entre las filas k y k + 1.
			gaps = []
			if TempleLayout.door_between(_floor, Vector2i(r, k), Vector2i(r, k + 1)) != &"":
				gaps.append(Vector3(from + room * 0.5, 0, line))
			_low_wall(Vector3(from, 0, line), Vector3(from + room, 0, line), gaps, DOOR_GAP)
	# Columnas en los muros lejanos.
	for i in int(edge * 2.0 / 4.6):
		var t := -edge + 2.0 + i * 4.6
		for at: Vector3 in [Vector3(t, 0, -edge + 0.6), Vector3(-edge + 0.6, 0, t)]:
			_put(PropFactory.prism_column(i % 3), at + Vector3(0, 2.2, 0), Vector3(0.6, 4.4, 0.6), _vary(STONE_TEMPLE, 0.03))
			_put(PropFactory.box(), at + Vector3(0, 4.5, 0), Vector3(0.9, 0.25, 0.9), _vary(STONE_TEMPLE.lightened(0.05), 0.03))
			_add_obstacle(at, 0.45)
			if _rng.randf() < 0.6:
				_put(PropFactory.trunk(), at + Vector3(0.35, 2.0, 0.35), Vector3(0.05, 3.2, 0.05), _vary(MOSS_TEMPLE, 0.05), 0.0, false, Vector3(0.1, 0, -0.1))


# --- Muros altos y salas a oscuras (v0.73.0) ------------------------------------------------
# Antes los muros entre salas eran bajos (1,1 m) y desde la cámara alta se veía todo el piso:
# salas sin pisar, sus enemigos y sus cofres. Ahora los muros son altos y, como en una
# mazmorra clásica, las salas en las que no estás quedan a oscuras (TempleRooms decide cuáles).
# Los muros del lado de la cámara de tu sala se quedan bajos para no tapar al héroe.

## Alto de los muros entre salas y de la oscuridad que cubre las demás salas.
const WALL_HEIGHT := 3.4
const VEIL_HEIGHT := 3.8
const VEIL_COLOR := Color(0.02, 0.022, 0.03)
const VEIL_FADE := 0.35

## Tramo alto de cada muro: [nodo, sala de la que es el muro cercano a la cámara].
var _wall_tops: Array = []
## Oscuridad de cada sala {celda: MeshInstance3D}.
var _veils: Dictionary = {}
var _veil_tweens: Dictionary = {}


func _build_wall_tops() -> void:
	var edge := half_size
	var room := TempleLayout.ROOM
	for k in TempleLayout.GRID - 1:
		var line := -edge + room * (k + 1)
		for r in TempleLayout.GRID:
			var from := -edge + room * r
			var door := TempleLayout.door_between(_floor, Vector2i(k, r), Vector2i(k + 1, r))
			_wall_top(Vector3(line, 0, from), Vector3(line, 0, from + room), Vector3(line, 0, from + room * 0.5) if door != &"" else Vector3.INF, Vector2i(k, r))
			door = TempleLayout.door_between(_floor, Vector2i(r, k), Vector2i(r, k + 1))
			_wall_top(Vector3(from, 0, line), Vector3(from + room, 0, line), Vector3(from + room * 0.5, 0, line) if door != &"" else Vector3.INF, Vector2i(r, k))


## Parte alta de un muro (encima del muro bajo), con dintel sobre su puerta si la tiene.
func _wall_top(from: Vector3, to: Vector3, gap: Vector3, near_of: Vector2i) -> void:
	var length := from.distance_to(to)
	var direction := (to - from).normalized()
	var yaw := atan2(direction.x, direction.z) + PI * 0.5
	var pieces := int(ceil(length / 1.0))
	var xforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var rise := WALL_HEIGHT - 1.1
	for i in pieces:
		var at := from + direction * (i + 0.5) * (length / pieces)
		if gap != Vector3.INF and Vector2(at.x - gap.x, at.z - gap.z).length() < DOOR_GAP * 0.5:
			continue
		xforms.append(Transform3D(Basis.from_euler(Vector3(0, yaw, 0)) * Basis.from_scale(Vector3(1.05, rise, 0.7)), at + Vector3(0, 1.1 + rise * 0.5, 0)))
		colors.append(_vary(STONE_TEMPLE.darkened(0.04 if i % 2 == 0 else 0.0), 0.03))
	# Remate: una cornisa algo más clara a lo largo de todo el tramo.
	var mid := (from + to) * 0.5
	xforms.append(Transform3D(Basis.from_euler(Vector3(0, yaw, 0)) * Basis.from_scale(Vector3(length, 0.22, 0.9)), mid + Vector3(0, WALL_HEIGHT + 0.11, 0)))
	colors.append(STONE_TEMPLE.lightened(0.08))
	if gap != Vector3.INF:
		xforms.append(Transform3D(Basis.from_euler(Vector3(0, yaw, 0)) * Basis.from_scale(Vector3(DOOR_GAP + 0.3, 0.7, 0.8)), gap + Vector3(0, WALL_HEIGHT - 0.35, 0)))
		colors.append(STONE_TEMPLE.darkened(0.08))
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = PropFactory.box()
	multimesh.instance_count = xforms.size()
	for i in xforms.size():
		multimesh.set_instance_transform(i, xforms[i])
		multimesh.set_instance_color(i, colors[i])
	var node := MultiMeshInstance3D.new()
	node.name = "WallTop"
	node.multimesh = multimesh
	node.material_override = ToonMaterials.vertex_colored(0.25, true)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	_wall_tops.append([node, near_of])


func _build_veils() -> void:
	for c in TempleLayout.GRID:
		for r in TempleLayout.GRID:
			var veil := MeshInstance3D.new()
			veil.name = "Veil_%d_%d" % [c, r]
			var material := StandardMaterial3D.new()
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
			material.albedo_color = VEIL_COLOR
			veil.material_override = material
			veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(veil)
			_veils[Vector2i(c, r)] = veil


## Da forma a la oscuridad para la sala `current`. `lean`: cuánto se desplaza en XZ, por
## metro de alto, un punto hacia la cámara. Las salas del lado de la cámara se cubren con un
## prisma inclinado como los rayos de vista (tapa justo su suelo, nada de la sala actual);
## las del fondo con una caja recta, que el muro alto ya tapa por delante.
func shape_veils(current: Vector2i, lean: Vector2) -> void:
	for cell: Vector2i in _veils:
		(_veils[cell] as MeshInstance3D).mesh = _veil_mesh(cell, current, lean)
	for entry: Array in _wall_tops:
		(entry[0] as Node3D).visible = entry[1] != current


func is_veiled(cell: Vector2i) -> bool:
	var veil: MeshInstance3D = _veils.get(cell)
	return veil != null and veil.visible


## Cubre o descubre una sala (con un fundido corto si `animated`).
func set_veil(cell: Vector2i, shown: bool, animated: bool = true) -> void:
	var veil: MeshInstance3D = _veils.get(cell)
	if veil == null:
		return
	var material := veil.material_override as StandardMaterial3D
	var target := 1.0 if shown else 0.0
	if _veil_tweens.has(cell):
		var running: Tween = _veil_tweens[cell]
		if running.is_valid() and is_equal_approx(float(running.get_meta(&"to", -1.0)), target):
			return
		running.kill()
		_veil_tweens.erase(cell)
	elif veil.visible == shown and is_equal_approx(material.albedo_color.a, target):
		return
	if not animated or not is_inside_tree():
		material.albedo_color.a = target
		veil.visible = shown
		return
	veil.visible = true
	var tween := create_tween()
	tween.set_meta(&"to", target)
	tween.tween_property(material, "albedo_color:a", target, VEIL_FADE)
	if not shown:
		tween.tween_callback(func() -> void: veil.visible = false)
	_veil_tweens[cell] = tween


func _veil_mesh(cell: Vector2i, current: Vector2i, lean: Vector2) -> ArrayMesh:
	var center := TempleLayout.center(cell)
	var half := TempleLayout.ROOM * 0.5
	var lo := Vector3(center.x - half, 0.02, center.z - half)
	var hi := Vector3(center.x + half, 0.02, center.z + half)
	var shift := Vector3(lean.x * VEIL_HEIGHT if cell.x >= current.x else 0.0, VEIL_HEIGHT, lean.y * VEIL_HEIGHT if cell.y >= current.y else 0.0)
	var bottom := [Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, lo.y, hi.z), Vector3(lo.x, lo.y, hi.z)]
	var top: Array = []
	for corner: Vector3 in bottom:
		top.append(corner + shift)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quads := [[top[0], top[1], top[2], top[3]]]
	for i in 4:
		quads.append([bottom[i], bottom[(i + 1) % 4], top[(i + 1) % 4], top[i]])
	for quad: Array in quads:
		for index: int in [0, 1, 2, 0, 2, 3]:
			tool.add_vertex(quad[index])
	return tool.commit()


func _build_doors() -> void:
	for id in TempleLayout.doors_of(_floor):
		var door := TempleDoor.new()
		door.name = "Door_%s" % id
		var kind: StringName = TempleLayout.DOORS[id][3]
		var seed := Vector3.INF
		if kind in TempleLayout.SAP_KINDS:
			seed = TempleLayout.SEEDS[TempleLayout.DOORS[id][4]][1]
			if TempleLayout.cross_floor(TempleLayout.DOORS[id][4], _floor):
				seed.y = 3.4
		door.setup(id, kind, seed)
		door.position = TempleLayout.door_point(id)
		if TempleLayout.door_across_x(id):
			door.rotation.y = PI * 0.5
		add_child(door)
		doors[id] = door


func _build_seedbeds() -> void:
	for id: StringName in TempleLayout.SEEDS:
		if int(TempleLayout.SEEDS[id][0]) != _floor:
			continue
		var bed := Seedbed.new()
		bed.name = "Seed_%s" % id
		bed.setup(id, false)
		bed.position = TempleLayout.SEEDS[id][1]
		add_child(bed)
		seedbeds[id] = bed
		_add_obstacle(bed.position, 0.75)


## Pedestal de piedra con el cántaro encima (escondido hasta que caiga el Rey).
const JUG_STAND := Vector3(-22.5, 0.0, 0.0)


func _build_jug_stand() -> void:
	jug_stand = Node3D.new()
	jug_stand.name = "JugStand"
	jug_stand.position = JUG_STAND
	add_child(jug_stand)
	var stone := ToonMaterials.toon(STONE_TEMPLE.lightened(0.05), 0.3, true)
	for k in 2:
		var step := MeshInstance3D.new()
		step.mesh = PropFactory.prism_column(k)
		step.material_override = stone
		step.scale = Vector3(0.75 - k * 0.2, 0.35 + k * 0.5, 0.75 - k * 0.2)
		step.position.y = step.scale.y * 0.5 + k * 0.35
		jug_stand.add_child(step)
	var jug := SapJugModel.new()
	jug.name = "Jug"
	jug.position.y = 1.2
	jug.scale = Vector3.ONE * 1.5
	jug.rotation.y = PI * 0.25
	jug_stand.add_child(jug)
	jug_pickup = Interactable.new()
	jug_pickup.name = "TakeJug"
	jug_pickup.prompt = "Tomar el Cántaro de savia"
	jug_pickup.radius = 2.4
	jug_pickup.glint = true
	jug_pickup.glint_radius = 0.8
	jug_pickup.position = Vector3(1.4, 0, 0)
	jug_stand.add_child(jug_pickup)
	_add_obstacle(JUG_STAND, 0.8)
	jug_stand.visible = false
	jug_pickup.enabled = false


# --- Puzzles encadenados (v0.57.0) ---------------------------------------------------

## Piso 3: manivela del tragaluz (mirador). Sin ella, los espejos no tienen luz.
var skylight_crank: Interactable
var skylight_open := true
var _shaft: MeshInstance3D
var _crank_wheel: Node3D
## Piso 2: sumidero con tapón (tesoro). Piso 1: poza de savia (sala del mapa).
var drain_plug: Interactable
var _plug: Node3D
var _pool: Node3D
var _pool_sap: MeshInstance3D


func _build_crank() -> void:
	var at := RegionOne.SKYLIGHT_CRANK
	var stone := ToonMaterials.toon(STONE_TEMPLE.lightened(0.05), 0.3, true)
	var post := MeshInstance3D.new()
	post.mesh = PropFactory.prism_column(2)
	post.material_override = stone
	post.scale = Vector3(0.55, 1.1, 0.55)
	post.position = at + Vector3(0, 0.55, 0)
	add_child(post)
	_crank_wheel = Node3D.new()
	_crank_wheel.position = at + Vector3(0, 1.25, 0.45)
	add_child(_crank_wheel)
	var wheel := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.38
	torus.outer_radius = 0.5
	torus.rings = 14
	torus.ring_segments = 5
	wheel.mesh = torus
	wheel.material_override = ToonMaterials.toon(TempleDoor.WOOD, 0.3, true)
	wheel.rotation.x = PI * 0.5
	_crank_wheel.add_child(wheel)
	for k in 2:
		var spoke := MeshInstance3D.new()
		spoke.mesh = PropFactory.box()
		spoke.material_override = ToonMaterials.toon(TempleDoor.IRON, 0.4, false)
		spoke.scale = Vector3(0.9, 0.08, 0.08)
		spoke.rotation.z = k * PI * 0.5
		_crank_wheel.add_child(spoke)
	# Cadena que sube hacia el techo (hacia el tragaluz).
	var chain := MeshInstance3D.new()
	chain.mesh = PropFactory.box()
	chain.material_override = ToonMaterials.toon(TempleDoor.IRON, 0.4, false)
	chain.scale = Vector3(0.06, 2.4, 0.06)
	chain.position = at + Vector3(0, 2.6, 0)
	add_child(chain)
	_add_obstacle(at, 0.5)
	skylight_crank = Interactable.new()
	skylight_crank.name = "SkylightCrank"
	skylight_crank.prompt = "Girar la manivela del tragaluz"
	skylight_crank.radius = 2.2
	skylight_crank.glint = true
	skylight_crank.position = at + Vector3(0, 0, 1.2)
	add_child(skylight_crank)


## El tragaluz abierto: cae la columna de luz y el haz recorre los espejos.
func set_skylight(open: bool, animated: bool = false) -> void:
	skylight_open = open
	if skylight_crank:
		skylight_crank.enabled = not open
		skylight_crank.glint = not open
	if _shaft:
		_shaft.visible = open
		if open and animated:
			_shaft.scale = Vector3(1, 0.05, 1)
			create_tween().tween_property(_shaft, ^"scale", Vector3.ONE, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _crank_wheel and open and animated:
		create_tween().tween_property(_crank_wheel, ^"rotation:z", _crank_wheel.rotation.z + TAU * 2.0, 1.2)
	if _beam:
		_beam.visible = open


func _build_drain() -> void:
	var at := RegionOne.DRAIN
	var stone := ToonMaterials.toon(STONE_TEMPLE.darkened(0.1), 0.3, true)
	var ring := MeshInstance3D.new()
	ring.mesh = PropFactory.flagstone()
	ring.material_override = stone
	ring.scale = Vector3(1.3, 0.12, 1.3)
	ring.position = at + Vector3(0, 0.06, 0)
	add_child(ring)
	var hole := MeshInstance3D.new()
	hole.mesh = PropFactory.flagstone()
	hole.material_override = ToonMaterials.unshaded(Color(0.06, 0.05, 0.08))
	hole.scale = Vector3(0.7, 0.02, 0.7)
	hole.position = at + Vector3(0, 0.13, 0)
	add_child(hole)
	_plug = Node3D.new()
	_plug.position = at + Vector3(0, 0.13, 0)
	add_child(_plug)
	var cork := MeshInstance3D.new()
	cork.mesh = PropFactory.flagstone()
	cork.material_override = ToonMaterials.toon(TempleDoor.WOOD, 0.3, true)
	cork.scale = Vector3(0.72, 0.3, 0.72)
	cork.position.y = 0.12
	_plug.add_child(cork)
	var handle := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.16
	torus.outer_radius = 0.24
	torus.rings = 10
	torus.ring_segments = 4
	handle.mesh = torus
	handle.material_override = ToonMaterials.toon(TempleDoor.IRON, 0.4, false)
	handle.rotation.x = PI * 0.5
	handle.position.y = 0.45
	_plug.add_child(handle)
	_add_obstacle(at, 0.6)
	drain_plug = Interactable.new()
	drain_plug.name = "DrainPlug"
	drain_plug.prompt = "Quitar el tapón del sumidero"
	drain_plug.radius = 2.2
	drain_plug.glint = true
	drain_plug.position = at + Vector3(1.0, 0, 0.8)
	add_child(drain_plug)


func set_drained(drained: bool, animated: bool = false) -> void:
	if drain_plug:
		drain_plug.enabled = not drained
		drain_plug.glint = not drained
	if _plug:
		# El tapón salta y cae tumbado junto al agujero.
		var aside := RegionOne.DRAIN + Vector3(1.35, -0.05, 0.5)
		if drained and animated:
			var tween := create_tween()
			tween.tween_property(_plug, ^"position", _plug.position + Vector3(0.6, 0.9, 0.25), 0.22).set_ease(Tween.EASE_OUT)
			tween.tween_property(_plug, ^"position", aside, 0.25).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			tween.parallel().tween_property(_plug, ^"rotation:z", 0.25, 0.25)
		elif drained:
			_plug.position = aside
			_plug.rotation.z = 0.25
	if _pool_sap:
		_pool_sap.visible = not drained


## Poza de savia espesa que tapa el cofre del fondo (piso 1, sala del mapa).
func _build_pool() -> void:
	_pool = Node3D.new()
	_pool.name = "SapPool"
	_pool.position = RegionOne.SAP_POOL
	add_child(_pool)
	var sap := MeshInstance3D.new()
	_pool_sap = sap
	sap.mesh = PropFactory.flagstone()
	sap.material_override = ToonMaterials.toon(Color(0.35, 0.75, 0.38), 0.5, false, Color(0.4, 0.95, 0.45), 0.5, 0.8)
	sap.scale = Vector3(2.4, 0.06, 2.0)
	sap.position.y = 0.05
	_pool.add_child(sap)
	var rim := MeshInstance3D.new()
	rim.mesh = PropFactory.flagstone()
	rim.material_override = ToonMaterials.toon(STONE_TEMPLE.darkened(0.15), 0.3, true)
	rim.scale = Vector3(2.7, 0.04, 2.3)
	rim.position.y = 0.02
	_pool.add_child(rim)
	_add_light(RegionOne.SAP_POOL + Vector3(0, 1.2, 0), Color(0.5, 1.0, 0.55), 0.5, 5.0)


func show_jug(on: bool) -> void:
	if jug_stand:
		jug_stand.visible = on
		jug_pickup.enabled = on


## La puerta sellada del puzzle de este piso (o null).
func seal_door() -> TempleDoor:
	for id: StringName in doors:
		if (doors[id] as TempleDoor).kind == &"seal":
			return doors[id]
	return null


## El puzzle del piso está resuelto: se retiran las raíces de la puerta.
func open_seal(animated: bool = true) -> void:
	if seal_open:
		return
	seal_open = true
	var door := seal_door()
	if door:
		door.open(animated)


## Barrotes en todas las puertas de una sala (reto o jefe).
func bar_room(cell: Vector2i, on: bool) -> void:
	for id in TempleLayout.doors_of_room(_floor, cell):
		(doors[id] as TempleDoor).set_barred(on)


func _build_stairs() -> void:
	# v0.78.0: escalera de verdad, metida en un macizo contra la esquina (Doorway).
	_stairs_arch = Doorway.new()
	_stairs_arch.name = "Stairs"
	_stairs_arch.position = RegionOne.TEMPLE_STAIRS
	_stairs_arch.rotation.y = PI * 0.25
	add_child(_stairs_arch)
	_stairs_arch.setup("Subir al piso %d" % (_floor + 1), Color(0.95, 0.85, 0.55), &"stairs_up")
	stairs_up = _stairs_arch.interactable
	# Lo macizo no se pisa: pies de la escalera, peldaños y macizo del fondo.
	var inward := Basis(Vector3.UP, PI * 0.25) * Vector3(0, 0, -1)
	for spot: Array in [[0.4, 1.5], [2.0, 2.2], [4.0, 3.0], [6.0, 3.2]]:
		_add_obstacle(RegionOne.TEMPLE_STAIRS + inward * float(spot[0]), float(spot[1]))


## Escalera practicable (piso resuelto y, en el 2, con la llave).
func light_stairs(animated: bool = true) -> void:
	if _stairs_arch:
		_stairs_arch.light(animated)


# --- Piso 1: antorchas ---------------------------------------------------------------

func _build_torches() -> void:
	_build_frieze()
	var symbols: Array[StringName] = RegionPuzzles.TorchPuzzle.SYMBOLS
	for i in RegionOne.TORCHES.size():
		var at := RegionOne.TORCHES[i]
		_put(PropFactory.prism_column(i % 3), at + Vector3(0, 0.55, 0), Vector3(0.5, 1.1, 0.5), _vary(STONE_TEMPLE, 0.03))
		_put(PropFactory.cone(8), at + Vector3(0, 1.25, 0), Vector3(0.55, 0.3, 0.55), Color(0.36, 0.32, 0.3), PI, true, Vector3(PI, 0, 0))
		_symbol(symbols[i], at + Vector3(0.32, 0.7, 0.32), 0.32)
		_add_obstacle(at, 0.4)
		var flame := MeshInstance3D.new()
		flame.mesh = PropFactory.cone(8)
		flame.material_override = ToonMaterials.unshaded(FLAME, true, true)
		flame.scale = Vector3(0.28, 0.6, 0.28)
		flame.position = at + Vector3(0, 1.6, 0)
		flame.visible = false
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(flame)
		_torch_flames.append(flame)
		var spot := Interactable.new()
		spot.name = "Torch%d" % i
		spot.prompt = "Encender la antorcha"
		spot.glint = true
		spot.radius = 1.8
		spot.position = at
		add_child(spot)
		torches.append(spot)
	_torch_light = _add_light(Vector3(-1, 2.5, -1), Color(1.0, 0.7, 0.4), 0.0, 9.0)


## v0.86.0: el mural de las antorchas es ahora un friso de la sala de los guardianes,
## parte de su decoración: dos guardianes en relieve a los lados, una cornisa con hojas y,
## en la banda de en medio, los cuatro símbolos (de izquierda a derecha en pantalla = de z
## mayor a menor) unidos por flechas. Sin marca en el mapa: hay que fijarse al pasar.
func _build_frieze() -> void:
	var mural := RegionOne.MURAL
	var length := 5.8
	var slab := STONE_TEMPLE.darkened(0.08)
	_put(PropFactory.box(), mural + Vector3(-0.3, 1.6, 0), Vector3(0.4, 3.2, length), _vary(slab, 0.02))
	_put(PropFactory.box(), mural + Vector3(-0.2, 3.3, 0), Vector3(0.6, 0.3, length + 0.4), _vary(STONE_TEMPLE.lightened(0.05), 0.02))
	_put(PropFactory.box(), mural + Vector3(-0.2, 0.15, 0), Vector3(0.6, 0.3, length + 0.4), _vary(STONE_TEMPLE.lightened(0.05), 0.02))
	_add_obstacle(mural + Vector3(-0.3, 0, 0), 0.6)
	_box_collider(mural + Vector3(-0.3, 0, 0), Vector3(0.6, 3.0, length))
	# Banda del cuento, más oscura, con los símbolos y flechas entre ellos.
	_put(PropFactory.box(), mural + Vector3(-0.1, 1.85, 0), Vector3(0.06, 1.2, 4.4), slab.darkened(0.22), 0.0, false)
	var story: Array[StringName] = RegionPuzzles.TorchPuzzle.MURAL
	for i in story.size():
		var at := mural + Vector3(-0.02, 1.85, 1.65 - i * 1.1)
		_symbol(story[i], at, 0.5)
		if i < story.size() - 1:
			_put(PropFactory.cone(3), at + Vector3(0, 0, -0.55), Vector3(0.1, 0.2, 0.1), Color(0.85, 0.8, 0.65), 0.0, false, Vector3(PI * 0.5, 0, 0))
	# Guardianes en relieve a los lados, con su báculo.
	for side: float in [-1.0, 1.0]:
		var at := mural + Vector3(-0.05, 0, side * (length * 0.5 - 0.45))
		_put(PropFactory.blob(1, 0.05), at + Vector3(0, 1.2, 0), Vector3(0.12, 0.85, 0.32), _vary(STONE_TEMPLE.lightened(0.08), 0.02), 0.0, false)
		_put(PropFactory.blob(0, 0.05), at + Vector3(0, 2.25, 0), Vector3(0.12, 0.22, 0.22), _vary(STONE_TEMPLE.lightened(0.08), 0.02), 0.0, false)
		_put(PropFactory.trunk(), at + Vector3(0, 1.5, -side * 0.32), Vector3(0.04, 1.2, 0.04), Color(0.72, 0.66, 0.52), 0.0, false)
	# Hojas talladas en la cornisa y hiedra que cuelga.
	for k in 7:
		_put(PropFactory.blob(1, 0.02), mural + Vector3(0.05, 3.3, -length * 0.5 + 0.4 + k * (length - 0.8) / 6.0), Vector3(0.1, 0.14, 0.24), MOSS_TEMPLE.lightened(0.1), 0.0, false, Vector3(0.5 * (1 if k % 2 == 0 else -1), 0, 0))
	for z: float in [-2.2, 0.6, 2.0]:
		_put(PropFactory.trunk(), mural + Vector3(0.0, 2.6, z), Vector3(0.05, 0.9, 0.05), _vary(MOSS_TEMPLE.darkened(0.15), 0.05), 0.0, false)


## Pinta las antorchas como estén en el puzzle. `failed`: se acaban de apagar.
func show_torches(puzzle: RegionPuzzles.TorchPuzzle, failed: bool = false) -> void:
	var count := 0
	for i in _torch_flames.size():
		var on := puzzle.is_lit(i)
		if on and not _torch_flames[i].visible:
			CombatFX.burst(_torch_flames[i].global_position, Color(1.6, 1.1, 0.5), 12, 2.5, 0.08, 0.5, 0.0, 180.0)
		if failed and _torch_flames[i].visible and not on:
			CombatFX.burst(_torch_flames[i].global_position, Color(0.5, 0.5, 0.55), 10, 1.5, 0.1, 0.6, 1.0, 180.0)
		_torch_flames[i].visible = on
		torches[i].enabled = not on and not puzzle.solved
		if on:
			count += 1
	_torch_light.light_energy = 0.5 * count


func _symbol(symbol: StringName, at: Vector3, size: float) -> void:
	var color: Color = SYMBOL_COLORS[symbol]
	match symbol:
		&"sun":
			_put(PropFactory.blob(0, 0.02), at, Vector3(0.6, 0.6, 0.6) * size, color, 0.0, false)
			for k in 6:
				var angle := TAU * k / 6.0
				_put(PropFactory.cone(4), at + Vector3(0, sin(angle), cos(angle)) * size * 0.6, Vector3(0.12, 0.3, 0.12) * size, color, 0.0, false, Vector3(-angle, 0, 0))
		&"leaf":
			_put(PropFactory.blob(1, 0.02), at, Vector3(0.25, 0.9, 0.5) * size, color, 0.0, false, Vector3(0.6, 0, 0))
		&"stone":
			_put(PropFactory.box(), at, Vector3(0.5, 0.5, 0.5) * size, color, PI * 0.25, false)
		&"drop":
			_put(PropFactory.blob(2, 0.02), at + Vector3(0, -0.12, 0) * size, Vector3(0.45, 0.45, 0.45) * size, color, 0.0, false)
			_put(PropFactory.cone(8), at + Vector3(0, 0.25, 0) * size, Vector3(0.32, 0.5, 0.32) * size, color, 0.0, false)


# --- Piso 2: bloques -----------------------------------------------------------------

static func block_cell_center(cell: Vector2i) -> Vector3:
	var half := (RegionPuzzles.BlockPuzzle.SIZE.x - 1) * 0.5
	return RegionOne.BLOCK_ORIGIN + Vector3((cell.x - half) * RegionOne.BLOCK_CELL, 0, (cell.y - half) * RegionOne.BLOCK_CELL)


static func block_cell_at(point: Vector3) -> Vector2i:
	var half := (RegionPuzzles.BlockPuzzle.SIZE.x - 1) * 0.5
	return Vector2i(roundi((point.x - RegionOne.BLOCK_ORIGIN.x) / RegionOne.BLOCK_CELL + half), roundi((point.z - RegionOne.BLOCK_ORIGIN.z) / RegionOne.BLOCK_CELL + half))


func _build_blocks() -> void:
	var size := RegionPuzzles.BlockPuzzle.SIZE
	for x in size.x:
		for y in size.y:
			var center := block_cell_center(Vector2i(x, y))
			_put(PropFactory.flagstone(), center + Vector3(0, 0.02, 0), Vector3(0.95, 0.04, 0.95) * RegionOne.BLOCK_CELL * 0.5, _vary(STONE_TEMPLE.lightened(0.06), 0.02), 0.0, false)
	for pillar in RegionPuzzles.BlockPuzzle.PILLARS:
		var at := block_cell_center(pillar)
		_put(PropFactory.prism_column(1), at + Vector3(0, 0.9, 0), Vector3(0.8, 1.8, 0.8), _vary(STONE_TEMPLE, 0.03))
		_add_obstacle(at, 0.8)
	for p in RegionPuzzles.BlockPuzzle.PLATES.size():
		var plate: Vector2i = RegionPuzzles.BlockPuzzle.PLATES[p]
		if RegionPuzzles.BlockPuzzle.PLATE_HEAVY[p]:
			# v0.86.0: placa de hierro (sólo la hunde un bloque pesado, de bandas como ella).
			var iron := block_cell_center(plate)
			_put(PropFactory.flagstone(), iron + Vector3(0, 0.03, 0), Vector3(0.98, 0.05, 0.98), Color(0.3, 0.3, 0.34), 0.0, false)
			for k in 2:
				_put(PropFactory.box(), iron + Vector3(0, 0.1, -0.3 + k * 0.6), Vector3(1.7, 0.05, 0.14), Color(0.26, 0.26, 0.3), 0.0, false)
		var mark := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 0.75
		disc.bottom_radius = 0.8
		disc.height = 0.08
		disc.radial_segments = 16
		mark.mesh = disc
		mark.material_override = ToonMaterials.toon(Color(0.55, 0.5, 0.42), 0.3)
		mark.position = block_cell_center(plate) + Vector3(0, 0.05, 0)
		add_child(mark)
		_plate_marks.append(mark)
	for entry: Array in RegionPuzzles.BlockPuzzle.START:
		var node := _make_block(entry[1])
		node.position = block_cell_center(entry[0])
		add_child(node)
		block_nodes.append(node)
	# Palanca para devolver los bloques (al borde de la rejilla, cerca de la entrada).
	var lever_at := block_cell_center(Vector2i(size.x - 1, 0)) + Vector3(2.4, 0, -0.6)
	_put(PropFactory.blob(0, 0.2), lever_at + Vector3(0, 0.25, 0), Vector3(0.45, 0.45, 0.45), _vary(STONE_TEMPLE, 0.03))
	_put(PropFactory.trunk(), lever_at + Vector3(0, 0.8, 0), Vector3(0.08, 0.9, 0.08), Color(0.5, 0.4, 0.3), 0.0, true, Vector3(0, 0, 0.5))
	_add_obstacle(lever_at, 0.4, 1.2)
	reset_lever = Interactable.new()
	reset_lever.name = "BlockLever"
	reset_lever.prompt = "Deshacer el último empujón"
	reset_lever.glint = true
	reset_lever.radius = 1.8
	reset_lever.position = lever_at
	add_child(reset_lever)


func _make_block(heavy: bool) -> Node3D:
	var node := StaticBody3D.new()
	node.collision_layer = 1
	node.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.7, 2.0, 1.7)
	shape.shape = box
	shape.position = Vector3(0, 1.0, 0)
	node.add_child(shape)
	var mesh := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = Vector3(1.6, 1.2 if heavy else 1.0, 1.6)
	mesh.mesh = cube
	mesh.material_override = ToonMaterials.toon(Color(0.42, 0.42, 0.44) if heavy else Color(0.82, 0.72, 0.52), 0.3, true)
	mesh.position = Vector3(0, cube.size.y * 0.5, 0)
	node.add_child(mesh)
	if heavy:
		var bands := ToonMaterials.toon(Color(0.3, 0.3, 0.34), 0.4)
		for k in 2:
			var band := MeshInstance3D.new()
			var band_mesh := BoxMesh.new()
			band_mesh.size = Vector3(1.66, 0.14, 1.66)
			band.mesh = band_mesh
			band.material_override = bands
			band.position = Vector3(0, 0.3 + k * 0.6, 0)
			node.add_child(band)
		var moss := MeshInstance3D.new()
		moss.mesh = PropFactory.blob(1, 0.1)
		moss.material_override = ToonMaterials.toon(MOSS_TEMPLE, 0.3)
		moss.scale = Vector3(1.2, 0.3, 1.0)
		moss.position = Vector3(0.1, 1.22, 0)
		node.add_child(moss)
	else:
		# Huella de mano tallada: «esto se empuja».
		var hand := MeshInstance3D.new()
		hand.mesh = PropFactory.blob(2, 0.02)
		hand.material_override = ToonMaterials.toon(Color(0.66, 0.56, 0.4), 0.2)
		hand.scale = Vector3(0.3, 0.36, 0.05)
		hand.position = Vector3(0.3, 0.55, 0.81)
		node.add_child(hand)
	node.add_child(ToonMaterials.make_blob_shadow(1.0))
	return node


## Coloca los bloques como estén en el puzzle (deslizando) y enciende las placas pisadas.
func show_blocks(puzzle: RegionPuzzles.BlockPuzzle, animated: bool = true) -> void:
	for i in block_nodes.size():
		var target := block_cell_center(puzzle.blocks[i])
		if animated and block_nodes[i].position.distance_to(target) > 0.01:
			create_tween().tween_property(block_nodes[i], "position", target, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			CombatFX.burst(block_nodes[i].position + Vector3(0, 0.2, 0), Color(0.75, 0.7, 0.6), 8, 2.0, 0.1, 0.4, -4.0, 60.0)
		else:
			block_nodes[i].position = target
	for i in _plate_marks.size():
		var pressed := puzzle.plate_pressed(i)
		_plate_marks[i].material_override = ToonMaterials.toon(Color(0.55, 1.0, 0.6), 0.4, false, Color(0.55, 1.0, 0.6), 0.8) if pressed else ToonMaterials.toon(Color(0.55, 0.5, 0.42), 0.3)
	if reset_lever:
		reset_lever.enabled = not puzzle.is_solved() and not puzzle.history.is_empty()


# --- Piso 3: luz ----------------------------------------------------------------------

static func beam_cell_center(cell: Vector2i) -> Vector3:
	var half := (RegionPuzzles.BeamPuzzle.SIZE.x - 1) * 0.5
	return RegionOne.BEAM_ORIGIN + Vector3((cell.x - half) * RegionOne.BEAM_CELL, 0, (cell.y - half) * RegionOne.BEAM_CELL)


func _build_beam() -> void:
	# Tragaluz: columna de luz sobre la celda de entrada y un sol tallado en el muro.
	var source := beam_cell_center(RegionPuzzles.BeamPuzzle.SOURCE)
	var shaft := MeshInstance3D.new()
	_shaft = shaft
	var shaft_mesh := CylinderMesh.new()
	shaft_mesh.top_radius = 0.9
	shaft_mesh.bottom_radius = 0.6
	shaft_mesh.height = 7.0
	shaft.mesh = shaft_mesh
	shaft.material_override = ToonMaterials.unshaded(Color(1.0, 0.92, 0.6, 0.22), true, true)
	shaft.position = source + Vector3(1.3, 3.5, 0)
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shaft)
	_put(PropFactory.prism_column(2), source + Vector3(1.4, 0.5, 0), Vector3(0.7, 1.0, 0.7), _vary(STONE_TEMPLE, 0.03))
	_add_obstacle(source + Vector3(1.4, 0, 0), 0.5)
	# Surcos de raíz: por dónde corría la luz. v0.86.0: sólo quedan los dos extremos (el
	# tramo que sale del tragaluz y el que llega al receptor); el resto se ha borrado.
	var guide := RegionPuzzles.BeamPuzzle.new()
	guide.turns = RegionPuzzles.BeamPuzzle.SOLUTION.duplicate()
	var cells := guide.path()
	for i in cells.size() - 1:
		if i > 1 and i < cells.size() - 3:
			continue
		var a := beam_cell_center(cells[i])
		var b := beam_cell_center(cells[i + 1])
		_put(PropFactory.box(), (a + b) * 0.5 + Vector3(0, 0.025, 0), Vector3(0.22, 0.03, a.distance_to(b)), Color(0.36, 0.3, 0.24), atan2(b.x - a.x, b.z - a.z), false)
	for wall in RegionPuzzles.BeamPuzzle.WALLS:
		var at := beam_cell_center(wall)
		_put(PropFactory.box(), at + Vector3(0, 0.8, 0), Vector3(2.0, 1.6, 2.0), _vary(STONE_TEMPLE.darkened(0.05), 0.03))
		_box_collider(at, Vector3(2.0, 3.0, 2.0))
	for i in RegionPuzzles.BeamPuzzle.DISCS.size():
		var at := beam_cell_center(RegionPuzzles.BeamPuzzle.DISCS[i][0])
		_put(PropFactory.prism_column(0), at + Vector3(0, 0.25, 0), Vector3(0.9, 0.5, 0.9), _vary(STONE_TEMPLE, 0.03))
		var mirror := Node3D.new()
		mirror.position = at + Vector3(0, 0.5, 0)
		add_child(mirror)
		var glass := MeshInstance3D.new()
		var pane := BoxMesh.new()
		pane.size = Vector3(1.4, 1.1, 0.12)
		glass.mesh = pane
		glass.material_override = ToonMaterials.toon(Color(0.78, 0.86, 0.92), 0.6, true, Color(0.5, 0.6, 0.7), 0.3)
		glass.position = Vector3(0, 0.55, 0)
		mirror.add_child(glass)
		_disc_mirrors.append(mirror)
		_add_obstacle(at, 0.6, 1.4)
		var spot := Interactable.new()
		spot.name = "Disc%d" % i
		spot.prompt = "Girar el disco"
		spot.glint = true
		spot.glint_radius = 1.35
		spot.radius = 1.9
		spot.position = at
		add_child(spot)
		discs.append(spot)
	# Ejes de bronce entre los discos unidos (v0.86.0): al girar uno, gira el otro.
	var links: Dictionary = RegionPuzzles.BeamPuzzle.LINKS
	for from: int in links:
		var a := beam_cell_center(RegionPuzzles.BeamPuzzle.DISCS[from][0])
		var b := beam_cell_center(RegionPuzzles.BeamPuzzle.DISCS[links[from]][0])
		var mid := (a + b) * 0.5 + Vector3(0, 0.08, 0)
		var yaw := atan2(b.x - a.x, b.z - a.z)
		_put(PropFactory.box(), mid, Vector3(0.24, 0.12, a.distance_to(b) - 1.0), Color(0.78, 0.55, 0.26), yaw, false)
		for end: Vector3 in [a, b]:
			_put(PropFactory.flagstone(), end + Vector3(0, 0.09, 0), Vector3(0.5, 0.06, 0.5), Color(0.86, 0.62, 0.3), 0.0, false)
	var receptor := beam_cell_center(RegionPuzzles.BeamPuzzle.RECEPTOR)
	_put(PropFactory.prism_column(1), receptor + Vector3(0, 0.6, 0), Vector3(0.6, 1.2, 0.6), _vary(STONE_TEMPLE, 0.03))
	_add_obstacle(receptor, 0.5)
	_receptor_glow = MeshInstance3D.new()
	_receptor_glow.mesh = PropFactory.crystal()
	_receptor_glow.material_override = ToonMaterials.toon(Color(0.6, 0.6, 0.55), 0.4, true)
	_receptor_glow.scale = Vector3(0.3, 0.5, 0.3)
	_receptor_glow.position = receptor + Vector3(0, 1.5, 0)
	add_child(_receptor_glow)
	_beam = Node3D.new()
	_beam.name = "Beam"
	add_child(_beam)


## La última pista de Lumo: un destello sobre los discos que hay que girar.
func flash_discs(indices: Array[int]) -> void:
	for i in indices:
		if i >= 0 and i < _disc_mirrors.size():
			CombatFX.burst(_disc_mirrors[i].global_position + Vector3(0, 1.0, 0), Color(1.4, 1.3, 0.7), 16, 2.0, 0.09, 0.8, 0.0, 180.0)
			CombatFX.shockwave(_disc_mirrors[i].global_position, Color(1.0, 0.9, 0.5), 1.4, 0.6)


## Dibuja el haz por donde pasa y orienta los espejos.
func show_beam(puzzle: RegionPuzzles.BeamPuzzle) -> void:
	for i in _disc_mirrors.size():
		var yaw := PI * 0.25 if puzzle.turns[i] == 0 else -PI * 0.25
		create_tween().tween_property(_disc_mirrors[i], "rotation:y", yaw, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		discs[i].enabled = not puzzle.is_solved()
	for child in _beam.get_children():
		child.queue_free()
	var cells := puzzle.path()
	var points: Array[Vector3] = [beam_cell_center(RegionPuzzles.BeamPuzzle.SOURCE) + Vector3(1.4, 0, 0)]
	for cell in cells:
		points.append(beam_cell_center(cell))
	if not puzzle.is_solved() and not cells.is_empty():
		# El haz se corta al chocar: medio paso más allá de la última celda.
		var last := cells[-1]
		var before := cells[-2] if cells.size() > 1 else RegionPuzzles.BeamPuzzle.SOURCE + Vector2i(1, 0)
		var direction := last - before
		var disc := puzzle.disc_at(last)
		if disc >= 0:
			direction = RegionPuzzles.BeamPuzzle._reflect(direction, puzzle.turns[disc])
		points.append(beam_cell_center(last) + Vector3(direction.x, 0, direction.y) * RegionOne.BEAM_CELL * 0.5)
	var material := ToonMaterials.unshaded(LIGHT_BEAM, true, true)
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		if a.distance_to(b) < 0.01:
			continue
		var ray := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.16, 0.16, a.distance_to(b))
		ray.mesh = box
		ray.material_override = material
		ray.position = (a + b) * 0.5 + Vector3(0, 1.05, 0)
		ray.rotation.y = atan2(b.x - a.x, b.z - a.z)
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_beam.add_child(ray)
	if puzzle.is_solved():
		_receptor_glow.material_override = ToonMaterials.toon(Color(1.0, 0.9, 0.5), 0.5, true, Color(1.0, 0.85, 0.4), 1.2)


func _build_altar() -> void:
	var altar := RegionOne.ALTAR
	for k in 3:
		_put(PropFactory.box(), altar + Vector3(0, 0.15 + k * 0.3, 0), Vector3(3.2 - k * 0.8, 0.3, 3.2 - k * 0.8), _vary(STONE_TEMPLE, 0.03), PI * 0.25)
	_add_obstacle(altar, 1.4)
	_crystal_mesh = MeshInstance3D.new()
	_crystal_mesh.mesh = PropFactory.crystal()
	_crystal_mesh.material_override = ToonMaterials.toon(Color(0.55, 1.0, 0.6), 0.6, true, Color(0.45, 1.0, 0.55), 1.1)
	_crystal_mesh.scale = Vector3(0.4, 0.75, 0.4)
	_crystal_mesh.position = altar + Vector3(0, 1.6, 0)
	add_child(_crystal_mesh)
	_add_light(altar + Vector3(0, 2.2, 0), Color(0.55, 1.0, 0.6), 1.2, 8.0)
	crystal = Interactable.new()
	crystal.name = "Crystal"
	crystal.prompt = "Tomar el Cristal de Vida"
	crystal.glint = true
	crystal.glint_radius = 1.3
	crystal.radius = 2.6
	crystal.enabled = false
	crystal.position = altar + Vector3(1.4, 0, 1.4)
	add_child(crystal)


## El cristal ya se llevó: el altar queda vacío.
func take_crystal() -> void:
	if _crystal_mesh:
		_crystal_mesh.visible = false
	if crystal:
		crystal.enabled = false


func _build_decor() -> void:
	if _floor >= 2:
		_build_ruins()
	for i in int(120 * decor_density):
		var at := Vector3(_rng.randf_range(-half_size + 1.5, half_size - 1.5), 0, _rng.randf_range(-half_size + 1.5, half_size - 1.5))
		if not is_free(at, 1.2) or _busy(at):
			continue
		if _rng.randf() < 0.5:
			_put(PropFactory.grass_tuft(), at, Vector3.ONE * _rng.randf_range(0.8, 1.3), _vary(MOSS_TEMPLE, 0.05), _rng.randf() * TAU, false)
		else:
			_put(PropFactory.blob(_rng.randi() % 4, 0.22), at + Vector3(0, 0.1, 0), Vector3(0.35, 0.22, 0.3), _vary(STONE_TEMPLE, 0.05), _rng.randf() * TAU, false)


## Pisos 2 y 3: se veían como un suelo liso y vacío. Losas sueltas, columnas caídas,
## montones de escombro y alfombras de musgo; todo va al mismo lote de mallas (sin
## luces ni partículas) y respeta los puzzles, cofres y esquirlas (`_busy`). Las columnas
## caídas sí estorban: llevan obstáculo para no atravesarlas. En la zona de pelea de una
## sala de reto o de jefe (TempleLayout.in_fight_zone) no cae ninguna (v1.0): había una a
## medio metro del centro de la Sala de la prueba y otra a 3,5 m del centro de la sala del
## Ciervo, y enemigos y jefes, que persiguen en línea recta, se quedaban parados contra
## ellas. Allí va un montón de escombro que no estorba.
func _build_ruins() -> void:
	var tries := int(200 * decor_density)
	var fallen := 0
	for i in tries:
		var at := Vector3(_rng.randf_range(-half_size + 2.0, half_size - 2.0), 0, _rng.randf_range(-half_size + 2.0, half_size - 2.0))
		if _busy(at) or not is_free(at, 1.6) or at.distance_to(RegionOne.TEMPLE_ARRIVAL) < 3.5:
			continue
		var roll := _rng.randf()
		if roll < 0.12 and fallen < 10:
			fallen += 1
			# Los mismos sorteos y en el mismo orden caiga donde caiga: el resto del decorado
			# no se mueve.
			var yaw := _rng.randf() * TAU
			var kind := _rng.randi() % 3
			var color := _vary(STONE_TEMPLE.darkened(0.08), 0.04)
			if TempleLayout.in_fight_zone(_floor, at):
				# Sin sorteos nuevos: las tres piedras salen del giro que ya tocó.
				for k in 3:
					var turn := yaw + TAU * k / 3.0
					var size := 0.28 + 0.06 * k
					_put(PropFactory.blob(k, 0.25), at + Vector3(cos(turn), 0, sin(turn)) * 0.42 + Vector3(0, size * 0.45, 0), Vector3(size, size * 0.8, size), color, turn, k == 0)
				# El hueco sigue contando como ocupado para lo que se reparte después.
				obstacles.append({"position": at, "radius": 0.7})
			else:
				_put(PropFactory.prism_column(kind), at + Vector3(0, 0.32, 0), Vector3(0.55, 2.6, 0.55), color, yaw, true, Vector3(PI * 0.5, 0, 0))
				_add_obstacle(at, 0.7, 0.8)
				fallen_columns.append(at)
		elif roll < 0.4:
			# Montón de escombro: tres o cuatro piedras juntas.
			for k in _rng.randi_range(3, 4):
				var offset := Vector3(_rng.randf_range(-0.6, 0.6), 0, _rng.randf_range(-0.6, 0.6))
				var size := _rng.randf_range(0.22, 0.42)
				_put(PropFactory.blob(_rng.randi() % 4, 0.25), at + offset + Vector3(0, size * 0.45, 0), Vector3(size, size * 0.8, size), _vary(STONE_TEMPLE, 0.06), _rng.randf() * TAU, k == 0)
		elif roll < 0.7:
			# Losa suelta, algo levantada y torcida.
			_put(PropFactory.flagstone(), at + Vector3(0, 0.05, 0), Vector3(_rng.randf_range(0.7, 1.1), 0.1, _rng.randf_range(0.6, 0.95)), _vary(STONE_TEMPLE.lightened(0.06), 0.05), _rng.randf() * TAU, false, Vector3(_rng.randf_range(-0.08, 0.08), 0, _rng.randf_range(-0.08, 0.08)))
		else:
			# Alfombra de musgo con matas.
			_put(PropFactory.flagstone(), at + Vector3(0, 0.02, 0), Vector3(_rng.randf_range(1.0, 1.6), 0.04, _rng.randf_range(0.8, 1.3)), _vary(MOSS_TEMPLE.darkened(0.1), 0.05), _rng.randf() * TAU, false)
			for k in 3:
				var tuft := at + Vector3(_rng.randf_range(-0.7, 0.7), 0, _rng.randf_range(-0.6, 0.6))
				_put(PropFactory.grass_tuft(), tuft, Vector3.ONE * _rng.randf_range(0.8, 1.2), _vary(MOSS_TEMPLE, 0.06), _rng.randf() * TAU, false)


func _busy(at: Vector3) -> bool:
	var flat := Vector2(at.x, at.z)
	if works:
		for rect in works.busy:
			if rect.has_point(flat):
				return true
	# Rejillas de los puzzles y sus alrededores.
	if _floor == 1 and flat.distance_to(Vector2(-1, -1)) < 7.5:
		return true
	if _floor == 1 and flat.distance_to(Vector2(RegionOne.MURAL.x, RegionOne.MURAL.z)) < 3.8:
		return true
	if _floor == 2 and Rect2(RegionOne.BLOCK_ORIGIN.x - 7.5, RegionOne.BLOCK_ORIGIN.z - 7.5, 15.0, 15.0).has_point(flat):
		return true
	if _floor == 3 and Rect2(RegionOne.BEAM_ORIGIN.x - 8.0, RegionOne.BEAM_ORIGIN.z - 8.0, 16.0, 16.0).has_point(flat):
		return true
	# Muros entre salas y huecos de las puertas.
	for k in TempleLayout.GRID - 1:
		var line := -half_size + TempleLayout.ROOM * (k + 1)
		if absf(at.x - line) < 1.4 or absf(at.z - line) < 1.4:
			return true
	for id in TempleLayout.doors_of(_floor):
		var reach := 5.0 if TempleLayout.DOORS[id][3] == &"pit" else 3.5
		if Vector2(at.x, at.z).distance_to(Vector2(TempleLayout.door_point(id).x, TempleLayout.door_point(id).z)) < reach:
			return true
	for id: StringName in TempleLayout.SEEDS:
		var bed: Vector3 = TempleLayout.SEEDS[id][1]
		if int(TempleLayout.SEEDS[id][0]) == _floor and flat.distance_to(Vector2(bed.x, bed.z)) < 2.0:
			return true
	if _floor == 2 and flat.distance_to(Vector2(JUG_STAND.x, JUG_STAND.z)) < 2.5:
		return true
	var chained: Vector3 = [Vector3.INF, RegionOne.SAP_POOL, RegionOne.DRAIN, RegionOne.SKYLIGHT_CRANK][_floor]
	if chained != Vector3.INF and flat.distance_to(Vector2(chained.x, chained.z)) < 3.2:
		return true
	for spot: Vector3 in [RegionOne.TEMPLE_ARRIVAL, RegionOne.TEMPLE_STAIRS, RegionOne.ALTAR, RegionOne.waypoint_position(&"temple")]:
		if flat.distance_to(Vector2(spot.x, spot.z)) < 4.0:
			return true
	for table: Dictionary in [RegionOne.SHARDS, RegionOne.CHESTS]:
		for id: StringName in RegionOne.here(table, RegionOne.TEMPLE, _floor):
			if Vector2(at.x - table[id][2].x, at.z - table[id][2].z).length() < 1.8:
				return true
	return false


## Mapa (v0.80.0): las 3 × 3 salas con sus muros y los huecos de las puertas (el color de
## cada puerta lo pone WorldMap.draw_temple encima); la niebla tapa las no vistas.
func paint_map(terrain: MapTerrain) -> void:
	terrain.use_palette(MapTerrain.TEMPLE)
	var half := TempleLayout.HALF
	var room := TempleLayout.ROOM
	var wall := 0.8
	terrain.paint(func(p: Vector2) -> int:
		if absf(p.x) > half + wall or absf(p.y) > half + wall:
			return MapTerrain.Cell.OUT
		var lx := fposmod(p.x + half, room)
		var ly := fposmod(p.y + half, room)
		if absf(p.x) > half - wall or absf(p.y) > half - wall or lx < wall or lx > room - wall or ly < wall or ly > room - wall:
			return MapTerrain.Cell.WALL
		return MapTerrain.Cell.GROUND)
	for id in TempleLayout.doors_of(temple_floor):
		var point := TempleLayout.door_point(id)
		var across := Vector2(1.4, 0) if TempleLayout.door_across_x(id) else Vector2(0, 1.4)
		var at := Vector2(point.x, point.z)
		terrain.stamp_line([at - across, at + across], TempleLayout.DOOR_WIDTH, MapTerrain.Cell.PATH)
	terrain.stamp_obstacles(obstacles)
