class_name TalentsTab
extends VBoxContainer
## Pestaña «Talentos». Dos vistas:
##   - Resumen: una rama por arma (nombre, descripción y puntos asignados).
##   - Rama: al tocar una, su árbol (TalentTreeView) y el detalle del talento elegido.
## Sólo las ramas de armas que existen (el arco llega con su arma).

var PATHS: Array[int]:
	get:
		var result: Array[int] = []
		for path in TalentCatalog.PATHS:
			if not _progression.catalog.in_path(path).is_empty():
				result.append(path)
		return result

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
	_progression.skills_changed.connect(func(_style: int) -> void: _queue_rebuild())
	_rebuild()


func is_in_branch() -> bool:
	return _path >= 0


func show_overview() -> void:
	_path = -1
	_queue_rebuild()


func open_path(path: int) -> void:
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
		_build_branch(_path)


## Aún sin talentos: las cinco ramas en sombra con un candado y, encima, cuánto falta.
func _build_locked() -> void:
	var by_story := not _progression.story.is_unlocked(StoryFeatures.TALENTS)
	var unlock_level := _progression.config.unlock_level(&"talents")
	var banner := Control.new()
	banner.custom_minimum_size = Vector2(0, 150)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(banner)
	var xp := _progression.experience
	banner.draw.connect(func() -> void:
		var rect := Rect2(Vector2.ZERO, banner.size)
		HudArt.plate(banner, rect, 18, 1.0, true)
		var lock_at := Vector2(80, rect.size.y * 0.5)
		banner.draw_circle(lock_at, 46, Color(UiStyle.GOLD, 0.08))
		banner.draw_circle(lock_at, 38, UiStyle.INK)
		banner.draw_circle(lock_at, 35, Color(0.22, 0.19, 0.34))
		UiIcons.padlock(banner, lock_at, 20.0, UiStyle.GOLD)
		var x := 150.0
		var width := rect.size.x - x - 40.0
		if by_story:
			UiStyle.text(banner, Vector2(x, 62), "Los talentos llegarán más adelante", 26, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, width, 8)
			UiStyle.text(banner, Vector2(x, 96), "Sigue las misiones de Lumo: te los enseñará cuando llegue el momento.", 17, Color(0.8, 0.8, 0.94), HORIZONTAL_ALIGNMENT_LEFT, width, 5)
			return
		UiStyle.text(banner, Vector2(x, 50), "Se desbloquean en el nivel %d" % unlock_level, 26, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, width, 8)
		UiStyle.text(banner, Vector2(x, 78), "Derrota enemigos y completa misiones para ganar experiencia.", 16, Color(0.8, 0.8, 0.94), HORIZONTAL_ALIGNMENT_LEFT, width, 5)
		UiStyle.bar(banner, Rect2(x, 96, width, 20), UiStyle.XP, xp.get_progress())
		UiStyle.text(banner, Vector2(x, 136), "Nivel %d → %d" % [xp.level, unlock_level], 15, UiStyle.GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
		UiStyle.text(banner, Vector2(x, 136), "%d / %d exp." % [xp.xp, xp.xp_to_next()], 15, Color(0.85, 0.84, 0.95), HORIZONTAL_ALIGNMENT_RIGHT, width, 5))

	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	var catalog := _progression.catalog
	for path in PATHS:
		var color := UiIcons.path_color(path)
		var card := UiCard.new()
		card.color = color.darkened(0.8).lerp(Color(0.12, 0.1, 0.2), 0.5)
		card.radius = 24
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", 6)
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(column)
		var emblem := Control.new()
		emblem.custom_minimum_size = Vector2(0, 96)
		emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon := catalog.path_icon(path)
		emblem.draw.connect(func() -> void:
			var center := Vector2(emblem.size.x * 0.5, 50)
			UiIcons.medallion(emblem, icon, center, 34.0, color, false)
			UiIcons.padlock(emblem, center + Vector2(26, 24), 9.0, Color(0.7, 0.68, 0.8)))
		column.add_child(emblem)
		var title := UiStyle.make_label(TalentData.path_name(path), 21, Color(color.lightened(0.2), 0.65), 7)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(title)
		var description := UiStyle.make_label(catalog.path_description(path), 13, Color(0.62, 0.6, 0.74), 4)
		description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(description)
		for talent in catalog.in_path(path):
			if talent.is_skill_node():
				var line := UiStyle.make_label(("Ulti · " if talent.icon == &"rune" else "") + talent.display_name, 13, Color(0.48, 0.46, 0.6), 4)
				line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				column.add_child(line)
		row.add_child(card)


# --- Resumen de ramas ---------------------------------------------------------------------

func _build_overview() -> void:
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	for path in PATHS:
		row.add_child(_branch_card(path))
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	add_child(footer)
	var help_text := "%d puntos libres · Sólo vale la rama del arma que llevas (y los nodos generales de todas). Sólo puedes completar una rama." % _progression.talents.points_available()
	var help := UiStyle.make_label(help_text, 15, Color(0.75, 0.77, 0.92), 5)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(help)
	var reset := UiStyle.make_button("Reiniciar talentos", Color(0.4, 0.38, 0.55), Vector2(220, 48), 18)
	reset.disabled = _progression.talents.points_spent() == 0 or not _progression.at_base
	if not _progression.at_base:
		reset.text = "Reiniciar en la Plaza"
	reset.pressed.connect(func() -> void: _progression.reset_talents())
	footer.add_child(reset)


func _branch_card(path: int) -> Control:
	var color := UiIcons.path_color(path)
	var catalog := _progression.catalog
	var tree := _progression.talents
	var points := tree.path_points(path)
	var equipped := _progression.stats.weapon_style == path
	var card := UiCard.new()
	card.name = "Branch%d" % path
	card.pressable = true
	card.color = color.darkened(0.72).lerp(Color(0.17, 0.14, 0.29), 0.35)
	card.accent = UiStyle.GOLD if equipped else (color.darkened(0.1) if points > 0 else Color.TRANSPARENT)
	card.radius = 24
	card.padding = 12
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.pressed.connect(open_path.bind(path))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(column)

	var emblem := Control.new()
	emblem.custom_minimum_size = Vector2(0, 104)
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := catalog.path_icon(path)
	emblem.draw.connect(func() -> void:
		var center := Vector2(emblem.size.x * 0.5, 54)
		for i in 3:
			emblem.draw_circle(center, 50.0 - i * 5.0, Color(color, 0.06 + i * 0.04))
		UiIcons.medallion(emblem, icon, center, 36.0, color))
	column.add_child(emblem)
	var title := UiStyle.make_label(TalentData.path_name(path), 24, color.lightened(0.25), 9)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var description := UiStyle.make_label(catalog.path_description(path), 14, Color(0.82, 0.82, 0.94), 5)
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(description)
	if equipped:
		var tag := UiStyle.make_label("Tu arma", 15, UiStyle.GOLD, 5)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(tag)
	# Las habilidades que se desbloquean en la rama (las ya aprendidas, en blanco).
	var skills := VBoxContainer.new()
	skills.add_theme_constant_override("separation", 2)
	skills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gap := Control.new()
	gap.custom_minimum_size.y = 6
	skills.add_child(gap)
	for talent in catalog.in_path(path):
		if not talent.is_skill_node():
			continue
		var learned := tree.rank(talent.id) > 0
		var line := UiStyle.make_label(("Ulti · " if talent.icon == &"rune" else "") + talent.display_name, 14, Color.WHITE if learned else Color(0.62, 0.6, 0.74), 4)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		skills.add_child(line)
	column.add_child(skills)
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
		UiStyle.text(progress, Vector2(0, 38), "%d/%d" % [points, max_ranks], 36, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, width, 11)
		UiStyle.text(progress, Vector2(0, 60), "puntos", 14, Color(0.75, 0.75, 0.9), HORIZONTAL_ALIGNMENT_CENTER, width, 5)
		var bar := Rect2(Vector2(width * 0.12, 74), Vector2(width * 0.76, 12))
		UiStyle.bar(progress, bar, color, float(points) / maxf(1.0, max_ranks), -1.0, Color.WHITE, 3.0))
	column.add_child(progress)
	var open := UiStyle.make_label("Ver árbol  ›", 17, UiStyle.GOLD, 6)
	open.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(open)
	return card


