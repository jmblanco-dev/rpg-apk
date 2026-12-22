class_name ChestScreen
extends Control
## Tienda del juego: abrir cofres con gemas ganadas jugando (logros y secretos;
## nunca se compran con dinero real).
## Enseña las probabilidades y la garantía antes de abrir. El resultado se guarda
## antes de mostrarse (ChestOpening + GameSession.save_now). Pausa el juego.

signal closed

const GEM_COLOR := Color(1.0, 0.45, 0.75)
const MUTED := Color(0.75, 0.74, 0.88)

var last_result: ChestOpening.Result

var _progression: CharacterProgression
var _cards: HBoxContainer
var _result_tile: ItemTile
var _result_text: RichTextLabel
var _gems_label: Label


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP


func open(progression: CharacterProgression) -> void:
	Sfx.play(Sfx.UI_OPEN)
	_progression = progression
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().paused = true
	_build()
	_refresh()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.15)


func close() -> void:
	Sfx.play(Sfx.UI_CLOSE)
	get_tree().paused = false
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


## Abre un cofre. "" si se abrió; si no, el motivo (no se cobra nada).
func open_chest(chest_id: StringName) -> String:
	var chest := ChestCatalog.get_default().find(chest_id)
	var problem := ChestOpening.check(_progression, chest)
	if not problem.is_empty():
		_show_text("[color=#ff8a80]%s[/color]" % problem)
		Sfx.play(Sfx.SKILL_FAIL)
		return problem
	last_result = ChestOpening.open(_progression, chest)
	GameSession.save_now()
	Sfx.play(Sfx.CHEST_OPEN)
	_show_result(last_result)
	_refresh()
	var reveal := ChestReveal.new()
	reveal.name = "Reveal"
	reveal.result = last_result
	add_child(reveal)
	return ""


# --- Construcción --------------------------------------------------------------

func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.03, 0.08, 0.82)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	add_child(UiStyle.vignette())
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 30)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	add_child(margin)
	var frame := UiCard.new()
	frame.color = Color(0.1, 0.12, 0.22)
	frame.radius = 28
	frame.ornate = true
	frame.padding = 18
	margin.add_child(frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	frame.add_child(column)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	column.add_child(header)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -4)
	header.add_child(titles)
	titles.add_child(UiStyle.window_title("Tienda", 28, GEM_COLOR.lightened(0.25)))
	titles.add_child(UiStyle.make_label("Elige un cofre y ábrelo con gemas. Las gemas se ganan con logros y descubriendo secretos.", 14, MUTED, 4))
	var gems := HBoxContainer.new()
	gems.alignment = BoxContainer.ALIGNMENT_END
	gems.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(gems)
	var gem_icon := Control.new()
	gem_icon.custom_minimum_size = Vector2(34, 34)
	gem_icon.draw.connect(func() -> void: UiIcons.medallion(gem_icon, &"gem", Vector2(17, 17), 14.0, GEM_COLOR))
	gems.add_child(gem_icon)
	_gems_label = UiStyle.make_label("", 24, GEM_COLOR.lightened(0.3), 7)
	_gems_label.name = "Gems"
	gems.add_child(_gems_label)
	var close_button := UiStyle.make_button("✕", Color(0.86, 0.33, 0.38), Vector2(58, 54), 24)
	UiStyle.tighten_button(close_button)
	close_button.pressed.connect(close)
	header.add_child(close_button)

	_cards = HBoxContainer.new()
	_cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cards.add_theme_constant_override("separation", 14)
	column.add_child(_cards)

	var result := UiCard.new()
	result.name = "Result"
	result.color = Color(0.14, 0.16, 0.28)
	result.padding = 12
	result.custom_minimum_size.y = 108
	column.add_child(result)
	var result_row := HBoxContainer.new()
	result_row.add_theme_constant_override("separation", 14)
	result.add_child(result_row)
	_result_tile = ItemTile.new()
	_result_tile.custom_minimum_size = Vector2(80, 80)
	_result_tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result_tile.visible = false
	result_row.add_child(_result_tile)
	_result_text = RichTextLabel.new()
	_result_text.name = "ResultText"
	_result_text.bbcode_enabled = true
	_result_text.fit_content = true
	_result_text.scroll_active = false
	_result_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_result_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_result_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result_text.add_theme_font_override("normal_font", UiStyle.font())
	_result_text.add_theme_font_size_override("normal_font_size", 18)
	_result_text.add_theme_color_override("font_outline_color", UiStyle.INK)
	_result_text.add_theme_constant_override("outline_size", 5)
	result_row.add_child(_result_text)
	_show_text("[color=#%s]Elige un cofre. Antes de abrirlo ves lo que puede salir.[/color]" % MUTED.to_html(false))


func _refresh() -> void:
	_gems_label.text = str(_progression.wallet.gems())
	for child in _cards.get_children():
		_cards.remove_child(child)
		child.queue_free()
	for chest in ChestCatalog.get_default().chests:
		_cards.add_child(_chest_card(chest))


