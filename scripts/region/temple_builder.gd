class_name TempleBuilder
extends InteriorBuilder
## Templo del Bosque (región 1, docs/REGION1.md): tres pisos, uno por carga
## (`temple_floor`, lo fija main.gd antes de construir). Cada piso tiene su puzzle
## (RegionPuzzles) y una parte sellada en la esquina lejana que el puzzle abre:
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
## la lógica y los avisos a la historia los lleva RegionDirector.

const STONE_TEMPLE := Color(0.62, 0.64, 0.6)
const MOSS_TEMPLE := Color(0.42, 0.56, 0.36)
const FLAME := Color(1.6, 1.05, 0.45)
const LIGHT_BEAM := Color(1.6, 1.45, 0.9)
const SYMBOL_COLORS := {&"sun": Color(1.0, 0.8, 0.3), &"leaf": Color(0.4, 0.78, 0.35), &"stone": Color(0.62, 0.62, 0.66), &"drop": Color(0.4, 0.66, 1.0)}

var temple_floor := 1
## Escalera al piso de arriba (pisos 1 y 2).
var stairs_up: Interactable
var _stairs_arch: PortalArch
## Puerta de la parte sellada.
var _seal: Node3D
var _seal_shapes: Array[CollisionShape3D] = []
var seal_open := false
# Piso 1
var torches: Array[Interactable] = []
var _torch_flames: Array[MeshInstance3D] = []
var _torch_light: OmniLight3D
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
	half_size = RegionOne.TEMPLE_HALF
	_place = RegionOne.TEMPLE
	_floor = clampi(temple_floor, 1, RegionOne.TEMPLE_FLOORS)
	floor_colors = [Color(0.5, 0.52, 0.48), Color(0.56, 0.58, 0.53), Color(0.4, 0.48, 0.36), Color(0.3, 0.32, 0.3), Color(0.64, 0.64, 0.6), Color(0.7, 0.7, 0.65), Color(0.52, 0.53, 0.5)]
	wall_color = STONE_TEMPLE
	_begin(70 + _floor)
	_build_halls()
	if _floor == 1:
		_build_exit(RegionOne.TEMPLE_ARRIVAL + Vector3(1.8, 0, 1.8), "Salir al bosque", Color(0.55, 1.0, 0.6))
		_build_campfire(&"temple")
		_build_torches()
	else:
		_build_exit(RegionOne.TEMPLE_ARRIVAL + Vector3(1.8, 0, 1.8), "Bajar al piso %d" % (_floor - 1), Color(0.95, 0.85, 0.55))
	if _floor < RegionOne.TEMPLE_FLOORS:
		_build_stairs()
	if _floor == 2:
		_build_blocks()
	if _floor == 3:
		_build_beam()
		_build_altar()
	_build_seal()
	_build_decor()
	_batch.commit(self)
	_add_light(Vector3(8, 3.5, 8), Color(1.0, 0.82, 0.55), 0.7, 12.0)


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


## ¿Está el punto dentro de la parte sellada?
static func in_sealed_part(point: Vector3, floor_: int) -> bool:
	if floor_ == 3:
		return point.x < RegionOne.SEAL_LINE
	return point.x < RegionOne.SEAL_LINE and point.z < RegionOne.SEAL_LINE


# --- Salas -------------------------------------------------------------------------

func _build_halls() -> void:
	var line := RegionOne.SEAL_LINE
	var edge := half_size
	if _floor == 3:
		_low_wall(Vector3(line, 0, -edge), Vector3(line, 0, edge), [RegionOne.BEAM_DOOR], 2.8)
	else:
		_low_wall(Vector3(line, 0, -edge), Vector3(line, 0, line), [RegionOne.SEAL_DOOR], 2.8)
		_low_wall(Vector3(-edge, 0, line), Vector3(line, 0, line))
	# Columnas en los muros lejanos.
	for i in 7:
		var t := -edge + 2.0 + i * 4.6
		for at: Vector3 in [Vector3(t, 0, -edge + 0.6), Vector3(-edge + 0.6, 0, t)]:
			_put(PropFactory.prism_column(i % 3), at + Vector3(0, 2.2, 0), Vector3(0.6, 4.4, 0.6), _vary(STONE_TEMPLE, 0.03))
			_put(PropFactory.box(), at + Vector3(0, 4.5, 0), Vector3(0.9, 0.25, 0.9), _vary(STONE_TEMPLE.lightened(0.05), 0.03))
			_add_obstacle(at, 0.45)
			if _rng.randf() < 0.6:
				_put(PropFactory.trunk(), at + Vector3(0.35, 2.0, 0.35), Vector3(0.05, 3.2, 0.05), _vary(MOSS_TEMPLE, 0.05), 0.0, false, Vector3(0.1, 0, -0.1))


