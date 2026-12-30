class_name MillBuilder
extends InteriorBuilder
## El Molino hundido (v1.2, RegionOne.MILL): la sala de máquinas enterrada bajo el molino
## de la cascada. Una mazmorra pequeña y opcional, de antes del templo.
##
## Un caz en cruz parte la planta en cuatro cámaras alrededor de la gran rueda. En cada
## brazo flota una balsa: con agua en su brazo, la balsa sube y hace de puente; sin agua,
## queda varada en el lecho y no se pasa. Dos ruedas de compuerta mueven el agua de un
## brazo a otro (MillPlay lleva las reglas) y una tercera llena la alberca del cofre.
##
##        −Z
##   reto  │ N │  NE (alberca, rueda c)
##   ──────┤   ├──────
##   alcoba  W ◎ E
##   ──────┤   ├──────
##   SW (rueda b) S │ SE (entrada, rueda a)
##        +Z
##
## La cámara noroeste está partida: la alcoba de la esquirla (se llega por la balsa W) y la
## sala de la muela, el reto final (por la balsa N).

const STONE_FLOOR := [Color(0.46, 0.48, 0.5), Color(0.53, 0.55, 0.56), Color(0.38, 0.4, 0.44), Color(0.22, 0.23, 0.28), Color(0.58, 0.58, 0.55), Color(0.64, 0.62, 0.57), Color(0.47, 0.5, 0.52)]
const M_WALL := Color(0.4, 0.42, 0.46)
const M_KERB := Color(0.5, 0.52, 0.54)
const M_BED := Color(0.2, 0.22, 0.27)
const M_WATER := Color(0.3, 0.62, 0.9)
const M_WOOD := Color(0.56, 0.42, 0.3)
const M_WOOD_DARK := Color(0.36, 0.26, 0.2)
const M_IRON := Color(0.34, 0.36, 0.42)

## Medio ancho del caz y del cubo central (donde gira la gran rueda).
const CHANNEL := 1.5
## Brazos del caz: id → [eje ("x": corre a lo largo de X), signo].
const ARMS := {&"s": ["z", 1.0], &"e": ["x", 1.0], &"w": ["x", -1.0], &"n": ["z", -1.0]}
## A qué distancia del centro cruza la balsa de cada brazo, y su largo.
const RAFT_AT := 11.0
const RAFT_LENGTH := 3.0

## Ruedas de compuerta {id: Interactable} y sus mallas (giran al usarlas).
var wheels := {}
var _wheel_meshes := {}
var _water := {}
var _rafts := {}
var _chains := {}
var _blockers := {}
var _pond_water: MeshInstance3D
var _pond_plank: MeshInstance3D
var _pond_blocker: CollisionShape3D
var _hub: Node3D
var _spin := 1.0


func build() -> void:
	half_size = RegionOne.MILL_HALF
	_place = RegionOne.MILL
	_floor = 0
	floor_colors.assign(STONE_FLOOR)
	floor_detail = 1
	moss_color = Color(0.24, 0.4, 0.36)
	wall_color = M_WALL
	_begin(173)
	_build_exit(RegionOne.MILL_ENTRY, "Subir al molino", Color(0.7, 0.9, 1.0), PI * 0.25, &"exit_cave")
	for id: StringName in ARMS:
		_build_arm(id)
	_build_hub_base()
	_build_rooms()
	_build_pond()
	_build_props()
	_batch.commit(self)
	_build_hub_wheel()
	for id: StringName in ARMS:
		_build_raft(id)
	for id: StringName in RegionOne.MILL_WHEELS:
		_build_wheel(id, RegionOne.MILL_WHEELS[id])
	_add_light(Vector3(0, 4.2, 0), Color(0.62, 0.82, 1.0), 1.2, 14.0)
	_add_light(Vector3(12, 3.4, 12), Color(1.0, 0.86, 0.66), 1.0, 13.0)
	_add_light(Vector3(-12, 3.4, 12), Color(0.7, 0.86, 1.0), 0.9, 13.0)
	_add_light(Vector3(12, 3.4, -12), Color(0.7, 0.86, 1.0), 0.9, 13.0)
	_add_light(Vector3(-13, 3.4, -14), Color(1.0, 0.7, 0.6), 1.0, 13.0)


