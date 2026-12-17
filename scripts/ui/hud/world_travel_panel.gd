class_name WorldTravelPanel
extends Control
## Mapa del mundo del altar de portales (fase D, docs/STORY.md §2 y §6.2). Lo abre el
## altar de la Plaza del Corazón y el de la aldea de Rama. Pausa el juego y devuelve la
## región elegida con `chosen` (&"" al cerrar sin elegir).
##
## El archipiélago de Brilloria con el Corazón en el centro y una isla por región, en el
## orden de WorldRegions. Cada isla se ve según su estado:
##   - cerrada: gris y en niebla, con lo que le falta para abrirse;
##   - abierta: gris con un borde de su color (la Penumbra sigue allí);
##   - restaurada: de su color, con su cristal encendido y un rayo de luz hasta el Corazón.
## Se toca una isla para leer su ficha (también las cerradas) y «Viajar» cruza si se puede.

signal chosen(id: StringName)

const SEA := Color(0.1, 0.13, 0.25, 0.97)
const SEA_RING := Color(0.32, 0.4, 0.66, 0.35)
const FOG := Color(0.46, 0.45, 0.52)
const GRAY_LAND := Color(0.56, 0.55, 0.6)
const MUTED := Color(0.7, 0.7, 0.84)
const HEART := Color(1.0, 0.84, 0.48)
## Radio con el que un toque acierta una isla (fracción del lado del mapa).
const HIT := 0.13

var story: StoryProgress
## Región en la que se está (&"" en la Plaza).
var here: StringName = &""
var _done := false
var _selected: StringName = &""
var _map: Control
var _name_label: Label
var _state_label: Label
var _detail_label: Label
var _go_button: Button


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP


func open(progress: StoryProgress, current: StringName = &"") -> void:
	story = progress
	here = current
	Sfx.play(Sfx.UI_OPEN)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().paused = true
	_build()
	# De entrada, la primera región por restaurar a la que se puede ir (lo normal es querer
	# ir allí); si no hay ninguna, la primera a la que se pueda ir.
	for id in WorldRegions.ORDER:
		if can_pick(id) and not WorldRegions.is_restored(story, id):
			_selected = id
			break
	if _selected == &"" and not destinations().is_empty():
		_selected = destinations()[0]
	_refresh()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.12)


func choose(id: StringName) -> void:
	if _done:
		return
	_done = true
	Sfx.play(Sfx.UI_CLOSE if id == &"" else Sfx.UI_TAP)
	get_tree().paused = false
	chosen.emit(id)
	queue_free()


## Marca una región (como tocar su isla). Todas se pueden leer; viajar, sólo a algunas.
func select(id: StringName) -> bool:
	if not WorldRegions.DATA.has(id):
		return false
	_selected = id
	Sfx.play(Sfx.UI_TAP)
	_refresh()
	return true


func selected_id() -> StringName:
	return _selected


## Se puede cruzar a esta región desde aquí.
func can_pick(id: StringName) -> bool:
	return id != here and WorldRegions.can_travel(story, id)


## Regiones a las que se puede cruzar ahora.
func destinations() -> Array[StringName]:
	var result: Array[StringName] = []
	for id in WorldRegions.ORDER:
		if can_pick(id):
			result.append(id)
	return result


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputSetup.MENU) or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		choose(&"")


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.08, 0.65)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var screen := get_viewport_rect().size
	var side := clampf(minf(screen.x - 440.0, screen.y - 120.0), 300.0, 820.0)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.panel_box(Color(0.15, 0.12, 0.24, 0.97), 26, 20))
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	panel.add_child(row)
	_map = Control.new()
	_map.name = "Map"
	_map.custom_minimum_size = Vector2(side, side)
	_map.mouse_filter = Control.MOUSE_FILTER_STOP
	_map.draw.connect(_draw_map)
	_map.gui_input.connect(_on_map_input)
	row.add_child(_map)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	column.custom_minimum_size = Vector2(290, 0)
	row.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var label := UiStyle.make_label("Altar de portales", 24, UiStyle.GOLD, 8)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(label)
	var close_button := UiStyle.make_button("✕", Color(0.85, 0.36, 0.36), Vector2(60, 56), 24)
	UiStyle.tighten_button(close_button)
	close_button.name = "Close"
	close_button.pressed.connect(choose.bind(&""))
	header.add_child(close_button)
	var level := WorldRegions.world_level(story)
	column.add_child(UiStyle.make_label("Nivel de mundo %d · Cristales %d/5" % [level, level], 16, MUTED, 4))
	column.add_child(UiStyle.section_title("Región"))
	_name_label = UiStyle.make_label("", 22, Color.WHITE, 6)
	_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_name_label)
	_state_label = UiStyle.make_label("", 17, UiStyle.GOLD, 4)
	_state_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_state_label)
	_detail_label = UiStyle.make_label("", 16, MUTED, 4)
	_detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_label.custom_minimum_size = Vector2(290, 0)
	column.add_child(_detail_label)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)
	_go_button = UiStyle.make_button("Viajar", Color(0.36, 0.5, 0.86), Vector2(280, 72), 24)
	_go_button.name = "Travel"
	_go_button.pressed.connect(func() -> void:
		if can_pick(_selected):
			choose(_selected))
	column.add_child(_go_button)


