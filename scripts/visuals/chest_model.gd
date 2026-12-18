class_name ChestModel
extends Node3D
## Cofre del tesoro con un diseño por calidad (v0.79.0), de menos a más llamativo:
##   0 Común: madera clara con dos flejes de hierro y tapa plana.
##   1 Raro: madera oscura, esquineras y flejes de acero con remaches, tapa curva y una
##     gema azul en la cerradura.
##   2 Épico: laca violeta con ribetes y esquineras de oro, tapa curva con bandas, asas,
##     una gran gema violeta y chispas que suben.
##   3 Legendario: marfil y oro, tapa curva coronada de puntas, aletas a los lados, gema
##     naranja enorme, un aro de luz en el suelo, luz propia y destellos.
## Lo usan los cofres de la región (RegionChest), el del jefe (TreasureChest) y la tienda
## dibuja su versión plana con los mismos rasgos (ChestReveal.draw_chest con `tier`).
## Mira hacia +Z y tiene el pivote en el suelo. La tapa gira sobre su bisagra (`lid`).

const COMMON := 0
const RARE := 1
const EPIC := 2
const LEGENDARY := 3

## Tamaño de cada tipo (los mejores, algo más grandes).
const SIZES: Array[float] = [0.95, 1.05, 1.16, 1.3]
const WOODS: Array[Color] = [Color(0.66, 0.42, 0.24), Color(0.4, 0.27, 0.2), Color(0.5, 0.28, 0.66), Color(0.96, 0.9, 0.78)]
const METALS: Array[Color] = [Color(0.42, 0.42, 0.48), Color(0.72, 0.78, 0.88), Color(1.0, 0.78, 0.3), Color(1.0, 0.8, 0.28)]
const GEMS: Array[Color] = [Color(0, 0, 0, 0), Color(0.35, 0.65, 1.0), Color(0.82, 0.45, 1.0), Color(1.0, 0.6, 0.18)]
## Interior cuando está abierto: la luz de lo que traía; vacío, sombra.
const SPENT := Color(0.12, 0.09, 0.08)

var tier := COMMON
var lid: Node3D
var _size := 1.0
var _inside: MeshInstance3D
var _gems: Array[MeshInstance3D] = []
var _sparkles: CPUParticles3D
var _light: OmniLight3D
var _halo: MeshInstance3D
var _time := 0.0


func _init(kind: int = COMMON) -> void:
	tier = clampi(kind, COMMON, LEGENDARY)


func _ready() -> void:
	_size = SIZES[tier]
	_build()


func _process(delta: float) -> void:
	if _halo == null or not _halo.visible:
		return
	_time += delta
	_halo.rotation.y += delta * 0.6
	var pulse := 0.92 + sin(_time * 2.4) * 0.08
	_halo.scale = Vector3(pulse, 1.0, pulse)


