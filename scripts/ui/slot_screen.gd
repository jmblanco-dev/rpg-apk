class_name SlotScreen
extends Control
## Elegir partida: tres ranuras independientes (GameSession). Cada tarjeta enseña el
## héroe guardado (nombre, personaje, nivel, oro) o «Nueva partida». Al elegir una se
## emite `chosen`; quien la abre decide (la pantalla de carga entra en el juego).
## Borrar pide confirmación en la propia tarjeta.

signal chosen(slot: int)

const MUTED := Color(0.78, 0.76, 0.9)
const DANGER := Color(0.86, 0.33, 0.38)

var _row: HBoxContainer
var _confirming: int = 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	refresh()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)


## Elige la ranura (como tocar su tarjeta).
func choose(number: int) -> void:
	Sfx.play(Sfx.UI_OPEN)
	GameSession.select_slot(number)
	chosen.emit(number)


func ask_delete(number: int) -> void:
	_confirming = number
	refresh()


func cancel_delete() -> void:
	_confirming = 0
	refresh()


## Borra la ranura que se está confirmando. false si no había confirmación.
func confirm_delete() -> bool:
	if _confirming == 0:
		return false
	GameSession.delete_slot(_confirming)
	_confirming = 0
	Sfx.play(Sfx.UI_CLOSE)
	refresh()
	return true


func get_card(number: int) -> Control:
	return _row.get_node_or_null("Slot%d" % number) if _row else null


func refresh() -> void:
	for child in _row.get_children():
		_row.remove_child(child)
		child.queue_free()
	for number in range(1, GameSession.SLOT_COUNT + 1):
		_row.add_child(_card(number, GameSession.peek_slot(number)))


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.1, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	center.add_child(column)
	var title := UiStyle.make_label("Elige tu partida", 34, UiStyle.GOLD, 10)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 18)
	column.add_child(_row)


func _card(number: int, profile: CharacterProfile) -> Control:
	var card := UiCard.new()
	card.name = "Slot%d" % number
	card.custom_minimum_size = Vector2(330, 330)
	card.radius = 26
	card.padding = 18
	var appearance := HeroAppearance.for_profile(profile) if profile else null
	var accent: Color = appearance.accent if appearance else Color(0.5, 0.5, 0.65)
	card.color = Color(0.13, 0.12, 0.24, 0.96).lerp(accent.darkened(0.6), 0.25)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	card.add_child(column)
	column.add_child(UiStyle.make_label("Partida %d" % number, 18, MUTED, 5))

	var badge := Control.new()
	badge.custom_minimum_size = Vector2(0, 110)
	var initial := profile.display_name.left(1).to_upper() if profile else "+"
	badge.draw.connect(func() -> void:
		var at := Vector2(badge.size.x * 0.5, 55)
		badge.draw_circle(at, 50, UiStyle.INK)
		badge.draw_circle(at, 45, accent.darkened(0.15) if profile else Color(0.25, 0.24, 0.38))
		badge.draw_circle(at + Vector2(-12, -14), 14, Color(1, 1, 1, 0.12))
		var font := UiStyle.font()
		var font_size := 54
		var text_size := font.get_string_size(initial, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var origin := at + Vector2(-text_size.x * 0.5, font_size * 0.36)
		badge.draw_string_outline(font, origin, initial, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 8, UiStyle.INK)
		badge.draw_string(font, origin, initial, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE))
	column.add_child(badge)

	if profile:
		var hero_name := UiStyle.make_label(profile.display_name, 28, Color.WHITE, 8)
		hero_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(hero_name)
		var info := UiStyle.make_label("%s · Nivel %d" % [appearance.display_name if appearance else "", profile.level], 17, accent.lightened(0.35), 5)
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(info)
		var gold := int(profile.wallet.get("gold", 0))
		var extra := UiStyle.make_label("%d de oro · %d gemas" % [gold, int(profile.wallet.get("gems", 0))], 14, MUTED, 4)
		extra.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(extra)
	else:
		var empty := UiStyle.make_label("Vacía", 26, MUTED, 7)
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(empty)
		var hint := UiStyle.make_label("Crea un héroe nuevo", 15, MUTED.darkened(0.15), 4)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(hint)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)

	if _confirming == number:
		var question := UiStyle.make_label("¿Borrar a %s? No se puede deshacer." % profile.display_name, 14, Color(1, 0.75, 0.75), 4)
		question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(question)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		column.add_child(row)
		var yes := UiStyle.make_button("Borrar", DANGER, Vector2(0, 54), 20)
		yes.name = "ConfirmDelete"
		yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		yes.pressed.connect(confirm_delete)
		row.add_child(yes)
		var no := UiStyle.make_button("Cancelar", Color(0.5, 0.5, 0.62), Vector2(0, 54), 20)
		no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		no.pressed.connect(cancel_delete)
		row.add_child(no)
		return card

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	var play := UiStyle.make_button("Continuar" if profile else "Nueva partida", UiStyle.GOLD if profile else Color(0.36, 0.78, 0.4), Vector2(0, 58), 22)
	play.name = "Play"
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play.pressed.connect(choose.bind(number))
	row.add_child(play)
	if profile:
		var delete := UiStyle.make_button("", DANGER, Vector2(58, 58), 22)
		UiStyle.tighten_button(delete)
		var icon := Control.new()
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.draw.connect(func() -> void: UiIcons.draw(icon, &"trash", icon.size * 0.5 + Vector2(0, -2), 14.0, Color.WHITE))
		delete.add_child(icon)
		delete.name = "Delete"
		delete.tooltip_text = "Borrar partida"
		delete.pressed.connect(ask_delete.bind(number))
		row.add_child(delete)
	return card
