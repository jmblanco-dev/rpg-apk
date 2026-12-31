class_name BarrowBuilder
extends InteriorBuilder
## El Túmulo de ceniza (v1.2, RegionOne.BARROW): una cripta a oscuras bajo la Cresta. Una
## mazmorra pequeña y opcional, de antes del templo.
##
## No hay más luz que la llama que se lleva en la mano (BarrowPlay): se toma en un pebetero
## encendido, enciende los apagados y se apaga al rodar. Tres muros parten la planta en un
## recorrido en zigzag:
##
##        −Z
##   cripta del   │  sala de los
##   centinela  ▒ │  dos fuegos
##   ─────────────┴───── ░ ──   (muro B, paso al este)
##        galería de las espinas
##   ── ░ ────────────────────   (muro A, paso al oeste)
##   nicho │   antesala (entrada)
##        +Z
##
## ▒ es la reja de la cripta: se alza con los cuatro pebeteros encendidos. El nicho de la
## esquirla está cerrado por espinas: se entra rodando, y por tanto a oscuras.

const FLOOR := [Color(0.33, 0.3, 0.3), Color(0.39, 0.36, 0.35), Color(0.26, 0.24, 0.25), Color(0.16, 0.15, 0.17), Color(0.45, 0.42, 0.4), Color(0.5, 0.46, 0.42), Color(0.34, 0.31, 0.31)]
const B_WALL := Color(0.4, 0.37, 0.38)
const B_STONE := Color(0.52, 0.5, 0.5)
const B_DARK := Color(0.3, 0.28, 0.3)
const B_IRON := Color(0.3, 0.31, 0.36)
const B_FLAME := Color(1.0, 0.66, 0.28)
const B_SPIKE := Color(0.58, 0.42, 0.72)
const B_CLUMP := Color(0.36, 0.26, 0.44)
## Muros: [desde, hasta, [huecos]]. Hueco de 3 m.
const GAP := 3.0
const WALLS: Array = [
	[Vector3(-22, 0, 6), Vector3(22, 0, 6), [Vector3(-12, 0, 6)]],
	[Vector3(-22, 0, -6), Vector3(22, 0, -6), [Vector3(12, 0, -6)]],
	[Vector3(-2, 0, -22), Vector3(-2, 0, -6), [Vector3(-2, 0, -14)]],
	# El nicho de la esquirla (su hueco lo tapan las espinas).
	[Vector3(-15, 0, 12), Vector3(-15, 0, 22), [Vector3(-15, 0, 17)]],
	[Vector3(-22, 0, 12), Vector3(-15, 0, 12), []],
]
## Espinas: [centro, radio]. La primera cierra el nicho; las demás hacen eslalon en la galería.
const THORNS: Array = [
	[Vector3(-15.0, 0, 17.0), 1.9],
	[Vector3(-6.0, 0, 3.0), 2.6],
	[Vector3(0.5, 0, -3.0), 2.6],
	[Vector3(7.5, 0, 3.0), 2.6],
]
const WALL_HALF := 0.5

## Pebeteros {índice: Interactable}, en el orden de RegionOne.BARROW_BRAZIERS.
var braziers: Array[Interactable] = []
## El de la cripta, siempre encendido (RegionOne.BARROW_CRYPT_FLAME).
var crypt_brazier: Interactable
var _flames: Array[MeshInstance3D] = []
var _lights: Array[OmniLight3D] = []
var _gate: Node3D
var _gate_shape: CollisionShape3D


## ¿Tapa algo el punto `p` (muros, reja cerrada y, si `thorns`, las espinas)?
static func blocked(p: Vector2, margin: float, thorns: bool, gate_open: bool) -> bool:
	if maxf(absf(p.x), absf(p.y)) > RegionOne.BARROW_HALF - margin:
		return true
	for wall: Array in WALLS:
		var a := Vector2(wall[0].x, wall[0].z)
		var b := Vector2(wall[1].x, wall[1].z)
		var nearest := Geometry2D.get_closest_point_to_segment(p, a, b)
		if p.distance_to(nearest) > WALL_HALF + margin:
			continue
		var in_gap := false
		for gap: Vector3 in wall[2]:
			if Vector2(gap.x, gap.z).distance_to(nearest) < GAP * 0.5 - margin:
				in_gap = gate_open or gap != RegionOne.BARROW_GATE
		if not in_gap:
			return true
	if thorns:
		for patch: Array in THORNS:
			if Vector2(patch[0].x, patch[0].z).distance_to(p) < float(patch[1]):
				return true
	return false


