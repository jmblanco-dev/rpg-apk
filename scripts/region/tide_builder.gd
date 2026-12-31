class_name TideBuilder
extends InteriorBuilder
## La Torre de la Marea (v1.4, RegionOne.TIDE): una sala cerrada donde se sube piso a piso
## (TidePlay). El centro queda despejado para pelear; las columnas y los cristales van
## pegados a los muros lejanos. A la entrada, el pedestal desde el que empieza la subida.

const FLOOR := [Color(0.3, 0.34, 0.42), Color(0.36, 0.4, 0.48), Color(0.24, 0.27, 0.35), Color(0.14, 0.16, 0.22), Color(0.42, 0.47, 0.56), Color(0.48, 0.54, 0.62), Color(0.3, 0.34, 0.42)]
const T_WALL := Color(0.36, 0.4, 0.5)
const T_STONE := Color(0.5, 0.54, 0.62)
const T_DARK := Color(0.26, 0.29, 0.38)
const T_TIDE := Color(0.5, 0.8, 1.0)
const RING := 7.5

## Donde empieza la subida.
var altar: Interactable
## Tablón de marcas de la semana (fase 3).
var board: Interactable
var _orb: MeshInstance3D
var _seal: MeshInstance3D


func build() -> void:
	half_size = RegionOne.TIDE_HALF
	_place = RegionOne.TIDE
	_floor = 0
	floor_colors.assign(FLOOR)
	floor_detail = 1
	moss_color = Color(0.26, 0.32, 0.42)
	wall_color = T_WALL
	_begin(233)
	_build_exit(RegionOne.TIDE_ENTRY, "Volver a la Plaza", Color(0.7, 0.88, 1.0), PI * 0.25, &"exit_cave")
	# Columnas y cristales de marea en los muros lejanos.
	var h := half_size - 1.6
	for k in 5:
		var along := lerpf(-h, h, k / 4.0)
		for at: Vector3 in [Vector3(along, 0, -h), Vector3(-h, 0, along)]:
			if k == 0 and at.x == -h and at.z != -h:
				continue
			_put(PropFactory.box(), at + Vector3(0, 0.2, 0), Vector3(1.5, 0.4, 1.5), _vary(T_DARK, 0.03))
			_put(PropFactory.prism_column(k % 2), at + Vector3(0, 2.0, 0), Vector3(0.9, 3.6, 0.9), _vary(T_STONE, 0.03))
			_add_obstacle(at, 1.2)
	_batch.commit(self)
	for at: Vector3 in [Vector3(-h * 0.5, 0, -h - 0.2), Vector3(-h - 0.2, 0, -h * 0.5), Vector3(h * 0.5, 0, -h - 0.2), Vector3(-h - 0.2, 0, h * 0.5)]:
		_build_crystal(at)
	_add_light(Vector3(-5.0, 4.5, -5.0), T_TIDE, 1.6, 16.0)
	_add_light(Vector3(6.0, 4.0, 6.0), Color(1.0, 0.86, 0.7), 1.2, 14.0)
	# El sello del suelo: marca dónde se pelea.
	_seal = CombatFX.create_ground_marker(RING, Color(T_TIDE, 0.22))
	_seal.name = "TideSeal"
	_seal.position = Vector3(0, 0.03, 0)
	add_child(_seal)
	_build_altar(RegionOne.TIDE_ALTAR)
	_build_board(RegionOne.TIDE_BOARD)


func arrival_point() -> Vector3:
	return RegionOne.TIDE_ENTRY + Vector3(-2.2, 0, -2.2)


## Sitio para el enemigo `index` de `count`: en corro alrededor del centro.
func spawn_point(index: int, count: int, turn: float) -> Vector3:
	var angle := TAU * index / maxi(count, 1) + turn
	return Vector3(cos(angle), 0, sin(angle)) * (RING - 1.5)


## La subida en marcha: el pedestal se apaga.
func show_running(on: bool) -> void:
	altar.enabled = not on
	board.enabled = not on
	_orb.visible = not on
	_seal.set_instance_shader_parameter(&"tint", Color(T_TIDE, 0.4 if on else 0.22))


