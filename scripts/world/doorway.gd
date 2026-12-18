class_name Doorway
extends PortalArch
## Entradas, salidas y escaleras de la región 1 (v0.78.0). Antes todas eran el arco de los
## portales de viaje con un disco de luz en medio: un marco plano que no se leía como
## puerta ni como escalera. Ahora cada una tiene volumen y profundidad:
##   - &"temple_gate": la puerta del templo en el bosque, honda, con jambas, dintel,
##     capas de oscuridad hacia dentro y la gema de la hoja que se enciende.
##   - &"exit_temple" / &"exit_cave": la salida al bosque desde dentro: un umbral con la luz
##     del día entrando (abanico en el suelo, haces y motas) entre pilares o peñas.
##   - &"stairs_up": la escalera del templo, metida en un macizo de piedra contra el muro:
##     peldaños que suben hacia una boca oscura, con braseros y una reja que se levanta.
##   - &"stairs_down": el hueco de la escalera que baja, con los peldaños oscureciéndose.
## Mira hacia +Z (girarlo con rotation.y). Misma interfaz que PortalArch (interactable,
## light, lit): los constructores sólo cambian `PortalArch.new()` por `Doorway.new()`.

const STONE_LIGHT := Color(0.66, 0.68, 0.63)
const STONE_MID := Color(0.56, 0.58, 0.54)
const STONE_DEEP := Color(0.42, 0.43, 0.41)
const IRON := Color(0.24, 0.23, 0.27)
const VOID := Color(0.035, 0.035, 0.05)
const DAYLIGHT := Color(1.0, 0.95, 0.72)
const CAVE_DAY := Color(0.8, 1.0, 0.72)
const FIRE := Color(1.0, 0.62, 0.22)

## Peldaños de la escalera que sube.
const STEPS := 6
const STEP_RISE := 0.4
const STEP_RUN := 0.42
const STEP_WIDTH := 2.4
## Dónde empieza el primer peldaño (hacia la sala, para que la boca entre en cámara).
const STAIR_START := 0.7

var _voids: Array[MeshInstance3D] = []
var _glows: Array[MeshInstance3D] = []
var _flames: Array[Node3D] = []
var _gate: Node3D
var _gem: MeshInstance3D


func _build(prompt: String) -> void:
	match _style:
		&"temple_gate":
			_build_temple_gate()
		&"exit_temple", &"exit_cave":
			_build_exit(_style == &"exit_cave")
		&"stairs_up":
			_build_stairs_up()
		&"stairs_down":
			_build_stairs_down()
		_:
			super._build(prompt)
			return
	_build_motes()
	_build_interactable(prompt)


