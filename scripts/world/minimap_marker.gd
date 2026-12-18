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
## Cofres (v0.79.0): su calidad (0 común … 3 legendario); −1, el rombo de siempre.
var tier: int = -1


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


## Dibuja la marca de un nodo: los cofres con su calidad, el resto por tipo.
static func draw_marker(canvas, center: Vector2, half: float, marker: MinimapMarker) -> void:
	if marker.kind == Kind.CHEST and marker.tier >= 0:
		draw_chest_icon(canvas, center, half, marker.tier)
	else:
		draw_icon(canvas, center, half, marker.kind)


## Cofre pequeño (v0.79.0) con el color de su calidad (ChestModel): tapa curva desde el
## raro, gema desde el raro y corona en el legendario. `spent`: abierto y vacío (gris,
## con la tapa levantada).
static func draw_chest_icon(canvas, center: Vector2, half: float, tier: int, spent: bool = false) -> void:
	tier = clampi(tier, 0, 3)
	var body_color: Color = ChestModel.WOODS[tier]
	var metal: Color = ChestModel.METALS[tier]
	if spent:
		body_color = Color(0.5, 0.47, 0.45)
		metal = Color(0.62, 0.6, 0.6)
	var w := half * (1.6 + 0.12 * tier)
	var h := half * 0.95
	var body := Rect2(center.x - w * 0.5, center.y - h * 0.2, w, h)
	canvas.draw_rect(body.grow(1.8), UiStyle.INK)
	canvas.draw_rect(body, body_color)
	canvas.draw_rect(Rect2(body.position.x + w * 0.42, body.position.y, w * 0.16, h), metal)
	var lid_h := h * (0.55 if tier > 0 else 0.45)
	var lid_y := body.position.y - lid_h - (h * 0.45 if spent else 0.0)
	var lid := Rect2(body.position.x, lid_y, w, lid_h)
	if tier > 0:
		var arc := PackedVector2Array()
		for i in 7:
			var angle := PI + PI * float(i) / 6.0
			arc.append(Vector2(center.x + cos(angle) * w * 0.5, lid.end.y + sin(angle) * lid_h))
		var outline := PackedVector2Array()
		for i in 7:
			var angle := PI + PI * float(i) / 6.0
			outline.append(Vector2(center.x + cos(angle) * (w * 0.5 + 1.8), lid.end.y + 1.0 + sin(angle) * (lid_h + 1.8)))
		canvas.draw_colored_polygon(outline, UiStyle.INK)
		canvas.draw_colored_polygon(arc, body_color.lightened(0.1))
	else:
		canvas.draw_rect(lid.grow(1.8), UiStyle.INK)
		canvas.draw_rect(lid, body_color.lightened(0.1))
	canvas.draw_rect(Rect2(lid.position.x, lid.end.y - 1.5, w, 2.0), metal)
	if spent:
		canvas.draw_rect(Rect2(body.position.x + 1.5, body.position.y - 1.0, w - 3.0, 2.0), UiStyle.INK)
		return
	if tier > 0:
		var gem: Color = ChestModel.GEMS[tier]
		var at := Vector2(center.x, body.position.y + h * 0.2)
		var r := half * (0.28 + 0.06 * tier)
		canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r * 0.8, 0), at + Vector2(0, r), at + Vector2(-r * 0.8, 0)]), gem)
	if tier == 3:
		for k in 3:
			var x := center.x + (-0.3 + k * 0.3) * w
			var top := lid.position.y - half * (0.5 if k == 1 else 0.3)
			canvas.draw_colored_polygon(PackedVector2Array([Vector2(x - half * 0.2, lid.position.y + 1.0), Vector2(x, top), Vector2(x + half * 0.2, lid.position.y + 1.0)]), metal)


## Chincheta (v0.78.0, MapPin): gota con la punta en el sitio marcado.
static func draw_pin(canvas, at: Vector2, half: float, color: Color) -> void:
	var head := at - Vector2(0, half * 1.5)
	var r := half * 0.95
	canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(0, 2.0), head + Vector2(-r - 2.0, 2.0), head + Vector2(r + 2.0, 2.0)]), UiStyle.INK)
	canvas.draw_circle(head, r + 2.5, UiStyle.INK)
	canvas.draw_colored_polygon(PackedVector2Array([at, head + Vector2(-r * 0.8, 0), head + Vector2(r * 0.8, 0)]), color)
	canvas.draw_circle(head, r, color)
	canvas.draw_circle(head, r * 0.4, Color.WHITE)
