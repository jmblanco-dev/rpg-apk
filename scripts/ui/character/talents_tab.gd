class_name TalentsTab
extends VBoxContainer
## Pestaña «Talentos». Dos vistas:
##   - Resumen: las tres ramas (nombre, descripción y puntos asignados).
##   - Rama: al tocar una, su árbol (TalentTreeView) y el detalle del talento elegido.

const PATHS: Array[TalentData.Path] = [TalentData.Path.OFFENSIVE, TalentData.Path.DEFENSIVE, TalentData.Path.MYSTIC]

var _progression: CharacterProgression
## -1 = resumen; si no, la rama abierta.
var _path: int = -1
var _selected: StringName = &""
var _rebuild_queued: bool = false


func setup(progression: CharacterProgression) -> void:
	_progression = progression
	add_theme_constant_override("separation", 12)
	_progression.talents_changed.connect(_queue_rebuild)
	_progression.changed.connect(_queue_rebuild)
	_rebuild()


func is_in_branch() -> bool:
	return _path >= 0


func show_overview() -> void:
	_path = -1
	_queue_rebuild()


func open_path(path: TalentData.Path) -> void:
	_path = path
	_selected = &""
	_queue_rebuild()


func select_talent(id: StringName) -> void:
	_selected = id
	_queue_rebuild()


func _queue_rebuild() -> void:
	if not _rebuild_queued:
		_rebuild_queued = true
		_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if not _progression.is_feature_unlocked(&"talents"):
		_build_locked()
	elif _path < 0:
		_build_overview()
	else:
		_build_branch(_path as TalentData.Path)


func _build_locked() -> void:
	var card := UiCard.new()
	card.color = Color(0.17, 0.14, 0.29)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(card)
	var message := "Los talentos se desbloquean en el nivel %d.\n¡Derrota enemigos para ganar experiencia!" % _progression.config.unlock_level(&"talents")
	if not _progression.story.is_unlocked(StoryFeatures.TALENTS):
		message = "Los talentos se abrirán más adelante en tu aventura.\nSigue las misiones de Lumo."
	var label := UiStyle.make_label(message, 24, Color(0.85, 0.85, 0.95), 8)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	card.add_child(label)


# --- Resumen de ramas ---------------------------------------------------------------------

func _build_overview() -> void:
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 16)
	add_child(row)
	for path in PATHS:
		row.add_child(_branch_card(path))
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	add_child(footer)
	var help := UiStyle.make_label("Combina libremente las tres ramas. Toca una para ver su árbol.", 15, Color(0.75, 0.77, 0.92), 5)
	help.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(help)
	var reset := UiStyle.make_button("Reiniciar talentos", Color(0.4, 0.38, 0.55), Vector2(220, 48), 18)
	reset.disabled = _progression.talents.points_spent() == 0
	reset.pressed.connect(func() -> void: _progression.reset_talents())
	footer.add_child(reset)


func _branch_card(path: TalentData.Path) -> Control:
	var color := UiIcons.path_color(path)
	var catalog := _progression.catalog
	var tree := _progression.talents
	var points := tree.path_points(path)
	var card := UiCard.new()
	card.name = "Branch%d" % path
	card.pressable = true
	card.color = color.darkened(0.72).lerp(Color(0.17, 0.14, 0.29), 0.35)
	card.accent = color.darkened(0.1) if points > 0 else Color.TRANSPARENT
	card.radius = 26
	card.padding = 18
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.pressed.connect(open_path.bind(path))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(column)

	var emblem := Control.new()
	emblem.custom_minimum_size = Vector2(0, 130)
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := catalog.path_icon(path)
	emblem.draw.connect(func() -> void:
		var center := Vector2(emblem.size.x * 0.5, 66)
		for i in 3:
			emblem.draw_circle(center, 62.0 - i * 6.0, Color(color, 0.06 + i * 0.04))
		UiIcons.medallion(emblem, icon, center, 44.0, color))
	column.add_child(emblem)
	var title := UiStyle.make_label(TalentData.path_name(path), 32, color.lightened(0.25), 11)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var description := UiStyle.make_label(catalog.path_description(path), 15, Color(0.82, 0.82, 0.94), 5)
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(description)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)

	var max_ranks := catalog.path_max_ranks(path)
	var progress := Control.new()
	progress.custom_minimum_size = Vector2(0, 96)
	progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress.draw.connect(func() -> void:
		var width := progress.size.x
		UiStyle.text(progress, Vector2(0, 38), str(points), 44, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, width, 13)
		UiStyle.text(progress, Vector2(0, 60), "puntos asignados", 14, Color(0.75, 0.75, 0.9), HORIZONTAL_ALIGNMENT_CENTER, width, 5)
		var bar := Rect2(Vector2(width * 0.12, 74), Vector2(width * 0.76, 12))
		UiStyle.bar(progress, bar, color, float(points) / maxf(1.0, max_ranks), -1.0, Color.WHITE, 3.0))
	column.add_child(progress)
	var open := UiStyle.make_label("Ver árbol  ›", 17, UiStyle.GOLD, 6)
	open.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(open)
	return card


