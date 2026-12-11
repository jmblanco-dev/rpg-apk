class_name EtherOrbFX
extends Node3D
## Esfera de Éter: viste un MagicProjectile con cuerpo toon, contorno de tinta,
## dos anillos que giran inclinados y brillitos que salen por detrás y viajan
## con el orbe (coordenadas locales: no se quedan por donde pasa). Todo va
## colgado del proyectil y muere con él; este nodo sólo gira los anillos.

const INK := Color(0.16, 0.08, 0.26)

var color := Color(0.75, 0.5, 1.0)

var _orb: MagicProjectile
var _size := 0.55
var _rings: Array[Node3D] = []

static var _ring_materials: Dictionary = {}
static var _ink_material: StandardMaterial3D
static var _sparkle_mesh: ArrayMesh
static var _sparkle_material: StandardMaterial3D
static var _sparkle_fade: Gradient


## Viste `orb` (ya en escena) con anillos y estela del color `color_`.
static func attach(orb: MagicProjectile, color_: Color) -> EtherOrbFX:
	if orb == null or not orb.is_inside_tree():
		return null
	var fx := EtherOrbFX.new()
	fx.name = "EtherOrbFX"
	fx._orb = orb
	fx._size = orb.spec.size
	fx.color = color_
	orb.get_parent().add_child(fx)
	fx._build()
	return fx


## Materiales a precalentar.
static func materials() -> Array[Material]:
	return [ring_material(Color(0.75, 0.5, 1.0)), body_material(Color(0.75, 0.5, 1.0)), ink_material(), sparkle_material()]


## Brillito: estrella de cuatro puntas siempre de frente a la cámara; toma el
## color de la partícula (vertex color).
static func sparkle_material() -> StandardMaterial3D:
	if _sparkle_material == null:
		_sparkle_material = StandardMaterial3D.new()
		_sparkle_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_sparkle_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_sparkle_material.vertex_color_use_as_albedo = true
		_sparkle_material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		# Sin esto el billboard descarta la escala de cada partícula (y la curva que las encoge).
		_sparkle_material.billboard_keep_scale = true
		_sparkle_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _sparkle_material


static func sparkle_mesh() -> ArrayMesh:
	if _sparkle_mesh == null:
		var thin := 0.28
		var vertices := PackedVector3Array([
			Vector3(0, 1, 0), Vector3(thin, 0, 0), Vector3(0, -1, 0), Vector3(-thin, 0, 0),
			Vector3(1, 0, 0), Vector3(0, thin, 0), Vector3(-1, 0, 0), Vector3(0, -thin, 0)])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3, 4, 5, 6, 4, 6, 7])
		_sparkle_mesh = ArrayMesh.new()
		_sparkle_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_sparkle_fade = Gradient.new()
		_sparkle_fade.set_color(0, Color(1, 1, 1, 1))
		_sparkle_fade.set_color(1, Color(1, 1, 1, 0))
		# Brillan enteros casi toda su vida y se apagan al final (ya encogen solos).
		_sparkle_fade.add_point(0.65, Color(1, 1, 1, 1))
	return _sparkle_mesh


static func ring_material(color_: Color) -> StandardMaterial3D:
	var key := color_.to_html()
	if not _ring_materials.has(key):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = color_.lerp(Color.WHITE, 0.35)
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_ring_materials[key] = material
	return _ring_materials[key]


## Cuerpo: el mismo toon que slimes y setas (con brillo y algo de emisión), para
## que el orbe tenga volumen y color fuerte; los no sombreados salen lavados.
static func body_material(color_: Color) -> Material:
	return ToonMaterials.toon(color_, 0.55, false, color_, 0.45, 0.8)


## Contorno: esfera algo mayor, oscura y por dentro (sólo caras traseras), como el toon.
static func ink_material() -> StandardMaterial3D:
	if _ink_material == null:
		_ink_material = StandardMaterial3D.new()
		_ink_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ink_material.albedo_color = INK
		_ink_material.cull_mode = BaseMaterial3D.CULL_FRONT
	return _ink_material


func _build() -> void:
	var ink := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 14
	sphere.rings = 7
	ink.mesh = sphere
	ink.material_override = ink_material()
	ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ink.scale = Vector3.ONE * _size * 1.2
	_orb.add_child(ink)
	# Cuerpo opaco del color (el brillo aditivo del proyectil va encima): sin él,
	# sobre la arena clara el orbe se quedaba en una mancha blanca.
	var body := MeshInstance3D.new()
	body.mesh = sphere
	body.material_override = body_material(color)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.scale = Vector3.ONE * _size * 1.08
	_orb.add_child(body)
	_orb.dim_glow(1.0)
	_orb.trail_sparks = false
	_orb.from_skill = true
	for i in 2:
		var pivot := Node3D.new()
		_orb.add_child(pivot)
		pivot.rotation = Vector3(deg_to_rad(65.0 if i == 0 else -50.0), 0.0, deg_to_rad(20.0 if i == 0 else -35.0))
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		var radius := _size * (1.45 if i == 0 else 1.75)
		torus.inner_radius = radius - 0.035
		torus.outer_radius = radius + 0.035
		torus.rings = 24
		torus.ring_segments = 4
		ring.mesh = torus
		ring.material_override = ring_material(color)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(ring)
		_rings.append(ring)
	_orb.add_child(_sparkles())


## Emisor de brillitos en coordenadas del orbe: salen por detrás, frenan y se
## apagan enseguida, así siempre van pegados a su cola.
func _sparkles() -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.name = "Sparkles"
	particles.mesh = sparkle_mesh()
	particles.material_override = sparkle_material()
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.local_coords = true
	particles.amount = 14
	particles.lifetime = 0.6
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	# Nacen en la parte trasera del orbe, no a su alrededor.
	particles.position = -_orb.direction * _size * 1.0
	particles.emission_sphere_radius = _size * 0.5
	particles.direction = -_orb.direction
	particles.spread = 35.0
	particles.gravity = Vector3.ZERO
	particles.initial_velocity_min = 2.0
	particles.initial_velocity_max = 3.4
	particles.damping_min = 2.5
	particles.damping_max = 3.5
	particles.angle_min = -30.0
	particles.angle_max = 30.0
	particles.scale_amount_min = _size * 0.45
	particles.scale_amount_max = _size * 0.75
	# Giran un poco: titilan.
	particles.angular_velocity_min = -180.0
	particles.angular_velocity_max = 180.0
	particles.scale_amount_curve = CombatFX.shrink_curve()
	particles.color = color.darkened(0.05)
	particles.color_ramp = _sparkle_fade
	particles.emitting = true
	return particles


func _process(delta: float) -> void:
	if not is_instance_valid(_orb) or _orb.is_queued_for_deletion():
		queue_free()
		return
	for i in _rings.size():
		_rings[i].rotation.y += delta * (5.0 if i == 0 else -3.5)
