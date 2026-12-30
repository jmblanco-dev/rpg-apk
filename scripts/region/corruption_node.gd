class_name CorruptionNode
extends Node3D
## Foco de Penumbra junto a la tercera higuera («limpiar la corrupción»): un bulto
## violeta con espinas que late. Con la misión en curso se quema con el farol
## (interactuar); al quemarse suelta a los apagados que tenía dentro (main.gd).

signal cleansed(node: CorruptionNode)

const GLOOM := Color(0.42, 0.24, 0.56)
const SPIKE := Color(0.62, 0.42, 0.78)

var index := 0
var interactable: Interactable
var _body: Node3D
var _time := 0.0


func _ready() -> void:
	_body = Node3D.new()
	add_child(_body)
	var gloom := ToonMaterials.toon(GLOOM, 0.4, true, GLOOM, 0.6)
	var spike := ToonMaterials.toon(SPIKE, 0.4)
	var core := MeshInstance3D.new()
	core.mesh = PropFactory.blob(index % 4, 0.25)
	core.material_override = gloom
	core.scale = Vector3(1.1, 0.8, 1.0)
	core.position = Vector3(0, 0.5, 0)
	_body.add_child(core)
	for i in 7:
		var angle := TAU * i / 7.0
		var tip := MeshInstance3D.new()
		tip.mesh = PropFactory.cone(5)
		tip.material_override = spike
		tip.scale = Vector3(0.1, 0.55, 0.1)
		tip.position = Vector3(cos(angle) * 0.6, 0.7 + 0.15 * (i % 2), sin(angle) * 0.6)
		tip.rotation = Vector3(sin(angle) * 0.8, 0, -cos(angle) * 0.8)
		_body.add_child(tip)
	# El bulto y sus siete púas, una malla (v1.0.1): son tres focos juntos y en plena pelea.
	var pieces: Array[MeshInstance3D] = []
	for child in _body.get_children():
		var piece := child as MeshInstance3D
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pieces.append(piece)
	for fused in ModelMerger.whole(_body, pieces, [], true):
		fused.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var light := OmniLight3D.new()
	light.light_color = SPIKE
	light.light_energy = 0.8
	light.omni_range = 3.0
	light.position = Vector3(0, 1.0, 0)
	add_child(light)
	interactable = Interactable.new()
	interactable.name = "Interact"
	interactable.prompt = "Quemar la Penumbra"
	interactable.radius = 2.4
	interactable.glint = true
	interactable.glint_radius = 1.1
	interactable.enabled = false
	add_child(interactable)
	interactable.interacted.connect(_on_interacted)


func _process(delta: float) -> void:
	_time += delta
	_body.scale = Vector3.ONE * (1.0 + sin(_time * 3.0 + index) * 0.06)


func _on_interacted(_player: Player) -> void:
	interactable.enabled = false
	CombatFX.burst(global_position + Vector3(0, 0.8, 0), Color(1.6, 1.3, 0.6), 26, 4.5, 0.12, 0.7, 0.0, 180.0)
	CombatFX.shockwave(global_position, Color(1.0, 0.86, 0.45, 0.9), 3.0, 0.4)
	cleansed.emit(self)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3(1.3, 0.02, 1.3), 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)
