class_name ShortcutGate
extends Node3D
## Atajo del bosque de la región 1 (v0.54.0): una barrera que sólo se abre desde un lado.
##
## - Raíz seca (&"root"): una raíz caída, gris y quebradiza, con brasas en las grietas. Desde
##   el lado bueno el farol la prende y se deshace en ceniza.
## - Tronco (&"log"): un árbol muerto alto en la orilla oeste del río. Desde ese lado se
##   empuja y cae de orilla a orilla: queda de puente.
##
## Los datos (barrera, palanca, cruce) vienen de ForestLayout.SHORTCUTS. El ForestBuilder
## lo crea; RegionDirector conecta `interactable` y guarda el estado.

signal opened(id: StringName)

const DRY_ROOT := Color(0.5, 0.44, 0.4)
const DRY_ROOT_DARK := Color(0.4, 0.34, 0.31)
const EMBER := Color(1.0, 0.5, 0.18)
const LOG_WOOD := Color(0.58, 0.44, 0.33)
const LOG_HEIGHT := 2.8
## El tronco cae hacia +X (la orilla de la aldea) desde su base.
const LOG_FALL_AXIS := Vector3(0, 0, 1)

var id: StringName
var kind: StringName
var is_open := false
var interactable: Interactable

var _data: Dictionary
var _visual: Node3D
var _embers: Array[MeshInstance3D] = []
var _collision: CollisionShape3D
var _material: Material


## `material`: material de color de vértice del bosque (el que apaga la Penumbra).
func setup(gate_id: StringName, material: Material) -> void:
	id = gate_id
	_data = ForestLayout.SHORTCUTS[gate_id]
	kind = _data["kind"]
	_material = material


func _ready() -> void:
	var a: Vector2 = _data["barrier"][0]
	var b: Vector2 = _data["barrier"][1]
	var body := StaticBody3D.new()
	body.name = "Barrier"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	_collision = CollisionShape3D.new()
	var box := BoxShape3D.new()
	var width: float = ForestLayout.SHORTCUT_WIDTH[kind]
	box.size = Vector3(width, 2.4, a.distance_to(b) + width * 0.5)
	_collision.shape = box
	var mid := (a + b) * 0.5
	_collision.position = Vector3(mid.x, 1.2, mid.y)
	_collision.rotation.y = atan2(b.x - a.x, b.y - a.y)
	body.add_child(_collision)
	if kind == &"log":
		_build_log()
	else:
		_build_root(a, b)
	var lever: Vector2 = _data["lever"]
	interactable = Interactable.new()
	interactable.name = "Lever"
	interactable.prompt = "Empujar el tronco" if kind == &"log" else "Prender la raíz seca"
	interactable.radius = 2.3
	interactable.glint = true
	interactable.position = Vector3(lever.x, 0, lever.y)
	add_child(interactable)


func _process(delta: float) -> void:
	# Las brasas de la raíz laten un poco: dicen «esto arde».
	if not _embers.is_empty() and not is_open:
		var pulse := 0.85 + sin(Time.get_ticks_msec() * 0.004) * 0.15
		for ember in _embers:
			ember.scale = Vector3.ONE * 0.17 * pulse