func light(animated: bool = true) -> void:
	if lit:
		return
	lit = true
	interactable.enabled = true
	if _sparks:
		_sparks.emitting = true
	var glow := Color(_color.r, _color.g, _color.b, 1.0)
	for flame in _flames:
		flame.visible = true
		if animated:
			flame.scale = Vector3(0.2, 0.2, 0.2)
			create_tween().tween_property(flame, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _gem:
		_gem.material_override = ToonMaterials.toon(glow, 0.5, true, glow, 1.2, 0.7)
	# El fondo de la boca deja ver un poco de luz (la de lo que hay detrás).
	if not _voids.is_empty():
		var deepest := _voids[-1]
		var tint := VOID.lerp(glow, 0.22)
		if animated:
			create_tween().tween_property(deepest.material_override, "albedo_color", tint, 1.0)
		else:
			(deepest.material_override as StandardMaterial3D).albedo_color = tint
	for g in _glows:
		g.visible = true
	if _gate:
		if animated:
			var tween := create_tween()
			tween.tween_property(_gate, "position:y", _gate.position.y + 2.5, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
			tween.tween_callback(func() -> void: _gate.visible = false)
			Sfx.play(Sfx.BLOCK, -3.0)
		else:
			_gate.visible = false
	if animated:
		CombatFX.burst(global_position + global_basis * Vector3(0, 1.6, -1.0), Color(glow.r * 1.6, glow.g * 1.6, glow.b * 1.6), 20, 3.0, 0.1, 0.8, 0.0, 180.0)


# --- Piezas -------------------------------------------------------------------------

## Une piezas [malla, transformación, color] en una sola malla con color por vértice
## (una llamada de dibujo y su contorno).
func _solid(parts: Array, outlined: bool = true) -> MeshInstance3D:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for part: Array in parts:
		var arrays := (part[0] as Mesh).surface_get_arrays(0)
		var xform: Transform3D = part[1]
		var color: Color = part[2]
		var base := verts.size()
		var normal_basis := xform.basis.inverse().transposed()
		var part_verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var part_normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in part_verts.size():
			verts.append(xform * part_verts[i])
			normals.append((normal_basis * part_normals[i]).normalized())
			colors.append(color)
		var part_indices: Variant = arrays[Mesh.ARRAY_INDEX]
		if part_indices is PackedInt32Array and not (part_indices as PackedInt32Array).is_empty():
			for index in part_indices:
				indices.append(base + index)
		else:
			for i in part_verts.size():
				indices.append(base + i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = ToonMaterials.vertex_colored(0.25, outlined)
	add_child(instance)
	return instance


static func _box(size: Vector3, at: Vector3, yaw := 0.0, tilt := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(tilt.x, yaw, tilt.z)) * Basis.from_scale(size), at)


## Capa de oscuridad (o de luz) sin sombreado: rectángulo vertical u horizontal.
func _flat(size: Vector3, at: Vector3, color: Color, additive := false, tilt := Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = PropFactory.box()
	var material := ToonMaterials.unshaded(color, color.a < 1.0 or additive, additive).duplicate() as StandardMaterial3D
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.transform = Transform3D(Basis.from_euler(tilt) * Basis.from_scale(size), at)
	add_child(instance)
	return instance


## Boca oscura con fondo: capas cada vez más pequeñas, oscuras y altas (lo de más al
## fondo se ve más arriba desde la cámara alta). `bottom`: y del umbral.
func _void_layers(width: float, height: float, bottom: float, z: float, layers: int = 3) -> void:
	for k in layers:
		var shrink := 1.0 - 0.17 * k
		var w := width * shrink
		var h := height * (1.0 - 0.12 * k)
		var tone := VOID.lerp(Color(0.16, 0.16, 0.2), 0.55 * (1.0 - float(k) / layers))
		var layer := _flat(Vector3(w, h, 0.02), Vector3(0, bottom + h * 0.5 + 0.1 * k, z + 0.03 * k), tone)
		_voids.append(layer)


## Llama de brasero: dos conos sin sombreado (se encienden con light()).
func _flame(at: Vector3) -> void:
	var holder := Node3D.new()
	holder.position = at
	add_child(holder)
	for k in 2:
		var cone := MeshInstance3D.new()
		cone.mesh = PropFactory.cone(6)
		cone.material_override = ToonMaterials.unshaded(FIRE if k == 0 else Color(1.0, 0.9, 0.5), true, true)
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cone.scale = Vector3(0.32, 0.6, 0.32) * (1.0 - 0.4 * k)
		cone.position = Vector3(0, 0.3 - 0.05 * k, 0)
		holder.add_child(cone)
	holder.visible = false
	_flames.append(holder)
	var flicker := holder.create_tween().set_loops()
	flicker.tween_property(holder.get_child(0), "scale:y", 0.72, 0.18)
	flicker.tween_property(holder.get_child(0), "scale:y", 0.55, 0.22)


func _brazier(at: Vector3, parts: Array) -> void:
	parts.append([PropFactory.prism_column(1), _box(Vector3(0.32, 0.9, 0.32), at + Vector3(0, 0.45, 0)), STONE_MID])
	parts.append([PropFactory.cone(8), Transform3D(Basis(Vector3.RIGHT, PI) * Basis.from_scale(Vector3(0.55, 0.35, 0.55)), at + Vector3(0, 1.08, 0)), IRON])
	_flame(at + Vector3(0, 1.05, 0))


# --- Escalera que sube ----------------------------------------------------------------

## Macizo de piedra contra la esquina con los peldaños subiendo hacia dentro (−Z) hasta
## una boca oscura. A los pies, braseros y una reja que se levanta al abrirse.
func _build_stairs_up() -> void:
	var parts: Array = []
	var top := STEPS * STEP_RISE
	var back := STAIR_START - STEPS * STEP_RUN
	for k in STEPS:
		var z := STAIR_START - (k + 0.5) * STEP_RUN
		var h := (k + 1) * STEP_RISE
		parts.append([PropFactory.box(), _box(Vector3(STEP_WIDTH, h, STEP_RUN), Vector3(0, h * 0.5, z)), STONE_LIGHT if k % 2 == 0 else STONE_MID])
		# Borde claro de cada peldaño: se cuentan los escalones desde arriba.
		parts.append([PropFactory.box(), _box(Vector3(STEP_WIDTH, 0.06, 0.08), Vector3(0, h + 0.01, z + STEP_RUN * 0.5 - 0.04)), STONE_LIGHT.lightened(0.15)])
		# Pretiles a los lados, escalonados con los peldaños.
		for side: float in [-1.0, 1.0]:
			parts.append([PropFactory.box(), _box(Vector3(0.42, h + 0.55, STEP_RUN), Vector3(side * (STEP_WIDTH * 0.5 + 0.21), (h + 0.55) * 0.5, z)), STONE_MID.darkened(0.06)])
	# Contrafuertes: el muro en el que está metida la escalera.
	for side: float in [-1.0, 1.0]:
		parts.append([PropFactory.box(), _box(Vector3(1.5, 4.2, -back + 0.1), Vector3(side * (STEP_WIDTH * 0.5 + 1.17), 2.1, back * 0.5 - 0.05)), STONE_DEEP])
		parts.append([PropFactory.box(), _box(Vector3(1.7, 0.3, -back + 0.3), Vector3(side * (STEP_WIDTH * 0.5 + 1.17), 4.35, back * 0.5 - 0.05)), STONE_LIGHT])
	# Macizo del fondo con la boca de arriba.
	parts.append([PropFactory.box(), _box(Vector3(STEP_WIDTH + 3.8, 5.6, 2.6), Vector3(0, 2.8, back - 1.3)), STONE_DEEP])
	parts.append([PropFactory.box(), _box(Vector3(STEP_WIDTH + 4.0, 0.35, 2.8), Vector3(0, 5.75, back - 1.3)), STONE_LIGHT])
	for side: float in [-1.0, 1.0]:
		parts.append([PropFactory.box(), _box(Vector3(0.4, 2.5, 0.5), Vector3(side * (STEP_WIDTH * 0.5 - 0.05), top + 1.25, back + 0.1)), STONE_LIGHT])
	parts.append([PropFactory.box(), _box(Vector3(STEP_WIDTH + 0.9, 0.5, 0.65), Vector3(0, top + 2.7, back + 0.12)), STONE_LIGHT])
	parts.append([PropFactory.cone(4), Transform3D(Basis(Vector3.UP, PI * 0.25) * Basis.from_scale(Vector3(0.5, 0.45, 0.5)), Vector3(0, top + 3.15, back + 0.1)), _color.darkened(0.25)])
	# Braseros a los pies.
	for side: float in [-1.0, 1.0]:
		_brazier(Vector3(side * 2.15, 0, STAIR_START + 0.8), parts)
	_solid(parts)
	_void_layers(STEP_WIDTH - 0.5, 2.3, top, back + 0.05)
	# Reja de hierro en la boca de arriba: se levanta al abrir el piso.
	_gate = Node3D.new()
	_gate.name = "Gate"
	_gate.position = Vector3(0, top, back + 0.3)
	add_child(_gate)
	var bars: Array = []
	for i in 7:
		bars.append([PropFactory.box(), _box(Vector3(0.09, 2.5, 0.09), Vector3(-0.9 + i * 0.3, 1.15, 0)), IRON])
	for y: float in [0.45, 1.4, 2.2]:
		bars.append([PropFactory.box(), _box(Vector3(STEP_WIDTH - 0.3, 0.12, 0.12), Vector3(0, y, 0)), IRON.lightened(0.1)])
	var gate_mesh := _solid(bars, false)
	remove_child(gate_mesh)
	_gate.add_child(gate_mesh)


# --- Hueco de la escalera que baja --------------------------------------------------------

## Peldaños pintados hacia +Z, cada vez más oscuros, con un brocal bajo alrededor.
func _build_stairs_down() -> void:
	var parts: Array = []
	var runs := 6
	for k in runs:
		var tone := STONE_MID.lerp(VOID, float(k + 1) / (runs + 1))
		parts.append([PropFactory.box(), _box(Vector3(2.3, 0.03, 0.44), Vector3(0, 0.02, 0.25 + k * 0.45)), tone])
		parts.append([PropFactory.box(), _box(Vector3(2.3, 0.035, 0.06), Vector3(0, 0.03, 0.05 + k * 0.45)), tone.lightened(0.12)])
	for side: float in [-1.0, 1.0]:
		parts.append([PropFactory.box(), _box(Vector3(0.36, 0.5, 3.2), Vector3(side * 1.33, 0.25, 1.4)), STONE_MID])
		parts.append([PropFactory.box(), _box(Vector3(0.44, 0.1, 3.3), Vector3(side * 1.33, 0.55, 1.4)), STONE_LIGHT])
		_brazier(Vector3(side * 1.55, 0, -0.45), parts)
	parts.append([PropFactory.box(), _box(Vector3(3.1, 0.5, 0.36), Vector3(0, 0.25, 3.0)), STONE_MID])
	parts.append([PropFactory.box(), _box(Vector3(3.2, 0.1, 0.44), Vector3(0, 0.55, 3.0)), STONE_LIGHT])
	_solid(parts)
	# Sombra que se hace honda hacia el fondo.
	_flat(Vector3(2.3, 0.01, 1.6), Vector3(0, 0.05, 2.05), Color(0, 0, 0, 0.55))
	_voids.append(_flat(Vector3(2.3, 0.01, 0.5), Vector3(0, 0.06, 2.6), VOID))


# --- Salida al bosque desde dentro -------------------------------------------------------

## Umbral hacia +Z (el exterior, del lado de la cámara) con la luz del día entrando.
func _build_exit(cave: bool) -> void:
	var parts: Array = []
	var day := CAVE_DAY if cave else DAYLIGHT
	parts.append([PropFactory.box(), _box(Vector3(2.9, 0.12, 1.3), Vector3(0, 0.06, 0.55)), STONE_LIGHT if not cave else Color(0.4, 0.38, 0.34)])
	for k in 2:
		parts.append([PropFactory.box(), _box(Vector3(2.7 - k * 0.2, 0.14 + k * 0.14, 0.5), Vector3(0, (0.14 + k * 0.14) * 0.5, 1.45 + k * 0.5)), STONE_MID if not cave else Color(0.36, 0.34, 0.31)])
	if cave:
		for spot: Array in [[Vector3(-2.1, 0, 0.9), 1.6, 0.4], [Vector3(2.15, 0, 1.0), 1.5, 2.1], [Vector3(-2.9, 0, 1.9), 1.2, 1.3], [Vector3(2.9, 0, 2.0), 1.3, 3.0]]:
			var size: float = spot[1]
			parts.append([PropFactory.crag(int(spot[2] * 10.0) % 2), Transform3D(Basis(Vector3.UP, spot[2]) * Basis.from_scale(Vector3(size, size * 0.9, size)), spot[0] + Vector3(0, -0.1, 0)), Color(0.4, 0.4, 0.44)])
		# Peña que hace de techo de la boca.
		parts.append([PropFactory.crag(1), Transform3D(Basis(Vector3.UP, 0.6) * Basis.from_scale(Vector3(2.8, 0.6, 1.0)), Vector3(0, 1.9, 1.3)), Color(0.36, 0.36, 0.4)])
		for x: float in [-1.2, -0.5, 0.6, 1.3]:
			parts.append([PropFactory.cone(5), _box(Vector3(0.18, 0.35, 0.18), Vector3(x, 0.12, 2.3 + absf(x) * 0.2)), Color(0.42, 0.7, 0.35)])
	else:
		for side: float in [-1.0, 1.0]:
			parts.append([PropFactory.prism_column(1), _box(Vector3(0.45, 1.9, 0.45), Vector3(side * 1.65, 0.95, 0.7)), STONE_LIGHT])
			parts.append([PropFactory.box(), _box(Vector3(0.7, 0.22, 0.7), Vector3(side * 1.65, 1.98, 0.7)), STONE_MID])
			parts.append([PropFactory.box(), _box(Vector3(1.6, 1.1, 0.7), Vector3(side * 2.75, 0.55, 0.9)), STONE_MID.darkened(0.04)])
		# Dintel sobre los pilares: se lee como una puerta, no como dos postes.
		parts.append([PropFactory.box(), _box(Vector3(4.1, 0.42, 0.85), Vector3(0, 2.3, 0.7)), STONE_LIGHT])
		parts.append([PropFactory.box(), _box(Vector3(1.0, 0.5, 0.3), Vector3(0, 2.55, 0.35)), STONE_MID])
		for x: float in [-1.1, 0.9]:
			parts.append([PropFactory.cone(5), _box(Vector3(0.16, 0.3, 0.16), Vector3(x, 0.15, 1.2)), Color(0.45, 0.72, 0.38)])
	_solid(parts)
	# El exterior: luz del día que se abre hacia fuera (+Z) y se apaga en los bordes.
	var outside := MeshInstance3D.new()
	outside.mesh = _fan_mesh(2.5, 4.2, 2.2)
	outside.material_override = _fan_material(Color(day.r, day.g, day.b, 0.55))
	outside.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outside.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.35, 1.3))
	add_child(outside)
	# La luz que entra: abanico en el suelo hacia dentro (−Z).
	var fan := MeshInstance3D.new()
	fan.mesh = _fan_mesh(2.5, 4.6, 4.2)
	fan.material_override = _fan_material(Color(day.r, day.g, day.b, 0.26))
	fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fan.position = Vector3(0, 0.03, 1.0)
	add_child(fan)


## Luz aditiva que se apaga hacia el extremo lejano (alfa por vértice).
static func _fan_material(color: Color) -> StandardMaterial3D:
	var material := ToonMaterials.unshaded(color, true, true).duplicate() as StandardMaterial3D
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


## Trapecio plano: ancho `near` en z = 0 y `far` en z = −`length`.
static func _fan_mesh(near: float, far: float, length: float) -> ArrayMesh:
	var verts := PackedVector3Array([Vector3(-near * 0.5, 0, 0), Vector3(near * 0.5, 0, 0), Vector3(far * 0.5, 0, -length), Vector3(-far * 0.5, 0, -length)])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0), Color(1, 1, 1, 0)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# --- Puerta del templo (bosque) -----------------------------------------------------------

