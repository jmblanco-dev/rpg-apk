class_name GameMenu
extends Control
## Menú del juego: pausa la partida y da acceso a las secciones. Las que la
## historia aún no ha abierto (StoryFeatures) no aparecen.
## No abre las pantallas por sí mismo: avisa con `section_chosen` y el HUD decide.

signal section_chosen(section: StringName)
signal closed

const CHARACTER := &"character"
const CODEX := &"codex"
const TALENTS := &"talents"
const INVENTORY := &"inventory"
const MAP := &"map"
const QUESTS := &"quests"
const SHOP := &"shop"
const SETTINGS := &"settings"

## Secciones en orden: [id, título, función que la abre (&"" = siempre), color, icono].
const SECTIONS := [
	[CHARACTER, "Personaje", &"", Color(1.0, 0.72, 0.26), &"helm"],
	[QUESTS, "Misiones", &"", Color(1.0, 0.82, 0.4), &"scroll"],
	[INVENTORY, "Inventario", StoryFeatures.EQUIPMENT, Color(0.4, 0.8, 0.5), &"bag"],
	[TALENTS, "Talentos", StoryFeatures.TALENTS, Color(0.62, 0.5, 1.0), &"star"],
	[CODEX, "Códice", StoryFeatures.CODEX, Color(0.45, 0.7, 1.0), &"book"],
	[MAP, "Mapa", StoryFeatures.MAP, Color(0.4, 0.75, 1.0), &"map"],
	[SHOP, "Tienda", StoryFeatures.SHOP, Color(1.0, 0.45, 0.75), &"shop"],
	[SETTINGS, "Ajustes", &"", Color(0.7, 0.72, 0.8), &"gear"],
]
const TILE_SIZE := Vector2(172, 132)
const TILE_COLOR := Color(0.2, 0.17, 0.32)

## Qué funciones están abiertas (null = todas).
var story: StoryProgress
## Para el resumen del héroe y los datos de cada casilla (null = sin ellos).
var progression: CharacterProgression
var _buttons: Dictionary = {}
var _opened_msec: int = 0


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP


func open() -> void:
	Sfx.play(Sfx.UI_OPEN)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().paused = true
	_opened_msec = Time.get_ticks_msec()
	_build()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.12)


func close() -> void:
	Sfx.play(Sfx.UI_CLOSE)
	get_tree().paused = false
	closed.emit()
	queue_free()


func is_available(section: StringName) -> bool:
	for entry: Array in SECTIONS:
		if entry[0] == section:
			return entry[2] == &"" or story == null or story.is_unlocked(entry[2])
	return false


func get_button(section: StringName) -> Button:
	return _buttons.get(section)


## Elige una sección (como si se tocara su botón). Devuelve false si no está disponible.
func choose(section: StringName) -> bool:
	if not is_available(section):
		return false
	close()
	section_chosen.emit(section)
	return true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputSetup.MENU) or event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.08, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(_on_dim_input)
	add_child(dim)
	add_child(UiStyle.vignette())

	var panel := PanelContainer.new()
	UiStyle.ornate_panel(panel, 26)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	column.add_child(header)
	header.add_child(UiStyle.window_title("Menú", 32))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var close_button := UiStyle.make_button("✕", Color(0.85, 0.36, 0.36), Vector2(60, 54), 24)
	UiStyle.tighten_button(close_button)
	close_button.name = "Close"
	close_button.pressed.connect(close)
	header.add_child(close_button)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	column.add_child(body)
	if progression:
		body.add_child(_hero_summary())

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 14)
	body.add_child(right)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	right.add_child(grid)
	for entry: Array in SECTIONS:
		var section: StringName = entry[0]
		if not is_available(section):
			continue
		var button := _tile(entry)
		button.name = "Section_%s" % section
		button.pressed.connect(choose.bind(section))
		grid.add_child(button)
		_buttons[section] = button

	var resume := UiStyle.make_button("Continuar", Color(0.36, 0.78, 0.4), Vector2(250, 62), 24)
	resume.name = "Resume"
	resume.size_flags_horizontal = Control.SIZE_SHRINK_END
	resume.pressed.connect(close)
	right.add_child(resume)


