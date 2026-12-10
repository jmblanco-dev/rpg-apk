class_name ShadowDanceFX
extends Node3D
## Danza de sombras: el recorrido de todas las acometidas queda dibujado como una
## línea quebrada morada (tinta ancha debajo y núcleo brillante) que se apaga al
## terminar; cada enemigo atravesado recibe un destello en cruz (cut()).

const WIDTH := 0.2
const HEIGHT := 0.9
const FADE := 0.45
## Separación mínima entre puntos del recorrido.
const STEP := 0.25
const INK := Color(0.16, 0.08, 0.24)

var color := Color(0.7, 0.42, 1.0)

var _points := PackedVector3Array()
var _mesh := ImmediateMesh.new()
var _finished := -1.0


static func spawn(color_: Color) -> ShadowDanceFX:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.current_scene == null:
		return null
	var fx := ShadowDanceFX.new()
	fx.name = "ShadowDance"
	fx.color = color_
	tree.current_scene.add_child(fx)
	return fx


## Cruz de dos tajos de frente a la cámara sobre `at`.
static func cut(at: Vector3, color_: Color) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.current_scene == null:
		return
	var root := Node3D.new()
	root.name = "ShadowCut"
	tree.current_scene.add_child(root)
	root.global_position = at
	var camera := tree.root.get_viewport().get_camera_3d()
	if camera:
		root.look_at(camera.global_position, Vector3.UP, true)
	var material := ToonMaterials.unshaded(Color(color_.r * 1.3, color_.g * 1.3, color_.b * 1.3, 0.95), true, true)
	for i in 2:
		var stroke := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(1.0, 0.14)
		stroke.mesh = quad
		stroke.material_override = material
		stroke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stroke.rotation.z = PI * 0.25 if i == 0 else -PI * 0.25
		stroke.scale = Vector3(0.05, 1.0, 1.0)
		root.add_child(stroke)
		var tween := stroke.create_tween()
		# El segundo tajo un instante después: "zas, zas".
		tween.tween_interval(0.05 * i)
		tween.tween_property(stroke, "scale", Vector3(1.9, 1.0, 1.0), 0.08).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tween.tween_property(stroke, "scale", Vector3(2.1, 0.1, 1.0), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	root.create_tween().tween_interval(0.36).finished.connect(root.queue_free)
	CombatFX.burst(at, Color(1.1, 0.8, 1.4), 6, 4.0, 0.08, 0.25, 0.0, 180.0)


func add_point(at: Vector3) -> void:
	var point := Vector3(at.x, at.y + HEIGHT, at.z)
	if _points.is_empty() or _points[_points.size() - 1].distance_to(point) >= STEP:
		_points.append(point)
	else:
		_points[_points.size() - 1] = point


## Fin de la danza: el recorrido se apaga y se libera.
func finish() -> void:
	if _finished < 0.0:
		_finished = 0.0


func _process(delta: float) -> void:
	var fade := 1.0
	if _finished >= 0.0:
		_finished += delta
		fade = 1.0 - clampf(_finished / FADE, 0.0, 1.0)
		if _finished >= FADE:
			queue_free()
			return
	_draw(fade)


func _draw(fade: float) -> void:
	_mesh.clear_surfaces()
	if _points.size() < 2:
		return
	if get_child_count() == 0:
		var node := MeshInstance3D.new()
		node.mesh = _mesh
		node.material_override = GroundFissureFX.material()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		node.top_level = true
		node.global_transform = Transform3D.IDENTITY
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	# Tinta ancha debajo y núcleo más fino encima (un pelo más alto).
	_ribbon(WIDTH, Color(INK, 0.75 * fade), 0.0)
	_ribbon(WIDTH * 0.45, Color(color.lerp(Color(1, 0.9, 1), 0.3), fade), 0.01)
	_mesh.surface_end()


## Cinta plana (mira hacia arriba) a lo largo del recorrido; más fina en la cola.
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
		var wa := width * lerpf(0.35, 1.0, float(i) / (count - 1))
		var wb := width * lerpf(0.35, 1.0, float(i + 1) / (count - 1))
		var up := Vector3(0, lift, 0)
		var quad := [a + side * wa + up, a - side * wa + up, b + side * wb + up, b - side * wb + up]
		for index: int in [0, 1, 2, 2, 1, 3]:
			_mesh.surface_set_color(tint)
			_mesh.surface_add_vertex(quad[index])