## Encaja en la fachada (cara delantera en z = −0,6, umbral a 0,72 m sobre la escalinata).
func _build_temple_gate() -> void:
	var parts: Array = []
	var sill := 0.72
	var width := 2.4
	var height := 3.0
	# Derrame: muros interiores y techo que salen de la fachada (la puerta tiene grosor).
	for side: float in [-1.0, 1.0]:
		parts.append([PropFactory.box(), _box(Vector3(0.28, height, 1.0), Vector3(side * (width * 0.5 + 0.14), sill + height * 0.5, -0.12)), STONE_DEEP])
		parts.append([PropFactory.box(), _box(Vector3(0.5, height + 0.5, 0.36), Vector3(side * (width * 0.5 + 0.42), sill + (height + 0.5) * 0.5, 0.42)), STONE_LIGHT])
		parts.append([PropFactory.box(), _box(Vector3(0.7, 0.3, 0.5), Vector3(side * (width * 0.5 + 0.42), sill + 0.15, 0.45)), STONE_MID])
	parts.append([PropFactory.box(), _box(Vector3(width + 0.6, 0.5, 1.0), Vector3(0, sill + height + 0.25, -0.12)), STONE_DEEP])
	parts.append([PropFactory.box(), _box(Vector3(width + 1.5, 0.55, 0.5), Vector3(0, sill + height + 0.75, 0.42)), STONE_LIGHT])
	parts.append([PropFactory.box(), _box(Vector3(0.7, 0.8, 0.3), Vector3(0, sill + height + 0.55, 0.62)), STONE_MID])
	# Suelo del derrame, más oscuro hacia dentro.
	for k in 3:
		parts.append([PropFactory.box(), _box(Vector3(width, 0.04, 0.33), Vector3(0, sill + 0.02, 0.22 - k * 0.33)), STONE_MID.lerp(VOID, 0.3 + 0.25 * k)])
	_solid(parts)
	_void_layers(width, height, sill, -0.6)
	_gem = MeshInstance3D.new()
	_gem.mesh = PropFactory.cone(4)
	_gem.material_override = ToonMaterials.toon(Color(0.5, 0.55, 0.5), 0.4, true)
	_gem.transform = Transform3D(Basis(Vector3.UP, PI * 0.25) * Basis.from_scale(Vector3(0.3, 0.4, 0.3)), Vector3(0, sill + height + 0.62, 0.8))
	add_child(_gem)
	# Al encenderse, un poco de luz verde en el umbral.
	var spill := MeshInstance3D.new()
	spill.mesh = _fan_mesh(width, width + 1.2, 1.4)
	spill.material_override = _fan_material(Color(_color.r, _color.g, _color.b, 0.25))
	spill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spill.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, sill + 0.05, -0.55))
	spill.visible = false
	add_child(spill)
	_glows.append(spill)


