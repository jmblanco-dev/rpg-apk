class_name CharacterCreation
extends Control
## Pantalla de creación del héroe: clase, sexo, cara (sólo visual) y nombre.
## No contiene reglas: valida con NameValidator y crea con GameSession.

const GAME_SCENE := "res://scenes/main/main.tscn"
const PANEL_WIDTH := 470.0

var _look: String = HeroAppearance.DEFAULT_ID
var _sex: CharacterProfile.Sex = CharacterProfile.Sex.MALE
var _face: String = HeroAppearance.default_face(HeroAppearance.DEFAULT_ID, CharacterProfile.Sex.MALE)
## Mientras el jugador no elija cara, la cara sigue a la clase.
var _face_chosen: bool = false
var _preview: HeroPreview
var _look_cards: Dictionary = {}
var _sex_cards: Dictionary = {}
var _face_row: HBoxContainer
var _look_note: Label
var _affinity_note: Label
var _name_edit: LineEdit
var _feedback: Label
var _start: Button


func _ready() -> void:
	GraphicsSettings.apply(get_viewport())
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	_select_look(_look, true)
	_on_name_changed("")
	if GameSession.last_load and GameSession.last_load.status in [SaveSystem.Status.CORRUPT, SaveSystem.Status.TOO_NEW]:
		_feedback.text = "No se pudo leer la partida anterior. Se conservará una copia aparte."
		_feedback.add_theme_color_override("font_color", UiStyle.GOLD)


## Para tests y para el botón: crea el héroe con el nombre escrito.
func confirm() -> Error:
	var check := NameValidator.validate(_name_edit.text)
	if not check.ok:
		_show_error(check.error)
		return ERR_INVALID_PARAMETER
	var error := GameSession.start_new(check.name, _sex, _look, _face)
	if error != OK:
		_show_error("No se pudo guardar el héroe (error %d). Inténtalo de nuevo." % error)
		return error
	_start.disabled = true
	get_tree().change_scene_to_file.call_deferred(GAME_SCENE)
	return OK


func set_hero_name(value: String) -> void:
	_name_edit.text = value
	_on_name_changed(value)


func select_look(look: String) -> void:
	_select_look(look)


func get_look() -> String:
	return _look


func select_sex(value: CharacterProfile.Sex) -> void:
	_select_sex(value)


func select_face(face: String) -> void:
	_select_face(face)


func get_sex() -> CharacterProfile.Sex:
	return _sex


func get_face() -> String:
	return _face


# --- Interacción ------------------------------------------------------------------

func _select_look(look: String, force: bool = false) -> void:
	if not HeroAppearance.PATHS.has(look):
		return
	var changed := look != _look
	_look = look
	if not _face_chosen:
		_face = HeroAppearance.default_face(look, _sex)
	_refresh_cards()
	var appearance := HeroAppearance.by_id(look)
	_look_note.text = appearance.description
	_affinity_note.text = HeroOrigin.describe(look)
	_affinity_note.add_theme_color_override("font_color", UiStyle.GOLD if HeroOrigin.has_affinity(look) else Color(0.8, 0.8, 0.9))
	if changed or force:
		_show_preview()


func _select_sex(value: CharacterProfile.Sex) -> void:
	if value == _sex:
		return
	_sex = value
	if not _face_chosen or not HeroAppearance.face_allowed(_face, _sex):
		_face = HeroAppearance.default_face(_look, _sex)
		_face_chosen = false
	_build_face_row()
	_refresh_cards()
	_show_preview()
	_preview.peek_face()


func _select_face(face: String) -> void:
	if not HeroAppearance.face_allowed(face, _sex):
		return
	_face_chosen = true
	if face == _face:
		return
	_face = face
	_refresh_cards()
	_show_preview()
	_preview.peek_face()


func _refresh_cards() -> void:
	for group: Dictionary in [_look_cards, _sex_cards]:
		for key in group:
			(group[key] as Control).queue_redraw()
	if _face_row:
		for card in _face_row.get_children():
			card.queue_redraw()


## Se ve con la ropa y el arma con las que empezará, y con su cara.
func _show_preview() -> void:
	_preview.outfit = Wardrobe.outfit_of(StarterKit.outfit_ids(_look))
	_preview.weapon_data = WeaponCatalog.get_default().find(StarterKit.start_weapon(_look))
	_preview.set_appearance(HeroAppearance.compose(_look, _sex, _face))


