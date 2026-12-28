class_name TempleDoor
extends Node3D
## Puerta entre dos salas del templo (v0.55.0, TempleLayout.DOORS). Todas tienen dos
## pilares a los lados del hueco; además, según el tipo:
##   &"lock": portón de tablas con bandas de hierro y un candado dorado grande (llave
##            pequeña). Al abrirse salta el candado y el portón se hunde.
##   &"boss": losa oscura con el contorno dorado, astas de brasa y un candado rojo (llave
##            grande).
##   &"seal": raíces cruzadas con una runa verde (las retira el puzzle de su sala).
##   &"open": sólo el hueco.
##   v0.56.0, pasos del Cántaro de savia (`grow` los abre; la raíz sale de su semillero):
##   &"pit": sima ante el hueco → puente de tres raíces con travesaños.
##   &"ledge": muro derrumbado → una raíz en arco por la que se trepa (`climb`).
##   &"stone": roca que tapa el hueco → la raíz la empuja a un lado.
##   &"grate": reja de hierro → las raíces trepan por los pilares y la levantan.
##   v0.59.0, fuera del templo (SapSpots; `outdoor`: sin pilares, hueco de
##   SapSpots.OUTDOOR_GAP entre las rocas o raíces del bosque):
##   &"river": el río (sin portón; la barrera va a lo largo del agua) → puente de raíces.
##   &"shaft": sima redonda en el suelo de la cueva → una raíz baja por ella (`climb`).
## Cualquiera puede cerrarse con **barrotes** de piedra que suben del suelo mientras dura
## una sala de reto o la pelea con un jefe (`set_barred`).
## Mira a lo largo de su X local; el TempleBuilder la gira según el muro.

const STONE := Color(0.62, 0.64, 0.6)
const WOOD := Color(0.56, 0.4, 0.27)
const IRON := Color(0.32, 0.32, 0.36)
const GOLD := Color(1.0, 0.78, 0.3)
const BOSS_STONE := Color(0.3, 0.27, 0.3)
const EMBER := Color(1.0, 0.45, 0.2)
const ROOT := Color(0.36, 0.3, 0.26)
const RUNE := Color(0.5, 1.0, 0.65)
const WIDTH := 2.8
## Ancho de lo macizo a cada lado del hueco (los pilares del marco), hasta el muro.
const JAMB := 0.6

var id: StringName
var kind: StringName = &"open"
var is_open := false
var barred := false
var interactable: Interactable

## Semillero de su raíz (posición global) y la raíz crecida.
var seed_point := Vector3.INF
## Paso del cántaro fuera del templo (SapSpots): sin pilares y más ancho.
var outdoor := false
## v0.60.0: se abre subiendo el portón (la reja de la alberca, que levanta el agua del
## canal; SideQuests), sin raíz aunque sea de un tipo del cántaro.
var lift := false
var climb: Interactable
var _root: Node3D
var _gate: Node3D
var _bars: Node3D
var _body: StaticBody3D
var _gate_shape: CollisionShape3D
var _bar_shape: CollisionShape3D


func setup(door_id: StringName, door_kind: StringName, seed_at: Vector3 = Vector3.INF, outside: bool = false) -> void:
	id = door_id
	kind = door_kind
	is_open = kind == &"open"
	seed_point = seed_at
	outdoor = outside or kind in TempleLayout.OUTDOOR_SAP_KINDS


## ¿Se abre con el Cántaro de savia?
func is_sap() -> bool:
	return kind in TempleLayout.SAP_KINDS or kind in TempleLayout.OUTDOOR_SAP_KINDS


const PIT_SIZE := Vector3(3.4, 3.0, 7.2)
## Sima redonda de la cueva (&"shaft") y largo del puente de raíces sobre el río.
const SHAFT_RADIUS := 1.5
const RIVER_SPAN := 7.6
static var _void_material: Material


## Mallas por tipo, compartidas entre todas las puertas (tres por puerta: marco, portón y
## barrotes; un solo material de color por vértice).
static var _meshes: Dictionary = {}
const PILLAR := 0.42


