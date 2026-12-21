class_name WeaponTrail
extends MeshInstance3D
## Estela de un arma: cinta entre la base y la punta de la hoja que se
## desvanece en `lifetime` segundos. Se dibuja en coordenadas de mundo
## (top_level) con un ImmediateMesh; sólo añade muestras mientras `emitting`.

@export var lifetime: float = 0.14
## Separación mínima (m) entre muestras para no acumular puntos parados.
@export var min_step: float = 0.04

var emitting: bool = false
## Multiplica la duración de la estela y la ensancha hacia la empuñadura
## (habilidades de giro). 1 = normal.
var boost: float = 1.0
var color := Color(0.75, 0.92, 1.0)

var _source: Node3D
var _base := Vector3.ZERO
var _tip := Vector3(0, -1, 0)
## Cada muestra: [base_mundo, punta_mundo, edad].
var _samples: Array = []
var _mesh := ImmediateMesh.new()


## `source`: nodo que lleva la hoja; `base`/`tip`: extremos en su espacio local.
func setup(source: Node3D, base: Vector3, tip: Vector3) -> void:
	_source = source
	_base = base
	_tip = tip
	_samples.clear()


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	mesh = _mesh
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# v0.88.0: mezcla normal; sumada se lavaba sobre la hierba clara y casi no se veía.
	material.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	material.no_depth_test = false
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	material_override = material


## Cuánto se ha movido la punta en los últimos `window` segundos (dirección del tajo).
func tip_motion(window: float = 0.08) -> Vector3:
	if _samples.size() < 2:
		return Vector3.ZERO
	var newest: Vector3 = _samples[-1][1]
	var oldest := newest
	for i in range(_samples.size() - 1, -1, -1):
		if float(_samples[i][2]) > window:
			break
		oldest = _samples[i][1]
	return newest - oldest


func clear() -> void:
	_samples.clear()
	_mesh.clear_surfaces()


func _process(delta: float) -> void:
	for sample: Array in _samples:
		sample[2] += delta
	while not _samples.is_empty() and _samples[0][2] > lifetime * boost:
		_samples.pop_front()
	if emitting and _source and is_instance_valid(_source) and _source.is_inside_tree():
		var base := _source.global_transform * _base
		var tip := _source.global_transform * _tip
		if _samples.is_empty() or (_samples[-1][1] as Vector3).distance_to(tip) >= min_step:
			_samples.append([base, tip, 0.0])
		else:
			_samples[-1] = [base, tip, 0.0]
	_draw()


func _draw() -> void:
	_mesh.clear_surfaces()
	if _samples.size() < 2:
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var count := _samples.size()
	for i in count:
		var sample: Array = _samples[i]
		var fade := 1.0 - clampf(float(sample[2]) / (lifetime * boost), 0.0, 1.0)
		# Más fino y transparente en la cola; la punta brilla más que la base.
		var along := float(i) / float(count - 1)
		var alpha := fade * lerpf(0.15, 0.85, along)
		var base: Vector3 = sample[0]
		var tip: Vector3 = sample[1]
		_mesh.surface_set_color(Color(color.r, color.g, color.b, alpha * 0.25))
		_mesh.surface_add_vertex(base.lerp(tip, 0.35 if boost <= 1.0 else 0.1))
		_mesh.surface_set_color(Color(color.r, color.g, color.b, alpha))
		_mesh.surface_add_vertex(tip)
	_mesh.surface_end()
