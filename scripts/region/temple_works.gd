class_name TempleWorks
extends Node3D
## Lo que se ve y se pisa del mecanismo de la savia (v1.1, TempleSap): estanques con sus
## galerías, balsas y trampillas, compuertas, simas con su puente de raíz viva, los brotes,
## los pebeteros de la llama, el cajón y la reja del examen y la Sala de los reflejos.
## Lo construye TempleBuilder (un piso por carga) y lo mueve TempleSapPlay: aquí no hay
## reglas, sólo `show_*` que ponen cada pieza como diga el estado.

const STONE := Color(0.62, 0.64, 0.6)
const STONE_DARK := Color(0.46, 0.47, 0.45)
const BED := Color(0.25, 0.27, 0.25)
const SAP := Color(0.3, 0.56, 0.3)
const SAP_GLOW := Color(0.35, 0.8, 0.4)
const BARK := Color(0.52, 0.38, 0.25)
const BARK_DARK := Color(0.38, 0.27, 0.19)
const BRONZE := Color(0.72, 0.55, 0.3)
const VOID := Color(0.05, 0.045, 0.06)
const MIRROR := Color(0.78, 0.9, 1.0)
## Cuánto se recuesta el espejo que mira de canto a la cámara.
const MIRROR_LEAN := 0.6
const RAY := Color(1.3, 1.5, 1.0)
const FLAME := Color(1.6, 1.05, 0.45)
const WALL := 0.4
const MOVE := 0.9

var temple_floor := 1
## Rectángulos que ocupa (el decorado del templo no cae dentro).
var busy: Array[Rect2] = []
## Compuerta de este piso.
var gate: Spot
var _wheel: Node3D
var _gate_chain: Node3D
## Estanques: id → Tank.
var tanks: Dictionary = {}
## Brotes: id → Seedbed. Y sus puentes: id → {"node", "body"}.
var sprouts: Dictionary = {}
var _bridges: Dictionary = {}
var _moor_root: Node3D
## Piso 1: la llama.
var flame_source: Interactable
var flame_target: Interactable
var _target_fire: Node3D
## Piso 3: el cajón, la placa y la reja de la llave grande.
var crate: Spot
var _crate: Node3D
var _plate: MeshInstance3D
var _exam_grate: Node3D
var _exam_body: StaticBody3D
## Piso 3: Sala de los reflejos.
var mirror_blocks: Array[Node3D] = []
var mirror_lever: Interactable
var _ray: Node3D
var _mouth: MeshInstance3D
var _store_grate: Node3D
var _store_body: StaticBody3D
## Piezas puestas durante `build`: al acabar se funden por pivote y material (ModelMerger).
var _built: Array[MeshInstance3D] = []
var _building := false


## Un interactuable que sólo se ofrece a quien pisa a su altura (los hay sobre galerías).
class Spot extends Interactable:
	func can_interact(player: Player) -> bool:
		return super.can_interact(player) and absf(player.global_position.y - global_position.y) < 0.7


## Un estanque: lo que cambia con la savia.
class Tank extends RefCounted:
	var id: StringName
	var data: Dictionary
	var raft_terrace: Terrace
	var raft: Node3D
	var surface: MeshInstance3D
	var up_body: StaticBody3D
	var down_body: StaticBody3D
	var gap_body: StaticBody3D
	var hatch_body: StaticBody3D
	var hatches: Array[Node3D] = []
	var is_up := false


func build(floor_: int) -> void:
	temple_floor = floor_
	name = "SapWorks"
	_building = true
	for id in TempleSap.tanks_of(floor_):
		_build_tank(id)
	for id in TempleSap.chasms_of(floor_):
		_build_chasm(id)
	for id in TempleSap.sprouts_of(floor_):
		_build_sprout(id)
	_build_gate()
	if floor_ == 1:
		_build_flames()
	if floor_ == 3:
		_build_exam()
		_build_store()
	# Una malla por pivote y material en vez de una llamada (y otra de contorno) por pieza.
	# La placa y la boca cambian de material al resolverse: se quedan sueltas.
	_building = false
	ModelMerger.merge(_built, [_plate, _mouth], true)
	_built.clear()


# --- Piezas sueltas ----------------------------------------------------------------------

func _stone(color: Color = STONE) -> Material:
	return ToonMaterials.toon(color, 0.3, true)


func _mesh(parent: Node3D, mesh: Mesh, material: Material, at: Vector3, size: Vector3, shadow := true) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	node.scale = size
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	if _building:
		_built.append(node)
	return node


