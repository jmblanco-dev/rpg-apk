class_name TreasureChest
extends Node3D
## Cofre del tesoro que deja un jefe al caer: se abre con el botón de interacción
## y da oro, materiales y, a veces, un fragmento comodín. Luego desaparece.
## (No da gemas: éstas sólo salen de logros y secretos.)

signal opened(reward: LootRoll.Drop)

const GOLD := Vector2i(40, 80)
const FRAGMENT_CHANCE := 0.3
const WOOD := Color(0.62, 0.38, 0.2)
const TRIM := Color(1.0, 0.78, 0.3)

var interactable: Interactable
var rng := RandomNumberGenerator.new()
var _lid: Node3D


func _ready() -> void:
	rng.randomize()
	_build()
	interactable = Interactable.new()
	interactable.name = "Interact"
	interactable.prompt = "Abrir cofre"
	interactable.kind = Interactable.Kind.CHEST
	interactable.radius = 2.2
	add_child(interactable)
	interactable.interacted.connect(_on_interacted)
	var marker := MinimapMarker.new()
	marker.kind = MinimapMarker.Kind.OBJECTIVE
	add_child(marker)
	scale = Vector3.ONE * 0.01
	create_tween().tween_property(self, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Tira el contenido (también lo usan las pruebas).
func roll() -> LootRoll.Drop:
	var drop := LootRoll.Drop.new()
	drop.gold = rng.randi_range(GOLD.x, GOLD.y)
	for i in rng.randi_range(2, 4):
		var id: StringName = ChestOpening.MATERIALS[rng.randi_range(0, ChestOpening.MATERIALS.size() - 1)]
		drop.materials[id] = int(drop.materials.get(id, 0)) + 1
	if rng.randf() < FRAGMENT_CHANCE:
		drop.materials[ChestOpening.FRAGMENT] = 1
	return drop


func _on_interacted(player: Player) -> void:
	interactable.enabled = false
	var drop := roll()
	player.progression.collect_loot(drop)
	Sfx.play(Sfx.CHEST_OPEN)
	CombatFX.burst(global_position + Vector3(0, 0.8, 0), Color(1.4, 1.1, 0.5), 18, 4.0, 0.12, 0.6, -6.0, 80.0)
	opened.emit(drop)
	var tween := create_tween()
	tween.tween_property(_lid, "rotation:x", -1.9, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.8)
	tween.tween_property(self, "scale", Vector3.ONE * 0.01, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)


func _build() -> void:
	var body := _box(Vector3(1.0, 0.55, 0.7), WOOD)
	body.position = Vector3(0, 0.3, 0)
	add_child(body)
	var band := _box(Vector3(1.04, 0.1, 0.74), TRIM)
	band.position = Vector3(0, 0.5, 0)
	add_child(band)
	_lid = Node3D.new()
	_lid.position = Vector3(0, 0.58, -0.35)
	add_child(_lid)
	var lid := _box(Vector3(1.0, 0.25, 0.7), WOOD.lightened(0.1))
	lid.position = Vector3(0, 0.12, 0.35)
	_lid.add_child(lid)
	var clasp := _box(Vector3(0.18, 0.2, 0.06), TRIM)
	clasp.position = Vector3(0, 0.02, 0.72)
	_lid.add_child(clasp)
	var light := OmniLight3D.new()
	light.light_color = TRIM
	light.light_energy = 0.8
	light.omni_range = 2.5
	light.position = Vector3(0, 1.0, 0.4)
	add_child(light)


func _box(size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = ToonMaterials.toon(color, 0.25, true)
	return mesh
