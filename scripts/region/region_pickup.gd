class_name RegionPickup
extends Node3D
## Algo que se recoge en la región 1: una esquirla del Corazón, una semilla de higuera o
## una seta de luz (v0.54.0, «Luz para la Hondonada»).
## Invisible hasta que el héroe pasa a menos de `reveal_radius`: entonces aparece con un
## destello y queda marcada en el mapa (`revealed`). Se recoge con el botón de
## interacción. main.gd decide qué da.

signal revealed(pickup: RegionPickup)
signal collected(pickup: RegionPickup)

enum Kind { SHARD, SEED, GLOWCAP }

const SHARD_COLOR := Color(1.0, 0.55, 0.85)
const SEED_COLOR := Color(1.0, 0.85, 0.4)
const GLOWCAP_COLOR := Color(0.45, 0.95, 1.0)
const COLORS := [SHARD_COLOR, SEED_COLOR, GLOWCAP_COLOR]
const PROMPTS := ["Recoger esquirla", "Recoger semilla", "Recoger seta de luz"]

var id: StringName
var kind: Kind = Kind.SHARD
var reveal_radius := RegionOne.SHARD_REVEAL
var is_revealed := false
var interactable: Interactable
var marker: MinimapMarker
var _gem: MeshInstance3D
var _glow: OmniLight3D
var _time := 0.0
## v1.2 (DawnMirror): una esquirla presa se ve pero no se coge hasta superar su prueba.
var caged := false
## Falso mientras una regla del sitio la esconde (la savia del templo): ni se ve ni se revela.
var present := true
var _cage: MeshInstance3D
const CAGE_COLOR := Color(0.2, 0.14, 0.3)


func setup(pickup_id: StringName, pickup_kind: Kind, already_seen: bool = false) -> void:
	id = pickup_id
	kind = pickup_kind
	is_revealed = already_seen


func _ready() -> void:
	var color: Color = COLORS[kind]
	_gem = MeshInstance3D.new()
	match kind:
		Kind.SHARD:
			_gem.mesh = PropFactory.crystal()
			_gem.scale = Vector3(0.22, 0.42, 0.22)
		Kind.SEED:
			_gem.mesh = PropFactory.blob(1, 0.05)
			_gem.scale = Vector3(0.24, 0.3, 0.24)
		Kind.GLOWCAP:
			# Seta pequeña de sombrero luminoso: no flota ni gira, crece del suelo.
			_gem.mesh = PropFactory.toadstool(color)
			_gem.scale = Vector3.ONE * 0.5
	_gem.material_override = ToonMaterials.toon(color, 0.5, true, color, 0.9) if kind != Kind.GLOWCAP else ToonMaterials.vertex_colored(0.5, true)
	_gem.position = Vector3(0, 0.9, 0) if kind != Kind.GLOWCAP else Vector3.ZERO
	add_child(_gem)
	_glow = OmniLight3D.new()
	_glow.light_color = color
	_glow.light_energy = 0.9
	_glow.omni_range = 2.6
	_glow.position = Vector3(0, 1.0, 0)
	add_child(_glow)
	interactable = Interactable.new()
	interactable.name = "Interact"
	interactable.prompt = PROMPTS[kind]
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


## Jaula de espinas de Penumbra alrededor de la esquirla (o fuera, con un estallido).
func set_caged(on: bool, animated: bool = false) -> void:
	if caged == on:
		return
	caged = on
	if on and _cage == null:
		var thorns: Array = []
		for k in 7:
			var angle := TAU * k / 7.0
			var lean := Basis(Vector3.UP, -angle) * Basis(Vector3.BACK, 0.42)
			thorns.append([PropFactory.crystal(), Transform3D(lean * Basis.from_scale(Vector3(0.1, 0.78, 0.1)), Vector3(cos(angle) * 0.5, 0.75, sin(angle) * 0.5)), CAGE_COLOR])
		_cage = MeshInstance3D.new()
		_cage.name = "Cage"
		_cage.mesh = PropFactory.painted(thorns)
		_cage.material_override = ToonMaterials.vertex_colored(0.3, true)
		_cage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_cage)
	if not on and animated and is_revealed and present:
		Sfx.play(Sfx.UI_TAP)
		CombatFX.burst(global_position + Vector3(0, 0.9, 0), Color(0.6, 0.4, 0.9), 18, 3.6, 0.09, 0.6, -2.0, 180.0)
	_show(is_revealed, false)


func set_present(on: bool) -> void:
	if present == on:
		return
	present = on
	_show(is_revealed, false)


func _process(delta: float) -> void:
	_time += delta
	if kind != Kind.GLOWCAP:
		_gem.rotation.y += delta * 1.4
		_gem.position.y = 0.9 + sin(_time * 2.2) * 0.1
	if not is_revealed and present:
		var player := get_tree().get_first_node_in_group(&"player") as Node3D
		if player and Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length() <= reveal_radius:
			is_revealed = true
			_show(true, true)
			revealed.emit(self)


func _show(on: bool, animated: bool) -> void:
	on = on and present
	_gem.visible = on
	_glow.visible = on
	interactable.enabled = on and not caged
	marker.visible = on
	if _cage:
		_cage.visible = on and caged
	if on and animated:
		Sfx.play(Sfx.UI_TAP)
		CombatFX.burst(global_position + Vector3(0, 1.0, 0), COLORS[kind], 16, 3.0, 0.08, 0.6, 0.0, 180.0)


func _on_interacted(_player: Player) -> void:
	interactable.enabled = false
	CombatFX.burst(global_position + Vector3(0, 1.0, 0), Color(1.6, 1.2, 1.4), 20, 4.0, 0.1, 0.6, 0.0, 180.0)
	collected.emit(self)
	queue_free()
