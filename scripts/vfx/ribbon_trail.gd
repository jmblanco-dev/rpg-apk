class_name RibbonTrail
extends MeshInstance3D
## Estela en cinta (v0.67.0) para lo que vuela: proyectiles mágicos y flechas. Una cinta
## horizontal (la cámara mira desde arriba) que sigue a `target`, ancha y brillante en la
## cabeza y fina y apagada en la cola. Vive en la escena, no en el proyectil: cuando éste
## desaparece, `release()` deja que la cola se apague sola y luego se borra.
## Un único material para todas (color por vértice).

const MAX_SAMPLES := 24

var target: Node3D
var color := Color(0.6, 0.85, 1.0)
var width: float = 0.3
var lifetime: float = 0.18
## Núcleo blanco en el centro de la cinta (0 = sólo color).
var core: float = 0.6

## Cada muestra: [posición, edad].
var _samples: Array = []
var _emitting := true
var _mesh := ImmediateMesh.new()

static var _material: StandardMaterial3D


## Crea una estela que sigue a `node` y la añade a la escena actual.
static func follow(node: Node3D, color_: Color, width_: float, lifetime_: float, core_: float = 0.6) -> RibbonTrail:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.current_scene == null or node == null:
		return null
	var trail := RibbonTrail.new()
	trail.name = "RibbonTrail"
	trail.target = node
	trail.color = color_
	trail.width = width_
	trail.lifetime = lifetime_
	trail.core = core_
	tree.current_scene.add_child(trail)
	return trail


## Deja de seguir: la cola se apaga y la estela se borra sola.
func release() -> void:
	_emitting = false
	target = null


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		# v1.0.1: mezcla normal; sumada, sobre la hierba clara quedaba blanca y sin color.
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_material.vertex_color_use_as_albedo = true
		_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	material_override = _material


func _process(delta: float) -> void:
	for sample: Array in _samples:
		sample[1] += delta
	while not _samples.is_empty() and float(_samples[0][1]) > lifetime:
		_samples.pop_front()
	if _emitting and is_instance_valid(target) and target.is_inside_tree():
		var at := target.global_position
		if _samples.is_empty() or (_samples[-1][0] as Vector3).distance_to(at) > 0.06:
			_samples.append([at, 0.0])
			if _samples.size() > MAX_SAMPLES:
				_samples.pop_front()
		else:
			_samples[-1] = [at, 0.0]
	elif _emitting:
		release()
	if not _emitting and _samples.is_empty():
		queue_free()
		return
	_draw()


func _draw() -> void:
	_mesh.clear_surfaces()
	var count := _samples.size()
	if count < 2:
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var edge := Color(color.r * color.r, color.g * color.g, color.b * color.b)
	var hot := color.lerp(Color(1, 1, 1), core)
	for i in count - 1:
		var a: Vector3 = _samples[i][0]
		var b: Vector3 = _samples[i + 1][0]
		var heading := b - a
		heading.y = 0.0
		if heading.length_squared() < 0.000001:
			continue
		var side := heading.normalized().cross(Vector3.UP)
		var ta := _strength(i, count)
		var tb := _strength(i + 1, count)
		var wa := width * 0.5 * ta
		var wb := width * 0.5 * tb
		# Dos tiras: borde de color y centro caliente (más fino).
		for strip: Array in [[1.0, edge, 0.85], [0.42, hot, 1.0]]:
			var k: float = strip[0]
			var tint: Color = strip[1]
			var gain: float = strip[2]
			var quad := [
				[a + side * wa * k, ta * gain], [a - side * wa * k, ta * gain],
				[b + side * wb * k, tb * gain], [b - side * wb * k, tb * gain],
			]
			for index in [0, 1, 2, 2, 1, 3]:
				_mesh.surface_set_color(Color(tint, clampf(quad[index][1], 0.0, 1.0)))
				_mesh.surface_add_vertex(quad[index][0])
	_mesh.surface_end()


## 0 en la cola, 1 en la cabeza; también se apaga con la edad.
func _strength(i: int, count: int) -> float:
	var along := float(i) / float(count - 1)
	var age := 1.0 - clampf(float(_samples[i][1]) / lifetime, 0.0, 1.0)
	return along * age
