class_name RegionPickup
extends Node3D
## Algo que se recoge en la región 1: una esquirla del Corazón o una semilla de higuera.
## Invisible hasta que el héroe pasa a menos de `reveal_radius`: entonces aparece con un
## destello y queda marcada en el mapa (`revealed`). Se recoge con el botón de
## interacción. main.gd decide qué da.

signal revealed(pickup: RegionPickup)
signal collected(pickup: RegionPickup)

enum Kind { SHARD, SEED }

const SHARD_COLOR := Color(1.0, 0.55, 0.85)
const SEED_COLOR := Color(1.0, 0.85, 0.4)

var id: StringName
var kind: Kind = Kind.SHARD
var reveal_radius := RegionOne.SHARD_REVEAL
var is_revealed := false
var interactable: Interactable
var marker: MinimapMarker
var _gem: MeshInstance3D
var _glow: OmniLight3D
var _time := 0.0


func setup(pickup_id: StringName, pickup_kind: Kind, already_seen: bool = false) -> void:
	id = pickup_id
	kind = pickup_kind
	is_revealed = already_seen


func _ready() -> void:
	var color := SHARD_COLOR if kind == Kind.SHARD else SEED_COLOR
	_gem = MeshInstance3D.new()
	_gem.mesh = PropFactory.crystal() if kind == Kind.SHARD else PropFactory.blob(1, 0.05)
	_gem.material_override = ToonMaterials.toon(color, 0.5, true, color, 0.9)
	_gem.scale = Vector3(0.22, 0.42, 0.22) if kind == Kind.SHARD else Vector3(0.24, 0.3, 0.24)
	_gem.position = Vector3(0, 0.9, 0)
	add_child(_gem)
	_glow = OmniLight3D.new()
	_glow.light_color = color
	_glow.light_energy = 0.9
	_glow.omni_range = 2.6
	_glow.position = Vector3(0, 1.0, 0)
	add_child(_glow)
	interactable = Interactable.new()
	interactable.name = "Interact"
	interactable.prompt = "Recoger esquirla" if kind == Kind.SHARD else "Recoger semilla"
	interactable.radius = 1.9
	interactable.glint = true
	interactable.glint_radius = 0.7
	add_child(interactable)
	interactable.interacted.connect(_on_interacted)
	marker = MinimapMarker.new()
	marker.kind = MinimapMarker.Kind.SHARD if kind == Kind.SHARD else MinimapMarker.Kind.SIDE_OBJECTIVE
	marker.pin_to_edge = false
	add_child(marker)
	_show(is_revealed, false)


func _process(delta: float) -> void:
	_time += delta
	_gem.rotation.y += delta * 1.4
	_gem.position.y = 0.9 + sin(_time * 2.2) * 0.1
	if not is_revealed:
		var player := get_tree().get_first_node_in_group(&"player") as Node3D
		if player and Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length() <= reveal_radius:
			is_revealed = true
			_show(true, true)
			revealed.emit(self)


func _show(on: bool, animated: bool) -> void:
	_gem.visible = on
	_glow.visible = on
	interactable.enabled = on
	marker.visible = on
	if on and animated:
		Sfx.play(Sfx.UI_TAP)
		CombatFX.burst(global_position + Vector3(0, 1.0, 0), SHARD_COLOR if kind == Kind.SHARD else SEED_COLOR, 16, 3.0, 0.08, 0.6, 0.0, 180.0)


func _on_interacted(_player: Player) -> void:
	interactable.enabled = false
	CombatFX.burst(global_position + Vector3(0, 1.0, 0), Color(1.6, 1.2, 1.4), 20, 4.0, 0.1, 0.6, 0.0, 180.0)
	collected.emit(self)
	queue_free()
