class_name WhirlwindFX
extends Node3D
## Remolino que acompaña a un giro (Tormenta de acero): dos capas de viento que
## giran en sentidos distintos, un remolino en el suelo, polvo levantado y un
## viento en bucle. Sigue a `follow` sin girar con él. Crece al empezar y se
## deshace con stop() (o solo, si `follow` desaparece).

const SHADER := preload("res://shaders/whirlwind.gdshader")
const GROW := 0.18
const FADE := 0.28
## Duración de una vuelta del sonido (y del silbido de la hoja).
const WIND_PERIOD := 0.42

static var _wall_material: ShaderMaterial
static var _floor_material: ShaderMaterial
static var _wind: AudioStreamWAV

var follow: Node3D
var radius: float = 3.0
var color := Color(1.0, 0.75, 0.45)

var _age := 0.0
var _stopping := -1.0
var _layers: Array[MeshInstance3D] = []
var _floor: MeshInstance3D
var _dust: CPUParticles3D
var _audio: AudioStreamPlayer
var _next_swish := 0.0


## Crea el remolino en la escena actual, siguiendo a `target`.
static func spawn(target: Node3D, radius_: float, color_: Color) -> WhirlwindFX:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.current_scene == null:
		return null
	var fx := WhirlwindFX.new()
	fx.name = "Whirlwind"
	fx.follow = target
	fx.radius = radius_
	# Saturado: sobre la arena clara un color pálido no se lee.
	fx.color = Color.from_hsv(color_.h, maxf(color_.s, 0.62), minf(color_.v, 0.98))
	tree.current_scene.add_child(fx)
	fx.global_position = target.global_position
	return fx


## Materiales compartidos (también para el precalentamiento de shaders).
static func materials() -> Array[Material]:
	if _wall_material == null:
		_wall_material = ShaderMaterial.new()
		_wall_material.shader = SHADER
		_floor_material = ShaderMaterial.new()
		_floor_material.shader = SHADER
		_floor_material.set_shader_parameter(&"ground", true)
		_floor_material.set_shader_parameter(&"streaks", 3.0)
		_floor_material.set_shader_parameter(&"twist", 1.4)
	return [_wall_material, _floor_material]


func stop() -> void:
	if _stopping < 0.0:
		_stopping = 0.0


func is_stopping() -> bool:
	return _stopping >= 0.0


func _ready() -> void:
	materials()
	# [radio abajo, radio arriba, alto, altura, velocidad, intensidad]
	for spec: Array in [[0.5, 0.95, 1.5, 0.85, 1.7, 0.95], [0.8, 1.05, 0.8, 0.5, 2.4, 0.7]]:
		var cylinder := CylinderMesh.new()
		cylinder.bottom_radius = spec[0]
		cylinder.top_radius = spec[1]
		cylinder.height = spec[2]
		cylinder.cap_top = false
		cylinder.cap_bottom = false
		cylinder.radial_segments = 28
		cylinder.rings = 1
		var layer := MeshInstance3D.new()
		layer.mesh = cylinder
		layer.material_override = _wall_material
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		layer.position.y = spec[3]
		layer.set_instance_shader_parameter(&"speed", spec[4])
		layer.set_meta(&"intensity", spec[5])
		add_child(layer)
		_layers.append(layer)
	var plane := PlaneMesh.new()
	plane.size = Vector2(2, 2)
	_floor = MeshInstance3D.new()
	_floor.mesh = plane
	_floor.material_override = _floor_material
	_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_floor.position.y = 0.06
	_floor.set_instance_shader_parameter(&"speed", 1.2)
	add_child(_floor)
	_dust = CombatFX.dust_emitter(radius, Color(0.72, 0.6, 0.45))
	add_child(_dust)
	_audio = AudioStreamPlayer.new()
	_audio.stream = wind_stream()
	_audio.bus = GameSettings.SFX_BUS
	_audio.volume_db = -60.0
	add_child(_audio)
	_audio.play()
	_apply(0.0)


func _process(delta: float) -> void:
	_age += delta
	if follow == null or not is_instance_valid(follow) or not follow.is_inside_tree():
		stop()
	else:
		global_position = follow.global_position
	var envelope := clampf(_age / GROW, 0.0, 1.0)
	envelope = 1.0 - pow(1.0 - envelope, 3.0)
	if _stopping >= 0.0:
		_stopping += delta
		envelope *= 1.0 - clampf(_stopping / FADE, 0.0, 1.0)
		_dust.emitting = false
		if _stopping >= FADE + _dust.lifetime:
			queue_free()
			return
	elif _age >= _next_swish:
		_next_swish = _age + WIND_PERIOD
		Sfx.play_weapon(Sfx.SWING, &"greatsword", -7.0)
	_apply(envelope)


func _apply(envelope: float) -> void:
	# Crece desde dentro y se abre un poco al deshacerse.
	var grow := lerpf(0.45, 1.0, envelope) if _stopping < 0.0 else lerpf(1.15, 1.0, envelope)
	for layer in _layers:
		layer.scale = Vector3(radius * grow, lerpf(0.6, 1.0, envelope), radius * grow)
		layer.set_instance_shader_parameter(&"tint", color)
		layer.set_instance_shader_parameter(&"intensity", envelope * float(layer.get_meta(&"intensity")))
	_floor.scale = Vector3(radius * grow, 1.0, radius * grow)
	_floor.set_instance_shader_parameter(&"tint", color)
	_floor.set_instance_shader_parameter(&"intensity", envelope * 0.9)
	_audio.volume_db = linear_to_db(maxf(envelope, 0.0001)) - 8.0


## Viento en bucle hecho por código (ruido filtrado que sube y baja con cada vuelta):
## no hace falta ningún archivo. Se crea una vez.
static func wind_stream() -> AudioStreamWAV:
	if _wind:
		return _wind
	var rate := 22050
	var frames := int(rate * WIND_PERIOD * 2.0)
	var data := PackedByteArray()
	data.resize(frames * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var low := 0.0
	var band := 0.0
	for i in frames:
		var t := float(i) / rate
		var noise := rng.randf_range(-1.0, 1.0)
		# Paso bajo que se abre con cada vuelta: "fshhh… fshhh…".
		var phase := fmod(t / WIND_PERIOD, 1.0)
		var gust := 0.35 + 0.65 * pow(sin(phase * PI), 2.0)
		var cutoff := lerpf(0.04, 0.16, gust)
		low += (noise - low) * cutoff
		band += (low - band) * 0.5
		var sample := (low - band * 0.6) * gust * 2.6
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 26000.0))
	_wind = AudioStreamWAV.new()
	_wind.format = AudioStreamWAV.FORMAT_16_BITS
	_wind.mix_rate = rate
	_wind.stereo = false
	_wind.data = data
	_wind.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_wind.loop_begin = 0
	_wind.loop_end = frames
	return _wind
