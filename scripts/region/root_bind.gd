class_name RootBind
extends Node3D
## Raíces que atan a un enemigo un momento (Cántaro de savia, v0.56.0): cuatro raíces que
## brotan del suelo y se curvan sobre él. Una malla compartida que se escala al tamaño del
## enemigo; crece, aguanta y se hunde.

static var _mesh: Mesh

var _radius := 0.6
var _time := 2.4


func setup(radius: float, duration: float) -> void:
	_radius = maxf(0.4, radius)
	_time = duration


func _ready() -> void:
	var node := MeshInstance3D.new()
	node.mesh = bind_mesh()
	node.material_override = ToonMaterials.vertex_colored(0.3, true)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	var size := Vector3(_radius, _radius * 0.9 + 0.4, _radius)
	scale = size * Vector3(1, 0.05, 1)
	# El nodo cuelga del enemigo: que no gire con él.
	top_level = true
	global_position = (get_parent() as Node3D).global_position
	var tween := create_tween()
	tween.tween_property(self, ^"scale", size, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(maxf(0.1, _time - 0.45))
	tween.tween_property(self, ^"scale", size * Vector3(1, 0.05, 1), 0.25)
	tween.tween_callback(queue_free)


## Cuatro raíces de radio 1 y alto 1 (se escalan al enemigo).
static func bind_mesh() -> Mesh:
	if _mesh == null:
		var parts: Array = []
		for k in 4:
			var angle := TAU * k / 4.0 + 0.4
			var out := Vector3(cos(angle), 0, sin(angle))
			var points := [out * 1.15, out * 1.2 + Vector3(0, 0.45, 0), out * 0.9 + Vector3(0, 0.85, 0), out * 0.45 + Vector3(0, 1.0, 0)]
			parts.append_array(SapRoots.vine(points, 0.13, 0.07, SapRoots.ROOT_LIVE, 2))
		_mesh = PropFactory.painted(parts)
	return _mesh
