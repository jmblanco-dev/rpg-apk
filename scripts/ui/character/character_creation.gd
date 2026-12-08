class_name CharacterCreation
extends Control
## Pantalla de creación del héroe: sexo (sólo visual) y nombre.
## No contiene reglas: valida con NameValidator y crea con GameSession.

const GAME_SCENE := "res://scenes/main/main.tscn"
const PANEL_WIDTH := 470.0

var _sex: CharacterProfile.Sex = CharacterProfile.Sex.MALE
var _preview: HeroPreview
var _sex_cards: Dictionary = {}
var _name_edit: LineEdit
var _feedback: Label
var _start: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	_preview.set_appearance(HeroAppearance.for_sex(_sex))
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
	var error := GameSession.start_new(check.name, _sex)
	if error != OK:
		_show_error("No se pudo guardar el héroe (error %d). Inténtalo de nuevo." % error)
		return error
	_start.disabled = true
	get_tree().change_scene_to_file.call_deferred(GAME_SCENE)
	return OK


func set_hero_name(value: String) -> void:
	_name_edit.text = value
	_on_name_changed(value)


func select_sex(value: CharacterProfile.Sex) -> void:
	_select_sex(value)


# --- Interacción ------------------------------------------------------------------

func _select_sex(value: CharacterProfile.Sex) -> void:
	var changed := value != _sex
	_sex = value
	for key: int in _sex_cards:
		(_sex_cards[key] as Control).queue_redraw()
	if changed:
		_preview.set_appearance(HeroAppearance.for_sex(value))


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
	var title := UiStyle.make_label("PROJECT AETHER", 22, UiStyle.GOLD, 8)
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
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)

	box.add_child(_section_title("Aspecto"))
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 14)
	box.add_child(cards)
	for sex: CharacterProfile.Sex in [CharacterProfile.Sex.MALE, CharacterProfile.Sex.FEMALE]:
		var card := _sex_card(sex)
		cards.add_child(card)
		_sex_cards[sex] = card
	var note := UiStyle.make_label("Solo cambia el aspecto. Ambos héroes tienen las mismas capacidades.", 15, Color(0.75, 0.77, 0.92), 5)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = PANEL_WIDTH - 52.0
	box.add_child(note)

	var spacer := Control.new()
	spacer.custom_minimum_size.y = 4
	box.add_child(spacer)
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


## Tarjeta seleccionable con el símbolo y el nombre de la variante.
func _sex_card(sex: CharacterProfile.Sex) -> Control:
	var card := Control.new()
	card.custom_minimum_size = Vector2(0, 112)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.gui_input.connect(func(event: InputEvent) -> void:
		var tapped: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed)
		if tapped:
			_select_sex(sex))
	var label := HeroAppearance.for_sex(sex).display_name
	var accent := Color(0.45, 0.7, 1.0) if sex == CharacterProfile.Sex.MALE else Color(1.0, 0.55, 0.75)
	card.draw.connect(func() -> void:
		var selected := _sex == sex
		var rect := Rect2(Vector2.ZERO, card.size)
		card.draw_style_box(UiStyle.box(Color(UiStyle.INK, 0.4), 20), Rect2(rect.position + Vector2(0, 5), rect.size))
		var fill := accent.darkened(0.45) if selected else Color(0.22, 0.19, 0.33)
		card.draw_style_box(UiStyle.box(fill, 20, UiStyle.GOLD if selected else UiStyle.INK, 4), rect)
		var symbol_center := Vector2(rect.size.x * 0.5, 44)
		_draw_sex_symbol(card, sex, symbol_center, 20.0, accent if selected else Color(0.6, 0.58, 0.72))
		UiStyle.text(card, Vector2(0, rect.size.y - 18), label, 20, Color.WHITE if selected else Color(0.75, 0.74, 0.85), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 7))
	return card


static func _draw_sex_symbol(canvas: CanvasItem, sex: CharacterProfile.Sex, center: Vector2, radius: float, color: Color) -> void:
	var ring_center := center + (Vector2(-4, 4) if sex == CharacterProfile.Sex.MALE else Vector2(0, -5))
	canvas.draw_arc(ring_center, radius * 0.7, 0.0, TAU, 32, UiStyle.INK, 11.0, true)
	if sex == CharacterProfile.Sex.MALE:
		var tip := ring_center + Vector2(1, -1).normalized() * radius * 1.55
		UiStyle.icon_line(canvas, PackedVector2Array([ring_center + Vector2(1, -1).normalized() * radius * 0.7, tip]), color, 5.0)
		UiStyle.icon_line(canvas, PackedVector2Array([tip + Vector2(-11, 0), tip, tip + Vector2(0, 11)]), color, 5.0)
	else:
		var bottom := ring_center + Vector2(0, radius * 0.7)
		UiStyle.icon_line(canvas, PackedVector2Array([bottom, bottom + Vector2(0, radius * 0.9)]), color, 5.0)
		UiStyle.icon_line(canvas, PackedVector2Array([bottom + Vector2(-9, radius * 0.48), bottom + Vector2(9, radius * 0.48)]), color, 5.0)
	canvas.draw_arc(ring_center, radius * 0.7, 0.0, TAU, 32, color, 5.0, true)