func build() -> void:
	half_size = RegionOne.BARROW_HALF
	_place = RegionOne.BARROW
	_floor = 0
	floor_colors.assign(FLOOR)
	floor_detail = 1
	moss_color = Color(0.3, 0.28, 0.3)
	wall_color = B_WALL
	_begin(191)
	_build_exit(RegionOne.BARROW_ENTRY, "Salir a la Cresta", Color(1.0, 0.8, 0.55), PI * 0.25, &"exit_cave")
	for wall: Array in WALLS:
		_low_wall(wall[0], wall[1], wall[2], GAP)
	for patch: Array in THORNS:
		_thorn_patch(patch[0], patch[1])
	_build_tombs()
	_batch.commit(self)
	for k in RegionOne.BARROW_BRAZIERS.size():
		_build_brazier(k, RegionOne.BARROW_BRAZIERS[k])
	# El de la cripta no cuenta para la reja: se saca de las listas y queda encendido.
	_build_brazier(RegionOne.BARROW_BRAZIERS.size(), RegionOne.BARROW_CRYPT_FLAME)
	crypt_brazier = braziers.pop_back()
	crypt_brazier.prompt = "Tomar la llama"
	_flames.pop_back()
	_lights.pop_back()
	_build_gate()


func arrival_point() -> Vector3:
	return RegionOne.BARROW_ENTRY + Vector3(-2.2, 0, -2.2)


# --- Lo que cambia (lo llama BarrowPlay) ---------------------------------------------------

func show_brazier(index: int, lit: bool) -> void:
	_flames[index].visible = lit
	_lights[index].visible = lit
	braziers[index].prompt = "Tomar la llama" if lit else "Encender el pebetero"


func show_gate(open: bool, animated: bool = false) -> void:
	_gate_shape.set_deferred(&"disabled", open)
	if animated and is_inside_tree():
		_gate.visible = true
		var tween := create_tween()
		tween.tween_property(_gate, ^"position:y", -2.2 if open else 0.0, 1.0).set_trans(Tween.TRANS_SINE)
		if open:
			tween.tween_callback(func() -> void: _gate.visible = false)
	else:
		_gate.position.y = -2.2 if open else 0.0
		_gate.visible = not open


# --- Piezas --------------------------------------------------------------------------------

## Espinas en el lote (una llamada de dibujo para todas, no dos por púa).
func _thorn_patch(at: Vector3, radius: float) -> void:
	thorn_zones.append({"center": at, "radius": radius})
	var count := int(radius * 7.0)
	for i in count:
		var angle := TAU * i / count * 2.4
		var spot := at + Vector3(cos(angle), 0, sin(angle)) * radius * sqrt(float(i + 1) / count) * 0.92
		_put(PropFactory.blob_lite(i % 4, 0.25), spot + Vector3(0, 0.12, 0), Vector3(0.42, 0.26, 0.42), B_CLUMP, angle, false)
		_put(PropFactory.cone(5), spot + Vector3(0, 0.42, 0), Vector3(0.09, 0.56, 0.09), B_SPIKE, 0.0, false, Vector3(sin(angle) * 0.4, 0, cos(angle) * 0.4))