func _refresh() -> void:
	if _selected == &"":
		_name_label.text = "Toca una isla del mapa"
		_state_label.text = ""
		_detail_label.text = "Cada región guarda un cristal del Corazón."
		_go_button.disabled = true
		_map.queue_redraw()
		return
	var id := _selected
	_name_label.text = WorldRegions.display_name(id)
	_state_label.text = state_text(story, id, here)
	_state_label.add_theme_color_override("font_color", WorldRegions.color(id).lerp(Color.WHITE, 0.25) if WorldRegions.is_open(story, id) else MUTED)
	_detail_label.text = detail_text(story, id)
	_go_button.disabled = not can_pick(id)
	_go_button.text = "Estás aquí" if id == here else "Viajar"
	_map.queue_redraw()


## Estado de la región en una línea.
static func state_text(progress: StoryProgress, id: StringName, current: StringName = &"") -> String:
	if id == current:
		return "Estás aquí"
	match WorldRegions.state(progress, id):
		WorldRegions.State.RESTORED:
			return "%s recuperado" % WorldRegions.crystal_name(id)
		WorldRegions.State.OPEN:
			if not WorldRegions.is_built(id):
				return "Abierta · la niebla aún tapa el camino"
			return "Abierta · en la Penumbra"
	return "Cerrada"


## Lo que se cuenta de la región: su historia, niveles y lo que falta para abrirla.
static func detail_text(progress: StoryProgress, id: StringName) -> String:
	var lines: PackedStringArray = [WorldRegions.blurb(id)]
	if WorldRegions.is_open(progress, id):
		var levels := WorldRegions.levels(progress, id)
		lines.append("Enemigos de nivel %d." % levels.x if levels.x == levels.y else "Enemigos de nivel %d–%d." % [levels.x, levels.y])
		if WorldRegions.is_preview(id) and not WorldRegions.is_restored(progress, id):
			lines.append("De momento sólo se llega hasta la caravana.")
	else:
		lines.append(WorldRegions.lock_reason(progress, id))
	return "\n".join(lines)


func _on_map_input(event: InputEvent) -> void:
	if not UiStyle.is_press(event):
		return
	var at: Vector2 = (event as InputEventMouseButton).position if event is InputEventMouseButton else (event as InputEventScreenTouch).position if event is InputEventScreenTouch else Vector2.INF
	if not at.is_finite():
		return
	_map.accept_event()
	var best := &""
	var best_distance := _map.size.x * HIT
	for id in WorldRegions.ORDER:
		var distance := at.distance_to(island_point(id))
		if distance < best_distance:
			best = id
			best_distance = distance
	if best != &"":
		select(best)


## Centro de la isla de una región en el mapa (px).
func island_point(id: StringName) -> Vector2:
	var half := _map.size * 0.5
	return half + WorldRegions.map_point(id) * (half - Vector2(56, 56))


## Para las guías y las pruebas: rectángulo en pantalla de la isla de una región.
func island_rect(id: StringName) -> Rect2:
	return Rect2(_map.global_position + island_point(id) - Vector2(40, 40), Vector2(80, 80))


func _draw_map() -> void:
	var size := _map.size
	_map.draw_style_box(UiStyle.box(SEA, 18, UiStyle.INK, 4), Rect2(Vector2.ZERO, size))
	var center := size * 0.5
	var reach := size.x * 0.37
	for ring: float in [0.55, 1.0]:
		_map.draw_arc(center, reach * ring, 0.0, TAU, 64, SEA_RING, 2.0, true)
	var radius := size.x * 0.1
	# Rayos de luz del Corazón a las regiones restauradas (debajo de las islas).
	for id in WorldRegions.ORDER:
		if WorldRegions.is_restored(story, id):
			var to := island_point(id)
			var glow := WorldRegions.color(id)
			_map.draw_line(center, to, Color(glow.r, glow.g, glow.b, 0.25), 14.0, true)
			_map.draw_line(center, to, Color(glow.r, glow.g, glow.b, 0.85), 4.0, true)
	for id in WorldRegions.ORDER:
		_draw_island(id, island_point(id), radius)
	_draw_heart(center, radius * 0.62)