func arrival_point() -> Vector3:
	return RegionOne.MILL_ENTRY + Vector3(-2.2, 0, -2.2)


func _process(delta: float) -> void:
	if _hub:
		_hub.rotation.z += delta * 0.5 * _spin


# --- Lo que cambia con el agua (lo llama MillPlay) ----------------------------------------

## Brazo con agua (la balsa flota y se cruza) o seco (varada, con la cadena echada).
func show_arm(id: StringName, flooded: bool, animated: bool = false) -> void:
	var water := _water[id] as MeshInstance3D
	var raft := _rafts[id] as Node3D
	(_chains[id] as MeshInstance3D).visible = not flooded
	(_blockers[id] as CollisionShape3D).set_deferred(&"disabled", flooded)
	var water_y := 0.07 if flooded else -0.3
	var raft_y := 0.1 if flooded else 0.04
	var tilt := 0.0 if flooded else 0.22
	if animated and is_inside_tree():
		water.visible = true
		var tween := create_tween().set_parallel(true)
		tween.tween_property(water, ^"position:y", water_y, 0.7).set_trans(Tween.TRANS_SINE)
		tween.tween_property(raft, ^"position:y", raft_y, 0.7).set_trans(Tween.TRANS_SINE)
		tween.tween_property(raft, ^"rotation:z", tilt, 0.7).set_trans(Tween.TRANS_SINE)
		if not flooded:
			tween.chain().tween_callback(func() -> void: water.visible = false)
	else:
		water.position.y = water_y
		water.visible = flooded
		raft.position.y = raft_y
		raft.rotation.z = tilt


## La alberca del cofre: llena, el tablón flota hasta el islote.
func show_pond(flooded: bool, animated: bool = false) -> void:
	_pond_blocker.set_deferred(&"disabled", flooded)
	var water_y := 0.07 if flooded else -0.3
	if animated and is_inside_tree():
		_pond_water.visible = true
		_pond_plank.visible = true
		var tween := create_tween().set_parallel(true)
		tween.tween_property(_pond_water, ^"position:y", water_y, 0.7)
		tween.tween_property(_pond_plank, ^"position:y", 0.1 if flooded else 0.04, 0.7)
		if not flooded:
			tween.chain().tween_callback(func() -> void: _pond_water.visible = false)
	else:
		_pond_water.position.y = water_y
		_pond_water.visible = flooded
		_pond_plank.position.y = 0.1 if flooded else 0.04
	_pond_plank.rotation.x = 0.0 if flooded else 0.2