func _build_seal() -> void:
	var door := RegionOne.BEAM_DOOR if _floor == 3 else RegionOne.SEAL_DOOR
	_seal = Node3D.new()
	_seal.name = "Seal"
	_seal.position = door
	add_child(_seal)
	var roots := ToonMaterials.toon(Color(0.36, 0.3, 0.26), 0.3, true)
	for i in 5:
		var bar := MeshInstance3D.new()
		bar.mesh = PropFactory.trunk()
		bar.material_override = roots
		bar.scale = Vector3(0.14, 1.6, 0.14)
		bar.position = Vector3(0, 0.8, -1.1 + i * 0.55)
		bar.rotation.x = 0.25 if i % 2 == 0 else -0.25
		_seal.add_child(bar)
	var rune := MeshInstance3D.new()
	rune.mesh = PropFactory.crystal()
	rune.material_override = ToonMaterials.toon(Color(0.5, 1.0, 0.65), 0.4, false, Color(0.5, 1.0, 0.65), 0.6)
	rune.scale = Vector3(0.14, 0.24, 0.14)
	rune.position = Vector3(0.1, 1.7, 0)
	_seal.add_child(rune)
	_seal_shapes.append(_box_collider(door, Vector3(0.8, 3.0, 2.8)))


## El puzzle del piso está resuelto: se retiran las raíces de la puerta.
func open_seal(animated: bool = true) -> void:
	if seal_open:
		return
	seal_open = true
	for shape in _seal_shapes:
		shape.disabled = true
	if not animated:
		_seal.visible = false
		return
	CombatFX.burst(_seal.global_position + Vector3(0, 1.2, 0), Color(0.8, 1.6, 0.8), 24, 4.0, 0.12, 0.8, 0.0, 180.0)
	var tween := create_tween()
	tween.tween_property(_seal, "scale", Vector3(1, 0.02, 1), 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void: _seal.visible = false)


func _build_stairs() -> void:
	_stairs_arch = PortalArch.new()
	_stairs_arch.name = "Stairs"
	_stairs_arch.position = RegionOne.TEMPLE_STAIRS
	_stairs_arch.rotation.y = PI * 0.25
	add_child(_stairs_arch)
	_stairs_arch.setup("Subir al piso %d" % (_floor + 1), Color(0.95, 0.85, 0.55))
	stairs_up = _stairs_arch.interactable
	for k in 4:
		_put(PropFactory.box(), RegionOne.TEMPLE_STAIRS + Vector3(-1.2 - k * 0.4, 0.15 + k * 0.3, -1.2 - k * 0.4), Vector3(2.6, 0.3, 0.8), _vary(STONE_TEMPLE, 0.03), PI * 0.25)
	_add_obstacle(RegionOne.TEMPLE_STAIRS, 1.0)


## Escalera practicable (piso resuelto y, en el 2, con la llave).
func light_stairs(animated: bool = true) -> void:
	if _stairs_arch:
		_stairs_arch.light(animated)


# --- Piso 1: antorchas ---------------------------------------------------------------