# --- Árbol de una rama ------------------------------------------------------------------------

func _build_branch(path: TalentData.Path) -> void:
	var color := UiIcons.path_color(path)
	var tree := _progression.talents
	var talents := _progression.catalog.in_path(path)
	if _selected == &"" or _progression.catalog.find(_selected) == null or _progression.catalog.find(_selected).path != path:
		_selected = talents[0].id if not talents.is_empty() else &""
		for talent in talents:
			if tree.can_invest(talent.id):
				_selected = talent.id
				break

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	add_child(header)
	var back := UiStyle.make_button("‹  Ramas", Color(0.4, 0.38, 0.55), Vector2(150, 50), 19)
	back.pressed.connect(show_overview)
	header.add_child(back)
	var title := UiStyle.make_label(TalentData.path_name(path), 30, color.lightened(0.25), 10)
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(title)
	var points := UiStyle.make_label("%d puntos en la rama" % tree.path_points(path), 16, Color(0.8, 0.8, 0.93), 5)
	points.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	points.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(points)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	add_child(body)
	var tree_card := UiCard.new()
	tree_card.color = color.darkened(0.78).lerp(Color(0.13, 0.11, 0.22), 0.4)
	tree_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tree_card.padding = 8
	body.add_child(tree_card)
	var view := TalentTreeView.new()
	view.setup(_progression, path, _selected)
	view.talent_selected.connect(select_talent)
	tree_card.add_child(view)
	body.add_child(_detail_card(_progression.catalog.find(_selected), color))


func _detail_card(talent: TalentData, color: Color) -> Control:
	var card := UiCard.new()
	card.custom_minimum_size.x = 360
	card.color = Color(0.17, 0.14, 0.29)
	card.padding = 18
	if talent == null:
		return card
	var tree := _progression.talents
	var rank := tree.rank(talent.id)
	var problem := tree.check_invest(talent.id)
	var maxed := rank >= talent.max_rank
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	column.add_child(head)
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(72, 72)
	var lit := rank > 0 or tree.is_reachable(talent.id)
	icon.draw.connect(func() -> void: UiIcons.medallion(icon, talent.icon, Vector2(36, 36), 30.0, color, lit))
	head.add_child(icon)
	var names := VBoxContainer.new()
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.add_theme_constant_override("separation", 0)
	head.add_child(names)
	names.add_child(UiStyle.make_label(talent.display_name, 24, Color.WHITE, 8))
	names.add_child(UiStyle.make_label("Rango %d / %d" % [rank, talent.max_rank], 15, UiStyle.GOLD, 5))

	var description := UiStyle.make_label(talent.description, 15, Color(0.82, 0.82, 0.94), 5)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(description)
	column.add_child(UiStyle.section_title("EFECTO", color.lightened(0.2)))
	if rank > 0:
		column.add_child(_effect_line("Ahora", talent.describe_effect(rank), Color.WHITE))
	if not maxed:
		column.add_child(_effect_line("Siguiente" if rank > 0 else "Rango 1", talent.describe_effect(rank + 1), Color(0.5, 1.0, 0.45)))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)
	if not problem.is_empty() and not maxed:
		var warning := UiStyle.make_label(problem, 15, Color(1.0, 0.68, 0.45), 5)
		warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(warning)
	var label := "Rango máximo" if maxed else "Aprender  ·  %d punto%s" % [talent.cost, "" if talent.cost == 1 else "s"]
	var learn := UiStyle.make_button(label, color.darkened(0.05), Vector2(0, 62), 21)
	learn.disabled = not problem.is_empty()
	learn.pressed.connect(func() -> void: _progression.invest_talent(talent.id))
	column.add_child(learn)
	return card


func _effect_line(prefix: String, effect: String, color: Color) -> Control:
	var label := UiStyle.make_label("%s:  %s" % [prefix, effect], 15, color, 5)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label
