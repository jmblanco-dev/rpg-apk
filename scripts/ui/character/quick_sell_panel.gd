class_name QuickSellPanel
extends Control
## Venta rápida (sobre la pestaña Equipo): vende de golpe lo que sobra de la mochila
## hasta la calidad elegida. Sólo a mano: desde la v0.51.0 nada se vende al recoger.
## Vende lo mismo que la forja gasta por su cuenta (GearSpares): nunca lo que llevas
## puesto, lo afinado, lo avanzado, lo que tiene candado, lo de un Set guardado ni la
## mejor copia de un arma, una pieza de conjunto o una pieza con pasiva
## (CharacterProgression.quick_sell_items). Dice cuántas no vende y por qué.

signal closed

const G := WeaponQuality.Grade
## [calidad máxima, texto]
const OPTIONS := [
	[G.COMMON, "Comunes"],
	[G.UNCOMMON, "Hasta Poco comunes"],
	[G.RARE, "Hasta Raras"],
]
const MUTED := Color(0.8, 0.78, 0.92)
const SELL := Color(0.95, 0.62, 0.3)

var choice: int = G.COMMON

var _progression: CharacterProgression
var _options: VBoxContainer
var _kept: Label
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
	var note := UiStyle.make_label("Vende de golpe lo que sobra de la mochila, también las copias repetidas de un arma o de una pieza de conjunto. Tu mejor copia de cada una se queda.", 14, MUTED, 4)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(note)
	_options = VBoxContainer.new()
	_options.add_theme_constant_override("separation", 8)
	column.add_child(_options)
	_kept = UiStyle.make_label("", 14, Color(1, 1, 1, 0.9), 4)
	_kept.name = "Kept"
	_kept.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_kept)
	_confirm = UiStyle.make_button("", SELL, Vector2(0, 58), 21)
	_confirm.name = "Confirm"
	_confirm.pressed.connect(confirm)
	column.add_child(_confirm)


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
		var button := UiStyle.make_button("%s   ·   %s   ·   +%d oro" % [entry[1], "1 pieza" if items.size() == 1 else "%d piezas" % items.size(), gold], WeaponQuality.color(grade).darkened(0.1) if picked else Color(0.34, 0.31, 0.48), Vector2(0, 50), 18)
		button.name = "Option_%d" % grade
		button.pressed.connect(choose.bind(grade))
		_options.add_child(button)
	var chosen := _progression.quick_sell_items(choice)
	var total := 0
	for item in chosen:
		total += item.sell_value()
	var kept := _progression.quick_sell_kept(choice)
	_kept.text = "Lo que llevas puesto no se vende."
	if GearSpares.kept_total(kept) > 0:
		_kept.text = "No se %s %d: %s. Lo que llevas puesto tampoco." % ["vende" if GearSpares.kept_total(kept) == 1 else "venden", GearSpares.kept_total(kept), GearSpares.kept_text(kept)]
	_confirm.text = "Vender %s por %d de oro" % ["1 pieza" if chosen.size() == 1 else "%d piezas" % chosen.size(), total] if not chosen.is_empty() else "No hay nada que vender"
	_confirm.disabled = chosen.is_empty()