# --- Comunes -----------------------------------------------------------------------------

func _build_motes() -> void:
	_sparks = CPUParticles3D.new()
	_sparks.amount = 12
	_sparks.lifetime = 2.6
	_sparks.preprocess = 2.6
	_sparks.local_coords = true
	var mote := SphereMesh.new()
	mote.radius = 0.04
	mote.height = 0.08
	mote.radial_segments = 4
	mote.rings = 2
	_sparks.mesh = mote
	var tone := CAVE_DAY if _style == &"exit_cave" else (DAYLIGHT if _style == &"exit_temple" else _color)
	_sparks.material_override = ToonMaterials.unshaded(Color(tone.r * 1.5, tone.g * 1.5, tone.b * 1.5), true, true)
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_sparks.emission_box_extents = Vector3(1.2, 1.0, 0.8)
	_sparks.gravity = Vector3(0, 0.12, 0)
	_sparks.initial_velocity_max = 0.15
	_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	match _style:
		&"stairs_up":
			_sparks.position = Vector3(0, STEPS * STEP_RISE + 1.2, STAIR_START - STEPS * STEP_RUN + 0.6)
		&"stairs_down":
			_sparks.position = Vector3(0, 0.6, 1.6)
		&"temple_gate":
			_sparks.position = Vector3(0, 2.0, 0.2)
		_:
			_sparks.position = Vector3(0, 1.0, -0.6)
	_sparks.emitting = false
	add_child(_sparks)


func _build_interactable(prompt: String) -> void:
	_veil = MeshInstance3D.new()  # PortalArch lo espera; aquí no se ve.
	_veil.visible = false
	add_child(_veil)
	interactable = Interactable.new()
	interactable.name = "Portal"
	interactable.prompt = prompt
	interactable.kind = Interactable.Kind.DOOR
	interactable.radius = 2.8
	interactable.enabled = false
	add_child(interactable)
	var marker := MinimapMarker.new()
	marker.kind = MinimapMarker.Kind.POINT_OF_INTEREST
	marker.pin_to_edge = false
	interactable.add_child(marker)