## Losas de tumba y estelas: dan forma a las salas y parapeto en las peleas.
func _build_tombs() -> void:
	var spots: Array = [
		[Vector3(6, 0, 18), 0.0], [Vector3(0, 0, 18), 0.0], [Vector3(-6, 0, 18), 0.0],
		[Vector3(17, 0, -1.5), PI * 0.5], [Vector3(18, 0, 3), PI * 0.5],
		[Vector3(18, 0, -18), 0.0], [Vector3(2, 0, -10), PI * 0.5],
		[Vector3(-18, 0, -9), 0.0], [Vector3(-6, 0, -19), 0.0], [Vector3(-19, 0, -14), PI * 0.5],
	]
	for k in spots.size():
		var at: Vector3 = spots[k][0]
		var yaw: float = spots[k][1]
		_put(PropFactory.box(), at + Vector3(0, 0.25, 0), Vector3(1.1, 0.5, 2.2), _vary(B_STONE, 0.03), yaw)
		_put(PropFactory.box(), at + Vector3(0, 0.56, 0), Vector3(1.3, 0.14, 2.4), _vary(B_DARK, 0.03), yaw, false)
		var head := at + Basis(Vector3.UP, yaw) * Vector3(0, 0, -1.5)
		_put(PropFactory.prism_column(k % 2), head + Vector3(0, 0.7, 0), Vector3(0.7, 1.4, 0.3), _vary(B_STONE.darkened(0.1), 0.03), yaw)
		_box_collider(at, Vector3(1.3, 1.2, 2.4) if is_zero_approx(yaw) else Vector3(2.4, 1.2, 1.3))
		_add_obstacle(at, 1.4)


func _build_brazier(index: int, at: Vector3) -> void:
	var node := Node3D.new()
	node.name = "Brazier_%d" % index
	node.position = at
	add_child(node)
	var bowl := CylinderMesh.new()
	bowl.top_radius = 0.6
	bowl.bottom_radius = 0.3
	bowl.height = 0.4
	bowl.radial_segments = 8
	var parts: Array = [
		[PropFactory.box(), Transform3D(Basis.from_scale(Vector3(0.9, 0.2, 0.9)), Vector3(0, 0.1, 0)), B_DARK],
		[PropFactory.prism_column(0), Transform3D(Basis.from_scale(Vector3(0.34, 0.9, 0.34)), Vector3(0, 0.6, 0)), B_STONE],
		[bowl, Transform3D(Basis.IDENTITY, Vector3(0, 1.2, 0)), B_IRON],
	]
	var mesh := MeshInstance3D.new()
	mesh.mesh = PropFactory.painted(parts)
	mesh.material_override = ToonMaterials.vertex_colored(0.3, true)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mesh)
	var flame := MeshInstance3D.new()
	flame.mesh = PropFactory.blob(1, 0.3)
	flame.material_override = ToonMaterials.unshaded(B_FLAME, true, true)
	flame.scale = Vector3(0.42, 0.7, 0.42)
	flame.position = Vector3(0, 1.75, 0)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(flame)
	_flames.append(flame)
	_lights.append(_add_light(at + Vector3(0, 2.4, 0), B_FLAME, 2.2, 12.0))
	_box_collider(at, Vector3(0.7, 1.6, 0.7))
	_add_obstacle(at, 0.8)
	var spot := Interactable.new()
	spot.name = "BrazierSpot_%d" % index
	spot.radius = 2.0
	spot.glint = true
	spot.position = at + Vector3(0.6, 0, 0.6)
	add_child(spot)
	braziers.append(spot)


## La reja de la cripta: barrotes en el hueco del muro C.
func _build_gate() -> void:
	_gate = Node3D.new()
	_gate.name = "CryptGate"
	add_child(_gate)
	var at: Vector3 = RegionOne.BARROW_GATE
	var parts: Array = []
	for k in 6:
		parts.append([PropFactory.box(), Transform3D(Basis.from_scale(Vector3(0.16, 2.0, 0.16)), at + Vector3(0, 1.0, -1.25 + k * 0.5)), B_IRON])
	parts.append([PropFactory.box(), Transform3D(Basis.from_scale(Vector3(0.2, 0.16, GAP)), at + Vector3(0, 1.9, 0)), B_IRON])
	var mesh := MeshInstance3D.new()
	mesh.mesh = PropFactory.painted(parts)
	mesh.material_override = ToonMaterials.vertex_colored(0.3, true)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gate.add_child(mesh)
	_gate_shape = _box_collider(at, Vector3(0.8, 3.0, GAP))
