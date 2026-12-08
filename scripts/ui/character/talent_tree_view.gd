class_name TalentTreeView
extends Control
## Árbol de una rama de talentos. Cada fila es un umbral de puntos en la rama
## (TalentCatalog.path_tiers) y la columna la da TalentData.tree_column.
## Entre filas, una «puerta» indica cuántos puntos hacen falta para pasar.

signal talent_selected(id: StringName)

const COLUMN_X := [0.2, 0.5, 0.8]
const NODE_RADIUS := 34.0

var _progression: CharacterProgression
var _path: TalentData.Path
var _selected: StringName
var _tiers: Array[int] = []
var _talents: Array[TalentData] = []
var _time: float = 0.0


func setup(progression: CharacterProgression, path: TalentData.Path, selected: StringName) -> void:
	_progression = progression
	_path = path
	_selected = selected
	_tiers = progression.catalog.path_tiers(path)
	_talents = progression.catalog.in_path(path)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _row_y(tier_index: int) -> float:
	var top := 70.0
	var bottom := size.y - 80.0
	if _tiers.size() <= 1:
		return (top + bottom) * 0.5
	return lerpf(top, bottom, float(tier_index) / (_tiers.size() - 1))


func node_position(talent: TalentData) -> Vector2:
	var column := clampi(talent.tree_column, 0, 2)
	return Vector2(size.x * COLUMN_X[column], _row_y(_tiers.find(talent.required_path_points)))


func _gui_input(event: InputEvent) -> void:
	var tapped: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed)
	if not tapped:
		return
	for talent in _talents:
		if event.position.distance_to(node_position(talent)) <= NODE_RADIUS + 14.0:
			_selected = talent.id
			talent_selected.emit(talent.id)
			accept_event()
			return


func _draw() -> void:
	if _progression == null:
		return
	var color := UiIcons.path_color(_path)
	var tree := _progression.talents
	var invested := tree.path_points(_path)

	# Conexiones: cada fila baja a una puerta y de ella salen las ramas a la siguiente.
	for i in range(_tiers.size() - 1):
		var gate := Vector2(size.x * 0.5, (_row_y(i) + _row_y(i + 1)) * 0.5)
		var reached := invested >= _tiers[i + 1]
		var line_color := color if reached else Color(0.36, 0.33, 0.47)
		for talent in _talents:
			var tier := _tiers.find(talent.required_path_points)
			if tier == i or tier == i + 1:
				var point := node_position(talent)
				var joint := Vector2(point.x, gate.y)
				var bend := PackedVector2Array([point, joint, gate])
				draw_polyline(bend, UiStyle.INK, 12.0, true)
				draw_polyline(bend, line_color.darkened(0.15), 6.0, true)
		_draw_gate(gate, _tiers[i + 1], invested, color)

	for talent in _talents:
		_draw_node(talent, color, tree)


func _draw_gate(center: Vector2, required: int, invested: int, color: Color) -> void:
	var reached := invested >= required
	var rect := Rect2(center - Vector2(62, 17), Vector2(124, 34))
	draw_style_box(UiStyle.box(Color(UiStyle.INK, 0.45), 17), Rect2(rect.position + Vector2(0, 3), rect.size))
	draw_style_box(UiStyle.box(color.darkened(0.45) if reached else Color(0.15, 0.13, 0.24), 17, UiStyle.INK, 3), rect)
	var text := "✓  %d puntos" % required if reached else "%d / %d puntos" % [mini(invested, required), required]
	UiStyle.text(self, Vector2(rect.position.x, center.y + 6), text, 14, Color.WHITE if reached else Color(0.75, 0.73, 0.86), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 5)


func _draw_node(talent: TalentData, color: Color, tree: TalentTree) -> void:
	var center := node_position(talent)
	var rank := tree.rank(talent.id)
	var can_invest := tree.can_invest(talent.id)
	var lit := rank > 0 or tree.is_reachable(talent.id)
	if can_invest:
		var pulse := 0.5 + 0.5 * sin(_time * 4.0)
		draw_circle(center, NODE_RADIUS + 12.0 + pulse * 4.0, Color(color, 0.16 + pulse * 0.12))
	if talent.id == _selected:
		draw_arc(center, NODE_RADIUS + 9.0, 0.0, TAU, 48, UiStyle.INK, 9.0, true)
		draw_arc(center, NODE_RADIUS + 9.0, 0.0, TAU, 48, UiStyle.GOLD, 5.0, true)
	UiIcons.medallion(self, talent.icon, center, NODE_RADIUS, color, lit)
	if rank >= talent.max_rank:
		draw_arc(center, NODE_RADIUS + 1.0, 0.0, TAU, 48, UiStyle.GOLD, 4.0, true)
	# Rango en una píldora bajo el nodo y nombre debajo.
	var pill := Rect2(center + Vector2(-26, NODE_RADIUS - 6), Vector2(52, 24))
	draw_style_box(UiStyle.box(UiStyle.GOLD if rank > 0 else Color(0.22, 0.2, 0.32), 12, UiStyle.INK, 3), pill)
	UiStyle.text(self, Vector2(pill.position.x, pill.position.y + 18), "%d/%d" % [rank, talent.max_rank], 14, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, pill.size.x, 5)
	UiStyle.text(self, Vector2(center.x - 90, center.y + NODE_RADIUS + 40), talent.display_name, 16, Color.WHITE if lit else Color(0.68, 0.66, 0.78), HORIZONTAL_ALIGNMENT_CENTER, 180, 6)
