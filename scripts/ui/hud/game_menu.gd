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

## Secciones en orden: [id, título, función que la abre (&"" = siempre), color].
const SECTIONS := [
	[CHARACTER, "Personaje", &"", Color(1.0, 0.72, 0.26)],
	[QUESTS, "Misiones", &"", Color(1.0, 0.82, 0.4)],
	[INVENTORY, "Inventario", StoryFeatures.EQUIPMENT, Color(0.4, 0.8, 0.5)],
	[TALENTS, "Talentos", StoryFeatures.TALENTS, Color(0.62, 0.5, 1.0)],
	[CODEX, "Códice", StoryFeatures.CODEX, Color(0.45, 0.7, 1.0)],
	[MAP, "Mapa", StoryFeatures.MAP, Color(0.4, 0.75, 1.0)],
	[SHOP, "Tienda", StoryFeatures.SHOP, Color(1.0, 0.45, 0.75)],
	[SETTINGS, "Ajustes", &"", Color(0.7, 0.72, 0.8)],
]

## Qué funciones están abiertas (null = todas).
var story: StoryProgress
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

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.panel_box(Color(0.15, 0.12, 0.24, 0.97), 26, 26))
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	panel.add_child(column)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	column.add_child(header)
	var title := UiStyle.make_label("Menú", 34, UiStyle.GOLD, 10)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_button := UiStyle.make_button("✕", Color(0.85, 0.36, 0.36), Vector2(64, 60), 26)
	UiStyle.tighten_button(close_button)
	close_button.name = "Close"
	close_button.pressed.connect(close)
	header.add_child(close_button)

	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	column.add_child(grid)
	for entry: Array in SECTIONS:
		var section: StringName = entry[0]
		if not is_available(section):
			continue
		var button := UiStyle.make_button(entry[1], entry[3], Vector2(190, 96), 22)
		button.name = "Section_%s" % section
		button.pressed.connect(choose.bind(section))
		grid.add_child(button)
		_buttons[section] = button

	var resume := UiStyle.make_button("Continuar", Color(0.36, 0.78, 0.4), Vector2(260, 70), 26)
	resume.name = "Resume"
	resume.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	resume.pressed.connect(close)
	column.add_child(resume)


func _on_dim_input(event: InputEvent) -> void:
	# Ignora el toque que lo abrió (llega a la capa oscura justo después).
	if UiStyle.is_press(event) and Time.get_ticks_msec() - _opened_msec > 250:
		close()