func _ready() -> void:
	_body = StaticBody3D.new()
	_body.collision_layer = 1
	_body.collision_mask = 0
	add_child(_body)
	var size := PIT_SIZE if kind == &"pit" else Vector3(WIDTH, 3.0, 1.6 if kind in [&"ledge", &"stone"] else 0.8)
	match kind:
		&"river":
			size = Vector3(SapSpots.RIVER_BARRIER, 3.0, 1.2)
		&"shaft":
			size = Vector3(SHAFT_RADIUS * 2.0, 3.0, SHAFT_RADIUS * 2.0)
		&"fell":
			# Tapa la salida de lo alto hacia el barranco (arriba, donde se anda).
			size = Vector3(FELL_GAP, 5.4, 1.6)
		_:
			if outdoor and kind != &"pit":
				size.x = SapSpots.OUTDOOR_GAP
	_gate_shape = _shape(size)
	# Fuera, el hueco es más ancho: los barrotes también (el círculo de la Penumbra).
	var bar_width := SapSpots.OUTDOOR_GAP if outdoor else WIDTH
	_bar_shape = _shape(Vector3(bar_width, 3.0, 0.8))
	_bar_shape.disabled = true
	_gate_shape.disabled = is_open
	# v1.0: los pilares del marco son macizos. Entre el portón o los barrotes (WIDTH) y el
	# muro (hueco de TempleBuilder.DOOR_GAP) quedaba una ranura de medio metro, justo donde
	# se dibuja el pilar: el héroe, empujado dentro en plena pelea, ya no salía (AUDIT §50).
	if not outdoor:
		for side: float in [-1.0, 1.0]:
			var jamb := _shape(Vector3(JAMB, 3.0, 0.8))
			jamb.position.x = side * (WIDTH + JAMB) * 0.5
	var material := ToonMaterials.vertex_colored(0.3, true)
	if not outdoor:
		_add_mesh(self, _mesh_for(&"frame"), material)
	_gate = Node3D.new()
	_gate.name = "Gate"
	add_child(_gate)
	if kind not in [&"open", &"river"]:
		_add_mesh(_gate, _mesh_for(kind), material)
	if kind == &"fell":
		# El árbol seco de pie al borde de lo alto: el nodo gira por su pie al caer.
		_gate.position = FELL_BASE
	if outdoor and kind in [&"ledge", &"stone"]:
		# Más ancho, como el hueco entre las rocas del bosque.
		_gate.scale = Vector3(1.4, 1.15, 1.2)
	elif outdoor and kind == &"grate":
		_gate.scale = Vector3(SapSpots.OUTDOOR_GAP / WIDTH, 1.1, 1.0)
	if kind == &"pit" or kind == &"shaft":
		if _void_material == null:
			_void_material = ToonMaterials.unshaded(Color(0.04, 0.03, 0.07))
		var hole := MeshInstance3D.new()
		if kind == &"shaft":
			var disc := CylinderMesh.new()
			disc.top_radius = SHAFT_RADIUS - 0.25
			disc.bottom_radius = SHAFT_RADIUS - 0.25
			disc.height = 0.04
			disc.radial_segments = 14
			hole.mesh = disc
		else:
			var plane := BoxMesh.new()
			plane.size = Vector3(PIT_SIZE.x - 0.3, 0.04, PIT_SIZE.z - 0.3)
			hole.mesh = plane
		hole.material_override = _void_material
		hole.position.y = 0.02
		hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_gate.add_child(hole)
	_bars = Node3D.new()
	_bars.name = "Bars"
	_bars.position = Vector3(0, -2.4, 0)
	_bars.visible = false
	add_child(_bars)
	_add_mesh(_bars, _mesh_for(&"bars"), material)
	_bars.scale.x = bar_width / WIDTH
	if kind == &"lock" or kind == &"boss":
		interactable = Interactable.new()
		interactable.name = "Lock"
		interactable.prompt = "Abrir con una llave pequeña" if kind == &"lock" else "Abrir con la llave grande"
		interactable.radius = 2.4
		interactable.glint = true
		interactable.glint_radius = 0.6
		add_child(interactable)
	if is_open:
		_gate.visible = false


func _shape(size: Vector3) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = Vector3(0, size.y * 0.5, 0)
	_body.add_child(shape)
	return shape


func _add_mesh(parent: Node3D, mesh: Mesh, material: Material) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)


