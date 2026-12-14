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
	var where := "Estás en la Plaza: puedes cargar un set." if _progression.at_base else "Los sets se cargan en la Plaza del Corazón (guardar, en cualquier sitio)."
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
	var card := UiCard.new()
	card.name = "Set%d" % index
	card.color = Color(0.17, 0.14, 0.29) if not empty else Color(0.12, 0.1, 0.2)
	card.radius = 20
	card.padding = 12
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	card.add_child(column)
	var title := UiStyle.make_label(sets.set_name(index) if not empty else "Hueco %d" % (index + 1), 20, Color.WHITE if not empty else Color(0.6, 0.58, 0.72), 7)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.clip_text = true
	column.add_child(title)
	var summary := UiStyle.make_label(_summary(data) if not empty else "Vacío", 13, Color(0.82, 0.82, 0.94), 4)
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(summary)
	if not empty:
		var load := _small_button("Cargar", UiStyle.GOLD.darkened(0.1))
		load.name = "Load"
		load.disabled = not sets.check_load(index).is_empty()
		load.pressed.connect(load_from.bind(index))
		column.add_child(load)
	var save := _small_button("Guardar aquí" if empty else "Sobrescribir", Color(0.35, 0.55, 0.9))
	save.name = "Save"
	save.disabled = empty and index > sets.count()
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


## «Espada y escudo · F 30 · A 5 … · Espada y escudo 11 pts · Muro de escudo / Salto del Juicio».
func _summary(data: Dictionary) -> String:
	var lines: PackedStringArray = []
	var gear: Dictionary = data.get("gear", {}) if data.get("gear", {}) is Dictionary else {}
	var weapon_item := _progression.inventory.find_by_uid(str(gear.get(str(GearSlot.Slot.WEAPON), "")))
	var weapon := weapon_item.weapon if weapon_item and weapon_item.weapon else null
	lines.append(weapon.display_name if weapon else "Arma: ya no está")
	var attributes: Dictionary = data.get("attributes", {}) if data.get("attributes", {}) is Dictionary else {}
	var parts: PackedStringArray = []
	for attribute in Stat.ATTRIBUTES:
		var points := int(attributes.get(attribute, attributes.get(String(attribute), 0)))
		if points > 0:
			parts.append("%s +%d" % [Stat.display_name(attribute).substr(0, 3), points])
	lines.append(", ".join(parts) if not parts.is_empty() else "Sin atributos")
	var talents: Dictionary = data.get("talents", {}) if data.get("talents", {}) is Dictionary else {}
	var per_path := {}
	for key: Variant in talents:
		var talent := _progression.catalog.find(StringName(str(key)))
		if talent:
			per_path[int(talent.path)] = int(per_path.get(int(talent.path), 0)) + int(talents[key]) * talent.cost
	var branches: PackedStringArray = []
	for path: int in per_path:
		branches.append("%s %d" % [TalentData.path_name(path), per_path[path]])
	lines.append("Talentos: " + (", ".join(branches) if not branches.is_empty() else "ninguno"))
	if weapon:
		var skills: Dictionary = data.get("skills", {}) if data.get("skills", {}) is Dictionary else {}
		var entry: Dictionary = skills.get(str(weapon.style), {}) if skills.get(str(weapon.style), {}) is Dictionary else {}
		var names: PackedStringArray = []
		for slot in 2:
			var id := StringName(str(entry.get(str(slot), "")))
			var skill := SkillCatalog.get_default().find(id) if id != &"" else weapon.get_skill(slot)
			names.append(skill.display_name if skill else "—")
		lines.append(" / ".join(names))
	return "\n".join(lines)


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
