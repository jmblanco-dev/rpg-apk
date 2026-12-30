class_name GuardianFlame
extends Node3D
## Llama de los guardianes (v0.73.0, misión «El sello de raíces»): un pebetero de piedra
## con tres runas en su pie. Apagado es gris y frío; al encenderlo con el farol sube una
## llama verde y dorada que ya no se apaga. Las tres juntas retiran el sello del templo.

const FLAME := Color(0.55, 1.5, 0.7)
const CORE := Color(1.6, 1.4, 0.6)
const STONE := Color(0.56, 0.57, 0.53)

var id: StringName
var lit := false
var interactable: Interactable
var _flame: MeshInstance3D
var _core: MeshInstance3D
var _light: OmniLight3D
var _runes: Array[MeshInstance3D] = []
var _time := 0.0


func setup(flame_id: StringName) -> void:
	id = flame_id


func _ready() -> void:
	# v1.0: el pedestal es una malla y las tres runas otra (antes seis piezas, tres con
	# contorno: nueve llamadas). Las runas cambian juntas de material al encenderse.
	var base := MergedParts.new(0.3)
	base.piece_outline = true
	var dark := STONE.darkened(0.3)
	base.add_part(PropFactory.prism_column(0), Vector3(0, 0.12, 0), Vector3(1.3, 0.24, 1.3), dark, true)
	base.add_part(PropFactory.prism_column(1), Vector3(0, 0.75, 0), Vector3(0.42, 1.1, 0.42), STONE, true)
	base.add_part(PropFactory.cone(8), Vector3(0, 1.48, 0), Vector3(0.95, 0.5, 0.95), dark, true, Vector3(PI, 0, 0))
	base.build(self)
	var runes := MergedParts.new(0.4)
	for i in 3:
		var angle := TAU * i / 3.0
		runes.add_part(PropFactory.crystal(), Vector3(cos(angle) * 0.56, 0.3, sin(angle) * 0.56), Vector3(0.12, 0.22, 0.12), STONE.darkened(0.1), false)
	for rune in runes.build(self):
		_runes.append(rune)
	_flame = _part(PropFactory.cone(6), Vector3(0, 2.05, 0), Vector3(0.55, 1.0, 0.55), ToonMaterials.toon(FLAME, 0.5, false, FLAME, 1.4))
	_core = _part(PropFactory.cone(6), Vector3(0, 1.95, 0), Vector3(0.28, 0.6, 0.28), ToonMaterials.unshaded(CORE))
	_light = OmniLight3D.new()
	_light.light_color = Color(0.6, 1.0, 0.65)
	_light.omni_range = 7.0
	_light.light_energy = 0.0
	_light.position = Vector3(0, 2.2, 0)
	# v1.0.1: apagada del todo hasta encenderla. Con energía 0 no alumbraba, pero contaba
	# igual entre las luces que cada píxel cercano repasa.
	_light.visible = false
	add_child(_light)
	_flame.visible = false
	_core.visible = false
	var shadow := ToonMaterials.make_blob_shadow(0.9)
	add_child(shadow)
	interactable = Interactable.new()
	interactable.name = "Flame"
	interactable.prompt = "Encender la llama"
	interactable.radius = 2.4
	interactable.glint = true
	interactable.glint_radius = 1.1
	interactable.enabled = false
	add_child(interactable)
	set_process(false)


func light(animated: bool = true) -> void:
	if lit:
		return
	lit = true
	interactable.enabled = false
	_light.visible = true
	_flame.visible = true
	_core.visible = true
	for rune in _runes:
		rune.material_override = ToonMaterials.toon(FLAME, 0.5, false, FLAME, 1.0)
	set_process(true)
	if not animated:
		_light.light_energy = 1.1
		return
	_flame.scale = Vector3(0.05, 0.05, 0.05)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_flame, "scale", Vector3(0.55, 1.0, 0.55), 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_light, "light_energy", 1.1, 0.7)
	CombatFX.burst(global_position + Vector3(0, 2.0, 0), FLAME, 22, 3.5, 0.12, 0.8, 2.0, 180.0)
	CombatFX.shockwave(global_position, Color(0.6, 1.0, 0.7, 0.7), 2.4, 0.45)


func _process(delta: float) -> void:
	_time += delta
	var flicker := 1.0 + sin(_time * 9.0) * 0.06 + sin(_time * 23.0) * 0.04
	_flame.scale = Vector3(0.55, 1.0 * flicker, 0.55)
	_flame.rotation.y += delta * 1.4
	_light.light_energy = 1.1 * (0.92 + 0.08 * flicker)


func _part(mesh: Mesh, at: Vector3, scale_: Vector3, material: Material, rotation_: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = at
	part.scale = scale_
	part.rotation = rotation_
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part