static func _mesh_for(part: StringName) -> Mesh:
	if not _meshes.has(part):
		var parts: Array = []
		match part:
			&"frame":
				_frame(parts)
			&"lock":
				_lock(parts)
			&"boss":
				_boss(parts)
			&"seal":
				_seal(parts)
			&"bars":
				_bar_parts(parts)
			&"pit":
				_pit(parts)
			&"ledge":
				_ledge(parts)
			&"stone":
				_stone(parts)
			&"grate":
				_grate(parts)
			&"shaft":
				_shaft(parts)
			&"fell":
				_fell_tree(parts)
		_meshes[part] = PropFactory.painted(parts)
	return _meshes[part]


static func _at(mesh: Mesh, at: Vector3, size: Vector3, color: Color, rotation_: Vector3 = Vector3.ZERO) -> Array:
	return [mesh, Transform3D(Basis.from_euler(rotation_) * Basis.from_scale(size), at), color]


## Dos pilares con su capitel a los lados del hueco.
static func _frame(parts: Array) -> void:
	for side: float in [-1.0, 1.0]:
		var x := side * (WIDTH * 0.5 + PILLAR * 0.8)
		parts.append(_at(PropFactory.prism_column(1), Vector3(x, 1.15, 0), Vector3(PILLAR, 2.3, PILLAR), STONE))
		parts.append(_at(PropFactory.box(), Vector3(x, 2.38, 0), Vector3(PILLAR * 2.3, 0.2, PILLAR * 2.3), STONE.lightened(0.1)))


## Portón de tres tablas, dos bandas de hierro y un candado a cada lado.
static func _lock(parts: Array) -> void:
	for k in 3:
		parts.append(_at(PropFactory.box(), Vector3(-0.9 + k * 0.9, 1.05, 0), Vector3(0.86, 2.1 - (k % 2) * 0.12, 0.22), WOOD.darkened(0.08 * (k % 2))))
	for y: float in [0.5, 1.6]:
		parts.append(_at(PropFactory.box(), Vector3(0, y, 0), Vector3(WIDTH - 0.1, 0.14, 0.26), IRON))
	for face: float in [-1.0, 1.0]:
		_padlock(parts, Vector3(0, 1.05, face * 0.2), GOLD, 1.0)


## Candado: cuerpo de color, arco de hierro y ojo de cerradura.
static func _padlock(parts: Array, at: Vector3, color: Color, size: float) -> void:
	parts.append(_at(PropFactory.box(), at, Vector3(0.56, 0.48, 0.16) * size, color))
	for side: float in [-1.0, 1.0]:
		parts.append(_at(PropFactory.box(), at + Vector3(side * 0.17, 0.33, 0) * size, Vector3(0.08, 0.28, 0.08) * size, IRON))
	parts.append(_at(PropFactory.box(), at + Vector3(0, 0.47, 0) * size, Vector3(0.42, 0.08, 0.08) * size, IRON))
	parts.append(_at(PropFactory.box(), at + Vector3(0, -0.04, signf(at.z) * 0.09) * size, Vector3(0.09, 0.18, 0.02) * size, Color(0.12, 0.08, 0.06)))


## Puerta del jefe: losa oscura con marco dorado, astas de brasa y un candado rojo.
static func _boss(parts: Array) -> void:
	parts.append(_at(PropFactory.box(), Vector3(0, 1.3, 0), Vector3(WIDTH, 2.6, 0.32), BOSS_STONE))
	for y: float in [0.08, 2.55]:
		parts.append(_at(PropFactory.box(), Vector3(0, y, 0), Vector3(WIDTH + 0.05, 0.12, 0.38), GOLD))
	for side: float in [-1.0, 1.0]:
		parts.append(_at(PropFactory.box(), Vector3(side * (WIDTH * 0.5 - 0.05), 1.3, 0), Vector3(0.12, 2.5, 0.38), GOLD))
		for face: float in [-1.0, 1.0]:
			# Asta: un tallo que sale del candado hacia arriba y afuera, con dos puntas.
			var base := Vector3(side * 0.3, 1.45, face * 0.18)
			parts.append(_at(PropFactory.box(), base + Vector3(side * 0.32, 0.38, 0), Vector3(0.1, 0.9, 0.06), EMBER, Vector3(0, 0, -side * 0.75)))
			parts.append(_at(PropFactory.box(), base + Vector3(side * 0.32, 0.62, 0), Vector3(0.08, 0.42, 0.06), EMBER, Vector3(0, 0, side * 0.2)))
			parts.append(_at(PropFactory.box(), base + Vector3(side * 0.62, 0.86, 0), Vector3(0.08, 0.38, 0.06), EMBER, Vector3(0, 0, -side * 0.15)))
	for face: float in [-1.0, 1.0]:
		_padlock(parts, Vector3(0, 1.0, face * 0.26), Color(0.85, 0.25, 0.2), 1.25)


