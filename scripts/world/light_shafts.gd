class_name LightShafts
extends Node3D
## Rayos de luz entre los árboles del bosque (v0.70.0). Unas pocas franjas inclinadas,
## aditivas y de bordes suaves, que aparecen y se apagan despacio
## alrededor de lo que ve la cámara (como AmbientDrift: no se reparten por todo el mapa).
##
## Cada rayo es un quad con su propia transparencia (`instance uniform`): una sola malla y
## un solo material para todos.

const COUNT := 5
## Zona alrededor del héroe donde nacen (medio ancho x, z) y alto del rayo.
const AREA := Vector2(10.0, 7.0)
const LENGTH := 10.0
const LIFE := Vector2(5.0, 9.0)
const COLOR := Color(1.0, 0.93, 0.7)
## Inclinación en pantalla (hacia la izquierda por cada metro hacia arriba).
const TILT := 0.45

static var _mesh: QuadMesh
static var _material: ShaderMaterial

var follow: Node3D
var _shafts: Array[MeshInstance3D] = []
var _age: PackedFloat32Array = []
var _life: PackedFloat32Array = []
var _strength: PackedFloat32Array = []
var _rng := RandomNumberGenerator.new()


static func create(follow_: Node3D) -> LightShafts:
	var shafts := LightShafts.new()
	shafts.name = "LightShafts"
	shafts.follow = follow_
	return shafts


func _ready() -> void:
	_rng.seed = 7
	for i in COUNT:
		var shaft := MeshInstance3D.new()
		shaft.mesh = _quad()
		shaft.material_override = _shaft_material().duplicate()
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shaft)
		_shafts.append(shaft)
		_age.append(0.0)
		_life.append(1.0)
		_strength.append(0.0)
		_respawn(i)
		# Que no nazcan todos a la vez.
		_age[i] = _rng.randf() * _life[i]


func _process(delta: float) -> void:
	for i in _shafts.size():
		_age[i] += delta
		if _age[i] >= _life[i]:
			_respawn(i)
		var t := _age[i] / _life[i]
		var fade := smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(0.65, 1.0, t))
		(_shafts[i].material_override as ShaderMaterial).set_shader_parameter(&"fade", clampf(fade * _strength[i], 0.0, 1.0))


func _respawn(index: int) -> void:
	_age[index] = 0.0
	_life[index] = _rng.randf_range(LIFE.x, LIFE.y)
	_strength[index] = _rng.randf_range(0.55, 1.0)
	var center := follow.global_position if follow and is_instance_valid(follow) else Vector3.ZERO
	# Más bien detrás del héroe (arriba en pantalla, -X -Z): delante taparía la acción.
	var ground := center + Vector3(_rng.randf_range(-AREA.x, AREA.x * 0.4), 0.0, _rng.randf_range(-AREA.y, AREA.y * 0.4))
	# v1.0.1: el rayo se apoya en la altura real (sobre una loma acababa en un corte).
	ground.y = Ground.height_at(ground)
	# En el plano de la pantalla y bajando desde arriba a la izquierda (de donde viene la
	# luz: las sombras caen hacia abajo a la derecha). Con la dirección real del sol, que
	# llega casi desde detrás de la cámara, los rayos se veían de punta, como manchas.
	var camera := get_viewport().get_camera_3d()
	var screen_basis := camera.global_basis if camera else Basis.IDENTITY
	var beam := (screen_basis.y - screen_basis.x * TILT).normalized()
	var to_camera := screen_basis.z
	var right := beam.cross(to_camera).normalized()
	var normal := right.cross(beam).normalized()
	# v1.0.1: finos (antes de 1,6 a 3,2 m): anchos y cortos parecían manchas pálidas.
	var width := _rng.randf_range(0.9, 1.7)
	var shaft := _shafts[index]
	shaft.global_transform = Transform3D(Basis(right * width, beam * LENGTH, normal), ground + beam * LENGTH * 0.5)


static func _quad() -> QuadMesh:
	if _mesh == null:
		_mesh = QuadMesh.new()
		_mesh.size = Vector2.ONE
	return _mesh


static func _shaft_material() -> ShaderMaterial:
	if _material:
		return _material
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.93, 0.7, 1.0);
// v0.83.0: uniforme del material de cada rayo (no por instancia: ver interact_glint).
uniform float fade = 0.0;

void fragment() {
	// UV.y = 0 arriba (copa), 1 abajo (suelo): fuerte arriba y se deshace al bajar.
	// v1.0.1: se deshace antes de llegar al suelo; sobre la tierra clara dejaba manchas.
	float along = smoothstep(0.0, 0.25, UV.y) * (1.0 - smoothstep(0.3, 0.92, UV.y));
	// v1.0: sin pow (base negativa en el borde = NaN en GPU de móvil: franjas de luz).
	float s = max(sin(UV.x * 3.14159), 0.0);
	// v1.0.1: hebras dentro del haz, para que se lea como rayo y no como mancha.
	float strands = 0.5 + 0.5 * sin(UV.x * 17.0 + 1.3) * sin(UV.x * 7.0 + TIME * 0.15);
	float across = s * mix(0.35, 1.0, strands);
	// Un poco de ondulación lenta a lo largo, para que no sea una franja plana.
	float shimmer = 0.85 + 0.15 * sin(UV.y * 9.0 - TIME * 0.8 + UV.x * 3.0);
	ALBEDO = clamp(tint.rgb, vec3(0.0), vec3(1.0));
	ALPHA = clamp(along * across * shimmer * fade * 0.5, 0.0, 0.6);
}
"""
	_material = ShaderMaterial.new()
	_material.shader = shader
	_material.set_shader_parameter(&"tint", COLOR)
	return _material
