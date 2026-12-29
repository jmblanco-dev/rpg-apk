class_name TalentTreeView
extends Control
## Árbol de una rama de talentos, de izquierda a derecha: cada columna es un umbral
## de puntos en la rama (TalentCatalog.path_tiers) y la fila la da TalentData.tree_column.
## Entre columnas, una «puerta» indica cuántos puntos hacen falta para pasar.
## Marcas: los nodos generales (valen con cualquier arma) llevan un anillo verde y
## los de habilidad, un rombo dorado.
## v1.0, sendas (docs/TALENTS.md): la fila de arriba y la de abajo son los carriles de las
## dos sendas de la rama. Cada carril lleva una banda del color de su senda con su nombre;
## sus nodos se pintan de ese color. Al elegir una, la otra se apaga.

signal talent_selected(id: StringName)

const ROW_Y := [0.2, 0.5, 0.8]
const NODE_RADIUS := 26.0
## Ancho máximo del nombre bajo el nodo (con siete columnas van a ~108 px unos de otros;
## el ancho real lo da la separación, `_name_width`).
const NAME_WIDTH := 124.0
const GENERAL_COLOR := Color(0.5, 1.0, 0.55)

var _progression: CharacterProgression
var _path: int
var _selected: StringName
var _tiers: Array[int] = []
var _talents: Array[TalentData] = []
var _sendas: Array[SendaData] = []
var _time: float = 0.0


func setup(progression: CharacterProgression, path: int, selected: StringName) -> void:
	_progression = progression
	_path = path
	_selected = selected
	_tiers = progression.catalog.path_tiers(path)
	_talents = progression.catalog.in_path(path)
	_sendas = progression.catalog.sendas_of(path)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _column_x(tier_index: int) -> float:
	var left := 66.0
	var right := size.x - 66.0
	if _tiers.size() <= 1:
		return (left + right) * 0.5
	return lerpf(left, right, float(tier_index) / (_tiers.size() - 1))


func _row_y(row: int) -> float:
	return lerpf(40.0, size.y - 56.0, ROW_Y[clampi(row, 0, 2)] * 1.25 - 0.125)


func node_position(talent: TalentData) -> Vector2:
	return Vector2(_column_x(_tiers.find(talent.required_path_points)), _row_y(talent.tree_column))


func _name_width() -> float:
	if _tiers.size() <= 1:
		return NAME_WIDTH
	return minf(NAME_WIDTH, _column_x(1) - _column_x(0) - 6.0)


## El color de un nodo: el de su senda, o el de la rama si es del tronco.
func _node_color(talent: TalentData, branch_color: Color) -> Color:
	if talent.senda == &"":
		return branch_color
	var senda := _progression.catalog.senda(talent.senda)
	return senda.color if senda else branch_color


## ¿Ese nodo es de la senda que el héroe NO sigue en esta rama?
func _is_closed(talent: TalentData) -> bool:
	if talent.senda == &"":
		return false
	var followed := _progression.talents.chosen_senda(_path)
	return followed != &"" and followed != talent.senda


## Banda de un carril de senda: del primer al último de sus nodos, con su nombre arriba.
func _draw_lane(senda: SendaData) -> void:
	var left := INF
	var right := -INF
	for talent in _talents:
		if talent.senda == senda.id:
			var x := node_position(talent).x
			left = minf(left, x)
			right = maxf(right, x)
	if left > right:
		return
	var followed := _progression.talents.chosen_senda(_path)
	var mine := followed == senda.id
	var closed := followed != &"" and not mine
	var y := _row_y(senda.lane)
	var rect := Rect2(Vector2(left - 54.0, y - 56.0), Vector2(right - left + 108.0, 140.0))
	var tint := senda.color if not closed else Color(0.45, 0.43, 0.55)
	draw_style_box(UiStyle.box(Color(tint, 0.2 if mine else 0.1), 20, Color(tint, 0.85 if mine else 0.4), 3 if mine else 2), rect)
	var label := senda.display_name.to_upper() + ("  ✓" if mine else "")
	UiStyle.text(self, Vector2(rect.position.x + 12.0, rect.position.y + 17.0), label, 13, tint.lightened(0.25) if not closed else Color(0.6, 0.58, 0.7), HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 20.0, 4)


func _gui_input(event: InputEvent) -> void:
	var tapped: bool = UiStyle.is_press(event)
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
	for senda in _sendas:
		_draw_lane(senda)

	# Conexiones: cada fila baja a una puerta y de ella salen las ramas a la siguiente.
	for i in range(_tiers.size() - 1):
		var gate := Vector2((_column_x(i) + _column_x(i + 1)) * 0.5, size.y * 0.5)
		var reached := invested >= _tiers[i + 1]
		for talent in _talents:
			var tier := _tiers.find(talent.required_path_points)
			if tier == i or tier == i + 1:
				var point := node_position(talent)
				var joint := Vector2(gate.x, point.y)
				var bend := PackedVector2Array([point, joint, gate])
				var line_color := _node_color(talent, color) if reached and not _is_closed(talent) else Color(0.36, 0.33, 0.47)
				draw_polyline(bend, UiStyle.INK, 12.0, true)
				draw_polyline(bend, line_color.darkened(0.15), 6.0, true)
		_draw_gate(gate, _tiers[i + 1], invested, color)

	for talent in _talents:
		_draw_node(talent, _node_color(talent, color), tree)