## Sello del puzzle: raíces cruzadas con una runa verde.
static func _seal(parts: Array) -> void:
	for i in 5:
		parts.append(_at(PropFactory.trunk(), Vector3(-1.1 + i * 0.55, 0.8, 0), Vector3(0.14, 1.6, 0.14), ROOT, Vector3(0, 0, 0.25 if i % 2 == 0 else -0.25)))
	parts.append(_at(PropFactory.crystal(), Vector3(0, 1.7, 0.1), Vector3(0.18, 0.3, 0.18), RUNE))


## Borde de la sima: losas rotas alrededor del hueco negro.
static func _pit(parts: Array) -> void:
	var ball := SapRoots.leaf()
	for k in 9:
		var t := float(k) / 8.0
		var z := lerpf(-PIT_SIZE.z * 0.5, PIT_SIZE.z * 0.5, t)
		for side: float in [-1.0, 1.0]:
			parts.append(_at(ball, Vector3(side * (PIT_SIZE.x * 0.5 - 0.05), 0.05, z), Vector3(0.3, 0.13, 0.5) * (1.0 + 0.2 * ((k + int(side)) % 3)), STONE.darkened(0.1 + 0.06 * (k % 2))))
	for side: float in [-1.0, 1.0]:
		for k in 3:
			parts.append(_at(ball, Vector3(-1.1 + k * 1.1, 0.05, side * (PIT_SIZE.z * 0.5 - 0.05)), Vector3(0.6, 0.13, 0.3), STONE.darkened(0.12)))


## Sima redonda: un corro de piedras rotas y un tocón de raíz seca asomando.
static func _shaft(parts: Array) -> void:
	var ball := SapRoots.leaf()
	for k in 11:
		var angle := TAU * k / 11.0
		var size := 1.0 + 0.25 * (k % 3)
		parts.append(_at(ball, Vector3(cos(angle), 0.0, sin(angle)) * (SHAFT_RADIUS - 0.05) + Vector3(0, 0.05, 0), Vector3(0.42, 0.16, 0.3) * size, STONE.darkened(0.25 + 0.06 * (k % 2)), Vector3(0, -angle, 0)))
	# Raíz seca que cuelga por el borde (la que la savia despierta).
	parts.append(_at(PropFactory.trunk(), Vector3(-0.9, 0.05, -0.9), Vector3(0.16, 1.3, 0.16), ROOT.lightened(0.1), Vector3(1.1, 0.8, 0)))


## v1.0 (&"fell"): pie del árbol seco (local: Z hacia el otro lado), cuánto mide y lo que
## tapa de ancho la salida de lo alto mientras sigue de pie.
const FELL_BASE := Vector3(0.0, 2.4, -1.6)
const FELL_LENGTH := 6.2
const FELL_GAP := 2.4
const DEADWOOD := Color(0.5, 0.45, 0.4)


