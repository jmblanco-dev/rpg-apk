class_name SetsTab
extends VBoxContainer
## Pestaña «Sets» de la ficha (sistema de personaje, v0.46.0): hasta cinco
## configuraciones con nombre (atributos, talentos, habilidades elegidas, arma y
## armadura). Guardar y renombrar, en cualquier sitio; cargar, sólo en la Plaza del
## Corazón y fuera de combate. Toda la lógica está en HeroSets.

var _progression: CharacterProgression
var _name_edit: LineEdit
var _feedback: Label
var _rebuild_queued := false
var _message := ""


func setup(progression: CharacterProgression) -> void:
	_progression = progression
	add_theme_constant_override("separation", 12)
	_progression.changed.connect(_queue_rebuild)
	_rebuild()


## Lo usan la interfaz y los tests. Devuelve el índice guardado (-1: no hay hueco).
func save_into(index: int) -> int:
	var saved := _progression.sets.save(index, _name_edit.text if _name_edit else "")
	_message = "Guardado en «%s»." % _progression.sets.set_name(saved) if saved >= 0 else "Ya tienes cinco sets."
	_queue_rebuild()
	return saved


## v0.75.0: sólo el arma y la armadura, en cualquier sitio fuera de combate.
func equip_from(index: int) -> PackedStringArray:
	var warnings := _progression.sets.equip_set(index)
	_message = "Equipado «%s» (atributos y talentos, sin cambios)." % _progression.sets.set_name(index) if warnings.is_empty() else " ".join(warnings)
	_queue_rebuild()
	return warnings


func load_from(index: int) -> PackedStringArray:
	var warnings := _progression.sets.load_set(index)
	_message = "Cargado «%s»." % _progression.sets.set_name(index) if warnings.is_empty() else " ".join(warnings)
	_queue_rebuild()
	return warnings


func _queue_rebuild() -> void:
	if not _rebuild_queued:
		_rebuild_queued = true
		_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	var typed := _name_edit.text if _name_edit else ""
	for child in get_children():
		remove_child(child)
		child.queue_free()

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	add_child(top)
	_name_edit = _make_name_field()
	_name_edit.text = typed
	top.add_child(_name_edit)
	var where := "Estás en la Plaza: puedes cargar un set entero." if _progression.at_base else "«Equipar» cambia arma y armadura en cualquier sitio; «Cargar todo» (con atributos y talentos), en la Plaza."
	var info := UiStyle.make_label(where, 15, Color(0.5, 1.0, 0.45) if _progression.at_base else Color(1.0, 0.75, 0.45), 5)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(info)

	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	for index in HeroSets.MAX_SETS:
		row.add_child(_set_card(index))

	_feedback = UiStyle.make_label(_message if not _message.is_empty() else "Cada set guarda atributos, talentos, las habilidades de cada arma, el arma y la armadura. Escribe un nombre arriba antes de guardar o renombrar.", 14, Color(0.78, 0.8, 0.94), 5)
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_feedback)