## Abre el atajo (sin animación al cargar uno ya abierto).
func open(animated: bool) -> void:
	if is_open:
		return
	is_open = true
	interactable.enabled = false
	interactable.visible = false
	_collision.set_deferred(&"disabled", true)
	if kind == &"log":
		var target := Basis(LOG_FALL_AXIS, -PI * 0.5)
		if animated:
			Sfx.play(Sfx.UI_OPEN)
			var tween := create_tween()
			tween.tween_property(_visual, ^"basis", target, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tween.tween_callback(func() -> void:
				var cross: Vector2 = _data["cross"]
				CombatFX.shockwave(Vector3(cross.x, 0.1, cross.y), Color(0.75, 0.85, 1.0), 3.5, 0.5)
				CombatFX.burst(Vector3(cross.x, 0.3, cross.y), Color(0.8, 0.9, 1.0), 24, 4.0, 0.12, 0.7, -8.0, 80.0))
		else:
			_visual.basis = target
	else:
		if animated:
			Sfx.play(Sfx.UI_OPEN)
			var mid := _mid()
			CombatFX.burst(mid + Vector3(0, 0.8, 0), EMBER * 1.6, 30, 5.0, 0.15, 0.8, -4.0, 120.0)
			CombatFX.burst(mid + Vector3(0, 0.5, 0), Color(0.35, 0.33, 0.35), 18, 2.5, 0.25, 1.2, 1.5, 60.0)
			var tween := create_tween()
			tween.tween_property(_visual, ^"scale", Vector3(1, 0.05, 1), 0.7).set_trans(Tween.TRANS_SINE)
			tween.tween_callback(func() -> void: _visual.visible = false)
		else:
			_visual.visible = false
	if animated:
		opened.emit(id)


func _mid() -> Vector3:
	var a: Vector2 = _data["barrier"][0]
	var b: Vector2 = _data["barrier"][1]
	var mid := (a + b) * 0.5
	return Vector3(mid.x, 0, mid.y)


## Raíz seca: un tronco gris claro tumbado a lo largo de la barrera (más fino y pálido
## que las raíces vivas de la muralla), dos arcos que se hunden en el suelo a cada lado y
## brasas en las grietas de arriba.
func _build_root(a: Vector2, b: Vector2) -> void:
	_visual = Node3D.new()
	_visual.name = "Root"
	add_child(_visual)
	var length := a.distance_to(b)
	var along := Vector3(b.x - a.x, 0, b.y - a.y).normalized()
	var side := along.cross(Vector3.UP)
	var start := Vector3(a.x, 0, a.y)
	var lying := Basis(side, PI * 0.5)
	var parts := []
	parts.append([PropFactory.trunk(), Transform3D(lying * Basis.from_scale(Vector3(0.5, length + 0.4, 0.5)), start + along * length * 0.5 + Vector3(0, 0.48, 0)), DRY_ROOT])
	var k := 0
	for t: float in [0.2, 0.75]:
		var lean := 1.0 if k == 0 else -1.0
		var tilt := Basis(along, 0.95 * lean)
		parts.append([PropFactory.trunk(), Transform3D(tilt * Basis.from_scale(Vector3(0.24, 1.7, 0.24)), start + along * length * t + side * 0.55 * lean + Vector3(0, 0.45, 0)), DRY_ROOT_DARK])
		k += 1
	var mesh := MeshInstance3D.new()
	mesh.mesh = PropFactory.painted(parts)
	mesh.material_override = _material
	_visual.add_child(mesh)
	var ember_material := ToonMaterials.toon(EMBER, 0.1, false, EMBER, 1.8)
	var ember_mesh := SphereMesh.new()
	ember_mesh.radial_segments = 6
	ember_mesh.rings = 3
	for e in 5:
		var spot := MeshInstance3D.new()
		spot.mesh = ember_mesh
		spot.material_override = ember_material
		spot.scale = Vector3.ONE * 0.17
		spot.position = start + along * length * (0.12 + 0.19 * e) + side * (0.12 if e % 2 == 0 else -0.1) + Vector3(0, 0.86, 0)
		spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_visual.add_child(spot)
		_embers.append(spot)


## Tronco: un árbol muerto alto en la orilla del lado bueno; su pivote es la base, así que
## al girar cae de orilla a orilla.
func _build_log() -> void:
	var cross: Vector2 = _data["cross"]
	_visual = Node3D.new()
	_visual.name = "Log"
	_visual.position = Vector3(cross.x - 3.6, 0.0, cross.y)
	add_child(_visual)
	var parts := [
		[PropFactory.trunk(), Transform3D(Basis.from_scale(Vector3(0.48, 7.4, 0.48)), Vector3(0, 3.7, 0)), LOG_WOOD],
		[PropFactory.dead_tree(1), Transform3D(Basis.from_scale(Vector3(1.6, 1.4, 1.6)), Vector3(0, 4.2, 0)), Color.WHITE],
	]
	for t: float in [0.0, 2.1, 4.2]:
		parts.append([PropFactory.trunk(), Transform3D(Basis(Vector3.UP, t) * Basis(Vector3.RIGHT, 1.3) * Basis.from_scale(Vector3(0.18, 1.0, 0.18)), Vector3(cos(t) * 0.45, 0.2, sin(t) * 0.45)), LOG_WOOD.darkened(0.15)])
	var mesh := MeshInstance3D.new()
	mesh.mesh = PropFactory.painted(parts)
	mesh.material_override = _material
	_visual.add_child(mesh)
