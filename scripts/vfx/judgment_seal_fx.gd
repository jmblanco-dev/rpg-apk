class_name JudgmentSealFX
extends Node3D
## Impacto del Salto del Juicio: un sello dorado se estampa en el suelo (aparece
## grande y se encoge de golpe), gira despacio mientras dura el aturdimiento y se
## apaga; a la vez cae un rayo de luz fino desde el cielo que se cierra.

const SHADER := preload("res://shaders/seal.gdshader")
const STAMP := 0.12
const FADE := 0.4

static var _material: ShaderMaterial

var color := Color(1.0, 0.82, 0.3)
var radius: float = 3.0
## Segundos que el sello se queda (el aturdimiento).
var hold: float = 1.2
## Rayo desde el cielo al estamparse (la Tormenta arcana no lo usa).
var beam: bool = true
## Vueltas del dibujo por segundo (en las unidades del shader).
var spin_speed: float = 0.8

var _age := 0.0
var _seal: MeshInstance3D


static func spawn(at: Vector3, radius_: float, hold_: float, color_: Color, beam_: bool = true, spin_speed_: float = 0.8) -> JudgmentSealFX:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.current_scene == null:
		return null
	var fx := JudgmentSealFX.new()
	fx.name = "JudgmentSeal"
	fx.radius = radius_
	fx.hold = hold_
	fx.color = color_
	fx.beam = beam_
	fx.spin_speed = spin_speed_
	tree.current_scene.add_child(fx)
	fx.global_position = Vector3(at.x, 0.05, at.z)
	return fx


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
	return _material


func _ready() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(2, 2)
	_seal = MeshInstance3D.new()
	_seal.mesh = plane
	_seal.material_override = material()
	_seal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_seal.set_instance_shader_parameter(&"tint", color)
	add_child(_seal)
	if beam:
		_beam()
	_apply()


## Rayo desde el cielo: un cilindro alto y fino que se cierra.
func _beam() -> void:
	var beam := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1.0
	mesh.bottom_radius = 1.0
	mesh.height = 1.0
	mesh.radial_segments = 10
	mesh.rings = 1
	mesh.cap_top = false
	mesh.cap_bottom = false
	beam.mesh = mesh
	beam.material_override = ToonMaterials.unshaded(Color(1.0, 0.95, 0.7, 0.85), true, true)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	beam.position.y = 5.0
	beam.scale = Vector3(0.5, 10.0, 0.5)
	var tween := beam.create_tween()
	tween.tween_property(beam, "scale", Vector3(0.02, 10.0, 0.02), 0.28).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tween.tween_callback(beam.queue_free)


func _process(delta: float) -> void:
	_age += delta
	if _age >= STAMP + hold + FADE:
		queue_free()
		return
	_apply()


func _apply() -> void:
	# Estampa: de 1,35 a 1 en STAMP; luego quieto hasta apagarse.
	var stamp := clampf(_age / STAMP, 0.0, 1.0)
	var size := radius * lerpf(1.35, 1.0, 1.0 - pow(1.0 - stamp, 3.0))
	_seal.scale = Vector3(size, 1.0, size)
	var fade := 1.0 - clampf((_age - STAMP - hold) / FADE, 0.0, 1.0)
	_seal.set_instance_shader_parameter(&"intensity", stamp * fade)
	_seal.set_instance_shader_parameter(&"spin", _age * spin_speed)
