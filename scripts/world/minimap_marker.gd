class_name MinimapMarker
extends Node3D
## Marca algo en el minimapa (objetivo, punto de interés, personaje, enemigo
## importante). Se añade como hijo del objeto que se quiere señalar.

enum Kind { OBJECTIVE, POINT_OF_INTEREST, NPC, IMPORTANT_ENEMY }

const GROUP := &"minimap_markers"

const KIND_COLORS := {
	Kind.OBJECTIVE: Color(1.0, 0.8, 0.28),
	Kind.POINT_OF_INTEREST: Color(0.4, 0.86, 1.0),
	Kind.NPC: Color(0.5, 1.0, 0.55),
	Kind.IMPORTANT_ENEMY: Color(1.0, 0.36, 0.32),
}

@export var kind: Kind = Kind.POINT_OF_INTEREST
## Fuera del alcance del mapa se dibuja pegado al borde (para no perder un objetivo).
@export var pin_to_edge: bool = true


func _enter_tree() -> void:
	add_to_group(GROUP)


func get_color() -> Color:
	return KIND_COLORS.get(kind, Color.WHITE)
