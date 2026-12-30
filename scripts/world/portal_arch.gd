class_name PortalArch
extends Node3D
## Portal de viaje entre lugares (Plaza del Corazón ↔ regiones): arco de piedra
## con un velo de luz. Apagado (gris) no se puede cruzar; `light()` lo enciende.
## Las piedras se funden en dos mallas. Mira hacia +Z (girarlo con rotation.y).
## Con `style = &"cave"` (v0.61.0) no hay arco: el velo es la boca oscura de una cueva (el
## escenario pone la roca alrededor) y encendido sólo deja ver un brillo verde al fondo.
##
## v0.64.0: sin luz propia (el velo ya brilla) y con las chispas en coordenadas del portal.
## En un móvil se veía una línea dorada vertical fija sobre el arco del bosque; las chispas
## nacían en el origen del mundo (se precalentaban antes de colocar el portal) y la luz
## puntual era lo único más del arco frente a la fogata, que se ve bien.

const STONE := Color(0.76, 0.75, 0.76)
const STONE_DARK := Color(0.6, 0.6, 0.66)
const DIM_VEIL := Color(0.55, 0.45, 0.7, 0.35)
const RADIUS := 1.55
## Arco de viaje: alto de la tarima y de las jambas rectas bajo el medio punto.
const FLOOR := 0.25
const JAMB := 1.15
const GOLD_TRIM := Color(1.0, 0.78, 0.3)
const RUNE_OFF := Color(0.46, 0.46, 0.54)
const VEIL_SHADER := preload("res://shaders/portal_veil.gdshader")

## Se cruza al interactuar (lo conecta main.gd).
var interactable: Interactable
var lit := false
var _color: Color
var _veil: MeshInstance3D
var _sparks: CPUParticles3D
var _style := &"arch"
## Capa más honda de la boca de la cueva (v0.78.0): se tiñe de verde al encender.
var _deep: MeshInstance3D
## Gema de la clave y runas del arco de viaje: grises hasta que se enciende.
var _glow: MeshInstance3D

const CAVE_MOUTH := Color(0.05, 0.06, 0.06, 0.94)


## `color`: el del velo encendido (el de la región a la que lleva).
func setup(prompt: String, color: Color, style: StringName = &"arch") -> void:
	_color = color
	_style = style
	_build(prompt)


## Se enciende: el velo toma su color y se puede cruzar.
func light(animated: bool = true) -> void:
	if lit:
		return
	lit = true
	interactable.enabled = true
	_sparks.emitting = true
	if _style != &"cave":
		_light_arch(animated)
		return
	var material := _veil.material_override as StandardMaterial3D
	var shown := Color(_color.r, _color.g, _color.b, 0.45)
	if _style == &"cave":
		# La boca sigue oscura; al fondo, un poco del verde de la cueva.
		shown = Color(0.13, 0.13, 0.15, 0.96)
		if _deep:
			(_deep.material_override as StandardMaterial3D).albedo_color = CAVE_MOUTH.lerp(Color(_color.r, _color.g, _color.b, CAVE_MOUTH.a), 0.22)
	if not animated:
		material.albedo_color = shown
		return
	var tween := create_tween()
	tween.tween_property(material, "albedo_color", shown, 1.2)
	CombatFX.burst(global_position + Vector3(0, 1.6, 0), Color(_color.r * 1.6, _color.g * 1.6, _color.b * 1.6), 24, 4.0, 0.12, 0.8, 0.0, 180.0)


func _light_arch(animated: bool) -> void:
	var bright := _color.lerp(Color.WHITE, 0.35)
	_glow.material_override = ToonMaterials.toon(bright, 0.5, false, bright, 1.0, 0.7)
	var material := _veil.material_override as ShaderMaterial
	if not animated:
		material.set_shader_parameter(&"power", 1.0)
		return
	var tween := create_tween()
	tween.tween_method(func(value: float) -> void: material.set_shader_parameter(&"power", value), 0.0, 1.0, 1.2)
	CombatFX.burst(global_position + Vector3(0, 1.8, 0), Color(_color.r * 1.6, _color.g * 1.6, _color.b * 1.6), 24, 4.0, 0.12, 0.8, 0.0, 180.0)


func _build(prompt: String) -> void:
	if _style == &"cave":
		_build_cave_mouth()
	else:
		_build_arch()
	_sparks = CPUParticles3D.new()
	_sparks.amount = 16
	_sparks.lifetime = 2.0
	_sparks.preprocess = 2.0
	# Se mueven con el portal: si no, el precalentado las deja en el origen del mundo.
	_sparks.local_coords = true
	var mote := SphereMesh.new()
	mote.radius = 0.05
	mote.height = 0.1
	mote.radial_segments = 4
	mote.rings = 2
	_sparks.mesh = mote
	_sparks.material_override = ToonMaterials.unshaded(Color(_color.r * 1.6, _color.g * 1.6, _color.b * 1.6), true, true)
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_sparks.emission_sphere_radius = 1.0
	_sparks.gravity = Vector3(0, 0.3, 0)
	_sparks.initial_velocity_max = 0.25
	_sparks.position = Vector3(0, 1.4 if _style == &"cave" else 1.7, 0.1)
	_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sparks.emitting = false
	add_child(_sparks)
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