func turn_wheel(id: StringName) -> void:
	var mesh := _wheel_meshes.get(id) as Node3D
	if mesh and is_inside_tree():
		create_tween().tween_property(mesh, ^"rotation:z", mesh.rotation.z + PI, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_spin = -_spin


## Centro del paso de la balsa del brazo `id`.
static func raft_point(id: StringName) -> Vector3:
	var arm: Array = ARMS[id]
	var along := float(arm[1]) * RAFT_AT
	return Vector3(along, 0, 0) if arm[0] == "x" else Vector3(0, 0, along)


# --- Piezas -------------------------------------------------------------------------------

func _arm_box(id: StringName, from: float, to: float, width: float) -> Array:
	var arm: Array = ARMS[id]
	var sign_ := float(arm[1])
	var mid := (from + to) * 0.5 * sign_
	var length := absf(to - from)
	if arm[0] == "x":
		return [Vector3(mid, 0, 0), Vector3(length, 1.0, width)]
	return [Vector3(0, 0, mid), Vector3(width, 1.0, length)]


## Un brazo del caz: lecho oscuro, bordillos, agua (aparte) y colisión con el hueco de la balsa.
func _build_arm(id: StringName) -> void:
	var reach := half_size + 0.5
	var bed := _arm_box(id, CHANNEL, reach, CHANNEL * 2.0)
	_put(PropFactory.box(), bed[0] + Vector3(0, 0.02, 0), Vector3(bed[1].x, 0.04, bed[1].z), M_BED, 0.0, false)
	var raft_from := RAFT_AT - RAFT_LENGTH * 0.5
	var raft_to := RAFT_AT + RAFT_LENGTH * 0.5
	for span: Array in [[CHANNEL, raft_from], [raft_to, reach]]:
		var solid := _arm_box(id, span[0], span[1], CHANNEL * 2.0)
		_box_collider(solid[0], Vector3(solid[1].x, 3.0, solid[1].z))
		for side: float in [-1.0, 1.0]:
			var kerb := _arm_box(id, span[0], span[1], 0.36)
			var offset := Vector3(0, 0, side * CHANNEL) if ARMS[id][0] == "x" else Vector3(side * CHANNEL, 0, 0)
			_put(PropFactory.box(), kerb[0] + offset + Vector3(0, 0.22, 0), Vector3(kerb[1].x, 0.44, kerb[1].z), _vary(M_KERB, 0.02), 0.0)
	var gap := _arm_box(id, raft_from, raft_to, CHANNEL * 2.0)
	_blockers[id] = _box_collider(gap[0], Vector3(gap[1].x, 3.0, gap[1].z))
	var water := MeshInstance3D.new()
	water.name = "Water_%s" % id
	water.mesh = PropFactory.box()
	water.material_override = ToonMaterials.toon(M_WATER, 0.2, false, M_WATER, 0.35, 0.7)
	water.scale = Vector3(bed[1].x - 0.3, 0.06, bed[1].z - 0.3)
	water.position = bed[0] + Vector3(0, 0.07, 0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	_water[id] = water


func _build_raft(id: StringName) -> void:
	var raft := Node3D.new()
	raft.name = "Raft_%s" % id
	raft.position = raft_point(id)
	raft.rotation.y = 0.0 if ARMS[id][0] == "z" else PI * 0.5
	add_child(raft)
	var parts: Array = []
	for k in 5:
		parts.append([PropFactory.box(), Transform3D(Basis.from_scale(Vector3(CHANNEL * 2.0 + 0.5, 0.08, 0.54)), Vector3(0, 0, -1.2 + k * 0.6)), M_WOOD if k % 2 == 0 else M_WOOD.darkened(0.12)])
	for side: float in [-1.0, 1.0]:
		parts.append([PropFactory.box(), Transform3D(Basis.from_scale(Vector3(CHANNEL * 2.0 + 0.5, 0.18, 0.16)), Vector3(0, 0.05, side * 1.42)), M_WOOD_DARK])
	var mesh := MeshInstance3D.new()
	mesh.mesh = PropFactory.painted(parts)
	mesh.material_override = ToonMaterials.vertex_colored(0.3, true)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	raft.add_child(mesh)
	_rafts[id] = raft
	# La cadena que cierra el paso cuando la balsa está varada.
	var chain := MeshInstance3D.new()
	var links: Array = []
	for side: float in [-1.0, 1.0]:
		links.append([PropFactory.box(), Transform3D(Basis.from_scale(Vector3(0.12, 0.12, RAFT_LENGTH)), Vector3(side * (CHANNEL + 0.1), 0.8, 0)), M_IRON])
		for end: float in [-1.0, 1.0]:
			links.append([PropFactory.box(), Transform3D(Basis.from_scale(Vector3(0.2, 0.9, 0.2)), Vector3(side * (CHANNEL + 0.1), 0.45, end * RAFT_LENGTH * 0.5)), M_IRON])
	chain.mesh = PropFactory.painted(links)
	chain.material_override = ToonMaterials.vertex_colored(0.3, true)
	chain.position = raft.position
	chain.rotation.y = raft.rotation.y
	chain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(chain)
	_chains[id] = chain


func _build_hub_base() -> void:
	_box_collider(Vector3.ZERO, Vector3(CHANNEL * 2.0 + 0.4, 3.0, CHANNEL * 2.0 + 0.4))
	_put(PropFactory.box(), Vector3(0, 0.02, 0), Vector3(CHANNEL * 2.0, 0.04, CHANNEL * 2.0), M_BED, 0.0, false)
	for corner: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		_put(PropFactory.prism_column(0), Vector3(corner.x * (CHANNEL + 0.3), 1.1, corner.y * (CHANNEL + 0.3)), Vector3(0.6, 2.2, 0.6), _vary(M_KERB.darkened(0.1), 0.02), 0.0)


## La gran rueda del molino, girando sobre el cruce.
func _build_hub_wheel() -> void:
	_hub = Node3D.new()
	_hub.name = "MillWheel"
	_hub.position = Vector3(0, 2.4, 0)
	_hub.rotation.y = PI * 0.25
	add_child(_hub)
	var rim := CylinderMesh.new()
	rim.top_radius = 2.0
	rim.bottom_radius = 2.0
	rim.height = 0.5
	rim.radial_segments = 14
	var parts: Array = [[rim, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), M_WOOD]]
	for k in 8:
		var angle := TAU * k / 8.0
		parts.append([PropFactory.box(), Transform3D(Basis(Vector3.BACK, angle) * Basis.from_scale(Vector3(0.9, 0.16, 0.9)), Vector3(cos(angle), sin(angle), 0) * 2.2), M_WOOD.lightened(0.18)])
	parts.append([PropFactory.box(), Transform3D(Basis.from_scale(Vector3(0.4, 0.4, 2.6)), Vector3.ZERO), M_IRON])
	var mesh := MeshInstance3D.new()
	mesh.mesh = PropFactory.painted(parts)
	mesh.material_override = ToonMaterials.vertex_colored(0.3, true)
	_hub.add_child(mesh)


## Muros de la cámara noroeste (alcoba y sala de la muela) y rótulos de piedra.
func _build_rooms() -> void:
	var split: Vector3 = RegionOne.MILL_SPLIT
	_low_wall(Vector3(-half_size, 0, split.z), Vector3(split.x, 0, split.z))
	_low_wall(Vector3(split.x, 0, split.z), Vector3(split.x, 0, -CHANNEL))
	# La muela vieja en el centro de la sala del reto (no estorba: baja y redonda).
	var hall: Vector3 = RegionOne.MILL_HALL
	var stone := CylinderMesh.new()
	stone.top_radius = 1.5
	stone.bottom_radius = 1.6
	stone.height = 0.3
	stone.radial_segments = 14
	_put(stone, hall + Vector3(0, 0.04, 0), Vector3(1.0, 0.26, 1.0), _vary(Color(0.74, 0.7, 0.62), 0.02), 0.0, false)


## Alberca de la cámara noreste: un foso cuadrado con el islote del cofre en medio.
func _build_pond() -> void:
	var center: Vector3 = RegionOne.CHESTS[&"r_mill_pond"][2]
	var outer := 3.4
	var inner := 1.5
	_put(PropFactory.box(), center + Vector3(0, 0.02, 0), Vector3(outer * 2.0, 0.04, outer * 2.0), M_BED, 0.0, false)
	_put(PropFactory.box(), center + Vector3(0, 0.14, 0), Vector3(inner * 2.0, 0.28, inner * 2.0), _vary(M_KERB, 0.02), 0.0)
	var band := (outer - inner)
	var mid := (outer + inner) * 0.5
	_box_collider(center + Vector3(0, 0, -mid), Vector3(outer * 2.0, 3.0, band))
	_box_collider(center + Vector3(-mid, 0, 0), Vector3(band, 3.0, outer * 2.0))
	_box_collider(center + Vector3(mid, 0, 0), Vector3(band, 3.0, outer * 2.0))
	# El lado sur (hacia la cámara) tiene el paso del tablón.
	for side: float in [-1.0, 1.0]:
		_box_collider(center + Vector3(side * (outer + 0.8) * 0.5, 0, mid), Vector3(outer - 0.8, 3.0, band))
	_pond_blocker = _box_collider(center + Vector3(0, 0, mid), Vector3(1.6, 3.0, band))
	for k in 4:
		var turn := Basis(Vector3.UP, k * PI * 0.5)
		var at := center + turn * Vector3(0, 0.22, outer)
		_put(PropFactory.box(), at, Vector3(outer * 2.0 + 0.36 if k % 2 == 0 else 0.36, 0.44, 0.36 if k % 2 == 0 else outer * 2.0 + 0.36), _vary(M_KERB, 0.02), 0.0)
	_pond_water = MeshInstance3D.new()
	_pond_water.name = "PondWater"
	_pond_water.mesh = PropFactory.box()
	_pond_water.material_override = ToonMaterials.toon(M_WATER, 0.2, false, M_WATER, 0.35, 0.7)
	_pond_water.scale = Vector3(outer * 2.0 - 0.3, 0.06, outer * 2.0 - 0.3)
	_pond_water.position = center + Vector3(0, 0.07, 0)
	_pond_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pond_water)
	_pond_plank = MeshInstance3D.new()
	_pond_plank.name = "PondPlank"
	_pond_plank.mesh = PropFactory.box()
	_pond_plank.material_override = ToonMaterials.toon(M_WOOD, 0.3, true)
	_pond_plank.scale = Vector3(1.5, 0.08, band + 0.7)
	_pond_plank.position = center + Vector3(0, 0.1, mid)
	_pond_plank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pond_plank)


