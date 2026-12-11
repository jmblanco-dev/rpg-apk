class_name LingeringField
extends Node3D
## Zona de suelo que daña a intervalos durante unos segundos (p. ej. las
## réplicas de «Tierra quebrada»). Usa el marcador de suelo compartido de
## CombatFX, o, si se le da un efecto con pulse() (las grietas del golpe), lo
## hace latir en cada golpe de daño en lugar de dibujar el marcador.

var _combat: PlayerCombat
var _radius: float = 2.0
var _duration: float = 2.0
var _interval: float = 0.5
var _multiplier: float = 0.3
var _color: Color = Color(1, 0.6, 0.3)
var _elapsed: float = 0.0
var _tick_left: float = 0.0
var _marker: MeshInstance3D
var _visual: Node3D


static func spawn(combat: PlayerCombat, at: Vector3, radius: float, duration: float, interval: float, multiplier: float, color: Color, visual: Node3D = null) -> LingeringField:
	if not is_instance_valid(combat) or combat.get_tree() == null or combat.get_tree().current_scene == null:
		return null
	var field := LingeringField.new()
	field._combat = combat
	field._radius = radius
	field._duration = duration
	field._interval = maxf(0.05, interval)
	field._tick_left = field._interval
	field._multiplier = multiplier
	field._color = color
	field._visual = visual
	combat.get_tree().current_scene.add_child(field)
	field.global_position = Vector3(at.x, 0.0, at.z)
	return field


func _ready() -> void:
	if _visual:
		return
	_marker = CombatFX.create_ground_marker(_radius, Color(_color, 0.55))
	_marker.set_instance_shader_parameter(&"fill", 0.35)
	add_child(_marker)


func _physics_process(delta: float) -> void:
	_elapsed += delta
	if not is_instance_valid(_combat) or _elapsed >= _duration:
		_finish()
		return
	_tick_left -= delta
	if _tick_left <= 0.0:
		_tick_left += _interval
		var center := global_position
		for enemy in _combat.enemies_in_radius(center, _radius):
			_combat.deal_damage(enemy, _multiplier, 1.5, center, -1, true)
		if _visual and is_instance_valid(_visual) and _visual.has_method(&"pulse"):
			_visual.call(&"pulse")
		else:
			CombatFX.burst(center + Vector3(0, 0.1, 0), _color, 6, 2.4, 0.13, 0.35, -12.0, 80.0)
	# Pulso suave del marcador mientras dura.
	if _marker:
		var pulse := _radius * (1.0 + 0.05 * sin(_elapsed * 9.0))
		_marker.scale = Vector3(pulse, 1.0, pulse)


func _finish() -> void:
	set_physics_process(false)
	if _marker == null:
		queue_free()
		return
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3(0.05, 1, 0.05), 0.25).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)