## Casilla de una sección: medallón con su icono, nombre, un dato al día y, si hay puntos
## por gastar, un globo rojo con el número. Es un Button (sin caja) dibujado a mano.
func _tile(entry: Array) -> Button:
	var button := Button.new()
	button.custom_minimum_size = TILE_SIZE
	button.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.pressed.connect(Sfx.play.bind(Sfx.UI_TAP))
	var color: Color = entry[3]
	var info := _section_info(entry[0])
	var badge := _section_badge(entry[0])
	button.draw.connect(func() -> void:
		var down := button.is_pressed()
		var rect := Rect2(Vector2.ZERO, button.size)
		UiStyle.card(button, rect, TILE_COLOR, 18, Color(color, 0.0), down)
		var lift := 5.0 if down else 0.0
		# Resplandor del color de la sección detrás del medallón.
		var glow_at := Vector2(rect.size.x * 0.5, 46 + lift)
		for i in 3:
			button.draw_circle(glow_at, 40.0 - i * 9.0, Color(color, 0.07))
		UiIcons.medallion(button, entry[4], glow_at, 27.0, color)
		UiStyle.text(button, Vector2(0, 98 + lift), entry[1], 21, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 7)
		if info != "":
			UiStyle.text(button, Vector2(6, 120 + lift), info, 13, color.lightened(0.35), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 12, 4)
		if badge > 0:
			var dot := Vector2(rect.size.x - 18, 18 + lift)
			button.draw_circle(dot, 14, UiStyle.INK)
			button.draw_circle(dot, 11, Color(0.95, 0.3, 0.3))
			UiStyle.text(button, Vector2(dot.x - 14, dot.y + 6), str(badge), 15, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 28, 4))
	button.button_down.connect(button.queue_redraw)
	button.button_up.connect(button.queue_redraw)
	return button


## Dato breve bajo el nombre de cada sección.
func _section_info(section: StringName) -> String:
	match section:
		CHARACTER:
			return "Nivel %d" % progression.profile.level if progression else "Atributos"
		QUESTS:
			var active := story.active_quests().size() if story else 0
			return "%d en curso" % active if active != 1 else "1 en curso"
		INVENTORY:
			return "%d en la mochila" % progression.inventory.bag.size() if progression else "Equipo"
		TALENTS:
			return "Árbol de tu arma"
		CODEX:
			return "Armas y maestría"
		MAP:
			return "Zona y fogatas"
		SHOP:
			return "%d gemas" % progression.wallet.gems() if progression else "Gemas"
		SETTINGS:
			return "Sonido y pantalla"
	return ""


## Puntos por gastar de una sección (globo rojo), o 0.
func _section_badge(section: StringName) -> int:
	if progression == null:
		return 0
	match section:
		CHARACTER:
			return progression.attributes.points_available() if progression.is_feature_unlocked(StoryFeatures.ATTRIBUTES) else 0
		TALENTS:
			return progression.talents.points_available() if progression.is_feature_unlocked(&"talents") else 0
	return 0


## Columna del héroe: nombre, nivel, experiencia, oro y gemas.
func _hero_summary() -> Control:
	var card := Control.new()
	card.custom_minimum_size = Vector2(236, 0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.draw.connect(func() -> void:
		var rect := Rect2(Vector2.ZERO, card.size)
		HudArt.plate(card, rect, 16, 1.0)
		var x := 18.0
		UiStyle.text(card, Vector2(x, 44), progression.profile.display_name, 26, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 30, 8)
		UiStyle.text(card, Vector2(x, 70), "Nivel %d" % progression.profile.level, 17, UiStyle.GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
		var xp := progression.experience
		UiStyle.text(card, Vector2(x, 106), "EXPERIENCIA", 12, Color(0.75, 0.7, 0.95), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
		UiStyle.bar(card, Rect2(x + 2, 116, rect.size.x - x * 2 - 4, 16), UiStyle.XP, xp.get_progress())
		var label := "Nivel máximo" if xp.is_max_level() else "%d / %d" % [xp.xp, xp.xp_to_next()]
		UiStyle.text(card, Vector2(x, 154), label, 13, Color(0.85, 0.84, 0.95), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - x * 2, 4)
		UiStyle.counter_pill(card, Rect2(x - 4, 178, rect.size.x - x * 2 + 8, 42), &"coin", "Oro", progression.wallet.gold(), UiStyle.GOLD)
		UiStyle.counter_pill(card, Rect2(x - 4, 228, rect.size.x - x * 2 + 8, 42), &"gem", "Gemas", progression.wallet.gems(), Color(0.55, 0.85, 1.0)))
	return card


func _on_dim_input(event: InputEvent) -> void:
	# Ignora el toque que lo abrió (llega a la capa oscura justo después).
	if UiStyle.is_press(event) and Time.get_ticks_msec() - _opened_msec > 250:
		close()
