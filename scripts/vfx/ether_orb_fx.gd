class_name EtherOrbFX
extends Node3D
## Esfera de Éter: viste un MagicProjectile con un contorno de tinta, dos
## anillos que giran inclinados y una estela suave que se afina hacia atrás.
## Los anillos van colgados del proyectil (mueren con él); la estela vive en la
## escena y se recoge sola cuando el orbe desaparece.

const TRAIL_LENGTH := 3.0
## Puntos de la estela (cada uno, al moverse el orbe STEP metros).
const STEP := 0.15
const RECOLLECT := 0.3
const INK := Color(0.16, 0.08, 0.26)

var color := Color(0.75, 0.5, 1.0)

var _orb: MagicProjectile
var _size := 0.55
var _rings: Array[Node3D] = []
var _points := PackedVector3Array()
var _mesh := ImmediateMesh.new()
var _gone := -1.0
var _age := 0.0

static var _ring_materials: Dictionary = {}
static var _ink_material: StandardMaterial3D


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
	return [ring_material(Color(0.75, 0.5, 1.0)), body_material(Color(0.75, 0.5, 1.0)), ink_material()]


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
	var trail := MeshInstance3D.new()
	trail.mesh = _mesh
	trail.material_override = GroundFissureFX.material()
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trail)


func _process(delta: float) -> void:
	_age += delta
	if is_instance_valid(_orb) and not _orb.is_queued_for_deletion() and _gone < 0.0:
		var at := _orb.global_position
		if _points.is_empty() or _points[_points.size() - 1].distance_to(at) >= STEP:
			_points.append(at)
		else:
			_points[_points.size() - 1] = at
		var keep := int(TRAIL_LENGTH / STEP) + 1
		if _points.size() > keep:
			_points = _points.slice(_points.size() - keep)
		for i in _rings.size():
			_rings[i].rotation.y += delta * (5.0 if i == 0 else -3.5)
	elif _gone < 0.0:
		_gone = 0.0
	if _gone >= 0.0:
		# El orbe ya no está: la estela se recoge hacia la punta y se libera.
		_gone += delta
		var drop := int(ceil(_points.size() * delta / RECOLLECT)) + 1
		_points = _points.slice(mini(drop, _points.size()))
		if _points.size() < 2 or _gone >= RECOLLECT:
			queue_free()
			return
	_draw()


func _draw() -> void:
	_mesh.clear_surfaces()
	var count := _points.size()
	if count < 2:
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_ribbon(_size * 1.1, Color(INK, 0.7), 0.0)
	_ribbon(_size * 0.85, Color(color, 0.95), 0.01)
	_ribbon(_size * 0.32, Color(color.lerp(Color.WHITE, 0.65), 1.0), 0.02)
	_mesh.surface_end()


## Cinta plana a la altura del orbe; ancha en la punta, nada en la cola.
func _ribbon(width: float, tint: Color, lift: float) -> void:
	var count := _points.size()
	for i in count - 1:
		var a := _points[i]
		var b := _points[i + 1]
		var along := b - a
		along.y = 0.0
		if along.length_squared() < 0.0001:
			continue
		var side := Vector3(along.z, 0, -along.x).normalized()
		var ta := float(i) / (count - 1)
		var tb := float(i + 1) / (count - 1)
		var up := Vector3(0, lift - 0.05, 0)
		var ca := Color(tint, tint.a * ta)
		var cb := Color(tint, tint.a * tb)
		var quad := [a + side * width * ta + up, a - side * width * ta + up, b + side * width * tb + up, b - side * width * tb + up]
		var colors := [ca, ca, cb, cb]
		for index: int in [0, 1, 2, 2, 1, 3]:
			_mesh.surface_set_color(colors[index])
			_mesh.surface_add_vertex(quad[index])