func _build_wheel(id: StringName, at: Vector3) -> void:
	var node := Node3D.new()
	node.name = "Wheel_%s" % id
	node.position = at
	node.rotation.y = PI * 0.25
	add_child(node)
	var post: Array = [
		[PropFactory.box(), Transform3D(Basis.from_scale(Vector3(1.0, 0.2, 0.8)), Vector3(0, 0.1, 0)), M_KERB],
		[PropFactory.box(), Transform3D(Basis.from_scale(Vector3(0.22, 1.3, 0.22)), Vector3(0, 0.75, -0.15)), M_WOOD_DARK],
	]
	var base := MeshInstance3D.new()
	base.mesh = PropFactory.painted(post)
	base.material_override = ToonMaterials.vertex_colored(0.3, true)
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(base)
	var spinner := Node3D.new()
	spinner.position = Vector3(0, 1.3, 0.0)
	node.add_child(spinner)
	var rim := CylinderMesh.new()
	rim.top_radius = 0.62
	rim.bottom_radius = 0.62
	rim.height = 0.12
	rim.radial_segments = 10
	var parts: Array = [[rim, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), M_IRON]]
	for k in 4:
		parts.append([PropFactory.box(), Transform3D(Basis(Vector3.BACK, k * PI * 0.25) * Basis.from_scale(Vector3(1.5, 0.1, 0.1)), Vector3(0, 0, 0.06)), M_WOOD])
	var wheel := MeshInstance3D.new()
	wheel.mesh = PropFactory.painted(parts)
	wheel.material_override = ToonMaterials.vertex_colored(0.3, true)
	wheel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spinner.add_child(wheel)
	_wheel_meshes[id] = spinner
	_box_collider(at, Vector3(0.7, 1.6, 0.7))
	_add_obstacle(at, 0.8)
	var spot := Interactable.new()
	spot.name = "WheelSpot_%s" % id
	spot.prompt = "Girar la rueda"
	spot.radius = 2.0
	spot.glint = true
	spot.position = at + Vector3(0.6, 0, 0.6)
	add_child(spot)
	wheels[id] = spot