func _set_card(index: int) -> Control:
	var sets := _progression.sets
	var data := sets.get_set(index)
	var empty := data.is_empty()
	var locked := empty and index > sets.count()
	var card := UiCard.new()
	card.name = "Set%d" % index
	card.color = Color(0.17, 0.14, 0.29) if not empty else Color(0.11, 0.09, 0.19)
	card.accent = Color(UiStyle.GOLD, 0.7) if not empty else Color.TRANSPARENT
	card.radius = 20
	card.padding = 12
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	card.add_child(column)
	# Medallón con el número del hueco.
	var badge := Control.new()
	badge.custom_minimum_size = Vector2(0, 50)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.draw.connect(func() -> void:
		var at := Vector2(badge.size.x * 0.5, 25)
		var tint := UiStyle.GOLD if not empty else Color(0.36, 0.33, 0.48)
		badge.draw_line(Vector2(8, at.y), Vector2(at.x - 28, at.y), Color(tint, 0.35), 2.0, true)
		badge.draw_line(Vector2(at.x + 28, at.y), Vector2(badge.size.x - 8, at.y), Color(tint, 0.35), 2.0, true)
		badge.draw_circle(at + Vector2(0, 3), 22, Color(UiStyle.INK, 0.4))
		badge.draw_circle(at, 22, UiStyle.INK)
		badge.draw_circle(at, 19, tint.darkened(0.45))
		badge.draw_circle(at - Vector2(0, 2), 16, tint.darkened(0.2))
		UiStyle.text(badge, Vector2(at.x - 20, at.y + 9), str(index + 1), 24, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 40, 6))
	column.add_child(badge)
	var title := UiStyle.make_label(sets.set_name(index) if not empty else "Hueco libre", 19, Color.WHITE if not empty else Color(0.6, 0.58, 0.72), 7)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.clip_text = true
	column.add_child(title)
	if empty:
		column.add_child(_empty_hint(locked, index))
	else:
		column.add_child(_contents(data))
	if not empty:
		var uses := HBoxContainer.new()
		uses.add_theme_constant_override("separation", 6)
		column.add_child(uses)
		var equip := _small_button("Equipar", Color(0.3, 0.62, 0.5))
		equip.name = "Equip"
		equip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		equip.disabled = not sets.check_equip(index).is_empty()
		equip.tooltip_text = "Sólo arma y armadura: en cualquier sitio fuera de combate."
		equip.pressed.connect(equip_from.bind(index))
		uses.add_child(equip)
		var load := _small_button("Cargar todo", UiStyle.GOLD.darkened(0.1))
		load.name = "Load"
		load.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		load.disabled = not sets.check_load(index).is_empty()
		load.tooltip_text = "Atributos, talentos, habilidades y equipo: sólo en la Plaza."
		load.pressed.connect(load_from.bind(index))
		uses.add_child(load)
	var save := _small_button("Guardar aquí" if empty else "Sobrescribir", Color(0.35, 0.55, 0.9))
	save.name = "Save"
	save.disabled = locked
	save.pressed.connect(func() -> void: save_into(index if not empty else -1))
	column.add_child(save)
	if not empty:
		var extras := HBoxContainer.new()
		extras.add_theme_constant_override("separation", 6)
		column.add_child(extras)
		var rename := _small_button("Renombrar", Color(0.4, 0.38, 0.55))
		rename.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rename.pressed.connect(func() -> void:
			if sets.rename(index, _name_edit.text):
				_message = "Renombrado."
			else:
				_message = "Escribe un nombre arriba para renombrar."
			_queue_rebuild())
		extras.add_child(rename)
		var remove := _small_button("Borrar", Color(0.7, 0.3, 0.35))
		remove.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		remove.pressed.connect(func() -> void:
			sets.remove(index)
			_message = "Set borrado."
			_queue_rebuild())
		extras.add_child(remove)
	return card


## Hueco vacío: un recuadro punteado con el marcador y qué hacer.
func _empty_hint(locked: bool, index: int) -> Control:
	var hint := Control.new()
	hint.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.draw.connect(func() -> void:
		var rect := Rect2(Vector2(4, 4), hint.size - Vector2(8, 8))
		var dash := Color(1, 1, 1, 0.12)
		for side in 4:
			var a: Vector2 = [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)][side]
			var b: Vector2 = [Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y), rect.position][side]
			hint.draw_dashed_line(a, b, dash, 2.0, 8.0)
		var mid := rect.get_center() - Vector2(0, 26)
		if locked:
			UiIcons.padlock(hint, mid, 16.0, Color(0.42, 0.4, 0.52))
		else:
			UiIcons.draw(hint, &"bookmark", mid, 24.0, Color(0.36, 0.33, 0.5))
		var line := "Llena antes el hueco %d" % index if locked else "Guarda aquí cómo vas ahora"
		var lines := UiStyle.wrap(line, rect.size.x - 16, 13)
		for i in lines.size():
			UiStyle.text(hint, Vector2(rect.position.x + 6, mid.y + 52 + 18 * i), lines[i], 13, Color(0.62, 0.6, 0.74), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 12, 4))
	return hint