func _on_name_changed(text: String) -> void:
	var check := NameValidator.validate(text)
	_start.disabled = not check.ok
	_feedback.remove_theme_color_override("font_color")
	if text.strip_edges().is_empty():
		_feedback.text = "Entre %d y %d caracteres." % [NameValidator.MIN_LENGTH, NameValidator.MAX_LENGTH]
		_feedback.add_theme_color_override("font_color", Color(0.72, 0.74, 0.88))
	elif check.ok:
		_feedback.text = "✓  ¡Buen nombre para un héroe!"
		_feedback.add_theme_color_override("font_color", UiStyle.HP)
	else:
		_show_error(check.error)


func _show_error(message: String) -> void:
	_feedback.text = message
	_feedback.add_theme_color_override("font_color", Color(1.0, 0.55, 0.5))


# --- Construcción -------------------------------------------------------------------

func _build() -> void:
	var background := TextureRect.new()
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.3, 0.26, 0.5))
	gradient.set_color(1, Color(0.08, 0.07, 0.16))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.33, 0.45)
	texture.fill_to = Vector2(1.1, 1.1)
	background.texture = texture
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_SCALE
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var layout := HBoxContainer.new()
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.add_theme_constant_override("separation", 0)
	add_child(layout)

	# Izquierda: título y vista previa.
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 0)
	layout.add_child(left)
	var title := UiStyle.make_label("BRILLORIA", 22, UiStyle.GOLD, 8)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.custom_minimum_size.y = 56
	title.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	left.add_child(title)
	var heading := UiStyle.make_label("Crea tu héroe", 44, Color.WHITE, 14)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left.add_child(heading)
	_preview = HeroPreview.new()
	_preview.camera_distance = 5.6
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(_preview)
	var hint := UiStyle.make_label("Arrastra para girar", 15, Color(1, 1, 1, 0.55), 5)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.custom_minimum_size.y = 40
	left.add_child(hint)

	# Derecha: panel de decisiones.
	var right := MarginContainer.new()
	right.custom_minimum_size.x = PANEL_WIDTH + 60.0
	for side in ["left", "right", "top", "bottom"]:
		right.add_theme_constant_override("margin_" + side, 30)
	right.add_theme_constant_override("margin_left", 0)
	layout.add_child(right)
	var center := CenterContainer.new()
	right.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = PANEL_WIDTH
	panel.add_theme_stylebox_override("panel", UiStyle.panel_box(Color(0.15, 0.12, 0.25, 0.94), 26, 26))
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)

	box.add_child(_section_title("Clase"))
	var cards := GridContainer.new()
	cards.columns = 3
	cards.add_theme_constant_override("h_separation", 10)
	cards.add_theme_constant_override("v_separation", 10)
	box.add_child(cards)
	for look in HeroAppearance.ids():
		var card := _look_card(look)
		cards.add_child(card)
		_look_cards[look] = card
	_look_note = UiStyle.make_label("", 15, Color(0.75, 0.77, 0.92), 5)
	_look_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_look_note.custom_minimum_size = Vector2(PANEL_WIDTH - 52.0, 0)
	box.add_child(_look_note)
	_affinity_note = UiStyle.make_label("", 16, UiStyle.GOLD, 5)
	_affinity_note.name = "Affinity"
	_affinity_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_affinity_note.custom_minimum_size = Vector2(PANEL_WIDTH - 52.0, 0)
	box.add_child(_affinity_note)

	box.add_child(_section_title("Aspecto"))
	var sex_row := HBoxContainer.new()
	sex_row.add_theme_constant_override("separation", 10)
	box.add_child(sex_row)
	for entry: Array in [[CharacterProfile.Sex.MALE, "Hombre"], [CharacterProfile.Sex.FEMALE, "Mujer"]]:
		var value: CharacterProfile.Sex = entry[0]
		var card := _choice_card(entry[1], func() -> bool: return _sex == value, func() -> void: _select_sex(value), Color(0.55, 0.72, 1.0), 48)
		sex_row.add_child(card)
		_sex_cards[value] = card
	_face_row = HBoxContainer.new()
	_face_row.add_theme_constant_override("separation", 10)
	box.add_child(_face_row)
	_build_face_row()
	box.add_child(_section_title("Nombre"))
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Escribe un nombre…"
	_name_edit.max_length = NameValidator.MAX_LENGTH + 4
	_name_edit.custom_minimum_size = Vector2(0, 64)
	_name_edit.add_theme_font_override("font", UiStyle.font())
	_name_edit.add_theme_font_size_override("font_size", 26)
	_name_edit.add_theme_color_override("font_color", Color.WHITE)
	_name_edit.add_theme_color_override("font_placeholder_color", Color(1, 1, 1, 0.35))
	_name_edit.add_theme_color_override("caret_color", UiStyle.GOLD)
	var field := UiStyle.box(Color(0.08, 0.06, 0.14), 16, UiStyle.INK, 4).duplicate() as StyleBoxFlat
	field.content_margin_left = 20
	field.content_margin_right = 20
	var field_focus := field.duplicate() as StyleBoxFlat
	field_focus.border_color = UiStyle.GOLD
	_name_edit.add_theme_stylebox_override("normal", field)
	_name_edit.add_theme_stylebox_override("focus", field_focus)
	_name_edit.text_changed.connect(_on_name_changed)
	_name_edit.text_submitted.connect(func(_text: String) -> void: confirm())
	box.add_child(_name_edit)
	_feedback = UiStyle.make_label("", 16, Color.WHITE, 5)
	_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback.custom_minimum_size = Vector2(PANEL_WIDTH - 52.0, 44)
	box.add_child(_feedback)

	_start = UiStyle.make_button("Comenzar aventura", UiStyle.GOLD, Vector2(0, 78), 28)
	_start.pressed.connect(confirm)
	box.add_child(_start)