func _body(body_name: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	return body


func _shape(body: StaticBody3D, rect: Rect2, tall: float = 3.0) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(rect.size.x, tall, rect.size.y)
	shape.shape = box
	shape.position = Vector3(rect.get_center().x, tall * 0.5, rect.get_center().y)
	body.add_child(shape)


static func _solid(body: StaticBody3D, on: bool) -> void:
	if body:
		body.collision_layer = 1 if on else 0


## Franja de muro del lado `side` de `rect`, entre `from` y `to` a lo largo del lado.
static func _strip(rect: Rect2, side: int, from: float, to: float, thick: float = WALL) -> Rect2:
	match side:
		Terrace.Side.SOUTH:
			return Rect2(from, rect.end.y - thick * 0.5, to - from, thick)
		Terrace.Side.NORTH:
			return Rect2(from, rect.position.y - thick * 0.5, to - from, thick)
		Terrace.Side.EAST:
			return Rect2(rect.end.x - thick * 0.5, from, thick, to - from)
	return Rect2(rect.position.x - thick * 0.5, from, thick, to - from)


static func _side_span(rect: Rect2, side: int) -> Vector2:
	if side == Terrace.Side.SOUTH or side == Terrace.Side.NORTH:
		return Vector2(rect.position.x, rect.end.x)
	return Vector2(rect.position.y, rect.end.y)


static func _side_line(rect: Rect2, side: int) -> float:
	match side:
		Terrace.Side.SOUTH:
			return rect.end.y
		Terrace.Side.NORTH:
			return rect.position.y
		Terrace.Side.EAST:
			return rect.end.x
	return rect.position.x


## ¿Cae esa línea sobre un muro de sala? (los vasos que llegan al muro no llevan el suyo)
static func _on_room_wall(line: float) -> bool:
	return absf(fposmod(line + TempleLayout.HALF, TempleLayout.ROOM)) < 0.05 or absf(fposmod(line + TempleLayout.HALF, TempleLayout.ROOM) - TempleLayout.ROOM) < 0.05


# --- Estanques ---------------------------------------------------------------------------

func _build_tank(id: StringName) -> void:
	var data: Dictionary = TempleSap.TANKS[id]
	var tank := Tank.new()
	tank.id = id
	tank.data = data
	tanks[id] = tank
	var rect: Rect2 = data["rect"]
	busy.append(rect.grow(1.6))
	# Galerías (se registran en Ground; el decorado las esquiva solo).
	for key: String in ["a", "b"]:
		var terrace := Terrace.make(data[key], TempleSap.DECK).add_opening(int(data["%s_open" % key]), 0.0, TempleSap.OPENING)
		if data.has("%s_ladder" % key):
			terrace.add_ladder(int(data["%s_ladder" % key][0]), float(data["%s_ladder" % key][1]))
		TerraceBuilder.build(self, terrace, TerraceBuilder.TEMPLE)
		busy.append((data[key] as Rect2).grow(1.6))
	# Lecho oscuro y savia.
	var center := Vector3(rect.get_center().x, 0, rect.get_center().y)
	_mesh(self, PropFactory.box(), ToonMaterials.toon(BED, 0.2, false), center + Vector3(0, 0.02, 0), Vector3(rect.size.x, 0.04, rect.size.y), false)
	tank.surface = _mesh(self, PropFactory.box(), ToonMaterials.toon(SAP, 0.5, false, SAP_GLOW, 0.12, 0.8), center + Vector3(0, TempleSap.SURFACE - 0.5, 0), Vector3(rect.size.x - 0.02, 1.0, rect.size.y - 0.02), false)
	# Vetas claras sobre la savia: se lee espesa, no un plano de color.
	for k in 4:
		var along_x := rect.size.x > rect.size.y
		var t := (k + 0.5) / 4.0
		var streak := Vector3(rect.size.x * 0.22, 0.02, 0.14) if along_x else Vector3(0.14, 0.02, rect.size.y * 0.22)
		var at := Vector3(lerpf(-0.36, 0.36, t), 0.505, (0.3 if k % 2 == 0 else -0.25) * 0.6) if along_x else Vector3((0.3 if k % 2 == 0 else -0.25) * 0.6, 0.505, lerpf(-0.36, 0.36, t))
		var node := _mesh(tank.surface, PropFactory.box(), ToonMaterials.unshaded(SAP.lightened(0.25)), at, Vector3.ONE, false)
		node.scale = Vector3(streak.x / tank.surface.scale.x, streak.y, streak.z / tank.surface.scale.z)
	# Muros del vaso, con sus trampillas.
	var walls := _body("Basin_%s" % id)
	tank.hatch_body = _body("Hatches_%s" % id)
	var stone := _stone(STONE_DARK)
	for side: int in [Terrace.Side.SOUTH, Terrace.Side.NORTH, Terrace.Side.EAST, Terrace.Side.WEST]:
		if _on_room_wall(_side_line(rect, side)):
			continue
		var span := _side_span(rect, side)
		var cuts: Array = []
		for key: String in ["a", "b"]:
			var gallery: Rect2 = data[key]
			if absf(_side_line(gallery, _opposite(side)) - _side_line(rect, side)) < 0.05:
				var g := _side_span(gallery, side)
				cuts.append([g.x, g.y, false])
		for hatch: Array in data["hatches"]:
			if int(hatch[0]) == side:
				cuts.append([float(hatch[1]) - float(hatch[2]) * 0.5, float(hatch[1]) + float(hatch[2]) * 0.5, true])
		cuts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var cursor := span.x
		for cut: Array in cuts:
			if cut[0] > cursor + 0.01:
				_wall_piece(walls, _strip(rect, side, cursor, cut[0]), stone)
			if cut[2]:
				_hatch(tank, _strip(rect, side, cut[0], cut[1]))
			cursor = maxf(cursor, cut[1])
		if cursor < span.y - 0.01:
			_wall_piece(walls, _strip(rect, side, cursor, span.y), stone)
	# Dique que acaba de partir la sala.
	if data.has("dam"):
		var from: Vector3 = data["dam"][0]
		var to: Vector3 = data["dam"][1]
		var dam := Rect2(minf(from.x, to.x), minf(from.z, to.z) - WALL, absf(to.x - from.x), WALL * 2.0) if absf(to.x - from.x) > absf(to.z - from.z) else Rect2(minf(from.x, to.x) - WALL, minf(from.z, to.z), WALL * 2.0, absf(to.z - from.z))
		_wall_piece(walls, dam, _stone(STONE), 1.8)
	# Balsa.
	var raft_rect: Rect2 = data["raft"]
	var axis_x: bool = data["raft_axis_x"]
	tank.raft_terrace = Terrace.make(raft_rect, TempleSap.DECK)
	for side: int in ([Terrace.Side.EAST, Terrace.Side.WEST] if axis_x else [Terrace.Side.NORTH, Terrace.Side.SOUTH]):
		tank.raft_terrace.add_opening(side, 0.0, TempleSap.OPENING)
	tank.raft = _raft_model(raft_rect, axis_x)
	var up_root := Node3D.new()
	up_root.name = "RaftUp_%s" % id
	add_child(up_root)
	TerraceBuilder._build_colliders(up_root, tank.raft_terrace)
	tank.up_body = up_root.get_node(^"Edge")
	tank.down_body = _body("RaftDown_%s" % id)
	_shape(tank.down_body, raft_rect.grow(-0.1), 1.4)
	# Tope de cada galería cuando no hay balsa a la que pasar.
	tank.gap_body = _body("Gaps_%s" % id)
	for key: String in ["a", "b"]:
		var gallery: Rect2 = data[key]
		var side := int(data["%s_open" % key])
		var middle := (gallery.get_center().y if side == Terrace.Side.EAST or side == Terrace.Side.WEST else gallery.get_center().x)
		_shape(tank.gap_body, _strip(gallery, side, middle - TempleSap.OPENING * 0.5 - 0.2, middle + TempleSap.OPENING * 0.5 + 0.2, 0.3))
	_solid(tank.up_body, false)
	_solid(tank.down_body, true)
	_solid(tank.gap_body, true)


static func _opposite(side: int) -> int:
	match side:
		Terrace.Side.SOUTH:
			return Terrace.Side.NORTH
		Terrace.Side.NORTH:
			return Terrace.Side.SOUTH
		Terrace.Side.EAST:
			return Terrace.Side.WEST
	return Terrace.Side.EAST


func _wall_piece(body: StaticBody3D, rect: Rect2, material: Material, tall: float = TempleSap.DECK) -> void:
	_mesh(self, PropFactory.box(), material, Vector3(rect.get_center().x, tall * 0.5, rect.get_center().y), Vector3(rect.size.x, tall, rect.size.y))
	# Un remate más claro: se lee el borde.
	_mesh(self, PropFactory.box(), _stone(STONE), Vector3(rect.get_center().x, tall + 0.04, rect.get_center().y), Vector3(rect.size.x + 0.1, 0.08, rect.size.y + 0.1), false)
	_shape(body, rect)


## Trampilla de tablas: cerrada con savia (y hace de muro), caída hacia fuera en seco.
func _hatch(tank: Tank, rect: Rect2) -> void:
	var node := Node3D.new()
	node.position = Vector3(rect.get_center().x, 0, rect.get_center().y)
	add_child(node)
	var wood := ToonMaterials.toon(BARK, 0.3, true)
	var along_x := rect.size.x > rect.size.y
	var size := Vector3(rect.size.x, TempleSap.DECK, 0.16) if along_x else Vector3(0.16, TempleSap.DECK, rect.size.y)
	_mesh(node, PropFactory.box(), wood, Vector3(0, TempleSap.DECK * 0.5, 0), size)
	for k in 2:
		var band := Vector3(rect.size.x * 0.96, 0.1, 0.2) if along_x else Vector3(0.2, 0.1, rect.size.y * 0.96)
		_mesh(node, PropFactory.box(), ToonMaterials.toon(TempleDoor.IRON, 0.4, false), Vector3(0, 0.3 + k * 0.6, 0), band, false)
	tank.hatches.append(node)
	_shape(tank.hatch_body, rect)


func _raft_model(rect: Rect2, axis_x: bool) -> Node3D:
	var node := Node3D.new()
	node.name = "Raft"
	node.position = Vector3(rect.get_center().x, 0, rect.get_center().y)
	add_child(node)
	var wood := ToonMaterials.toon(BARK, 0.3, true)
	var dark := ToonMaterials.toon(BARK_DARK, 0.3, true)
	# Tablones a lo largo del paso y dos travesaños.
	var across := rect.size.y if axis_x else rect.size.x
	var along := rect.size.x if axis_x else rect.size.y
	var planks := 5
	for k in planks:
		var offset := (k - (planks - 1) * 0.5) * (across / planks)
		var size := Vector3(along - 0.06, 0.2, across / planks - 0.06)
		var at := Vector3(0, -0.1, offset)
		if not axis_x:
			size = Vector3(size.z, size.y, size.x)
			at = Vector3(offset, -0.1, 0)
		_mesh(node, PropFactory.box(), wood if k % 2 == 0 else dark, at, size)
	for side: float in [-1.0, 1.0]:
		var rail := Vector3(along - 0.2, 0.16, 0.16)
		var at := Vector3(0, 0.08, side * (across * 0.5 - 0.12))
		if not axis_x:
			rail = Vector3(rail.z, rail.y, rail.x)
			at = Vector3(at.z, at.y, at.x)
		_mesh(node, PropFactory.box(), dark, at, rail, false)
	return node


## Pone el estanque como toca: savia, trampillas y balsa (arriba o en el lecho).
func show_tank(id: StringName, flooded: bool, raft_up: bool, animated: bool) -> void:
	var tank: Tank = tanks.get(id)
	if tank == null:
		return
	var surface_y := TempleSap.SURFACE - 0.5 if flooded else -0.52
	var raft_y := TempleSap.DECK if raft_up else 0.24
	_solid(tank.hatch_body, flooded)
	_solid(tank.up_body, raft_up)
	_solid(tank.down_body, not raft_up)
	_solid(tank.gap_body, not raft_up)
	if raft_up != tank.is_up:
		tank.is_up = raft_up
		if raft_up:
			Ground.add(tank.raft_terrace)
		else:
			Ground.remove(tank.raft_terrace)
	for hatch in tank.hatches:
		var target := 0.0 if flooded else -TempleSap.DECK + 0.1
		if animated:
			create_tween().tween_property(hatch, ^"position:y", target, MOVE)
		else:
			hatch.position.y = target
	if animated:
		tank.surface.visible = true
		var tween := create_tween().set_parallel()
		tween.tween_property(tank.surface, ^"position:y", surface_y, MOVE * 1.6).set_trans(Tween.TRANS_SINE)
		tween.tween_property(tank.raft, ^"position:y", raft_y, MOVE * 1.6).set_trans(Tween.TRANS_SINE)
		tween.chain().tween_callback(func() -> void: tank.surface.visible = flooded)
	else:
		tank.surface.position.y = surface_y
		tank.surface.visible = flooded
		tank.raft.position.y = raft_y


# --- Simas y raíz viva -------------------------------------------------------------------

func _build_chasm(id: StringName) -> void:
	var rect: Rect2 = TempleSap.CHASMS[id]["rect"]
	busy.append(rect.grow(1.8))
	var center := Vector3(rect.get_center().x, 0, rect.get_center().y)
	_mesh(self, PropFactory.box(), ToonMaterials.unshaded(VOID), center + Vector3(0, 0.03, 0), Vector3(rect.size.x, 0.02, rect.size.y), false)
	# Borde de losas rotas a los dos lados largos.
	var long_x := rect.size.x > rect.size.y
	for side: float in [-1.0, 1.0]:
		var rim := Vector3(rect.size.x + 0.3, 0.1, 0.28) if long_x else Vector3(0.28, 0.1, rect.size.y + 0.3)
		var at := center + (Vector3(0, 0.05, side * rect.size.y * 0.5) if long_x else Vector3(side * rect.size.x * 0.5, 0.05, 0))
		_mesh(self, PropFactory.box(), _stone(STONE_DARK), at, rim, false)
	var body := _body("Chasm_%s" % id)
	var span := Rect2()
	for sprout: StringName in TempleSap.SPROUTS:
		if TempleSap.SPROUTS[sprout].get("over", &"") == id:
			span = TempleSap.SPROUTS[sprout]["span"]
			_build_bridge(sprout, span)
	if span.size == Vector2.ZERO:
		_shape(body, rect)
	elif long_x:
		_shape(body, Rect2(rect.position.x, rect.position.y, span.position.x - rect.position.x, rect.size.y))
		_shape(body, Rect2(span.end.x, rect.position.y, rect.end.x - span.end.x, rect.size.y))
	else:
		_shape(body, Rect2(rect.position.x, rect.position.y, rect.size.x, span.position.y - rect.position.y))
		_shape(body, Rect2(rect.position.x, span.end.y, rect.size.x, rect.end.y - span.end.y))


## Puente de raíz sobre la sima: tres raíces trenzadas. Nace oculto, con la sima cerrada.
func _build_bridge(sprout: StringName, span: Rect2) -> void:
	var node := Node3D.new()
	node.name = "Bridge_%s" % sprout
	node.position = Vector3(span.get_center().x, 0, span.get_center().y)
	add_child(node)
	var chasm: Rect2 = TempleSap.CHASMS[TempleSap.SPROUTS[sprout]["over"]]["rect"]
	var across_x := chasm.size.x < chasm.size.y
	var length := (chasm.size.x if across_x else chasm.size.y) + 1.0
	var width := span.size.y if across_x else span.size.x
	var root := ToonMaterials.toon(TempleDoor.ROOT, 0.3, true)
	for k in 3:
		var offset := (k - 1) * width * 0.3
		var size := Vector3(length, 0.3, width * 0.3)
		var at := Vector3(0, 0.1 + 0.03 * (k % 2), offset)
		if not across_x:
			size = Vector3(size.z, size.y, size.x)
			at = Vector3(offset, at.y, 0)
		_mesh(node, PropFactory.box(), root, at, size)
	for k in 4:
		var leaf := Vector3((k - 1.5) * length * 0.22, 0.3, (k % 2 - 0.5) * width * 0.7)
		if not across_x:
			leaf = Vector3(leaf.z, leaf.y, leaf.x)
		_mesh(node, SapRoots.leaf(), ToonMaterials.toon(Seedbed.GREEN, 0.3, false), leaf, Vector3(0.22, 0.05, 0.14), false)
	node.visible = false
	var body := _body("BridgeGap_%s" % sprout)
	_shape(body, span)
	_bridges[sprout] = {"node": node, "body": body}


func _build_sprout(id: StringName) -> void:
	var data: Dictionary = TempleSap.SPROUTS[id]
	var bed := Seedbed.new()
	bed.name = "Sprout_%s" % id
	bed.setup(id, false)
	bed.position = data["at"]
	add_child(bed)
	bed.interactable.prompt = "Regar el brote"
	sprouts[id] = bed
	busy.append(Rect2(bed.position.x - 1.2, bed.position.z - 1.2, 2.4, 2.4))
	if data["kind"] == &"moor":
		# La raíz que amarra: un arco de la tierra a la balsa.
		var raft: Rect2 = TempleSap.TANKS[data["tank"]]["raft"]
		var hook := Vector3(raft.end.x - 0.3, TempleSap.DECK + 0.1, clampf(bed.position.z, raft.position.y + 0.3, raft.end.y - 0.3))
		_moor_root = Node3D.new()
		_moor_root.name = "MoorRoot"
		add_child(_moor_root)
		var from: Vector3 = bed.position + Vector3(0, 0.2, 0)
		var points: Array = [from, from.lerp(hook, 0.35) + Vector3(0, 0.7, 0), from.lerp(hook, 0.7) + Vector3(0, 0.6, 0), hook]
		var mesh := PropFactory.painted(SapRoots.vine(points, 0.12, 0.08, TempleDoor.ROOT, 0))
		_mesh(_moor_root, mesh, ToonMaterials.vertex_colored(0.3, true), Vector3.ZERO, Vector3.ONE, false)
		_moor_root.visible = false


## Qué raíz está viva (y si sujeta la balsa): puentes, brotes y amarre.
func show_roots(live: StringName, held: StringName, animated: bool) -> void:
	for id: StringName in sprouts:
		var bed: Seedbed = sprouts[id]
		if id == live:
			bed.grow(animated)
		else:
			bed.wither()
	for id: StringName in _bridges:
		var alive: bool = id == live
		var node: Node3D = _bridges[id]["node"]
		_solid(_bridges[id]["body"], not alive)
		if alive and not node.visible and animated:
			node.scale = Vector3(0.1, 1, 0.1)
			create_tween().tween_property(node, ^"scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		node.visible = alive
	if _moor_root:
		# Sólo se ve tendida cuando de verdad sujeta la balsa.
		_moor_root.visible = held == &"sp_moor"


# --- Compuerta ---------------------------------------------------------------------------

func _build_gate() -> void:
	if not TempleSap.GATES.has(temple_floor):
		return
	var at: Vector3 = TempleSap.GATES[temple_floor]
	busy.append(Rect2(at.x - 1.6, at.z - 1.6, 3.2, 3.2))
	var base := Node3D.new()
	base.name = "SapGate"
	base.position = at
	add_child(base)
	_mesh(base, PropFactory.prism_column(1), _stone(STONE_DARK), Vector3(0, 0.45, 0), Vector3(0.6, 0.9, 0.6))
	_mesh(base, PropFactory.box(), _stone(STONE), Vector3(0, 0.95, 0), Vector3(0.8, 0.12, 0.8), false)
	_wheel = Node3D.new()
	_wheel.position = Vector3(0, 1.1, 0)
	base.add_child(_wheel)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.42
	torus.outer_radius = 0.56
	torus.rings = 14
	torus.ring_segments = 5
	_mesh(_wheel, torus, ToonMaterials.toon(BRONZE, 0.4, true, Color.BLACK, 1.0, 0.5), Vector3.ZERO, Vector3.ONE)
	for k in 3:
		var spoke := _mesh(_wheel, PropFactory.box(), ToonMaterials.toon(BRONZE.darkened(0.15), 0.4, false), Vector3.ZERO, Vector3(1.0, 0.07, 0.09), false)
		spoke.rotation.y = k * PI / 3.0
	_mesh(_wheel, SapRoots.leaf(), ToonMaterials.toon(SAP, 0.5, true, SAP_GLOW, 1.2, 0.7), Vector3(0, 0.1, 0), Vector3(0.2, 0.12, 0.2), false)
	# Cadena que la traba hasta que se suelta (pebetero o espejos).
	_gate_chain = Node3D.new()
	base.add_child(_gate_chain)
	for k in 2:
		var link := _mesh(_gate_chain, PropFactory.box(), ToonMaterials.toon(TempleDoor.IRON, 0.4, false), Vector3(0, 1.12, 0), Vector3(1.5, 0.09, 0.09), false)
		link.rotation.y = PI * 0.25 + k * PI * 0.5
	var body := _body("GateBody")
	_shape(body, Rect2(at.x - 0.35, at.z - 0.35, 0.7, 0.7), at.y + 1.2)
	gate = Spot.new()
	gate.name = "SapGateWheel"
	gate.prompt = "Girar la compuerta de savia"
	gate.radius = 2.0
	gate.glint = true
	gate.position = at + Vector3(0.5, 0, 0.5)
	add_child(gate)


func show_gate(free: bool, turn: bool = false) -> void:
	if gate == null:
		return
	_gate_chain.visible = not free
	if turn:
		create_tween().tween_property(_wheel, ^"rotation:y", _wheel.rotation.y + TAU, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


# --- Piso 1: la llama --------------------------------------------------------------------

func _build_flames() -> void:
	for k in 2:
		var at: Vector3 = [TempleSap.FLAME_SOURCE, TempleSap.FLAME_TARGET][k]
		busy.append(Rect2(at.x - 1.4, at.z - 1.4, 2.8, 2.8))
		var node := Node3D.new()
		node.position = at
		add_child(node)
		_mesh(node, PropFactory.prism_column(0), _stone(STONE_DARK), Vector3(0, 0.4, 0), Vector3(0.55, 0.8, 0.55))
		var bowl := CylinderMesh.new()
		bowl.top_radius = 0.55
		bowl.bottom_radius = 0.3
		bowl.height = 0.3
		bowl.radial_segments = 10
		_mesh(node, bowl, ToonMaterials.toon(BRONZE, 0.4, true, Color.BLACK, 1.0, 0.5), Vector3(0, 0.95, 0), Vector3.ONE)
		var fire := Node3D.new()
		fire.position = Vector3(0, 1.3, 0)
		node.add_child(fire)
		_mesh(fire, PropFactory.blob(1, 0.3), ToonMaterials.unshaded(FLAME, true, true), Vector3.ZERO, Vector3(0.36, 0.6, 0.36), false)
		var body := _body("Brazier%d" % k)
		_shape(body, Rect2(at.x - 0.35, at.z - 0.35, 0.7, 0.7), 1.2)
		var spot := Interactable.new()
		spot.radius = 1.9
		spot.glint = true
		spot.position = at + Vector3(0.6, 0, 0.6)
		add_child(spot)
		if k == 0:
			spot.name = "FlameSource"
			spot.prompt = "Tomar la llama"
			flame_source = spot
		else:
			spot.name = "FlameTarget"
			spot.prompt = "Encender el pebetero"
			flame_target = spot
			_target_fire = fire
			fire.visible = false


func show_flame(lit: bool, animated: bool = false) -> void:
	if _target_fire == null:
		return
	_target_fire.visible = lit
	flame_target.enabled = not lit
	flame_source.enabled = not lit
	if lit and animated:
		_target_fire.scale = Vector3.ONE * 0.2
		create_tween().tween_property(_target_fire, ^"scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Piso 3: el examen -------------------------------------------------------------------

func _build_exam() -> void:
	# Placa del lecho.
	var disc := CylinderMesh.new()
	disc.top_radius = 0.7
	disc.bottom_radius = 0.76
	disc.height = 0.08
	disc.radial_segments = 16
	_plate = _mesh(self, disc, ToonMaterials.toon(Color(0.55, 0.5, 0.42), 0.3), TempleSap.CRATE_PLATE + Vector3(0, 0.08, 0), Vector3.ONE, false)
	# Cajón de corteza.
	_crate = Node3D.new()
	_crate.name = "Crate"
	add_child(_crate)
	_mesh(_crate, PropFactory.box(), ToonMaterials.toon(BARK, 0.3, true), Vector3(0, 0.5, 0), Vector3(1.0, 1.0, 1.0))
	for k in 2:
		_mesh(_crate, PropFactory.box(), ToonMaterials.toon(BARK_DARK, 0.3, false), Vector3(0, 0.25 + k * 0.5, 0), Vector3(1.06, 0.12, 1.06), false)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	_crate.add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 1.6, 1.0)
	shape.shape = box
	shape.position.y = 0.8
	body.add_child(shape)
	crate = Spot.new()
	crate.name = "CrateSpot"
	crate.prompt = "Empujar el cajón"
	crate.radius = 1.9
	crate.glint = true
	add_child(crate)
	# Reja ante el cofre de la llave grande (en el paso de la galería del fondo).
	var data: Dictionary = TempleSap.TANKS[&"exam"]
	var gallery: Rect2 = data["b"]
	var strip := _strip(gallery, Terrace.Side.EAST, gallery.get_center().y - TempleSap.OPENING * 0.5 - 0.2, gallery.get_center().y + TempleSap.OPENING * 0.5 + 0.2, 0.2)
	strip.position.x -= 0.5
	_exam_grate = Node3D.new()
	_exam_grate.position = Vector3(strip.get_center().x, TempleSap.DECK, strip.get_center().y)
	add_child(_exam_grate)
	for k in 6:
		_mesh(_exam_grate, PropFactory.box(), ToonMaterials.toon(TempleDoor.IRON, 0.4, true), Vector3(0, 0.9, (k - 2.5) * 0.5), Vector3(0.1, 1.8, 0.1), false)
	_mesh(_exam_grate, PropFactory.box(), ToonMaterials.toon(TempleDoor.IRON, 0.4, true), Vector3(0, 1.8, 0), Vector3(0.14, 0.12, 3.0), false)
	_exam_body = _body("ExamGrate")
	_shape(_exam_body, strip, 4.0)


func show_exam(crate_state: int, flooded: bool, open: bool, animated: bool) -> void:
	if _crate == null:
		return
	var at := TempleSap.CRATE_START
	match crate_state:
		TempleSap.Crate.IN_BED:
			at = TempleSap.CRATE_BED
		TempleSap.Crate.ON_PLATE:
			at = TempleSap.CRATE_PLATE
	if crate_state != TempleSap.Crate.ON_GALLERY and flooded:
		at.y = TempleSap.SURFACE - 0.7
	crate.position = at + Vector3(0.9, 0, 0.5) if crate_state == TempleSap.Crate.ON_GALLERY else at + Vector3(0.7, 0, -0.9)
	crate.enabled = crate_state != TempleSap.Crate.ON_PLATE
	crate.glint = crate.enabled
	if animated:
		create_tween().tween_property(_crate, ^"position", at, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	else:
		_crate.position = at
	_plate.material_override = ToonMaterials.toon(Color(0.55, 1.0, 0.6), 0.4, false, Color(0.55, 1.0, 0.6), 0.8) if open else ToonMaterials.toon(Color(0.55, 0.5, 0.42), 0.3)
	_solid(_exam_body, not open)
	var grate_y := TempleSap.DECK - (1.75 if open else 0.0)
	if animated:
		create_tween().tween_property(_exam_grate, ^"position:y", grate_y, 0.6)
	else:
		_exam_grate.position.y = grate_y


# --- Piso 3: Sala de los reflejos ---------------------------------------------------------

static func mirror_cell_center(cell: Vector2i) -> Vector3:
	return TempleSap.MIRROR_ORIGIN + Vector3(cell.x, 0, cell.y) * TempleSap.MIRROR_CELL


func _build_store() -> void:
	var puzzle := RegionPuzzles.MirrorPuzzle
	var size: Vector2i = puzzle.SIZE
	var cell := TempleSap.MIRROR_CELL
	var grid := Rect2(TempleSap.MIRROR_ORIGIN.x - cell * 0.5, TempleSap.MIRROR_ORIGIN.z - cell * 0.5, size.x * cell, size.y * cell)
	busy.append(grid.grow(2.6))
	for x in size.x:
		for y in size.y:
			_mesh(self, PropFactory.box(), ToonMaterials.toon(STONE.lightened(0.05 if (x + y) % 2 == 0 else 0.0), 0.2, false), mirror_cell_center(Vector2i(x, y)) + Vector3(0, 0.02, 0), Vector3(cell * 0.95, 0.04, cell * 0.95), false)
	var pillars := _body("MirrorPillars")
	for pillar: Vector2i in puzzle.PILLARS:
		var at := mirror_cell_center(pillar)
		_mesh(self, PropFactory.prism_column(1), _stone(), at + Vector3(0, 0.9, 0), Vector3(0.8, 1.8, 0.8))
		_shape(pillars, Rect2(at.x - 0.7, at.z - 0.7, 1.4, 1.4))
	for entry: Array in puzzle.START:
		var node := _mirror_block(int(entry[1]))
		node.position = mirror_cell_center(entry[0])
		add_child(node)
		mirror_blocks.append(node)
	# Cristal de savia que da el rayo, al norte de su columna.
	var source := mirror_cell_center(puzzle.SOURCE - puzzle.SOURCE_DIR)
	_mesh(self, PropFactory.prism_column(2), _stone(STONE_DARK), source + Vector3(0, 0.5, 0), Vector3(0.6, 1.0, 0.6))
	_mesh(self, PropFactory.blob(2, 0.2), ToonMaterials.toon(SAP, 0.5, true, SAP_GLOW, 1.6, 0.7), source + Vector3(0, 1.2, 0), Vector3(0.34, 0.5, 0.34), false)
	_shape(pillars, Rect2(source.x - 0.4, source.z - 0.4, 0.8, 0.8))
	_ray = Node3D.new()
	_ray.name = "MirrorRay"
	add_child(_ray)
	# Muro de la alcoba, con la boca de bronce (receptor) y la reja.
	var wall_x := TempleSap.STORE_WALL_X
	var walls := _body("StoreWall")
	var gate_z := TempleSap.STORE_GRATE_Z
	for piece: Array in [[TempleLayout.ROOM * 0.5, gate_z - 1.1], [gate_z + 1.1, TempleLayout.HALF]]:
		_wall_piece(walls, Rect2(wall_x - WALL, piece[0], WALL * 2.0, piece[1] - piece[0]), _stone(STONE), TempleSap.DECK)
	busy.append(Rect2(wall_x - 2.0, TempleLayout.ROOM * 0.5, 4.0, TempleLayout.ROOM))
	busy.append(Rect2(-TempleLayout.HALF, TempleLayout.ROOM * 0.5, TempleLayout.HALF + wall_x, 8.5))
	var exit_at := mirror_cell_center(puzzle.EXIT)
	_mouth = _mesh(self, PropFactory.box(), ToonMaterials.toon(BRONZE, 0.4, true, Color.BLACK, 1.0, 0.5), Vector3(wall_x, 1.5, exit_at.z), Vector3(WALL * 2.0 + 0.2, 0.9, 0.9), false)
	_store_grate = Node3D.new()
	_store_grate.position = Vector3(wall_x, 0, gate_z)
	add_child(_store_grate)
	for k in 5:
		_mesh(_store_grate, PropFactory.box(), ToonMaterials.toon(TempleDoor.IRON, 0.4, true), Vector3(0, 1.0, (k - 2) * 0.5), Vector3(0.1, 2.0, 0.1), false)
	_store_body = _body("StoreGrate")
	_shape(_store_body, Rect2(wall_x - 0.2, gate_z - 1.1, 0.4, 2.2))
	# Palanca de deshacer, junto a la entrada.
	var lever_at := mirror_cell_center(Vector2i(size.x - 1, size.y - 1)) + Vector3(2.4, 0, -2.4)
	_mesh(self, PropFactory.blob(0, 0.2), _stone(), lever_at + Vector3(0, 0.25, 0), Vector3(0.45, 0.45, 0.45))
	var stick := _mesh(self, PropFactory.trunk(), ToonMaterials.toon(Color(0.5, 0.4, 0.3), 0.3, true), lever_at + Vector3(0, 0.8, 0), Vector3(0.08, 0.9, 0.08))
	stick.rotation.z = 0.5
	mirror_lever = Interactable.new()
	mirror_lever.name = "MirrorLever"
	mirror_lever.prompt = "Deshacer el último empujón"
	mirror_lever.glint = true
	mirror_lever.radius = 1.8
	mirror_lever.position = lever_at
	add_child(mirror_lever)


## Bloque con espejo: un cubo de piedra con una lámina clara en diagonal (o liso).
func _mirror_block(kind: int) -> Node3D:
	var node := Node3D.new()
	_mesh(node, PropFactory.box(), _stone(STONE if kind != RegionPuzzles.MirrorPuzzle.PLAIN else STONE_DARK), Vector3(0, 0.6, 0), Vector3(1.5, 1.2, 1.5))
	if kind != RegionPuzzles.MirrorPuzzle.PLAIN:
		var plate := _mesh(node, PropFactory.box(), ToonMaterials.toon(MIRROR, 0.6, true, MIRROR, 0.5, 0.9), Vector3(0, 1.65, 0), Vector3(1.9, 0.9, 0.16), false)
		# «/» (0) devuelve hacia arriba lo que viene de la derecha; en planta, la lámina va
		# de abajo-izquierda a arriba-derecha (z crece hacia abajo en la rejilla).
		plate.rotation.y = PI * 0.25 if kind == 0 else -PI * 0.25
		if kind != 0:
			# Esta diagonal mira de canto a la cámara (+X+Z): la lámina se recuesta como un
			# espejo de pie y enseña la cara; más gruesa, para que el canto también cuente.
			plate.rotation.x = -MIRROR_LEAN
			plate.scale = Vector3(1.9, 0.9, 0.24)
			plate.position = Vector3(-0.14, 1.6, 0.14)
		# Una de las dos diagonales queda de canto a la cámara: la misma línea, pintada en
		# la cara de arriba del bloque, dice hacia dónde mira el espejo.
		var mark := _mesh(node, PropFactory.box(), ToonMaterials.toon(MIRROR, 0.6, false, MIRROR, 0.5, 0.9), Vector3(0, 1.215, 0), Vector3(1.9, 0.03, 0.3), false)
		mark.rotation.y = plate.rotation.y
		_mesh(node, PropFactory.box(), ToonMaterials.toon(BRONZE, 0.4, false), Vector3(0, 0.62, 0), Vector3(1.56, 0.12, 1.56), false)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	node.add_child(body)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.5, 2.0, 1.5)
	shape.shape = box
	shape.position.y = 1.0
	body.add_child(shape)
	node.add_child(ToonMaterials.make_blob_shadow(1.0))
	return node


func flash_mirror(index: int) -> void:
	if index < 0 or index >= mirror_blocks.size():
		return
	var tween := create_tween().set_loops(4)
	tween.tween_property(mirror_blocks[index], ^"scale", Vector3(1.08, 0.94, 1.08), 0.16)
	tween.tween_property(mirror_blocks[index], ^"scale", Vector3.ONE, 0.16)


func show_mirrors(puzzle: RegionPuzzles.MirrorPuzzle, animated: bool = true) -> void:
	for i in mirror_blocks.size():
		var target := mirror_cell_center(puzzle.blocks[i])
		if animated and mirror_blocks[i].position.distance_to(target) > 0.01:
			create_tween().tween_property(mirror_blocks[i], ^"position", target, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		else:
			mirror_blocks[i].position = target
	for child in _ray.get_children():
		child.queue_free()
	var out: Array = []
	var cells := puzzle.path(out)
	var source_dir := Vector3(puzzle.SOURCE_DIR.x, 0, puzzle.SOURCE_DIR.y)
	var points: Array[Vector3] = [mirror_cell_center(puzzle.SOURCE) - source_dir * TempleSap.MIRROR_CELL]
	for cell in cells:
		points.append(mirror_cell_center(cell))
	if out.size() == 2:
		var direction: Vector2i = out[1]
		var reach := 3.0 if puzzle.is_solved() else 1.6
		points.append(points[-1] + Vector3(direction.x, 0, direction.y) * reach)
	var material := ToonMaterials.unshaded(RAY, true, true)
	for i in points.size() - 1:
		var a := points[i]
		var b := points[i + 1]
		if a.distance_to(b) < 0.01:
			continue
		var box := BoxMesh.new()
		box.size = Vector3(0.14, 0.14, a.distance_to(b))
		var ray := _mesh(_ray, box, material, (a + b) * 0.5 + Vector3(0, 1.45, 0), Vector3.ONE, false)
		ray.rotation.y = atan2(b.x - a.x, b.z - a.z)
	var solved := puzzle.is_solved()
	_mouth.material_override = ToonMaterials.toon(Color(1.0, 0.9, 0.5), 0.5, true, Color(1.0, 0.85, 0.4), 1.2) if solved else ToonMaterials.toon(BRONZE, 0.4, true, Color.BLACK, 1.0, 0.5)
	mirror_lever.enabled = not solved and not puzzle.history.is_empty()
	_solid(_store_body, not solved)
	var grate_y := -1.9 if solved else 0.0
	if animated:
		create_tween().tween_property(_store_grate, ^"position:y", grate_y, 0.6)
	else:
		_store_grate.position.y = grate_y
