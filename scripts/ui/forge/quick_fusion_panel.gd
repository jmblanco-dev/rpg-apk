class_name QuickFusionPanel
extends Control
## Fusión rápida (sobre la Forja de Bram): muchas fusiones de un toque. Enseña antes de
## confirmar qué piezas se gastan, cuánto cuesta y qué no se toca. No decide nada: el plan
## lo hace QuickFusion y qué sobra lo dice GearSpares.
##
## Dos formas: sin pieza, funde lo que sobra de la mochila (hasta Rara); con `base`, sube
## esa pieza hasta Épica fabricando el material que falte.

signal closed
## Se hicieron fusiones.
signal fused(outcome: QuickFusion.Outcome)

const G := WeaponQuality.Grade
## [calidad a la que se llega, texto]
const OPTIONS := [
	[G.UNCOMMON, "Sólo Comunes"],
	[G.RARE, "Comunes y Poco comunes"],
]
const PLURALS := {G.COMMON: "Comunes", G.UNCOMMON: "Poco comunes", G.RARE: "Raras", G.EPIC: "Épicas", G.LEGENDARY: "Legendarias"}
const MUTED := Color(0.86, 0.8, 0.8)
const FORGE := Color(1.0, 0.56, 0.26)
const WARN := Color(1.0, 0.62, 0.5)
const TILE := Vector2(62, 62)
const COLUMNS := 6

## Hasta qué calidad funde lo que sobra.
var up_to: int = G.RARE
## Pieza que se sube (null: fundir lo que sobra).
var base: GearItem
var plan: QuickFusion.Plan

var _progression: CharacterProgression
var _options: HBoxContainer
var _summary: VBoxContainer
var _spent_title: Label
var _spent: GridContainer
var _kept: Label
var _confirm: Button


func open(progression: CharacterProgression, raise_item: GearItem = null) -> void:
	_progression = progression
	base = raise_item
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


## Hace el plan que se está viendo. Devuelve lo que pasó (también se avisa a la forja).
func confirm() -> QuickFusion.Outcome:
	var outcome := QuickFusion.run(_progression, plan)
	if outcome.done > 0:
		Sfx.play(Sfx.MASTERY_UP)
		fused.emit(outcome)
		close()
	else:
		Sfx.play(Sfx.SKILL_FAIL)
		_kept.text = outcome.problem
		_kept.add_theme_color_override("font_color", WARN)
	return outcome


func choose(grade: int) -> void:
	up_to = grade
	_refresh()


## Piezas que se van a gastar, tal como se enseñan (lo usan los tests).
func get_spent_tiles() -> Array[ItemTile]:
	var tiles: Array[ItemTile] = []
	for child in _spent.get_children():
		if child is ItemTile:
			tiles.append(child)
	return tiles


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.02, 0.03, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var card := UiCard.new()
	card.color = Color(0.2, 0.13, 0.15)
	card.radius = 26
	card.padding = 20
	card.custom_minimum_size = Vector2(940, 0)
	center.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	card.add_child(column)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	column.add_child(header)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", 2)
	header.add_child(titles)
	titles.add_child(UiStyle.make_label("Subir de un toque" if base else "Fusión rápida", 28, FORGE.lightened(0.2), 8))
	var note_text := "Bram funde de tres en tres lo que te sobra en la mochila. Cuesta lo mismo que hacerlo a mano."
	if base:
		note_text = "Bram sube esta pieza con lo que te sobra de su ranura y hace por el camino el material que falte."
	var note := UiStyle.make_label(note_text, 14, MUTED, 4)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titles.add_child(note)
	var close_button := UiStyle.make_button("✕", Color(0.86, 0.33, 0.38), Vector2(54, 50), 22)
	UiStyle.tighten_button(close_button)
	close_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close_button.pressed.connect(close)
	header.add_child(close_button)

	_options = HBoxContainer.new()
	_options.add_theme_constant_override("separation", 10)
	_options.visible = base == null
	column.add_child(_options)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	column.add_child(body)
	var left := UiCard.new()
	left.color = Color(0.25, 0.16, 0.18)
	left.padding = 14
	left.custom_minimum_size = Vector2(430, 268)
	body.add_child(left)
	_summary = VBoxContainer.new()
	_summary.name = "Summary"
	_summary.add_theme_constant_override("separation", 6)
	left.add_child(_summary)
	var right := UiCard.new()
	right.color = Color(0.25, 0.16, 0.18)
	right.padding = 14
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	var right_column := VBoxContainer.new()
	right_column.add_theme_constant_override("separation", 8)
	right.add_child(right_column)
	_spent_title = UiStyle.make_label("", 17, UiStyle.GOLD, 6)
	right_column.add_child(_spent_title)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 214)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_column.add_child(scroll)
	_spent = GridContainer.new()
	_spent.name = "Spent"
	_spent.columns = COLUMNS
	_spent.add_theme_constant_override("h_separation", 8)
	_spent.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_spent)

	_kept = UiStyle.make_label("", 14, MUTED, 4)
	_kept.name = "Kept"
	_kept.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_kept)
	_confirm = UiStyle.make_button("", FORGE, Vector2(0, 58), 21)
	_confirm.name = "Confirm"
	_confirm.pressed.connect(confirm)
	column.add_child(_confirm)


func _refresh() -> void:
	plan = QuickFusion.plan_raise(_progression, base) if base else QuickFusion.plan_spares(_progression, up_to)
	for box: Node in [_options, _summary, _spent]:
		for child in box.get_children():
			box.remove_child(child)
			child.queue_free()
	if base == null:
		for entry: Array in OPTIONS:
			var grade: int = entry[0]
			var button := UiStyle.make_button(entry[1], FORGE if grade == up_to else Color(0.4, 0.3, 0.34), Vector2(0, 46), 17)
			button.name = "Option_%d" % grade
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.pressed.connect(choose.bind(grade))
			_options.add_child(button)
		_build_spares_summary()
	else:
		_build_raise_summary()
	for item in plan.consumed:
		var tile := ItemTile.new()
		tile.item = item
		tile.custom_minimum_size = TILE
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_spent.add_child(tile)
	_spent_title.text = "Se %s %d %s" % ["gasta" if plan.consumed.size() == 1 else "gastan", plan.consumed.size(), "pieza" if plan.consumed.size() == 1 else "piezas"] if not plan.is_empty() else "No se gasta nada"
	_kept.remove_theme_color_override("font_color")
	var kept_count := GearSpares.kept_total(plan.kept)
	_kept.text = "" if kept_count == 0 else "No se %s %d: %s. Lo que llevas puesto tampoco." % ["toca" if kept_count == 1 else "tocan", kept_count, GearSpares.kept_text(plan.kept)]
	_kept.visible = not _kept.text.is_empty()
	_confirm.disabled = plan.is_empty()
	if plan.is_empty():
		_confirm.text = "No hay nada que fundir"
	elif base:
		_confirm.text = "Subir a %s por %d de oro" % [WeaponQuality.display_name(plan.reach), plan.gold]
	else:
		_confirm.text = "Hacer %s por %d de oro" % [_times(plan.steps.size()), plan.gold]
	if not plan.is_empty() and _progression.wallet.gold() < plan.gold:
		_confirm.disabled = true
		_kept.text = GearForge.missing_text(_progression.wallet, Wallet.Cost.make(plan.gold))
		_kept.add_theme_color_override("font_color", WARN)
		_kept.visible = true