func _section_title(text: String) -> Label:
	return UiStyle.make_label(text.to_upper(), 17, UiStyle.GOLD, 6)


## Caras que se pueden elegir con el sexo actual.
func _build_face_row() -> void:
	for child in _face_row.get_children():
		_face_row.remove_child(child)
		child.queue_free()
	for face: String in HeroAppearance.faces_for(_sex):
		var id := face
		_face_row.add_child(_choice_card(HeroAppearance.FACES[id].name, func() -> bool: return _face == id, func() -> void: _select_face(id), Color(1.0, 0.78, 0.55), 48))


## Tarjeta seleccionable sencilla (sexo, cara).
func _choice_card(text: String, is_selected: Callable, on_tap: Callable, accent: Color, height: float) -> Control:
	var card := Control.new()
	card.custom_minimum_size = Vector2(0, height)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.gui_input.connect(func(event: InputEvent) -> void:
		if UiStyle.is_press(event):
			on_tap.call())
	card.draw.connect(func() -> void:
		var selected: bool = is_selected.call()
		var rect := Rect2(Vector2.ZERO, card.size)
		card.draw_style_box(UiStyle.box(Color(UiStyle.INK, 0.4), 16), Rect2(rect.position + Vector2(0, 4), rect.size))
		var fill := accent.darkened(0.55) if selected else Color(0.22, 0.19, 0.33)
		card.draw_style_box(UiStyle.box(fill, 16, UiStyle.GOLD if selected else UiStyle.INK, 4), rect)
		UiStyle.text(card, Vector2(0, rect.size.y * 0.5 + 6), text, 16, Color.WHITE if selected else Color(0.75, 0.74, 0.85), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 5))
	return card


## Tarjeta seleccionable con el nombre de la clase (en el género elegido) y su color.
func _look_card(look: String) -> Control:
	var appearance := HeroAppearance.by_id(look)
	var card := Control.new()
	card.custom_minimum_size = Vector2(0, 58)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.gui_input.connect(func(event: InputEvent) -> void:
		var tapped: bool = UiStyle.is_press(event)
		if tapped:
			_select_look(look))
	var accent := appearance.accent
	card.draw.connect(func() -> void:
		var selected := _look == look
		var rect := Rect2(Vector2.ZERO, card.size)
		card.draw_style_box(UiStyle.box(Color(UiStyle.INK, 0.4), 18), Rect2(rect.position + Vector2(0, 4), rect.size))
		var fill := accent.darkened(0.5) if selected else Color(0.22, 0.19, 0.33)
		card.draw_style_box(UiStyle.box(fill, 18, UiStyle.GOLD if selected else UiStyle.INK, 4), rect)
		card.draw_circle(Vector2(rect.size.x * 0.5, 18), 7.0, accent if selected else Color(0.6, 0.58, 0.72))
		UiStyle.text(card, Vector2(0, rect.size.y - 13), appearance.name_for(_sex), 17, Color.WHITE if selected else Color(0.75, 0.74, 0.85), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 6))
	return card
