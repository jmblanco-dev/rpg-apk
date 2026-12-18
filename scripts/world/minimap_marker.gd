class_name MinimapMarker
extends Node3D
## Marca algo en el minimapa (objetivo, punto de interés, personaje, enemigo
## importante). Se añade como hijo del objeto que se quiere señalar.

## Por tipo (región 1, prompt 4): objetivo de la misión seguida (principal) y de una
## secundaria, fogata de viaje, cofre y esquirla. Se añaden al final: las escenas
## guardadas con un valor numérico siguen igual.
enum Kind { OBJECTIVE, POINT_OF_INTEREST, NPC, IMPORTANT_ENEMY, SIDE_OBJECTIVE, WAYPOINT, CHEST, SHARD, PIN }

const GROUP := &"minimap_markers"

const KIND_COLORS := {
	Kind.OBJECTIVE: Color(1.0, 0.8, 0.28),
	Kind.POINT_OF_INTEREST: Color(0.4, 0.86, 1.0),
	Kind.NPC: Color(0.5, 1.0, 0.55),
	Kind.IMPORTANT_ENEMY: Color(1.0, 0.36, 0.32),
	Kind.SIDE_OBJECTIVE: Color(0.72, 0.55, 1.0),
	Kind.WAYPOINT: Color(1.0, 0.55, 0.25),
	Kind.CHEST: Color(0.9, 0.7, 0.42),
	Kind.SHARD: Color(1.0, 0.55, 0.85),
	Kind.PIN: Color(1.0, 0.42, 0.42),
}
## Nombre en la leyenda del mapa grande.
const KIND_NAMES := {
	Kind.OBJECTIVE: "Misión principal",
	Kind.SIDE_OBJECTIVE: "Misión secundaria",
	Kind.POINT_OF_INTEREST: "Lugar de interés",
	Kind.NPC: "Personaje",
	Kind.WAYPOINT: "Fogata",
	Kind.CHEST: "Cofre",
	Kind.SHARD: "Esquirla",
	Kind.IMPORTANT_ENEMY: "Jefe",
	Kind.PIN: "Tu marca",
}

@export var kind: Kind = Kind.POINT_OF_INTEREST
## Fuera del alcance del mapa se dibuja pegado al borde (para no perder un objetivo).
@export var pin_to_edge: bool = true


func _enter_tree() -> void:
	add_to_group(GROUP)


func get_color() -> Color:
	return KIND_COLORS.get(kind, Color.WHITE)


## Icono por tipo (prompt 5, «icono según tipo de misión»): estrella para el objetivo de
## una misión principal; rombo para todo lo demás (secundarias incluidas). El color
## distingue además secundaria, fogata, cofre, esquirla…
static func draw_icon(canvas, center: Vector2, half: float, marker_kind: int) -> void:
	var color: Color = KIND_COLORS.get(marker_kind, Color.WHITE)
	if marker_kind == Kind.OBJECTIVE:
		HudArt.star(canvas, center, half * 1.25, color)
	elif marker_kind == Kind.PIN:
		draw_pin(canvas, center, half, color)
	else:
		HudArt.diamond(canvas, center, half, color)


## Chincheta (v0.78.0, MapPin): gota con la punta en el sitio marcado.
static func draw_pin(canvas, at: Vector2, half: float, color: Color) -> void:
	var head := at - Vector2(0, half * 1.5)
	var r := half * 0.95
	canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(0, 2.0), head + Vector2(-r - 2.0, 2.0), head + Vector2(r + 2.0, 2.0)]), UiStyle.INK)
	canvas.draw_circle(head, r + 2.5, UiStyle.INK)
	canvas.draw_colored_polygon(PackedVector2Array([at, head + Vector2(-r * 0.8, 0), head + Vector2(r * 0.8, 0)]), color)
	canvas.draw_circle(head, r, color)
	canvas.draw_circle(head, r * 0.4, Color.WHITE)