## Boca de cueva (v0.61.0): sin arco; capas de sombra y un suelo que se oscurece.
func _build_cave_mouth() -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = RADIUS - 0.25
	disc.bottom_radius = RADIUS - 0.25
	disc.height = 0.02
	disc.radial_segments = 24
	_veil = MeshInstance3D.new()
	_veil.name = "Veil"
	_veil.mesh = disc
	_veil.material_override = ToonMaterials.unshaded(CAVE_MOUTH, true, false).duplicate()
	_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Boca ancha y apoyada en el suelo, un poco metida en la roca.
	_veil.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(1.3, 1, 1.45)), Vector3(0, 0.9, -0.35))
	add_child(_veil)
	_veil.material_override.albedo_color = Color(0.13, 0.13, 0.15, 0.96)
	# v0.78.0: hondura. Capas cada vez más pequeñas, oscuras y altas (el fondo de un túnel
	# se ve más arriba desde la cámara alta); la última es la que se tiñe al encender.
	for k in 2:
		var layer := MeshInstance3D.new()
		layer.mesh = disc
		layer.material_override = ToonMaterials.unshaded(Color(0.07, 0.07, 0.08, 0.97) if k == 0 else CAVE_MOUTH, true, false).duplicate()
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var shrink := 0.78 - 0.24 * k
		layer.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(1.3 * shrink, 1, 1.45 * shrink * 0.9)), Vector3(0, 0.9 + 0.14 * (k + 1), -0.3 + 0.04 * (k + 1)))
		add_child(layer)
		_deep = layer
	# Suelo que entra: tierra que se oscurece hacia la boca.
	var floor_pieces: Array[MeshInstance3D] = []
	for k in 3:
		var ground := MeshInstance3D.new()
		ground.mesh = PropFactory.box()
		ground.material_override = ToonMaterials.unshaded(Color(0.3, 0.27, 0.23).lerp(Color(0.05, 0.05, 0.06), 0.3 + 0.3 * k), false, false)
		ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ground.transform = Transform3D(Basis.from_scale(Vector3(2.2 - k * 0.35, 0.02, 0.4)), Vector3(0, 0.03, 0.45 - k * 0.38))
		add_child(ground)
		floor_pieces.append(ground)
	# v1.0.1: los tres tramos, una malla (eran tres llamadas en cada boca de cueva).
	for piece in ModelMerger.whole(self, floor_pieces, [], true):
		piece.material_override = ToonMaterials.toon_pieces(false)


