class_name ForestFirefly
extends Node3D
## Una luciérnaga apagada del Bosque Esmeralda (misión de Pip, docs/STORY.md §8.2):
## una lucecita gris que flota y parpadea. Al pasar cerca (`collect`) se enciende,
## sube hacia el héroe y desaparece en chispas. main.gd decide cuándo se pueden
## recoger (`active`) y lo guarda.

const DIM := Color(0.78, 0.74, 0.9, 0.85)
const BRIGHT := Color(1.4, 1.5, 0.6, 1.0)
## Distancia a la que se recoge al pasar.
const REACH := 1.7

var index: int = 0
var active: bool = false:
	set(value):
		active = value
		visible = value
var _glow: MeshInstance3D
var _halo: MeshInstance3D
var _time: float = 0.0
var _collected := false


func _ready() -> void:
	_time = index * 1.7
	_glow = _sphere(0.09, ToonMaterials.unshaded(DIM, true, true).duplicate())
	_halo = _sphere(0.26, ToonMaterials.unshaded(Color(0.7, 0.66, 0.9, 0.18), true, true))
	visible = active
	var marker := MinimapMarker.new()
	marker.kind = MinimapMarker.Kind.OBJECTIVE
	marker.pin_to_edge = false
	add_child(marker)


func _process(delta: float) -> void:
	if _collected or not visible:
		return
	_time += delta
	position.y = 1.0 + sin(_time * 1.8) * 0.18
	_glow.position.x = sin(_time * 0.9) * 0.25
	_glow.position.z = cos(_time * 1.3) * 0.2
	_halo.position = _glow.position
	var pulse := 0.6 + 0.4 * absf(sin(_time * 2.4))
	_halo.scale = Vector3.ONE * pulse


## Se enciende y vuela hacia `target` (el héroe). Devuelve false si ya se recogió.
func collect(target: Node3D) -> bool:
	if _collected or not active:
		return false
	_collected = true
	for child in get_children():
		if child is MinimapMarker:
			child.queue_free()
	var material := _glow.material_override as StandardMaterial3D
	material.albedo_color = BRIGHT
	var from := global_position + _glow.position
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		if is_instance_valid(target):
			var to := target.global_position + Vector3(0, 1.3, 0)
			global_position = from.lerp(to, t) + Vector3(0, sin(t * PI) * 1.2, 0) - _glow.position, 0.0, 1.0, 0.55).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func() -> void:
		CombatFX.burst(global_position + _glow.position, Color(1.3, 1.4, 0.6), 10, 2.0, 0.06, 0.5, 0.0, 180.0)
		queue_free())
	return true


func _sphere(radius: float, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 5
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance
