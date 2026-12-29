class_name ApothecaryScreen
extends Control
## Botica de la Plaza (v0.62.0), en el mostrador junto a la forja de Bram: se compran
## pociones de vida y de maná con oro (hasta el tope que se puede llevar) y las mejoras
## de la botica (Potencia, Capacidad, Destilado). Pausa el juego mientras está abierta.
## No calcula nada: muestra lo que dice PotionBelt y llama a sus reglas.

signal closed

const MUTED := Color(0.8, 0.76, 0.86)
const CARD := Color(0.22, 0.16, 0.2)

var _progression: CharacterProgression
var _belt: PotionBelt
var _potions_box: VBoxContainer
var _upgrades_box: VBoxContainer
var _message: Label
var _refresh_queued := false


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP


func open(progression: CharacterProgression) -> void:
	Sfx.play(Sfx.UI_OPEN)
	_progression = progression
	_belt = progression.potions
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().paused = true
	_build()
	_belt.changed.connect(_queue_refresh)
	_progression.wallet.changed.connect(_queue_refresh)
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


# --- Acciones (también las usan los tests) -------------------------------------------

func buy(kind: StringName, amount: int) -> int:
	var bought := _belt.buy(kind, amount, _progression.wallet)
	_say("Compras %d %s." % [bought, _potion_name(kind, bought)] if bought > 0 else _why_not(kind))
	return bought


func refill() -> int:
	var bought := _belt.refill(_progression.wallet)
	_say("Llenas el cinturón: %d pociones." % bought if bought > 0 else ("Ya lo llevas lleno." if _belt.refill_price() == 0 else "No te llega el oro."))
	return bought


func upgrade(id: StringName) -> bool:
	var done := _belt.upgrade(id, _progression.wallet)
	if done:
		Sfx.play(Sfx.MASTERY_UP)
		_say("%s · nivel %d." % [PotionBelt.UPGRADE_INFO[id][0], _belt.level(id)])
	else:
		_say("Ya está al máximo." if _belt.is_maxed(id) else "No te llega el oro.")
	return done


func _why_not(kind: StringName) -> String:
	return "Ya llevas todas las que caben." if _belt.missing(kind) == 0 else "No te llega el oro."


static func _potion_name(kind: StringName, amount: int) -> String:
	var plural := amount != 1
	if kind == PotionBelt.HEALTH:
		return "pociones de vida" if plural else "poción de vida"
	return "pociones de maná" if plural else "poción de maná"


func _say(text: String) -> void:
	if _message:
		_message.text = text


# --- Construcción --------------------------------------------------------------------

func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.05, 0.02, 0.04, 0.8)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	add_child(UiStyle.vignette())
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 60)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	add_child(margin)
	var frame := UiCard.new()
	frame.color = Color(0.16, 0.11, 0.15)
	frame.radius = 28
	frame.ornate = true
	frame.padding = 18
	# v1.0.1: tan alta como su contenido; antes medio panel quedaba vacío.
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	margin.add_child(frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	frame.add_child(column)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	column.add_child(header)
	var titles := VBoxContainer.new()
	titles.add_theme_constant_override("separation", -4)
	header.add_child(titles)
	titles.add_child(UiStyle.make_label("Botica", 28, Color(1.0, 0.6, 0.66), 9))
	titles.add_child(UiStyle.make_label("«Las cuezo en el horno de la forja. Pagas en oro.» — Bram", 14, MUTED, 4))
	var wallet := WalletBar.new()
	wallet.name = "Wallet"
	wallet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wallet.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(wallet)
	wallet.setup(_progression.wallet)
	var close_button := UiStyle.make_button("✕", Color(0.86, 0.33, 0.38), Vector2(58, 54), 24)
	UiStyle.tighten_button(close_button)
	close_button.pressed.connect(close)
	header.add_child(close_button)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	column.add_child(body)
	_potions_box = _section(body, "POCIONES")
	_upgrades_box = _section(body, "MEJORAS DE LA BOTICA")

	_message = UiStyle.make_label("", 18, Color(1.0, 0.86, 0.6), 5)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_message)


func _section(parent: Control, title: String) -> VBoxContainer:
	var card := UiCard.new()
	card.color = CARD
	card.padding = 14
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	card.add_child(outer)
	outer.add_child(UiStyle.section_title(title))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(box)
	return box