## Sacos, toneles y engranajes viejos por las cámaras.
func _build_props() -> void:
	var spots: Array[Vector3] = [Vector3(19, 0, 8), Vector3(8, 0, 19.5), Vector3(-19.5, 0, 18), Vector3(-8, 0, 19), Vector3(19, 0, -4), Vector3(6, 0, -19.5), Vector3(-19.5, 0, -19.5), Vector3(-4, 0, -19.5)]
	for k in spots.size():
		var at := spots[k]
		if k % 2 == 0:
			_put(PropFactory.blob_lite(k % 4, 0.1), at + Vector3(0, 0.32, 0), Vector3(0.6, 0.64, 0.5), Color(0.8, 0.72, 0.56), k * 0.8)
			_put(PropFactory.blob_lite((k + 1) % 4, 0.1), at + Vector3(0.6, 0.28, 0.2), Vector3(0.5, 0.56, 0.5), Color(0.74, 0.66, 0.5), k * 1.3)
		else:
			var barrel := CylinderMesh.new()
			barrel.top_radius = 0.4
			barrel.bottom_radius = 0.4
			barrel.height = 0.9
			barrel.radial_segments = 8
			_put(barrel, at + Vector3(0, 0.45, 0), Vector3.ONE, _vary(M_WOOD, 0.04), 0.0)
		_add_obstacle(at, 0.8)