## Árbol seco y alto, sin hojas, con dos ramas rotas y el pie de raíces (su pie en el origen).
static func _fell_tree(parts: Array) -> void:
	var points := [Vector3(0, 0, 0), Vector3(0.06, 2.2, 0.02), Vector3(-0.05, 4.4, -0.04), Vector3(0.04, FELL_LENGTH, 0.0)]
	var widths := [0.36, 0.3, 0.22, 0.13]
	for i in points.size() - 1:
		var limb := PropFactory._limb(points[i], points[i + 1], widths[i], widths[i + 1], 7)
		parts.append([limb[0], limb[1], DEADWOOD.darkened(0.04 * i)])
	for branch: Array in [[Vector3(0.05, 3.1, 0), Vector3(0.95, 4.0, 0.1)], [Vector3(-0.03, 4.0, 0), Vector3(-0.8, 4.9, -0.1)], [Vector3(0.0, 5.0, 0), Vector3(0.45, 5.7, 0.05)]]:
		var limb := PropFactory._limb(branch[0], branch[1], 0.09, 0.04, 5)
		parts.append([limb[0], limb[1], DEADWOOD])
	for k in 4:
		var angle := TAU * k / 4.0 + 0.4
		var out := Vector3(cos(angle), 0, sin(angle))
		var limb := PropFactory._limb(out * 0.15 + Vector3(0, 0.5, 0), out * 0.75 + Vector3(0, -0.05, 0), 0.16, 0.06, 5)
		parts.append([limb[0], limb[1], DEADWOOD.darkened(0.1)])
	# Hongos de repisa en el tronco (se ve que está muerto y blando).
	for shelf: Array in [[Vector3(0.28, 1.4, 0.0), 0.0], [Vector3(-0.22, 2.6, 0.12), PI], [Vector3(0.18, 3.5, -0.12), 0.3]]:
		parts.append(_at(PropFactory.box(), shelf[0], Vector3(0.3, 0.05, 0.24), Color(0.86, 0.72, 0.5), Vector3(0, shelf[1], 0)))


## Muro derrumbado: bloques caídos que tapan el hueco hasta media altura de un pilar.
static func _ledge(parts: Array) -> void:
	var blocks := [
		[Vector3(-0.8, 0.45, 0.2), Vector3(1.3, 0.9, 1.2), 0.1], [Vector3(0.7, 0.4, -0.15), Vector3(1.4, 0.8, 1.3), -0.15],
		[Vector3(-0.1, 1.15, 0.0), Vector3(1.6, 0.7, 1.1), 0.25], [Vector3(0.9, 1.1, 0.25), Vector3(0.9, 0.6, 0.8), -0.3],
		[Vector3(-0.9, 1.3, -0.2), Vector3(0.8, 0.7, 0.9), 0.4], [Vector3(0.2, 1.8, 0.1), Vector3(1.1, 0.5, 0.8), -0.2],
		[Vector3(0.0, 0.15, 0.9), Vector3(0.7, 0.3, 0.6), 0.6], [Vector3(-0.5, 0.12, -0.95), Vector3(0.6, 0.25, 0.5), -0.5],
	]
	for i in blocks.size():
		var block: Array = blocks[i]
		parts.append(_at(PropFactory.box(), block[0], block[1], STONE.darkened(0.05 * (i % 3)), Vector3(0, block[2], block[2] * 0.3)))


## Roca redonda que tapa el hueco.
static func _stone(parts: Array) -> void:
	parts.append(_at(SapJugModel._ball(), Vector3(0, 1.05, 0), Vector3(1.35, 1.1, 1.15), STONE.darkened(0.12)))
	parts.append(_at(SapJugModel._ball(), Vector3(0.5, 1.6, 0.3), Vector3(0.5, 0.35, 0.45), Color(0.4, 0.55, 0.32)))
	parts.append(_at(SapJugModel._ball(), Vector3(-0.6, 0.4, -0.5), Vector3(0.45, 0.3, 0.4), Color(0.4, 0.55, 0.32)))


## Reja de hierro con una cruceta.
static func _grate(parts: Array) -> void:
	for i in 7:
		parts.append(_at(PropFactory.box(), Vector3(-1.2 + i * 0.4, 1.15, 0), Vector3(0.09, 2.3, 0.09), IRON))
	for y: float in [0.35, 1.25, 2.2]:
		parts.append(_at(PropFactory.box(), Vector3(0, y, 0), Vector3(WIDTH - 0.1, 0.1, 0.12), IRON.lightened(0.08)))


## Barrotes de piedra (salas de reto y de jefe): escondidos bajo el suelo.
static func _bar_parts(parts: Array) -> void:
	# Una fila a cada lado del hueco: delante del portón o de las raíces, se ven igual.
	for face: float in [-1.0, 1.0]:
		for i in 5:
			parts.append(_at(PropFactory.box(), Vector3(-1.1 + i * 0.55, 1.1, face * 0.42), Vector3(0.2, 2.2, 0.2), STONE.darkened(0.2)))
		parts.append(_at(PropFactory.box(), Vector3(0, 2.15, face * 0.42), Vector3(WIDTH, 0.16, 0.26), STONE.darkened(0.3)))