func _queue_refresh() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	(func() -> void:
		_refresh_queued = false
		if is_inside_tree():
			_refresh()).call_deferred()


func _refresh() -> void:
	for child in _potions_box.get_children() + _upgrades_box.get_children():
		child.queue_free()
	var gold := _progression.wallet.gold()
	for kind: StringName in PotionBelt.KINDS:
		_potions_box.add_child(_potion_row(kind, gold))
	var price := _belt.refill_price()
	var fill := UiStyle.make_button("Llenar todo · %d oro" % price if price > 0 else "Cinturón lleno", Color(0.95, 0.68, 0.3), Vector2(0, 58), 22)
	fill.disabled = price == 0 or gold < PotionBelt.PRICE
	fill.pressed.connect(refill)
	_potions_box.add_child(fill)
	var note := UiStyle.make_label("Se beben con los frascos junto a la esquiva (teclas 1 y 2). Descansar en una hoguera cura, pero no rellena pociones.", 14, MUTED, 3)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_potions_box.add_child(note)
	for id: StringName in PotionBelt.UPGRADES:
		_upgrades_box.add_child(_upgrade_row(id, gold))


func _potion_row(kind: StringName, gold: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var color := PotionButton.HEALTH_COLOR if kind == PotionBelt.HEALTH else PotionButton.MANA_COLOR
	row.add_child(_icon(&"potion", color))
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", -2)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(texts)
	var what := "vida" if kind == PotionBelt.HEALTH else "maná"
	texts.add_child(UiStyle.make_label("Poción de %s   %d / %d" % [what, _belt.count(kind), _belt.capacity()], 21, Color.WHITE, 5))
	texts.add_child(UiStyle.make_label("Devuelve el %d %% de tu %s · %d oro" % [roundi(_belt.potency(kind) * 100.0), what, PotionBelt.PRICE], 15, MUTED, 3))
	var buy_one := UiStyle.make_button("+1", color.darkened(0.15), Vector2(78, 56), 22)
	buy_one.disabled = _belt.missing(kind) == 0 or gold < PotionBelt.PRICE
	buy_one.pressed.connect(buy.bind(kind, 1))
	row.add_child(buy_one)
	return row


func _upgrade_row(id: StringName, gold: int) -> Control:
	var info: Array = PotionBelt.UPGRADE_INFO[id]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(_icon(info[2], Color(1.0, 0.78, 0.4)))
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", -2)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(texts)
	var pips := ""
	for i in _belt.max_level(id):
		pips += "●" if i < _belt.level(id) else "○"
	texts.add_child(UiStyle.make_label("%s  %s" % [info[0], pips], 21, Color.WHITE, 5))
	texts.add_child(UiStyle.make_label("%s %s" % [info[1], _next_text(id)], 15, MUTED, 3))
	var price := _belt.upgrade_price(id)
	var button := UiStyle.make_button("%d oro" % price if price >= 0 else "Máximo", Color(0.45, 0.75, 0.45), Vector2(132, 56), 20)
	button.disabled = price < 0 or gold < price
	button.pressed.connect(upgrade.bind(id))
	row.add_child(button)
	return row


## Lo que cambia con el siguiente nivel («35 → 45 %»).
func _next_text(id: StringName) -> String:
	if _belt.is_maxed(id):
		return ""
	var next := _belt.level(id) + 1
	match id:
		PotionBelt.POTENCY:
			return "(vida %d → %d %%)" % [roundi(PotionBelt.HEAL_BY_POTENCY[next - 1] * 100.0), roundi(PotionBelt.HEAL_BY_POTENCY[next] * 100.0)]
		PotionBelt.CAPACITY:
			return "(%d → %d)" % [PotionBelt.CAPACITY_BY_LEVEL[next - 1], PotionBelt.CAPACITY_BY_LEVEL[next]]
		PotionBelt.DISTILL:
			return "(%d → %d s)" % [roundi(PotionBelt.COOLDOWN_BY_LEVEL[next - 1]), roundi(PotionBelt.COOLDOWN_BY_LEVEL[next])]
	return ""


func _icon(icon: StringName, color: Color) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(54, 54)
	holder.draw.connect(func() -> void: UiIcons.medallion(holder, icon, Vector2(27, 27), 22.0, color.darkened(0.2)))
	return holder