func _chest_card(chest: ChestData) -> Control:
	var card := UiCard.new()
	card.name = "Chest_%s" % chest.id
	card.color = chest.color.darkened(0.72).lerp(Color(0.12, 0.13, 0.24), 0.35)
	card.radius = 22
	card.padding = 14
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	card.add_child(column)
	# Dibujo del cofre con su halo, y el precio en una píldora.
	var art := Control.new()
	art.custom_minimum_size = Vector2(0, 118)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.draw.connect(func() -> void:
		var center := Vector2(art.size.x * 0.5, 66)
		for i in 4:
			art.draw_circle(center + Vector2(0, -6), 64.0 - i * 12.0, Color(chest.color, 0.06 + i * 0.03))
		ChestReveal.draw_chest(art, center, 118.0, chest.color, 0.0, chest.tier))
	column.add_child(art)
	var title := UiStyle.make_label(chest.display_name, 21, chest.color.lightened(0.25), 7)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var description := UiStyle.make_label(chest.description, 13, MUTED, 4)
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(description)
	column.add_child(UiStyle.section_title("Probabilidades", chest.color.lightened(0.2)))
	for entry: Array in chest.odds():
		column.add_child(_odds_row(entry[0], float(entry[1]), chest.color))
	var left := ChestOpening.pity_left(_progression, chest)
	if left >= 0:
		var grade := WeaponQuality.display_name(chest.pity_quality)
		var pity_text := "La próxima trae una pieza %s o mejor." % grade if left == 0 else "Pieza %s o mejor, como muy tarde en %d aperturas." % [grade, left + 1]
		var pity := UiStyle.make_label(pity_text, 13, Color(0.6, 1.0, 0.7), 4)
		pity.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(pity)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)
	# v0.51.0: el Legendario se abre al acabar la región 1 (tope de calidad).
	var locked := ChestOpening.is_locked(_progression, chest)
	if locked:
		var why := UiStyle.make_label(ChestOpening.check(_progression, chest), 13, Color(1.0, 0.72, 0.5), 4)
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(why)
	var button := UiStyle.make_button("Cerrado" if locked else "Abrir · %d gemas" % chest.cost_gems, chest.color.darkened(0.15), Vector2(0, 54), 18)
	button.name = "Open"
	button.disabled = locked or _progression.wallet.gems() < chest.cost_gems
	button.pressed.connect(open_chest.bind(chest.id))
	column.add_child(button)
	return card


## Probabilidad: nombre y porcentaje, con una barra fina debajo que la muestra.
func _odds_row(text: String, chance: float, color: Color) -> Control:
	var row := Control.new()
	row.custom_minimum_size = Vector2(0, 28)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tint := _odds_color(text, color)
	row.draw.connect(func() -> void:
		var width := row.size.x
		UiStyle.text(row, Vector2(0, 16), text, 14, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, width - 70, 4)
		UiStyle.text(row, Vector2(0, 16), "%s %%" % Stat.decimal_text(chance * 100.0), 14, tint.lightened(0.3), HORIZONTAL_ALIGNMENT_RIGHT, width, 4)
		row.draw_rect(Rect2(0, 21, width, 4), Color(0, 0, 0, 0.35))
		row.draw_rect(Rect2(0, 21, width * clampf(chance, 0.0, 1.0), 4), tint))
	return row


## Color de una línea de probabilidades: el de la calidad que nombra, si nombra una.
func _odds_color(text: String, fallback: Color) -> Color:
	var lower := text.to_lower()
	for grade in range(WeaponQuality.Grade.size() - 1, -1, -1):
		if lower.contains(WeaponQuality.display_name(grade).to_lower()):
			return WeaponQuality.color(grade)
	return fallback


func _show_result(result: ChestOpening.Result) -> void:
	var lines: PackedStringArray = []
	if result.item:
		_result_tile.item = result.item
		_result_tile.visible = true
		lines.append("[color=#%s][b]%s[/b][/color] · %s · Nv. %d%s" % [result.item.color().lightened(0.25).to_html(false), result.item.display_name(), result.item.quality_name(), result.item.level, "  [color=#9dffb3](garantía)[/color]" if result.guaranteed else ""])
		lines.append("[font_size=14]Está en tu mochila.[/font_size]")
	else:
		_result_tile.visible = false
		var parts: PackedStringArray = ["%d de oro" % result.gold]
		for id: StringName in result.materials:
			parts.append("%d %s" % [result.materials[id], MaterialCatalog.get_default().display_name(id)])
		lines.append("[b]%s[/b]" % ", ".join(parts))
	if result.fragments > 0:
		lines.append("[color=#dff4ff]+ %d Fragmento%s comodín[/color]" % [result.fragments, "s" if result.fragments > 1 else ""])
	_show_text("\n".join(lines))
	_result_tile.pivot_offset = _result_tile.size * 0.5


func _show_text(bbcode: String) -> void:
	_result_text.text = bbcode