# --- Árbol de una rama ------------------------------------------------------------------------

func _build_branch(path: int) -> void:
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
	var kind := "Habilidad" if talent.is_skill_node() else "Variante" if talent.is_variant_node() else ("General · cualquier arma" if talent.general else "Sólo con " + TalentData.path_name(talent.path).to_lower())
	names.add_child(UiStyle.make_label("Rango %d / %d  ·  %s" % [rank, talent.max_rank, kind], 14, UiStyle.GOLD, 5))

	var description := UiStyle.make_label(talent.description, 15, Color(0.82, 0.82, 0.94), 5)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(description)
	if not talent.required_attributes.is_empty():
		var met := tree.meets_attributes(talent)
		var requirement := UiStyle.make_label(talent.describe_requirements() + ("  ✓" if met else ""), 15, Color(0.5, 1.0, 0.45) if met else Color(1.0, 0.68, 0.45), 5)
		requirement.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(requirement)
	column.add_child(UiStyle.section_title("EFECTO", color.lightened(0.2)))
	if talent.is_skill_node():
		column.add_child(_effect_line("Efecto", talent.describe_effect(1), Color.WHITE))
		if rank > 0:
			column.add_child(_equip_skill_button(talent, color))
	elif rank > 0:
		column.add_child(_effect_line("Ahora", talent.describe_effect(rank), Color.WHITE))
	if not maxed and not talent.is_skill_node():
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


## Nodo de habilidad aprendido: ponerla en su ranura (o volver a la inicial del arma).
## Se guarda por tipo de arma; se usa al llevar un arma de esa rama.
func _equip_skill_button(talent: TalentData, color: Color) -> Control:
	var skill := SkillCatalog.get_default().find(talent.unlocks_skill)
	var slot_name := "ulti" if skill and skill.slot == 1 else "estándar"
	var worn := skill != null and _progression.loadout.selected_id(talent.path, skill.slot) == skill.id
	var text := ("En tu ranura %s  ·  quitar" if worn else "Ponerla en tu ranura %s") % slot_name
	var button := UiStyle.make_button(text, color.darkened(0.25) if not worn else Color(0.4, 0.38, 0.55), Vector2(0, 46), 16)
	button.name = "EquipSkill"
	button.disabled = skill == null
	button.pressed.connect(func() -> void:
		_progression.select_skill(talent.path, skill.slot, SkillLoadout.INITIAL if worn else skill.id))
	return button


func _effect_line(prefix: String, effect: String, color: Color) -> Control:
	var label := UiStyle.make_label("%s:  %s" % [prefix, effect], 15, color, 5)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label
