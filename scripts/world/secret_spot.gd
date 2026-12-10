class_name SecretSpot
extends Node3D
## Secreto escondido: un destello discreto (sin marca en el minimapa). Al examinarlo da
## sus gemas una sola vez (GemRewards) y desaparece. Si ya se encontró, no aparece.

signal found(id: StringName, gems: int)

const GLINT := Color(1.0, 0.55, 0.85)

var id: StringName
var interactable: Interactable
var _shard: MeshInstance3D
var _time: float = 0.0


func setup(secret_id: StringName) -> void:
	id = secret_id


func _ready() -> void:
	_shard = MeshInstance3D.new()
	_shard.mesh = PropFactory.crystal()
	_shard.material_override = ToonMaterials.toon(GLINT, 0.6, false, GLINT, 1.6)
	_shard.scale = Vector3(0.2, 0.34, 0.2)
	_shard.position = Vector3(0, 0.3, 0)
	add_child(_shard)
	var glow := OmniLight3D.new()
	glow.light_color = GLINT
	glow.light_energy = 0.6
	glow.omni_range = 1.4
	glow.position = Vector3(0, 0.5, 0)
	add_child(glow)
	interactable = Interactable.new()
	interactable.name = "Interact"
	interactable.prompt = "Examinar"
	interactable.kind = Interactable.Kind.GATHER
	interactable.radius = 1.6
	add_child(interactable)
	interactable.interacted.connect(_on_interacted)


func _process(delta: float) -> void:
	_time += delta
	_shard.rotation.y = _time * 1.2
	_shard.position.y = 0.3 + sin(_time * 2.4) * 0.06


func _on_interacted(player: Player) -> void:
	interactable.enabled = false
	var gems := GemRewards.claim(player.progression, id)
	Sfx.play(Sfx.LEVEL_UP)
	CombatFX.burst(global_position + Vector3(0, 0.4, 0), Color(1.4, 0.7, 1.2), 14, 3.0, 0.1, 0.5, -5.0, 60.0)
	found.emit(id, gems)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3.ONE * 0.01, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)