func _draw_gate(center: Vector2, required: int, invested: int, color: Color) -> void:
	var reached := invested >= required
	var rect := Rect2(center - Vector2(30, 15), Vector2(60, 30))
	draw_style_box(UiStyle.box(Color(UiStyle.INK, 0.45), 17), Rect2(rect.position + Vector2(0, 3), rect.size))
	draw_style_box(UiStyle.box(color.darkened(0.45) if reached else Color(0.15, 0.13, 0.24), 17, UiStyle.INK, 3), rect)
	var text := "✓ %d" % required if reached else "%d/%d" % [mini(invested, required), required]
	UiStyle.text(self, Vector2(rect.position.x, center.y + 6), text, 13, Color.WHITE if reached else Color(0.75, 0.73, 0.86), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 5)


func _draw_node(talent: TalentData, color: Color, tree: TalentTree) -> void:
	var center := node_position(talent)
	var rank := tree.rank(talent.id)
	var can_invest := tree.can_invest(talent.id)
	var lit := (rank > 0 or tree.is_reachable(talent.id)) and not _is_closed(talent)
	if can_invest:
		var pulse := 0.5 + 0.5 * sin(_time * 4.0)
		draw_circle(center, NODE_RADIUS + 12.0 + pulse * 4.0, Color(color, 0.16 + pulse * 0.12))
	if talent.id == _selected:
		draw_arc(center, NODE_RADIUS + 9.0, 0.0, TAU, 48, UiStyle.INK, 9.0, true)
		draw_arc(center, NODE_RADIUS + 9.0, 0.0, TAU, 48, UiStyle.GOLD, 5.0, true)
	if talent.general:
		draw_arc(center, NODE_RADIUS + 4.0, 0.0, TAU, 40, Color(GENERAL_COLOR, 0.9 if lit else 0.45), 3.0, true)
	UiIcons.medallion(self, talent.icon, center, NODE_RADIUS, color, lit)
	# Rombo dorado: el nodo desbloquea algo (habilidad o variante).
	if talent.is_skill_node() or talent.is_variant_node() or talent.is_senda_node():
		var tip := center + Vector2(NODE_RADIUS * 0.75, -NODE_RADIUS * 0.75)
		var diamond := PackedVector2Array([tip + Vector2(0, -9), tip + Vector2(9, 0), tip + Vector2(0, 9), tip + Vector2(-9, 0)])
		draw_colored_polygon(diamond, UiStyle.INK)
		draw_colored_polygon(PackedVector2Array([tip + Vector2(0, -6), tip + Vector2(6, 0), tip + Vector2(0, 6), tip + Vector2(-6, 0)]), UiStyle.GOLD)
	if rank >= talent.max_rank:
		draw_arc(center, NODE_RADIUS + 1.0, 0.0, TAU, 48, UiStyle.GOLD, 4.0, true)
	# Rango en una píldora bajo el nodo y nombre debajo.
	var pill := Rect2(center + Vector2(-24, NODE_RADIUS - 8), Vector2(48, 22))
	draw_style_box(UiStyle.box(UiStyle.GOLD if rank > 0 else Color(0.22, 0.2, 0.32), 12, UiStyle.INK, 3), pill)
	UiStyle.text(self, Vector2(pill.position.x, pill.position.y + 17), "%d/%d" % [rank, talent.max_rank], 13, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, pill.size.x, 5)
	# Nombres largos («Andanada perforante»): v1.0.1: dos líneas antes que
	# encoger por debajo de 13; sólo una palabra que no cabe baja hasta 11.
	var name_color := Color.WHITE if lit else Color(0.68, 0.66, 0.78)
	var font := UiStyle.font()
	var name_size := 13
	var name_width := _name_width()
	var name_y := center.y + NODE_RADIUS + 32
	if font.get_string_size(talent.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x <= name_width or not " " in talent.display_name:
		UiStyle.text(self, Vector2(center.x - name_width * 0.5, name_y), talent.display_name, name_size, name_color, HORIZONTAL_ALIGNMENT_CENTER, name_width, 5)
	else:
		var words := talent.display_name.split(" ")
		var half := ceili(words.size() / 2.0)
		var parts: Array[String] = [" ".join(words.slice(0, half)), " ".join(words.slice(half))]
		for part in parts:
			while name_size > 11 and font.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x > name_width:
				name_size -= 1
		for i in 2:
			var part := parts[i]
			UiStyle.text(self, Vector2(center.x - name_width * 0.5, name_y + i * 14.0), part, name_size, name_color, HORIZONTAL_ALIGNMENT_CENTER, name_width, 4)