func _draw_island(id: StringName, at: Vector2, radius: float) -> void:
	var state := WorldRegions.state(story, id)
	var tint := WorldRegions.color(id)
	var land := GRAY_LAND
	if state == WorldRegions.State.RESTORED:
		land = tint.lerp(Color(0.95, 0.92, 0.8), 0.15)
	elif state == WorldRegions.State.OPEN:
		land = GRAY_LAND.lerp(tint, 0.18)
	else:
		land = FOG
	var shape := island_shape(id, at, radius)
	var chosen_one := id == _selected
	if chosen_one:
		_map.draw_polyline(_closed(island_shape(id, at, radius + 9.0)), UiStyle.INK, 9.0, true)
		_map.draw_polyline(_closed(island_shape(id, at, radius + 9.0)), UiStyle.GOLD, 5.0, true)
	# Sombra en el agua y orilla clara.
	_map.draw_colored_polygon(island_shape(id, at + Vector2(0, 6), radius), Color(0.02, 0.03, 0.08, 0.5))
	_map.draw_colored_polygon(island_shape(id, at, radius + 4.0), land.lightened(0.35) if state != WorldRegions.State.LOCKED else FOG.darkened(0.1))
	_map.draw_colored_polygon(shape, land)
	var rim := tint if state != WorldRegions.State.LOCKED else FOG.darkened(0.25)
	_map.draw_polyline(_closed(shape), UiStyle.INK, 5.0, true)
	_map.draw_polyline(_closed(shape), rim, 2.5, true)
	_draw_crystal(at + Vector2(0, -radius * 0.12), radius * 0.36, tint, state)
	if state == WorldRegions.State.LOCKED:
		# Niebla: tres bandas grises sobre la isla.
		for i in 3:
			var y := at.y - radius * 0.35 + i * radius * 0.35
			_map.draw_line(Vector2(at.x - radius * 0.8, y), Vector2(at.x + radius * 0.8, y), Color(0.8, 0.8, 0.88, 0.35), 6.0, true)
	var caption := "Estás aquí" if id == here else WorldRegions.display_name(id)
	var color := UiStyle.GOLD if chosen_one else (Color.WHITE if state != WorldRegions.State.LOCKED else MUTED)
	UiStyle.text(_map, at + Vector2(-100, radius + 28), caption, 15, color, HORIZONTAL_ALIGNMENT_CENTER, 200.0, 5)


## Cristal en forma de rombo: apagado (gris) hasta recuperarlo.
func _draw_crystal(at: Vector2, size: float, tint: Color, state: WorldRegions.State) -> void:
	var gem := PackedVector2Array([at + Vector2(0, -size), at + Vector2(size * 0.6, 0), at + Vector2(0, size), at + Vector2(-size * 0.6, 0)])
	var fill := Color(0.5, 0.5, 0.58)
	if state == WorldRegions.State.RESTORED:
		_map.draw_circle(at, size * 1.35, Color(tint.r, tint.g, tint.b, 0.3))
		fill = tint.lightened(0.2)
	elif state == WorldRegions.State.OPEN:
		fill = Color(0.6, 0.6, 0.66).lerp(tint, 0.2)
	_map.draw_colored_polygon(gem, fill)
	_map.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -size), at + Vector2(size * 0.6, 0), at]), fill.lightened(0.3))
	_map.draw_polyline(_closed(gem), UiStyle.INK, 3.0, true)


func _draw_heart(at: Vector2, size: float) -> void:
	_map.draw_circle(at, size * 1.5, Color(HEART.r, HEART.g, HEART.b, 0.18))
	_map.draw_circle(at, size * 1.05, UiStyle.INK)
	_map.draw_circle(at, size * 0.9, Color(0.98, 0.9, 0.7))
	_draw_crystal(at, size * 0.75, HEART, WorldRegions.State.RESTORED)
	var caption := "Estás aquí" if here == &"" else "Corazón"
	UiStyle.text(_map, at + Vector2(-90, size * 1.1 + 22), caption, 15, UiStyle.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 180.0, 5)


## Contorno de isla irregular pero fijo por región (siempre la misma forma).
static func island_shape(id: StringName, at: Vector2, radius: float) -> PackedVector2Array:
	var seed_ := float(WorldRegions.ORDER.find(id) + 1) * 1.7
	var points := PackedVector2Array()
	var count := 18
	for i in count:
		var angle := TAU * i / count
		var wobble := 1.0 + 0.12 * sin(angle * 3.0 + seed_) + 0.07 * sin(angle * 5.0 + seed_ * 2.3)
		points.append(at + Vector2(cos(angle), sin(angle) * 0.82) * radius * wobble)
	return points


static func _closed(points: PackedVector2Array) -> PackedVector2Array:
	var result := points.duplicate()
	result.append(points[0])
	return result