func _build_crystal(at: Vector3) -> void:
	var mesh := MeshInstance3D.new()
	mesh.mesh = PropFactory.painted([
		[PropFactory.prism_column(1), Transform3D(Basis.from_scale(Vector3(0.5, 1.6, 0.5)), Vector3(0, 0.8, 0)), T_TIDE],
		[PropFactory.prism_column(0), Transform3D(Basis(Vector3.FORWARD, 0.4).scaled(Vector3(0.34, 1.0, 0.34)), Vector3(0.4, 0.45, 0.1)), T_TIDE.darkened(0.15)],
	])
	mesh.material_override = ToonMaterials.vertex_colored(0.5, true)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.position = at
	add_child(mesh)


func _build_board(at: Vector3) -> void:
	var mesh := MeshInstance3D.new()
	mesh.name = "TideBoard"
	mesh.mesh = PropFactory.painted([
		[PropFactory.box(), Transform3D(Basis.from_scale(Vector3(1.9, 0.22, 0.7)), Vector3(0, 0.11, 0)), T_DARK],
		[PropFactory.box(), Transform3D(Basis.from_scale(Vector3(1.6, 1.9, 0.28)), Vector3(0, 1.15, 0)), T_STONE],
		[PropFactory.box(), Transform3D(Basis.from_scale(Vector3(1.3, 0.1, 0.06)), Vector3(0, 1.6, 0.17)), T_TIDE],
		[PropFactory.box(), Transform3D(Basis.from_scale(Vector3(1.0, 0.1, 0.06)), Vector3(-0.15, 1.25, 0.17)), T_TIDE],
		[PropFactory.box(), Transform3D(Basis.from_scale(Vector3(1.15, 0.1, 0.06)), Vector3(-0.07, 0.9, 0.17)), T_TIDE],
	])
	mesh.material_override = ToonMaterials.vertex_colored(0.3, true)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.position = at
	mesh.rotation.y = PI * 0.25
	add_child(mesh)
	_box_collider(at, Vector3(1.4, 1.8, 1.4))
	_add_obstacle(at, 1.0)
	_sign(at + Vector3(0, 2.9, 0), "Marcas", T_TIDE)
	board = Interactable.new()
	board.name = "TideBoardUse"
	board.prompt = "Ver las marcas"
	board.radius = 2.2
	board.glint = true
	board.position = at + Vector3(0.8, 0, 0.8)
	add_child(board)


func _build_altar(at: Vector3) -> void:
	var node := Node3D.new()
	node.name = "TideAltar"
	node.position = at
	add_child(node)
	var mesh := MeshInstance3D.new()
	mesh.mesh = PropFactory.painted([
		[PropFactory.box(), Transform3D(Basis.from_scale(Vector3(1.3, 0.24, 1.3)), Vector3(0, 0.12, 0)), T_DARK],
		[PropFactory.prism_column(0), Transform3D(Basis.from_scale(Vector3(0.5, 1.0, 0.5)), Vector3(0, 0.7, 0)), T_STONE],
		[PropFactory.box(), Transform3D(Basis.from_scale(Vector3(0.8, 0.14, 0.8)), Vector3(0, 1.25, 0)), T_DARK],
	])
	mesh.material_override = ToonMaterials.vertex_colored(0.3, true)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(mesh)
	_orb = MeshInstance3D.new()
	_orb.mesh = PropFactory.blob(1, 0.3)
	_orb.material_override = ToonMaterials.unshaded(T_TIDE, true, true)
	_orb.scale = Vector3(0.45, 0.6, 0.45)
	_orb.position = Vector3(0, 1.75, 0)
	_orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(_orb)
	_box_collider(at, Vector3(0.9, 1.6, 0.9))
	_add_obstacle(at, 0.9)
	altar = Interactable.new()
	altar.name = "TideStart"
	altar.prompt = "Empezar la subida"
	altar.radius = 2.0
	altar.glint = true
	altar.position = at + Vector3(-0.7, 0, -0.7)
	add_child(altar)
