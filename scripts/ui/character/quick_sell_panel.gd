class_name QuickSellPanel
extends Control
## Venta rápida (sobre la pestaña Equipo): vende de golpe lo que sobra de la mochila
## hasta la calidad elegida, y configura la venta al recoger botín. Nunca toca piezas
## de conjunto, afinadas, avanzadas ni lo que llevas puesto
## (CharacterProgression.is_quick_sellable).

signal closed

const G := WeaponQuality.Grade
## [calidad máxima, texto]
const OPTIONS := [
	[G.COMMON, "Comunes"],
	[G.UNCOMMON, "Hasta Poco comunes"],
	[G.RARE, "Hasta Raras"],
]
const AUTO_OPTIONS := [[-1, "No vender"], [G.COMMON, "Comunes"], [G.UNCOMMON, "Hasta Poco comunes"]]
const MUTED := Color(0.8, 0.78, 0.92)
const SELL := Color(0.95, 0.62, 0.3)

var choice: int = G.COMMON

var _progression: CharacterProgression
var _options: VBoxContainer
var _auto: HBoxContainer
var _confirm: Button


func open(progression: CharacterProgression) -> void:
	_progression = progression
	top_level = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	position = Vector2.ZERO
	size = get_viewport_rect().size
	_build()
	_refresh()


func close() -> void:
	closed.emit()
	queue_free()


## Vende lo de la opción elegida. Devuelve el oro recibido.
func confirm() -> int:
	var gold := _progression.quick_sell(choice)
	if gold > 0:
		Sfx.play(Sfx.LEVEL_UP)
	close()
	return gold


func choose(max_quality: int) -> void:
	choice = max_quality
	_refresh()


func set_auto(max_quality: int) -> void:
	_progression.set_auto_sell(max_quality)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.06, 0.65)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var card := UiCard.new()
	card.color = Color(0.17, 0.14, 0.29)
	card.radius = 26
	card.padding = 20
	card.custom_minimum_size = Vector2(620, 0)
	center.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	card.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := UiStyle.make_label("Venta rápida", 28, UiStyle.GOLD, 8)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_button := UiStyle.make_button("✕", Color(0.86, 0.33, 0.38), Vector2(54, 50), 22)
	UiStyle.tighten_button(close_button)
	close_button.pressed.connect(close)
	header.add_child(close_button)
	var note := UiStyle.make_label("Vende de golpe lo que sobra de la mochila. Nunca vende lo que llevas puesto, piezas de conjunto ni piezas afinadas.", 14, MUTED, 4)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(note)
	_options = VBoxContainer.new()
	_options.add_theme_constant_override("separation", 8)
	column.add_child(_options)
	_confirm = UiStyle.make_button("", SELL, Vector2(0, 58), 21)
	_confirm.name = "Confirm"
	_confirm.pressed.connect(confirm)
	column.add_child(_confirm)
	column.add_child(UiStyle.section_title("Al recoger botín", Color(0.6, 0.9, 1.0)))
	var auto_note := UiStyle.make_label("Las piezas de esta calidad o menor se venden solas al caer (las de conjunto, no).", 13, MUTED, 4)
	auto_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(auto_note)
	_auto = HBoxContainer.new()
	_auto.add_theme_constant_override("separation", 8)
	column.add_child(_auto)


func _refresh() -> void:
	for child in _options.get_children():
		_options.remove_child(child)
		child.queue_free()
	for entry: Array in OPTIONS:
		var grade: int = entry[0]
		var items := _progression.quick_sell_items(grade)
		var gold := 0
		for item in items:
			gold += item.sell_value()
		var picked := grade == choice
		var button := UiStyle.make_button("%s   ·   %d piezas   ·   +%d oro" % [entry[1], items.size(), gold], WeaponQuality.color(grade).darkened(0.1) if picked else Color(0.34, 0.31, 0.48), Vector2(0, 50), 18)
		button.name = "Option_%d" % grade
		button.pressed.connect(choose.bind(grade))
		_options.add_child(button)
	var chosen := _progression.quick_sell_items(choice)
	var total := 0
	for item in chosen:
		total += item.sell_value()
	_confirm.text = "Vender %d piezas por %d de oro" % [chosen.size(), total] if not chosen.is_empty() else "No hay nada que vender"
	_confirm.disabled = chosen.is_empty()
	for child in _auto.get_children():
		_auto.remove_child(child)
		child.queue_free()
	for entry: Array in AUTO_OPTIONS:
		var on: bool = _progression.profile.auto_sell_quality == entry[0]
		var button := UiStyle.make_button(entry[1], Color(0.4, 0.75, 1.0) if on else Color(0.34, 0.31, 0.48), Vector2(0, 46), 17)
		button.name = "Auto_%d" % entry[0]
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(set_auto.bind(entry[0]))
		_auto.add_child(button)