## Contenido de un set: arma dibujada, atributos con icono, ramas de talento y habilidades.
func _contents(data: Dictionary) -> Control:
	var info := _details(data)
	var box := Control.new()
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.draw.connect(func() -> void:
		var width := box.size.x
		var weapon: WeaponData = info.weapon
		# v1.0: si las habilidades no caben en una línea (pantallas estrechas), una por línea.
		var skill_lines: PackedStringArray = [info.skills]
		if UiStyle.font().get_string_size(info.skills, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x > width - 68:
			skill_lines = (info.skills as String).split(" / ")
		var extra := 15.0 * (skill_lines.size() - 1)
		var plate := Rect2(0, 0, width, 64 + extra)
		HudArt.plate(box, plate, 12, 0.9)
		if weapon:
			UiIcons.weapon_glyph(box, weapon.style, Vector2(34, 32 + extra * 0.5), 0.62, Color.WHITE)
		UiStyle.text(box, Vector2(62, 28), weapon.display_name if weapon else "Arma: ya no está", 14, Color.WHITE if weapon else Color(1.0, 0.6, 0.55), HORIZONTAL_ALIGNMENT_LEFT, width - 68, 5)
		for k in skill_lines.size():
			UiStyle.text(box, Vector2(62, 48 + 15.0 * k), skill_lines[k], 13, Color(0.75, 0.74, 0.88), HORIZONTAL_ALIGNMENT_LEFT, width - 68, 3)
		# Atributos: dos por fila, icono y puntos.
		var y := 80.0 + extra
		var cell := (width - 6.0) / 2.0
		var attributes: Array = info.attributes
		for i in attributes.size():
			var entry: Array = attributes[i]
			var at := Vector2(cell * (i % 2) + 16, y + 34.0 * floorf(i / 2.0) + 12)
			UiIcons.medallion(box, entry[0], at, 12.0, HeroTab.ATTRIBUTE_COLORS[entry[0]], entry[1] > 0)
			UiStyle.text(box, Vector2(at.x + 18, at.y + 7), "+%d" % entry[1], 17, Color.WHITE if entry[1] > 0 else Color(0.5, 0.48, 0.6), HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
		y += 34.0 * ceilf(attributes.size() / 2.0) + 8.0
		UiStyle.text(box, Vector2(2, y + 10), "TALENTOS", 13, UiStyle.GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, 3)
		y += 18.0
		var branches: Array = info.branches
		if branches.is_empty():
			UiStyle.text(box, Vector2(2, y + 12), "Ninguno", 13, Color(0.6, 0.58, 0.72), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
		for entry: Array in branches:
			var color := UiIcons.path_color(entry[0])
			HudArt.diamond(box, Vector2(8, y + 8), 4.0, color)
			UiStyle.text(box, Vector2(20, y + 14), TalentData.path_name(entry[0]), 13, Color(0.88, 0.87, 0.96), HORIZONTAL_ALIGNMENT_LEFT, width - 56, 4)
			UiStyle.text(box, Vector2(0, y + 14), str(entry[1]), 14, color.lightened(0.3), HORIZONTAL_ALIGNMENT_RIGHT, width - 2, 4)
			y += 22.0)
	return box


## Datos de un set ya leídos: {weapon, attributes [[id, puntos]], branches [[rama, puntos]], skills}.
func _details(data: Dictionary) -> Dictionary:
	var gear: Dictionary = data.get("gear", {}) if data.get("gear", {}) is Dictionary else {}
	var weapon_item := _progression.inventory.find_by_uid(str(gear.get(str(GearSlot.Slot.WEAPON), "")))
	var weapon := weapon_item.weapon if weapon_item and weapon_item.weapon else null
	var attributes: Dictionary = data.get("attributes", {}) if data.get("attributes", {}) is Dictionary else {}
	var attribute_list: Array = []
	for attribute in Stat.ATTRIBUTES:
		attribute_list.append([attribute, int(attributes.get(attribute, attributes.get(String(attribute), 0)))])
	var talents: Dictionary = data.get("talents", {}) if data.get("talents", {}) is Dictionary else {}
	var per_path := {}
	for key: Variant in talents:
		var talent := _progression.catalog.find(StringName(str(key)))
		if talent:
			per_path[int(talent.path)] = int(per_path.get(int(talent.path), 0)) + int(talents[key]) * talent.cost
	var branches: Array = []
	for path: int in per_path:
		branches.append([path, per_path[path]])
	var names: PackedStringArray = []
	if weapon:
		var skills: Dictionary = data.get("skills", {}) if data.get("skills", {}) is Dictionary else {}
		var entry: Dictionary = skills.get(str(weapon.style), {}) if skills.get(str(weapon.style), {}) is Dictionary else {}
		for slot in 2:
			var id := StringName(str(entry.get(str(slot), "")))
			var skill := SkillCatalog.get_default().find(id) if id != &"" else weapon.get_skill(slot)
			names.append(skill.display_name if skill else "—")
	return {"weapon": weapon, "attributes": attribute_list, "branches": branches, "skills": " / ".join(names)}


func _small_button(text: String, color: Color) -> Button:
	var button := UiStyle.make_button(text, color, Vector2(0, 40), 15)
	UiStyle.tighten_button(button)
	return button


func _make_name_field() -> LineEdit:
	var edit := LineEdit.new()
	edit.name = "SetName"
	edit.placeholder_text = "Nombre del set…"
	edit.max_length = HeroSets.MAX_NAME
	edit.custom_minimum_size = Vector2(320, 50)
	edit.add_theme_font_override("font", UiStyle.font())
	edit.add_theme_font_size_override("font_size", 20)
	edit.add_theme_color_override("font_color", Color.WHITE)
	edit.add_theme_color_override("font_placeholder_color", Color(1, 1, 1, 0.35))
	edit.add_theme_color_override("caret_color", UiStyle.GOLD)
	var field := UiStyle.box(Color(0.08, 0.06, 0.14), 14, UiStyle.INK, 4).duplicate() as StyleBoxFlat
	field.content_margin_left = 16
	field.content_margin_right = 16
	var focus := field.duplicate() as StyleBoxFlat
	focus.border_color = UiStyle.GOLD
	edit.add_theme_stylebox_override("normal", field)
	edit.add_theme_stylebox_override("focus", focus)
	return edit