## Abre la tapa (con salto) y enciende el interior.
func open(animated: bool = true) -> void:
	if animated:
		create_tween().tween_property(lid, "rotation:x", -1.9, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		lid.rotation.x = -1.9
	_inside.visible = true


## Ya abierto en otra visita: la tapa atrás, el interior vacío y sin brillo.
func set_spent() -> void:
	open(false)
	(_inside.material_override as StandardMaterial3D).albedo_color = SPENT
	for gem in _gems:
		gem.material_override = ToonMaterials.toon(GEMS[tier].darkened(0.45), 0.3, true)
	if _sparkles:
		_sparkles.emitting = false
		_sparkles.visible = false
	if _light:
		_light.visible = false
	if _halo:
		_halo.visible = false
	set_process(false)


# --- Construcción --------------------------------------------------------------------------

func _build() -> void:
	var s := _size
	var w := 1.0 * s
	var h := 0.52 * s
	var d := 0.7 * s
	var wood := WOODS[tier]
	var metal := METALS[tier]
	add_child(ToonMaterials.make_blob_shadow(0.72 * s))
	var body := MergedParts.new(0.3)
	# Cuerpo: caja con tablas (franjas algo más oscuras) y zócalo.
	body.add_part(PropFactory.box(), Vector3(0, h * 0.5, 0), Vector3(w, h, d), wood, true)
	for k in 2:
		body.add_part(PropFactory.box(), Vector3(0, h * (0.36 + 0.3 * k), d * 0.5 + 0.004), Vector3(w * 0.98, 0.025 * s, 0.01), wood.darkened(0.22), false)
	body.add_part(PropFactory.box(), Vector3(0, 0.04 * s, 0), Vector3(w + 0.06 * s, 0.08 * s, d + 0.06 * s), wood.darkened(0.3), false)
	# Flejes verticales.
	for x: float in [-0.3, 0.3]:
		body.add_part(PropFactory.box(), Vector3(x * w, h * 0.5, 0), Vector3(0.1 * s, h + 0.02, d + 0.03), metal, false)
	if tier >= RARE:
		# Esquineras de metal (abajo) y remaches en los flejes.
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				body.add_part(PropFactory.box(), Vector3(sx * (w * 0.5 - 0.06 * s), h * 0.2, sz * (d * 0.5 - 0.06 * s)), Vector3(0.16, 0.42, 0.16) * s, metal.darkened(0.1), false)
			for k in 3:
				body.add_part(PropFactory.blob_lite(0, 0.0), Vector3(sx * 0.3 * w, h * (0.25 + 0.25 * k), d * 0.5 + 0.02), Vector3(0.03, 0.03, 0.02) * s, metal.lightened(0.25), false)
	if tier >= EPIC:
		# Ribete de oro arriba y abajo, y asas a los lados.
		body.add_part(PropFactory.box(), Vector3(0, h - 0.03 * s, 0), Vector3(w + 0.04 * s, 0.07 * s, d + 0.04 * s), metal, false)
		body.add_part(PropFactory.box(), Vector3(0, 0.1 * s, 0), Vector3(w + 0.05 * s, 0.06 * s, d + 0.05 * s), metal, false)
		for sx: float in [-1.0, 1.0]:
			body.add_part(PropFactory.box(), Vector3(sx * (w * 0.5 + 0.04 * s), h * 0.55, 0), Vector3(0.05, 0.16, 0.3) * s, metal.darkened(0.15), false)
	if tier == LEGENDARY:
		# Aletas doradas a los lados (como alas) y patas de garra.
		for sx: float in [-1.0, 1.0]:
			body.add_part(PropFactory.blob_mid(2, 0.02), Vector3(sx * (w * 0.5 + 0.12 * s), h * 0.62, -0.05 * s), Vector3(0.05, 0.17, 0.22) * s, metal, true, Vector3(0, 0, sx * 0.5))
			for sz: float in [-1.0, 1.0]:
				body.add_part(PropFactory.cone(5), Vector3(sx * (w * 0.5 - 0.05 * s), 0.07 * s, sz * (d * 0.5 - 0.05 * s)), Vector3(0.1, 0.14, 0.1) * s, metal.darkened(0.2), false, Vector3(PI, 0, 0))
	body.build(self)
	# Interior (se ve con la tapa abierta).
	_inside = MeshInstance3D.new()
	_inside.mesh = PropFactory.box()
	var glow := GEMS[tier] if tier > COMMON else Color(1.0, 0.82, 0.45)
	_inside.material_override = ToonMaterials.unshaded(glow.lightened(0.35)).duplicate()
	_inside.scale = Vector3(w * 0.86, 0.02, d * 0.82)
	_inside.position = Vector3(0, h + 0.005, 0)
	_inside.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_inside.visible = false
	add_child(_inside)
	_build_lid(w, h, d, wood, metal)
	if tier >= RARE:
		# Gema de la cerradura (delante, bajo la tapa).
		_gem(Vector3(0, h - 0.06 * s, d * 0.5 + 0.06 * s), Vector3(0.07, 0.09, 0.05) * s * (1.0 + 0.3 * (tier - 1)), self)
	if tier >= EPIC:
		_sparkles = _make_sparkles()
		add_child(_sparkles)
	if tier == LEGENDARY:
		_light = OmniLight3D.new()
		_light.light_color = GEMS[tier]
		_light.light_energy = 0.9
		_light.omni_range = 3.2
		_light.position = Vector3(0, 1.1 * s, 0.5)
		add_child(_light)
		_halo = MeshInstance3D.new()
		_halo.mesh = _ring_mesh()
		_halo.material_override = ToonMaterials.unshaded(Color(1.0, 0.8, 0.35, 0.55), true, true)
		_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_halo.position = Vector3(0, 0.03, 0)
		add_child(_halo)
	elif tier == EPIC:
		_light = OmniLight3D.new()
		_light.light_color = GEMS[tier]
		_light.light_energy = 0.6
		_light.omni_range = 2.6
		_light.position = Vector3(0, 1.0 * s, 0.5)
		add_child(_light)


func _build_lid(w: float, h: float, d: float, wood: Color, metal: Color) -> void:
	var s := _size
	lid = Node3D.new()
	lid.name = "Lid"
	lid.position = Vector3(0, h, -d * 0.5)
	add_child(lid)
	var parts := MergedParts.new(0.3)
	var lid_h := 0.2 * s
	if tier == COMMON:
		parts.add_part(PropFactory.box(), Vector3(0, lid_h * 0.5, d * 0.5), Vector3(w + 0.04 * s, lid_h, d + 0.04 * s), wood.lightened(0.08), true)
		parts.add_part(PropFactory.box(), Vector3(0, lid_h + 0.01, d * 0.5), Vector3(w * 0.9, 0.02, d * 0.85), wood.lightened(0.15), false)
	else:
		# Tapa curva: medio tonel tumbado a lo ancho.
		var dome := Transform3D(Basis.from_scale(Vector3(w + 0.04 * s, d * 0.62, d + 0.04 * s)), Vector3(0, 0, d * 0.5))
		parts.add(_half_barrel(), dome, wood.lightened(0.06), true)
		lid_h = d * 0.31
	for x: float in [-0.3, 0.3]:
		if tier == COMMON:
			parts.add_part(PropFactory.box(), Vector3(x * w, lid_h * 0.5, d * 0.5), Vector3(0.1 * s, lid_h + 0.02, d + 0.06 * s), metal, false)
		else:
			parts.add(_half_barrel(), Transform3D(Basis.from_scale(Vector3(0.1 * s, d * 0.66, d + 0.08 * s)), Vector3(x * w, 0, d * 0.5)), metal, false)
	if tier >= EPIC:
		# Banda central y canto de oro.
		parts.add(_half_barrel(), Transform3D(Basis.from_scale(Vector3(0.14 * s, d * 0.67, d + 0.09 * s)), Vector3(0, 0, d * 0.5)), metal.lightened(0.1), false)
		parts.add_part(PropFactory.box(), Vector3(0, 0.02, d + 0.02 * s), Vector3(w + 0.06 * s, 0.05 * s, 0.05 * s), metal, false)
	if tier == LEGENDARY:
		# Corona: cinco puntas sobre la tapa.
		for k in 5:
			var x := (-0.36 + k * 0.18) * w
			var tall := 0.22 if k == 2 else (0.16 if k % 2 == 1 else 0.12)
			parts.add_part(PropFactory.cone(5), Vector3(x, lid_h + tall * 0.5 * s - 0.02, d * 0.5), Vector3(0.09, tall, 0.09) * s, metal, false)
	# Cierre que cuelga por delante.
	parts.add_part(PropFactory.box(), Vector3(0, 0.0, d + 0.035 * s), Vector3(0.16, 0.2, 0.05) * s, metal.lightened(0.1) if tier > COMMON else Color(0.78, 0.66, 0.4), false)
	parts.build(lid)
	if tier >= EPIC:
		_gem(Vector3(0, lid_h * 0.8, d * 0.5 + d * 0.32), Vector3(0.11, 0.13, 0.07) * s * (1.25 if tier == LEGENDARY else 1.0), lid)
		if tier == LEGENDARY:
			_gem(Vector3(0, lid_h + 0.27 * s, d * 0.5), Vector3(0.07, 0.1, 0.07) * s, lid)


func _gem(at: Vector3, scale_: Vector3, parent: Node3D) -> void:
	var gem := MeshInstance3D.new()
	gem.mesh = PropFactory.crystal()
	var color := GEMS[tier]
	gem.material_override = ToonMaterials.toon(color, 0.5, true, color, 0.9, 0.7)
	gem.position = at
	gem.scale = scale_
	gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(gem)
	_gems.append(gem)


func _make_sparkles() -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.amount = 6 if tier == EPIC else 10
	particles.lifetime = 1.6
	particles.preprocess = 1.6
	var mote := SphereMesh.new()
	mote.radius = 0.035
	mote.height = 0.07
	mote.radial_segments = 4
	mote.rings = 2
	particles.mesh = mote
	var color := GEMS[tier]
	particles.material_override = ToonMaterials.unshaded(Color(color.r * 1.6, color.g * 1.6, color.b * 1.6), true, true)
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents = Vector3(0.5, 0.1, 0.35) * _size
	particles.position = Vector3(0, 0.75 * _size, 0)
	particles.gravity = Vector3(0, 0.5, 0)
	particles.initial_velocity_max = 0.2
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return particles


static var _barrel: ArrayMesh
static var _ring: ArrayMesh


## Medio cilindro tumbado a lo largo de X: ancho 1, base plana en y = 0 (de z −0,5 a 0,5),
## alto 0,5. Seis caras: se ve tallado, como el resto del arte.
static func _half_barrel() -> ArrayMesh:
	if _barrel:
		return _barrel
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 6
	var arc: Array[Vector2] = []
	for i in segments + 1:
		var angle := PI * float(i) / segments
		arc.append(Vector2(cos(angle) * 0.5, sin(angle) * 0.5))
	for i in segments:
		var a := arc[i]
		var b := arc[i + 1]
		var normal := Vector3(0, (a.y + b.y) * 0.5, (a.x + b.x) * 0.5).normalized()
		var quad := [Vector3(-0.5, a.y, a.x), Vector3(0.5, a.y, a.x), Vector3(0.5, b.y, b.x), Vector3(-0.5, b.y, b.x)]
		for index: int in [0, 2, 1, 0, 3, 2]:
			tool.set_normal(normal)
			tool.add_vertex(quad[index])
	for side: float in [-0.5, 0.5]:
		for i in segments:
			var a := arc[i]
			var b := arc[i + 1]
			var tri := [Vector3(side, 0, 0), Vector3(side, a.y, a.x), Vector3(side, b.y, b.x)]
			var order: Array = [0, 1, 2] if side > 0.0 else [0, 2, 1]
			for index: int in order:
				tool.set_normal(Vector3(signf(side), 0, 0))
				tool.add_vertex(tri[index])
	# Fondo plano (se ve por debajo con la tapa abierta).
	var bottom := [Vector3(-0.5, 0, -0.5), Vector3(0.5, 0, -0.5), Vector3(0.5, 0, 0.5), Vector3(-0.5, 0, 0.5)]
	for index: int in [0, 2, 1, 0, 3, 2]:
		tool.set_normal(Vector3.DOWN)
		tool.add_vertex(bottom[index])
	_barrel = tool.commit()
	return _barrel


## Aro plano en el suelo (radio 0,75–0,95), para el brillo del legendario.
static func _ring_mesh() -> ArrayMesh:
	if _ring:
		return _ring
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 24
	for i in segments:
		var a := TAU * i / segments
		var b := TAU * (i + 1) / segments
		var points := [Vector3(cos(a) * 0.75, 0, sin(a) * 0.75), Vector3(cos(a) * 0.95, 0, sin(a) * 0.95), Vector3(cos(b) * 0.95, 0, sin(b) * 0.95), Vector3(cos(b) * 0.75, 0, sin(b) * 0.75)]
		for index: int in [0, 2, 1, 0, 3, 2]:
			tool.set_normal(Vector3.UP)
			tool.add_vertex(points[index])
	_ring = tool.commit()
	return _ring