## Una fila por ranura: cuántas piezas entran y cuántas salen en cada calidad.
func _build_spares_summary() -> void:
	if plan.is_empty():
		var empty := UiStyle.make_label("No hay tres piezas que sobren de la misma ranura y calidad." if plan.unpaid == 0 else "No te llega el oro ni para una fusión.", 16, MUTED, 5)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_summary.add_child(empty)
		return
	var grid := GridContainer.new()
	grid.columns = plan.goal + 1
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 5)
	_summary.add_child(grid)
	grid.add_child(UiStyle.make_label("", 14, MUTED, 4))
	for grade in plan.goal:
		grid.add_child(UiStyle.make_label("%s → %s" % [PLURALS[grade], PLURALS[grade + 1]], 14, WeaponQuality.color(grade + 1).lightened(0.25), 4))
	for slot in GearSlot.all():
		var total := 0
		for grade in plan.goal:
			total += plan.count(slot, grade)
		if total == 0:
			continue
		grid.add_child(UiStyle.make_label(GearSlot.display_name(slot), 16, Color.WHITE, 5))
		for grade in plan.goal:
			var count := plan.count(slot, grade)
			var cell := UiStyle.make_label("%d → %d" % [count * WeaponQuality.FUSION_COST, count] if count > 0 else "·", 16, Color.WHITE if count > 0 else Color(1, 1, 1, 0.35), 5)
			cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(cell)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_summary.add_child(gap)
	var bag := _progression.inventory.bag.size()
	var totals := UiStyle.make_label("%s · la mochila pasa de %d a %d piezas" % [_times(plan.steps.size()), bag, bag - plan.consumed.size()], 15, UiStyle.GOLD, 5)
	totals.name = "Totals"
	totals.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.add_child(totals)
	var limit := "No se hacen Épicas: ésas las eliges tú."
	if plan.unpaid > 0:
		limit = "No te llega el oro para %s más." % _times(plan.unpaid)
	var limit_label := UiStyle.make_label(limit, 14, WARN if plan.unpaid > 0 else MUTED, 4)
	limit_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.add_child(limit_label)


## La pieza ahora y como queda, y los pasos que hacen falta.
func _build_raise_summary() -> void:
	var slot_name := GearSlot.display_name(base.slot()).to_lower()
	if plan.is_empty():
		var why := "Ya está en %s." % base.quality_name()
		if base.quality < plan.goal:
			why = "No te sobran piezas de %s para subirla." % slot_name
		var empty := UiStyle.make_label(why, 16, MUTED, 5)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_summary.add_child(empty)
		return
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	_summary.add_child(row)
	var level := base.level
	for item in plan.consumed:
		level = maxi(level, item.level)
	var result := GearItem.create(base.id, plan.reach, "", level)
	row.add_child(_tile(base, base.quality_name()))
	row.add_child(UiStyle.make_label("→", 30, FORGE, 7))
	row.add_child(_tile(result, result.quality_name()))
	var name_label := UiStyle.make_label(base.display_name(), 18, result.color().lightened(0.25), 6)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary.add_child(name_label)
	var lines: PackedStringArray = []
	for grade in range(G.COMMON, plan.reach):
		var made := plan.count_at(grade) - (1 if grade >= base.quality else 0)
		if made > 0:
			lines.append("Hace %d %s con %d %s." % [made, PLURALS[grade + 1], made * WeaponQuality.FUSION_COST, PLURALS[grade]])
	var path: PackedStringArray = []
	for grade in range(base.quality, plan.reach + 1):
		path.append(WeaponQuality.display_name(grade))
	lines.append("La sube: %s." % " → ".join(path))
	if level > base.level:
		lines.append("Se queda con el nivel más alto de lo gastado: %d." % level)
	var steps := UiStyle.make_label("\n".join(lines), 15, Color.WHITE, 5)
	steps.name = "Steps"
	steps.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.add_child(steps)
	if plan.reach < plan.goal:
		var short := UiStyle.make_label("Con lo que te sobra de %s no llega a %s." % [slot_name, WeaponQuality.display_name(plan.goal)], 14, WARN, 4)
		short.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_summary.add_child(short)


func _tile(item: GearItem, caption: String) -> ItemTile:
	var tile := ItemTile.new()
	tile.item = item
	tile.caption = caption
	tile.custom_minimum_size = Vector2(84, 84)
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tile


static func _times(count: int) -> String:
	return "1 fusión" if count == 1 else "%d fusiones" % count