## Arco de viaje (v0.99.16): tarima de dos escalones, dos pilares con basa y capitel, un
## arco de dovelas a dos tonos con la clave dorada y su gema, runas en los pilares y el
## velo con remolino. Toda la piedra es una malla; gema y runas, otra, que se enciende.
func _build_arch() -> void:
	var stone: Array = []
	var box := PropFactory.box()
	# Tarima: dos losas, la de abajo más ancha y oscura.
	stone.append([box, _slab(Vector3(4.7, 0.13, 2.1), Vector3(0, 0.065, 0.25)), STONE_DARK])
	stone.append([box, _slab(Vector3(4.0, 0.13, 1.45), Vector3(0, 0.19, 0.05)), STONE])
	for step: float in [1.75, 2.5]:
		stone.append([PropFactory.flagstone(), _slab(Vector3(0.7, 0.06, 0.5), Vector3(0, 0.04, step)), STONE_DARK])
	for side: float in [-1.0, 1.0]:
		var x := side * RADIUS
		stone.append([box, _slab(Vector3(0.8, 0.2, 0.84), Vector3(x, FLOOR + 0.1, 0)), STONE_DARK])
		stone.append([box, _slab(Vector3(0.58, JAMB, 0.62), Vector3(x, FLOOR + JAMB * 0.5, 0)), STONE])
		stone.append([box, _slab(Vector3(0.76, 0.16, 0.8), Vector3(x, FLOOR + JAMB + 0.02, 0)), STONE_DARK])
		stone.append([box, _slab(Vector3(0.36, 0.14, 0.4), Vector3(x + side * 0.42, FLOOR + JAMB + 0.07, 0)), STONE])
		# Contrafuerte bajo, hacia fuera: el arco no parece una lámina de canto.
		stone.append([box, Transform3D(Basis(Vector3.BACK, side * -0.22) * Basis.from_scale(Vector3(0.42, 0.95, 0.5)), Vector3(x + side * 0.52, FLOOR + 0.42, -0.05)), STONE_DARK])
		stone.append([PropFactory.blob_lite(0, 0.22), _slab(Vector3(0.5, 0.34, 0.5), Vector3(x + side * 0.95, 0.16, 0.55)), STONE_DARK])
	var spring := FLOOR + JAMB
	var count := 9
	for i in count:
		var angle := PI * (i + 0.5) / count
		var keystone := i == count / 2
		var at := Vector3(cos(angle) * RADIUS, spring + sin(angle) * RADIUS, 0)
		var size := Vector3(0.62, 0.64, 0.7) if keystone else Vector3(0.56, 0.52, 0.56 if i % 2 == 0 else 0.62)
		var tone := STONE if i % 2 == 1 else STONE_DARK
		if keystone:
			at.y += 0.05
			# Remate dorado: una cinta sobre la clave.
			stone.append([box, _slab(Vector3(0.5, 0.1, 0.56), at + Vector3(0, 0.34, 0)), GOLD_TRIM])
		stone.append([box, Transform3D(Basis(Vector3.BACK, angle - PI * 0.5) * Basis.from_scale(size), at), tone])
	_add_mesh(PropFactory.painted(stone), ToonMaterials.vertex_colored(0.25, true))
	# Lo que se enciende: la gema de la clave y una runa en cada pilar.
	var glow: Array = []
	var white := Color.WHITE
	glow.append([PropFactory.crystal(), _slab(Vector3(0.24, 0.3, 0.14), Vector3(0, spring + RADIUS + 0.03, 0.36)), white])
	for side: float in [-1.0, 1.0]:
		# Runa: un rombo y una raya debajo, en la cara del pilar.
		glow.append([box, Transform3D(Basis(Vector3.BACK, PI * 0.25) * Basis.from_scale(Vector3(0.2, 0.2, 0.05)), Vector3(side * RADIUS, FLOOR + JAMB * 0.62, 0.32)), white])
		glow.append([box, _slab(Vector3(0.08, 0.22, 0.05), Vector3(side * RADIUS, FLOOR + JAMB * 0.62 - 0.3, 0.32)), white])
		# Y un cristal sobre cada capitel.
		glow.append([PropFactory.crystal(), _slab(Vector3(0.13, 0.26, 0.13), Vector3(side * (RADIUS + 0.42), FLOOR + JAMB + 0.4, 0.0)), white])
	_glow = MeshInstance3D.new()
	_glow.name = "Glow"
	_glow.mesh = PropFactory.painted(glow)
	_glow.material_override = ToonMaterials.toon(RUNE_OFF, 0.3, false)
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_glow)
	_veil = MeshInstance3D.new()
	_veil.name = "Veil"
	_veil.mesh = _veil_mesh(RADIUS - 0.27, JAMB, 1.9, 1.25)
	var material := ShaderMaterial.new()
	material.shader = VEIL_SHADER
	material.set_shader_parameter(&"tint", _color)
	material.set_shader_parameter(&"power", 0.0)
	_veil.material_override = material
	_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_veil.position = Vector3(0, FLOOR, 0)
	add_child(_veil)


static func _slab(size: Vector3, at: Vector3) -> Transform3D:
	return Transform3D(Basis.from_scale(size), at)


## Material del velo, para precalentar su shader (ShaderPrewarm).
static func veil_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = VEIL_SHADER
	return material


## El hueco del arco (jambas rectas y medio punto) como abanico desde su centro, y delante,
## tumbado, el charco de luz. COLOR.r: 0 velo, 1 suelo; COLOR.g: 0 centro, 1 borde.
static func _veil_mesh(half: float, jamb: float, pool_width: float, pool_depth: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim: Array[Vector3] = [Vector3(-half, 0, 0), Vector3(-half, jamb, 0)]
	var arc := 12
	for i in range(1, arc):
		var angle := PI - PI * i / arc
		rim.append(Vector3(cos(angle) * half, jamb + sin(angle) * half, 0))
	rim.append(Vector3(half, jamb, 0))
	rim.append(Vector3(half, 0, 0))
	var height := jamb + half
	var center := Vector3(0, jamb * 0.85, 0)
	var uv := func(point: Vector3) -> Vector2:
		return Vector2(0.5 + point.x / (2.0 * half), 0.5 - (point.y - center.y) / height)
	for i in rim.size():
		var a := rim[i]
		var b := rim[(i + 1) % rim.size()]
		for corner: Array in [[center, 0.0], [a, 1.0], [b, 1.0]]:
			tool.set_color(Color(0.0, corner[1], 0.0))
			tool.set_uv(uv.call(corner[0]))
			tool.add_vertex(corner[0])
	var middle := Vector3(0, -FLOOR + 0.1, 0.75 + pool_depth * 0.5)
	var around := 14
	for i in around:
		var a0 := TAU * i / around
		var a1 := TAU * (i + 1) / around
		var corners: Array = [[middle, 0.0], [middle + Vector3(cos(a0) * pool_width, 0, sin(a0) * pool_depth), 1.0], [middle + Vector3(cos(a1) * pool_width, 0, sin(a1) * pool_depth), 1.0]]
		for corner: Array in corners:
			tool.set_color(Color(1.0, corner[1], 0.0))
			tool.set_uv(Vector2(0.5, 0.5))
			tool.add_vertex(corner[0])
	return tool.commit()


func _add_mesh(mesh: Mesh, material: Material) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	add_child(instance)