func _build_torches() -> void:
	# Mural: losa en el muro oeste con los cuatro símbolos (de izquierda a derecha en
	# pantalla = de z mayor a menor) y escenas talladas debajo.
	var mural := RegionOne.MURAL
	_put(PropFactory.box(), mural + Vector3(-0.3, 1.5, 0), Vector3(0.4, 3.0, 5.2), _vary(STONE_TEMPLE.darkened(0.08), 0.02))
	_add_obstacle(mural + Vector3(-0.3, 0, 0), 0.6)
	_box_collider(mural + Vector3(-0.3, 0, 0), Vector3(0.6, 3.0, 5.2))
	var story: Array[StringName] = RegionPuzzles.TorchPuzzle.MURAL
	for i in story.size():
		var at := mural + Vector3(-0.05, 2.0, 1.8 - i * 1.2)
		_symbol(story[i], at, 0.55)
		if i < story.size() - 1:
			_put(PropFactory.cone(3), at + Vector3(0, -0.9, -0.6), Vector3(0.12, 0.25, 0.12), Color(0.85, 0.8, 0.65), 0.0, false, Vector3(PI * 0.5, 0, 0))
	var mural_marker := MinimapMarker.new()
	mural_marker.kind = MinimapMarker.Kind.POINT_OF_INTEREST
	mural_marker.pin_to_edge = false
	mural_marker.position = mural
	add_child(mural_marker)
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
	_torch_light.light_energy = 0.35 * count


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
	for plate in RegionPuzzles.BlockPuzzle.PLATES:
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
	reset_lever.prompt = "Devolver los bloques"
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
		var pressed := puzzle.block_at(RegionPuzzles.BlockPuzzle.PLATES[i]) >= 0
		_plate_marks[i].material_override = ToonMaterials.toon(Color(0.55, 1.0, 0.6), 0.4, false, Color(0.55, 1.0, 0.6), 0.8) if pressed else ToonMaterials.toon(Color(0.55, 0.5, 0.42), 0.3)
	if reset_lever:
		reset_lever.enabled = not puzzle.is_solved()


# --- Piso 3: luz ----------------------------------------------------------------------

static func beam_cell_center(cell: Vector2i) -> Vector3:
	var half := (RegionPuzzles.BeamPuzzle.SIZE.x - 1) * 0.5
	return RegionOne.BEAM_ORIGIN + Vector3((cell.x - half) * RegionOne.BEAM_CELL, 0, (cell.y - half) * RegionOne.BEAM_CELL)


func _build_beam() -> void:
	# Tragaluz: columna de luz sobre la celda de entrada y un sol tallado en el muro.
	var source := beam_cell_center(RegionPuzzles.BeamPuzzle.SOURCE)
	var shaft := MeshInstance3D.new()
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
	# Surcos de raíz: por dónde corría la luz (la pista; no dice cómo girar cada disco).
	var guide := RegionPuzzles.BeamPuzzle.new()
	guide.turns = [0, 1, 1, 0]
	var cells := guide.path()
	for i in cells.size() - 1:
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
	for i in int(40 * decor_density):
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
## caídas sí estorban: llevan obstáculo para no atravesarlas.
func _build_ruins() -> void:
	var tries := int(70 * decor_density)
	var fallen := 0
	for i in tries:
		var at := Vector3(_rng.randf_range(-half_size + 2.0, half_size - 2.0), 0, _rng.randf_range(-half_size + 2.0, half_size - 2.0))
		if _busy(at) or not is_free(at, 1.6) or at.distance_to(RegionOne.TEMPLE_ARRIVAL) < 3.5:
			continue
		var roll := _rng.randf()
		if roll < 0.12 and fallen < 4:
			fallen += 1
			var yaw := _rng.randf() * TAU
			_put(PropFactory.prism_column(_rng.randi() % 3), at + Vector3(0, 0.32, 0), Vector3(0.55, 2.6, 0.55), _vary(STONE_TEMPLE.darkened(0.08), 0.04), yaw, true, Vector3(PI * 0.5, 0, 0))
			_add_obstacle(at, 0.7, 0.8)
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
	if _floor == 2 and Rect2(-3.5, -3.5, 13.0, 13.0).has_point(Vector2(at.x, at.z)):
		return true
	if _floor == 3 and Rect2(-3.5, -4.0, 14.0, 12.0).has_point(Vector2(at.x, at.z)):
		return true
	if absf(at.x - RegionOne.SEAL_LINE) < 1.4 or (_floor != 3 and absf(at.z - RegionOne.SEAL_LINE) < 1.4):
		return true
	for table: Dictionary in [RegionOne.SHARDS, RegionOne.CHESTS]:
		for id: StringName in RegionOne.here(table, RegionOne.TEMPLE, _floor):
			if Vector2(at.x - table[id][2].x, at.z - table[id][2].z).length() < 1.8:
				return true
	return false
