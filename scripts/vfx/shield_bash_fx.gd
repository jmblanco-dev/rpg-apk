class_name ShieldBashFX
extends Node3D
## Embestida: mientras carga, un frente de energía curvo por delante del escudo
## (franjas que corren, el shader del remolino), el escudo brillando y polvo que
## salta de los pies. Al chocar con un enemigo, impact() estampa un emblema de
## escudo de frente a la cámara. Sigue al jugador y mira hacia donde carga.

const ARC_DEGREES := 130.0
const FADE := 0.15

static var _arc_mesh: ArrayMesh

var color := Color(0.45, 0.75, 1.0)

var _player: Player
var _front: MeshInstance3D
var _dust: CPUParticles3D
var _age := 0.0
var _stopping := -1.0
var _ghost := 0.0


static func spawn(player: Player, color_: Color) -> ShieldBashFX:
	var scene := player.get_tree().current_scene if player.is_inside_tree() else null
	if scene == null:
		return null
	var fx := ShieldBashFX.new()
	fx.name = "ShieldBash"
	fx._player = player
	fx.color = color_
	scene.add_child(fx)
	fx._follow()
	return fx


## Emblema de escudo que se abre y se apaga donde choca (de frente a la cámara).
static func impact(at: Vector3, color_: Color) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.current_scene == null:
		return
	var quad := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(2, 2)
	quad.mesh = mesh
	quad.material_override = JudgmentSealFX.material()
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.set_instance_shader_parameter(&"tint", color_)
	tree.current_scene.add_child(quad)
	quad.global_position = at
	var camera := tree.root.get_viewport().get_camera_3d()
	if camera:
		quad.look_at(camera.global_position, Vector3.UP, true)
	quad.scale = Vector3.ONE * 0.35
	var tween := quad.create_tween().set_parallel(true)
	tween.tween_property(quad, "scale", Vector3.ONE * 1.5, 0.26).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tween.tween_method(func(value: float) -> void:
		quad.set_instance_shader_parameter(&"intensity", value)
		quad.set_instance_shader_parameter(&"spin", (1.0 - value) * 2.0), 1.0, 0.0, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(quad.queue_free)
	CombatFX.burst(at, Color(color_.r * 1.4, color_.g * 1.4, color_.b * 1.4), 10, 5.0, 0.1, 0.3, -4.0, 180.0)


func stop() -> void:
	if _stopping < 0.0:
		_stopping = 0.0
		if _dust:
			_dust.emitting = false


func _ready() -> void:
	_front = MeshInstance3D.new()
	_front.mesh = _arc()
	_front.material_override = WhirlwindFX.materials()[0]
	_front.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_front.position = Vector3(0, 0.75, 0)
	_front.set_instance_shader_parameter(&"tint", color)
	_front.set_instance_shader_parameter(&"speed", 4.0)
	add_child(_front)
	_dust = CombatFX.kick_dust(Color(0.82, 0.72, 0.56))
	add_child(_dust)
	if _player and _player.model:
		_player.model.glow_offhand(Color(color, 0.85))


func _process(delta: float) -> void:
	_age += delta
	if _player == null or not is_instance_valid(_player) or not _player.is_inside_tree():
		queue_free()
		return
	_follow()
	if _stopping < 0.0:
		_ghost -= delta
		if _ghost <= 0.0:
			# v1.0.1: menos siluetas y más tenues (se suman: apiladas quemaban al héroe en blanco).
			_ghost = 0.1
			CombatFX.afterimage(_player.model, Color(color.r * 0.7, color.g * 0.8, color.b, 0.2))
	var grow := clampf(_age / 0.06, 0.0, 1.0)
	var fade := 1.0
	if _stopping >= 0.0:
		_stopping += delta
		fade = 1.0 - clampf(_stopping / FADE, 0.0, 1.0)
		if _stopping >= FADE + 0.4:
			queue_free()
			return
	_front.set_instance_shader_parameter(&"intensity", grow * fade)
	_front.scale = Vector3.ONE * lerpf(0.7, 1.0, grow) * lerpf(1.2, 1.0, fade)


func _exit_tree() -> void:
	if _player and is_instance_valid(_player) and _player.model:
		_player.model.glow_offhand(Color.TRANSPARENT)


func _follow() -> void:
	global_position = _player.global_position
	var facing := _player.facing
	rotation.y = atan2(facing.x, facing.z)


## Pared curva por delante (+Z), abierta, con UV.x a lo largo del arco y UV.y de
## arriba abajo (como el lateral de un cilindro, para el shader del remolino).
static func _arc() -> ArrayMesh:
	if _arc_mesh:
		return _arc_mesh
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 14
	var half := deg_to_rad(ARC_DEGREES) * 0.5
	var radius := 1.15
	var height := 1.6
	for i in segments:
		var quad := []
		for j in [i, i + 1]:
			var t := float(j) / segments
			var angle := lerpf(-half, half, t)
			# Un poco más cerrado arriba: forma de escudo que se inclina hacia delante.
			var bottom := Vector3(sin(angle), 0, cos(angle)) * radius
			var top := Vector3(sin(angle) * 0.85, 0, cos(angle) * 0.85 + 0.15) * radius
			quad.append([top + Vector3(0, height * 0.5, 0), Vector2(t, 0.0)])
			quad.append([bottom - Vector3(0, height * 0.5, 0), Vector2(t, 1.0)])
		for index: int in [0, 1, 2, 2, 1, 3]:
			tool.set_uv(quad[index][1])
			tool.add_vertex(quad[index][0])
	_arc_mesh = tool.commit()
	return _arc_mesh
