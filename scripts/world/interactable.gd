class_name Interactable
extends Node3D
## Algo con lo que el jugador puede interactuar (cofre, puerta, personaje,
## recurso, entrada de mazmorra). El HUD muestra el botón contextual cuando el
## jugador está a menos de `radius` y llama a `interact()` al pulsarlo.
## Quien lo use conecta `interacted` para hacer lo que toque.

signal interacted(player: Player)

const GROUP := &"interactables"

enum Kind { GENERIC, CHEST, DOOR, TALK, GATHER, DUNGEON, FORGE }

## Texto del botón («Abrir cofre», «Hablar»…).
@export var prompt: String = "Interactuar"
@export var kind: Kind = Kind.GENERIC
@export var radius: float = 2.2
## Se puede desactivar (cofre ya abierto, puerta cerrada con llave…).
@export var enabled: bool = true


func _enter_tree() -> void:
	add_to_group(GROUP)


func can_interact(player: Player) -> bool:
	if not enabled or not is_visible_in_tree() or player == null:
		return false
	var offset := player.global_position - global_position
	offset.y = 0.0
	return offset.length() <= radius


func interact(player: Player) -> void:
	if can_interact(player):
		interacted.emit(player)


## El más cercano de los disponibles para el jugador, o null.
static func find_nearest(player: Player, tree: SceneTree) -> Interactable:
	var best: Interactable = null
	var best_distance := INF
	for node in tree.get_nodes_in_group(GROUP):
		var candidate := node as Interactable
		if candidate == null or not candidate.can_interact(player):
			continue
		var distance := player.global_position.distance_squared_to(candidate.global_position)
		if distance < best_distance:
			best = candidate
			best_distance = distance
	return best