## Abre la puerta (sin animación al cargar una ya abierta).
func open(animated: bool) -> void:
	if is_open:
		return
	if is_sap() and not lift:
		grow(animated)
		return
	is_open = true
	_gate_shape.set_deferred(&"disabled", true)
	if interactable:
		interactable.enabled = false
		interactable.visible = false
	if lift:
		# Como un rastrillo: sube y se queda arriba, a la vista.
		if animated:
			Sfx.play(Sfx.UI_OPEN)
			create_tween().tween_property(_gate, ^"position:y", 2.5, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		else:
			_gate.position.y = 2.5
		return
	if not animated:
		_gate.visible = false
		return
	Sfx.play(Sfx.UI_OPEN)
	var color := RUNE if kind == &"seal" else GOLD
	CombatFX.burst(global_position + Vector3(0, 1.2, 0), Color(color.r * 1.5, color.g * 1.5, color.b * 1.5), 22, 4.0, 0.12, 0.8, 0.0, 180.0)
	var tween := create_tween()
	if kind == &"seal":
		tween.tween_property(_gate, ^"scale", Vector3(1, 0.02, 1), 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	else:
		tween.tween_property(_gate, ^"position:y", -2.7, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void: _gate.visible = false)


## Barrotes arriba (reto o jefe) o abajo.
func set_barred(on: bool, animated: bool = true) -> void:
	if barred == on:
		return
	barred = on
	_bar_shape.set_deferred(&"disabled", not on)
	_bars.visible = true
	var target := 0.0 if on else -2.4
	if not animated:
		_bars.position.y = target
		_bars.visible = on
		return
	if on:
		CombatFX.burst(global_position + Vector3(0, 0.3, 0), Color(0.75, 0.72, 0.68), 12, 2.5, 0.12, 0.5, -3.0, 90.0)
	var tween := create_tween()
	tween.tween_property(_bars, ^"position:y", target, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if not on:
		tween.tween_callback(func() -> void: _bars.visible = false)




# --- Pasos del Cántaro de savia (v0.56.0) ----------------------------------------------

## Lado (±1 en Z local) del semillero: de ahí sale la raíz.
func _seed_side() -> float:
	if seed_point == Vector3.INF or not is_inside_tree():
		return 1.0
	return 1.0 if to_local(seed_point).z >= 0.0 else -1.0


func _seed_local() -> Vector3:
	if seed_point == Vector3.INF or not is_inside_tree():
		return Vector3(0, 0, 4.0)
	var local := to_local(seed_point)
	# Un semillero de otro piso (TempleLayout.cross_floor) llega con altura: la raíz baja del techo.
	return Vector3(local.x, maxf(0.15, local.y), local.z)


## La raíz del semillero crece y abre el paso.
func grow(animated: bool) -> void:
	if is_open or not is_sap():
		return
	is_open = true
	var side := _seed_side()
	var start := _seed_local()
	var parts: Array = []
	match kind:
		&"pit", &"river":
			var span := PIT_SIZE.z if kind == &"pit" else RIVER_SPAN
			var near := Vector3(0, 0.15, side * (span * 0.5 + 0.2))
			parts.append_array(SapRoots.vine(SapRoots.arc(start, near, 0.25, 5), 0.16, 0.14))
			for x: float in [-0.6, 0.0, 0.6]:
				parts.append_array(SapRoots.vine(SapRoots.arc(Vector3(x, 0.12, near.z), Vector3(x, 0.12, -near.z), 0.25 if kind == &"pit" else 0.45, 8, 0.05), 0.13, 0.11, SapRoots.ROOT_LIVE, 3))
			var planks := 8 if kind == &"pit" else 10
			for k in planks:
				var z := -span * 0.5 + 0.5 + k * (span - 1.0) / (planks - 1)
				var lift := sin(PI * (z / span + 0.5)) * (0.25 if kind == &"pit" else 0.45)
				parts.append([PropFactory.box(), Transform3D(Basis.from_scale(Vector3(1.6, 0.07, 0.24)), Vector3(0, 0.22 + lift, z)), SapRoots.ROOT])
		&"shaft":
			# La raíz sale del semillero, se asoma al borde y baja por la sima enroscándose.
			var lip := Vector3(0.0, 0.1, SHAFT_RADIUS * 0.8) if start.z >= 0.0 else Vector3(0.0, 0.1, -SHAFT_RADIUS * 0.8)
			parts.append_array(SapRoots.vine(SapRoots.arc(start, lip, 0.3, 5), 0.2, 0.17))
			var spiral: Array = [lip]
			for k in 9:
				var angle := k * 0.8 + (0.0 if lip.z > 0.0 else PI) + PI * 0.5
				spiral.append(Vector3(cos(angle) * 0.75, -0.25 - k * 0.3, sin(angle) * 0.75))
			parts.append_array(SapRoots.vine(spiral, 0.17, 0.1, SapRoots.ROOT_LIVE, 3))
			for k in 4:
				var angle := TAU * k / 4.0 + 0.5
				parts.append([SapRoots.leaf(), Transform3D(Basis(Vector3.UP, angle).scaled(Vector3(0.22, 0.06, 0.12)), Vector3(cos(angle) * 0.9, 0.12, sin(angle) * 0.9)), SapRoots.LEAF])
		&"ledge":
			var foot := Vector3(0.3, 0.1, side * 1.4)
			parts.append_array(SapRoots.vine(SapRoots.arc(start, foot, 0.2, 4), 0.18, 0.16))
			parts.append_array(SapRoots.vine(climb_points(side), 0.17, 0.12))
			parts.append_array(SapRoots.vine(SapRoots.arc(Vector3(-0.4, 0.1, side * 1.3), Vector3(-0.4, 0.1, -side * 1.6), 2.3, 9, 0.12), 0.09, 0.06))
		&"fell":
			# La raíz corre por lo alto hasta el pie del árbol y se le enrosca: lo empuja.
			var foot := FELL_BASE + Vector3(0.0, 0.05, -0.5)
			parts.append_array(SapRoots.vine(SapRoots.arc(start, foot, 0.25, 6), 0.2, 0.17))
			var spiral: Array = [foot]
			for k in 7:
				var angle := k * 1.1
				spiral.append(FELL_BASE + Vector3(cos(angle) * 0.42, 0.15 + k * 0.28, sin(angle) * 0.42))
			parts.append_array(SapRoots.vine(spiral, 0.13, 0.07, SapRoots.ROOT_LIVE, 3))
		&"stone":
			parts.append_array(SapRoots.vine(SapRoots.arc(start, Vector3(0, 0.45, side * 0.2), 0.3, 6), 0.24, 0.16))
			parts.append_array(SapRoots.vine(SapRoots.arc(start + Vector3(0.4, 0, 0), Vector3(0.6, 0.2, side * 0.6), 0.5, 5), 0.11, 0.07))
		&"grate":
			for x: float in [-1.0, 1.0]:
				var pillar := Vector3(x * (WIDTH * 0.5 + PILLAR * 0.8), 0, 0)
				var base := pillar + Vector3(0, 0.1, side * 0.6)
				parts.append_array(SapRoots.vine(SapRoots.arc(start, base, 0.2, 4), 0.13, 0.11))
				var spiral: Array = [base]
				for k in 10:
					var angle := k * 0.9 + (0.0 if x > 0 else PI)
					spiral.append(pillar + Vector3(cos(angle) * 0.5, 0.2 + k * 0.24, sin(angle) * 0.5))
				spiral.append(Vector3(x * 0.6, 2.55, 0))
				parts.append_array(SapRoots.vine(spiral, 0.11, 0.07, SapRoots.ROOT_LIVE, 3))
	# Las raíces salen de su semillero: el nodo está en él y crece desde ahí.
	for part: Array in parts:
		var xform: Transform3D = part[1]
		part[1] = Transform3D(xform.basis, xform.origin - start)
	_root = Node3D.new()
	_root.name = "Root"
	_root.position = start
	add_child(_root)
	_add_mesh(_root, PropFactory.painted(parts), ToonMaterials.vertex_colored(0.3, true))
	_gate_shape.set_deferred(&"disabled", kind not in [&"ledge", &"shaft", &"fell"])
	if kind == &"ledge" or kind == &"shaft":
		climb = Interactable.new()
		climb.name = "Climb"
		climb.prompt = "Trepar por la raíz" if kind == &"ledge" else "Bajar por la raíz"
		climb.radius = 2.9
		climb.glint = true
		climb.glint_radius = 0.6
		climb.position = Vector3(0, 0, 0)
		add_child(climb)
	if not animated:
		_finish_growth(side, false)
		return
	Sfx.play(Sfx.LEAVES)
	_root.scale = Vector3.ONE * 0.05
	var tween := create_tween()
	tween.tween_property(_root, ^"scale", Vector3.ONE, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_finish_growth.bind(side, true))
	CombatFX.burst(to_global(start) + Vector3(0, 0.4, 0), Color(0.7, 1.5, 0.75), 18, 3.5, 0.1, 0.8, -3.0, 160.0)


## Lo que hace la raíz al terminar de crecer: aparta la roca, levanta la reja.
func _finish_growth(side: float, animated: bool) -> void:
	match kind:
		&"fell":
			# Cae hacia el otro lado y queda tumbado, hundido en la roca lo justo para andar
			# por encima (el puente lo pone Ground en cuanto toca).
			var lying := Vector3(PI * 0.5, 0, 0)
			var rest := FELL_BASE - Vector3(0, 0.2, 0)
			if animated:
				var tween := create_tween()
				tween.tween_property(_gate, ^"rotation", Vector3(-0.08, 0, 0), 0.35).set_trans(Tween.TRANS_SINE)
				tween.tween_property(_gate, ^"rotation", lying, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				tween.parallel().tween_property(_gate, ^"position", rest, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				tween.tween_callback(func() -> void:
					Sfx.play(Sfx.UI_OPEN)
					var far := to_global(Vector3(0, FELL_BASE.y, FELL_BASE.z + FELL_LENGTH * 0.8))
					CombatFX.shockwave(far, Color(0.85, 0.8, 0.7), 3.0, 0.5)
					CombatFX.burst(far + Vector3(0, 0.3, 0), Color(0.8, 0.72, 0.6), 26, 4.0, 0.14, 0.8, -6.0, 90.0)
					_lay_bridge())
				tween.tween_property(_gate, ^"rotation", lying - Vector3(0.05, 0, 0), 0.12)
				tween.tween_property(_gate, ^"rotation", lying, 0.18)
			else:
				_gate.rotation = lying
				_gate.position = rest
				_lay_bridge()
		&"stone":
			var target := Vector3(1.9, 0, -side * 2.6)
			if animated:
				var tween := create_tween()
				tween.tween_property(_gate, ^"position", target, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				tween.parallel().tween_property(_gate, ^"rotation:x", -side * 1.6, 0.7)
				CombatFX.burst(global_position + Vector3(0, 0.4, 0), Color(0.75, 0.7, 0.6), 14, 3.0, 0.12, 0.6, -4.0, 80.0)
			else:
				_gate.position = target
				_gate.rotation.x = -side * 1.6
		&"grate":
			if animated:
				create_tween().tween_property(_gate, ^"position:y", 2.25, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			else:
				_gate.position.y = 2.25


## El tronco caído hace de suelo entre lo alto y la Peña (ForestLayout.dawn_bridge).
var _bridge_laid := false


func _lay_bridge() -> void:
	if _bridge_laid:
		return
	_bridge_laid = true
	var holder := Node3D.new()
	holder.name = "Bridge"
	holder.top_level = true
	add_child(holder)
	holder.global_transform = Transform3D.IDENTITY
	var bridge := ForestLayout.dawn_bridge()
	TerraceBuilder._build_colliders(holder, bridge)
	Ground.add(bridge)
	_gate_shape.set_deferred(&"disabled", true)


## Puntos (locales) de la raíz por la que se trepa el muro, desde el lado `side`.
func climb_points(side: float) -> Array:
	return SapRoots.arc(Vector3(0.3, 0.1, side * 1.4), Vector3(0.3, 0.1, -side * 1.7), 2.6, 10, 0.06)


## Camino global para trepar desde donde está `from` hasta el otro lado.
func climb_path(from: Vector3) -> Array[Vector3]:
	var side := 1.0 if to_local(from).z >= 0.0 else -1.0
	var path: Array[Vector3] = []
	for point: Vector3 in climb_points(side):
		path.append(to_global(point))
	path.append(to_global(Vector3(0.3, 0, -side * 3.0)))
	return path
