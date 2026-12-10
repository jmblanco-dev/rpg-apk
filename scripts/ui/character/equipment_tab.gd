class_name EquipmentTab
extends HBoxContainer
## Pestaña «Equipo»: el héroe con sus seis ranuras, la mochila y el detalle del
## objeto elegido comparado con lo que llevas puesto. Equipar y quitar sólo
## llaman a CharacterProgression; el jugador, la vista previa y el guardado escuchan.

const TILE := Vector2(92, 92)
const BAG_TILE := Vector2(82, 82)
const BAG_COLUMNS := 7
const LEFT_SLOTS := [GearSlot.Slot.HEAD, GearSlot.Slot.CHEST, GearSlot.Slot.LEGS, GearSlot.Slot.FEET]
const RIGHT_SLOTS := [GearSlot.Slot.WEAPON, GearSlot.Slot.HANDS, GearSlot.Slot.NECK, GearSlot.Slot.RING]
const UP := Color(0.45, 0.92, 0.45)
const DOWN := Color(1.0, 0.42, 0.38)
const SAME := Color(0.72, 0.72, 0.84)

var preview: HeroPreview

var _progression: CharacterProgression
var _slot_tiles: Dictionary = {}
var _bag_grid: GridContainer
var _bag_title: Label
var _summary: Label
var _detail_tile: ItemTile
var _detail_name: Label
var _detail_kind: Label
var _detail_stats: RichTextLabel
var _detail_note: Label
var _action: Button
var _sell: Button
var _sell_armed: bool = false
var wallet_bar: WalletBar
var _selected: GearItem
var _selected_slot: int = -1
var _refresh_queued: bool = false


func setup(progression: CharacterProgression) -> void:
	_progression = progression
	add_theme_constant_override("separation", 14)
	_build()
	_progression.equipment_changed.connect(_queue_refresh)
	_select_slot_item(GearSlot.Slot.WEAPON)
	_refresh()


# --- Acciones (también las usan los tests) -------------------------------------

func select_bag_item(item: GearItem) -> void:
	_selected = item
	_selected_slot = -1
	_refresh_detail()
	_refresh_selection()


func select_slot(slot: int) -> void:
	_select_slot_item(slot)
	_refresh_detail()
	_refresh_selection()


## Equipa lo elegido de la mochila. "" si se hizo; si no, el motivo.
func equip_selected() -> String:
	if _selected == null or _selected_slot >= 0:
		return "Elige un objeto de la mochila."
	var item := _selected
	var problem := _progression.equip_item(item)
	if problem.is_empty():
		_select_slot_item(item.slot())
		_flash_slot(item.slot())
	_show_problem(problem)
	return problem


## Vende lo elegido de la mochila. Las piezas Épicas o mejores piden un segundo toque.
## Devuelve el oro recibido (0 si no se vendió todavía o no se pudo).
func sell_selected(confirmed: bool = false) -> int:
	if _selected == null or _selected_slot >= 0:
		return 0
	if _selected.quality >= WeaponQuality.Grade.EPIC and not confirmed and not _sell_armed:
		_sell_armed = true
		_sell.text = "¿Seguro? +%d" % _selected.sell_value()
		return 0
	var gold := _progression.sell_item(_selected)
	_sell_armed = false
	if gold > 0:
		Sfx.play(Sfx.UI_TAP)
		_selected = null
		_selected_slot = -1
	return gold


## Quita lo de la ranura elegida. "" si se hizo; si no, el motivo.
func unequip_selected() -> String:
	if _selected_slot < 0:
		return "Elige una ranura."
	var item := _selected
	var problem := _progression.unequip_slot(_selected_slot)
	if problem.is_empty():
		_selected = item
		_selected_slot = -1
	_show_problem(problem)
	return problem


func get_slot_tile(slot: int) -> ItemTile:
	return _slot_tiles.get(slot)


func get_bag_tiles() -> Array[ItemTile]:
	var tiles: Array[ItemTile] = []
	for child in _bag_grid.get_children():
		if child is ItemTile:
			tiles.append(child)
	return tiles


# --- Construcción ----------------------------------------------------------------

func _build() -> void:
	# Izquierda: el héroe con sus ranuras.
	var doll := UiCard.new()
	doll.color = Color(0.17, 0.14, 0.29)
	doll.padding = 14
	doll.custom_minimum_size.x = 500
	add_child(doll)
	var doll_column := VBoxContainer.new()
	doll_column.add_theme_constant_override("separation", 8)
	doll.add_child(doll_column)
	# El héroe ocupa toda la tarjeta y las ranuras van encima, a los lados.
	var stage := Control.new()
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	doll_column.add_child(stage)
	preview = HeroPreview.new()
	preview.camera_distance = 5.0
	preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var weapon := _progression.inventory.get_weapon()
	preview.weapon_data = weapon.weapon if weapon else null
	preview.weapon_quality = weapon.quality if weapon else 0
	preview.gear_tints = GearLook.tints(_progression.inventory)
	stage.add_child(preview)
	preview.set_appearance(HeroAppearance.for_profile(_progression.profile))
	var doll_row := HBoxContainer.new()
	doll_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	doll_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(doll_row)
	doll_row.add_child(_slot_column(LEFT_SLOTS))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	doll_row.add_child(gap)
	doll_row.add_child(_slot_column(RIGHT_SLOTS))
	_summary = UiStyle.make_label("", 15, Color(0.85, 0.86, 0.96), 5)
	_summary.name = "Summary"
	_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.custom_minimum_size = Vector2(460, 44)
	doll_column.add_child(_summary)

	# Derecha: mochila y detalle.
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	add_child(right)
	var bag_header := HBoxContainer.new()
	right.add_child(bag_header)
	_bag_title = UiStyle.make_label("", 18, UiStyle.GOLD, 6)
	bag_header.add_child(_bag_title)
	wallet_bar = WalletBar.new()
	wallet_bar.name = "Wallet"
	wallet_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag_header.add_child(wallet_bar)
	wallet_bar.setup(_progression.wallet)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	_bag_grid = GridContainer.new()
	_bag_grid.name = "Bag"
	_bag_grid.columns = BAG_COLUMNS
	_bag_grid.add_theme_constant_override("h_separation", 10)
	_bag_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_bag_grid)

	var detail := UiCard.new()
	detail.name = "Detail"
	detail.color = Color(0.19, 0.16, 0.31)
	detail.padding = 14
	detail.custom_minimum_size.y = 214
	right.add_child(detail)
	var detail_row := HBoxContainer.new()
	detail_row.add_theme_constant_override("separation", 14)
	detail.add_child(detail_row)
	_detail_tile = ItemTile.new()
	_detail_tile.custom_minimum_size = Vector2(104, 104)
	_detail_tile.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_detail_tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_row.add_child(_detail_tile)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	detail_row.add_child(info)
	_detail_name = UiStyle.make_label("", 23, Color.WHITE, 7)
	_detail_name.name = "ItemName"
	info.add_child(_detail_name)
	_detail_kind = UiStyle.make_label("", 14, Color(0.78, 0.78, 0.9), 4)
	info.add_child(_detail_kind)
	_detail_stats = RichTextLabel.new()
	_detail_stats.name = "ItemStats"
	_detail_stats.bbcode_enabled = true
	_detail_stats.fit_content = true
	_detail_stats.scroll_active = false
	_detail_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_stats.add_theme_font_override("normal_font", UiStyle.font())
	_detail_stats.add_theme_font_size_override("normal_font_size", 17)
	_detail_stats.add_theme_color_override("font_outline_color", UiStyle.INK)
	_detail_stats.add_theme_constant_override("outline_size", 5)
	info.add_child(_detail_stats)
	_detail_note = UiStyle.make_label("", 13, Color(0.7, 0.72, 0.86), 4)
	_detail_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(_detail_note)
	var actions := VBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	detail_row.add_child(actions)
	_action = UiStyle.make_button("Equipar", UiStyle.GOLD, Vector2(170, 62), 22)
	_action.name = "Action"
	_action.pressed.connect(_on_action)
	actions.add_child(_action)
	_sell = UiStyle.make_button("Vender", Color(0.5, 0.46, 0.62), Vector2(170, 48), 17)
	_sell.name = "Sell"
	_sell.pressed.connect(_on_sell)
	actions.add_child(_sell)


func _slot_column(slots: Array) -> Control:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 8)
	for slot: int in slots:
		var tile := ItemTile.new()
		tile.name = "Slot_%s" % GearSlot.key(slot)
		tile.slot = slot
		tile.caption = GearSlot.display_name(slot)
		tile.custom_minimum_size = TILE
		tile.pressed.connect(select_slot.bind(slot))
		column.add_child(tile)
		_slot_tiles[slot] = tile
	return column


# --- Refresco ------------------------------------------------------------------------

func _queue_refresh() -> void:
	if not _refresh_queued:
		_refresh_queued = true
		_refresh.call_deferred()


func _refresh() -> void:
	_refresh_queued = false
	var inventory := _progression.inventory
	for slot: int in _slot_tiles:
		(_slot_tiles[slot] as ItemTile).item = inventory.get_equipped(slot)
	for child in _bag_grid.get_children():
		_bag_grid.remove_child(child)
		child.queue_free()
	var items := inventory.bag.duplicate()
	items.sort_custom(func(a: GearItem, b: GearItem) -> bool:
		if a.slot() != b.slot():
			return a.slot() < b.slot()
		return a.quality > b.quality)
	for item: GearItem in items:
		var tile := ItemTile.new()
		tile.item = item
		tile.custom_minimum_size = BAG_TILE
		tile.pressed.connect(select_bag_item.bind(item))
		_bag_grid.add_child(tile)
	for i in maxi(0, BAG_COLUMNS * 2 - items.size()):
		var empty := ItemTile.new()
		empty.custom_minimum_size = BAG_TILE
		empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
		empty.modulate.a = 0.55
		_bag_grid.add_child(empty)
	_bag_title.text = "Mochila  %d/%d" % [inventory.bag.size(), HeroInventory.BAG_CAPACITY]
	_summary.text = _summary_text()
	var weapon := inventory.get_weapon()
	preview.set_gear(weapon.weapon if weapon else null, weapon.quality if weapon else 0, GearLook.tints(inventory))
	if _selected and not inventory.owns(_selected):
		_select_slot_item(GearSlot.Slot.WEAPON)
	_refresh_detail()
	_refresh_selection()


func _refresh_selection() -> void:
	for slot: int in _slot_tiles:
		(_slot_tiles[slot] as ItemTile).selected = _selected_slot == slot
	for tile in get_bag_tiles():
		tile.selected = _selected_slot < 0 and tile.item != null and tile.item == _selected


func _select_slot_item(slot: int) -> void:
	_selected_slot = slot
	_selected = _progression.inventory.get_equipped(slot)


func _refresh_detail() -> void:
	_detail_note.remove_theme_color_override("font_color")
	var item := _selected
	_detail_tile.item = item
	_detail_tile.slot = _selected_slot
	if item == null:
		_detail_name.text = GearSlot.display_name(_selected_slot) if _selected_slot >= 0 else "Mochila"
		_detail_name.add_theme_color_override("font_color", Color(0.8, 0.8, 0.9))
		_detail_kind.text = "Vacío"
		_detail_stats.text = ""
		_detail_note.text = "Elige en la mochila una pieza de este tipo para ponértela."
		_action.visible = false
		_sell.visible = false
		return
	_detail_name.text = item.display_name()
	_detail_name.add_theme_color_override("font_color", item.color().lightened(0.25))
	var kind := GearSlot.display_name(item.slot())
	if item.weapon:
		kind = WeaponsTab.style_name(item.weapon.style) + (" avanzada" if item.weapon.advanced else "")
	_detail_kind.text = "%s · %s · Nv. %d%s" % [kind, item.quality_name(), item.level, "  ·  Puesto" if _selected_slot >= 0 else ""]
	var current: GearItem = null if _selected_slot >= 0 else _progression.inventory.get_equipped(item.slot())
	_detail_stats.text = _stats_text(item, current)
	_detail_note.text = item.description()
	if item.weapon and HeroOrigin.affinity(_progression.profile.get_look()) == item.weapon.style:
		_detail_note.text = "Afín a tu clase: +25 % de maestría. " + _detail_note.text
	_action.visible = true
	if _selected_slot >= 0:
		_action.text = "Quitar"
		_action.disabled = item.is_weapon()
		if item.is_weapon():
			_detail_note.text = "Siempre llevas un arma: elige otra en la mochila para cambiarla."
	else:
		_action.text = "Equipar"
		_action.disabled = false
	_sell_armed = false
	_sell.visible = _selected_slot < 0
	_sell.text = "Vender +%d" % item.sell_value()


## Estadísticas del objeto con la diferencia frente a lo puesto (▲ mejora, ▼ empeora).
func _stats_text(item: GearItem, current: GearItem) -> String:
	var lines: PackedStringArray = []
	if item.weapon:
		var damage := item.weapon_damage()
		var line := "Daño por golpe  [b]%d[/b]" % damage
		if current:
			line += "  " + _delta_text(damage - current.weapon_damage(), "%d")
		lines.append(line)
		lines.append("%.1f ataques/s · %s" % [item.weapon.attacks_per_second, item.weapon.scaling_text])
		if current and current.weapon.style != item.weapon.style:
			lines.append("[color=#%s]Cambia tu forma de combatir y tus habilidades.[/color]" % SAME.to_html(false))
		_append_tunings(lines, item)
		_append_passive(lines, item)
		return "\n".join(lines)
	var compared := HeroInventory.compare_base(item, current)
	for stat: StringName in compared:
		var pair: Array = compared[stat]
		if is_zero_approx(pair[0]) and not current:
			continue
		var text := "%s  [b]%s[/b]" % [Stat.display_name(stat), Stat.format_amount(stat, StatModifier.Op.FLAT, pair[0]) if not is_zero_approx(pair[0]) else "—"]
		if current:
			text += "  " + _delta_text_stat(stat, pair[0] - pair[1])
		lines.append(text)
	_append_tunings(lines, item)
	_append_passive(lines, item)
	_append_set(lines, item)
	return "\n".join(lines)


## Conjunto de la pieza: piezas que cuentan y sus tres bonificaciones (activas, en su color).
func _append_set(lines: PackedStringArray, item: GearItem) -> void:
	var gear_set := GearSetCatalog.get_default().for_item(item.id)
	if gear_set == null:
		return
	var count := int(_progression.inventory.set_counts().get(gear_set.id, 0))
	var header := "[color=#%s]◈ %s  %d/6[/color]" % [gear_set.color.to_html(false), gear_set.display_name, count]
	if not GearSet.counts(item):
		header += "[color=#%s]  (desde Épica)[/color]" % SAME.to_html(false)
	lines.append(header)
	for threshold in GearSet.THRESHOLDS:
		var lit := count >= threshold
		lines.append("[font_size=14][color=#%s]  %d piezas: %s[/color][/font_size]" % [(gear_set.color.lightened(0.3) if lit else SAME.darkened(0.2)).to_html(false), threshold, gear_set.describe_bonus(threshold)])


## Pasiva de la pieza: activa (Épica o mejor) o, en gris, lo que dará al llegar a Épica.
func _append_passive(lines: PackedStringArray, item: GearItem) -> void:
	var passive := GearPassiveCatalog.get_default().for_item(item.id)
	if passive == null:
		return
	if GearPassive.tier(item.quality) >= 0:
		lines.append("[color=#%s]✦ %s:[/color] %s" % [passive.color.to_html(false), passive.display_name, passive.describe(item.quality)])
	else:
		lines.append("[color=#%s]✧ %s (desde Épica): %s[/color]" % [SAME.darkened(0.15).to_html(false), passive.display_name, passive.describe(item.quality)])


## Huecos de afinación: los elegidos con su valor y los libres como ◇.
func _append_tunings(lines: PackedStringArray, item: GearItem) -> void:
	if item.tunings.is_empty():
		return
	var parts: PackedStringArray = []
	for stat in item.tunings:
		if stat == &"":
			parts.append("◇ libre")
		else:
			parts.append("◆ %s %s" % [Stat.display_name(stat), Stat.format_amount(stat, StatModifier.Op.FLAT, GearTuning.value(stat, item.quality))])
	lines.append("[color=#%s]Afinación: %s[/color]" % [UiStyle.GOLD.to_html(false), "  ".join(parts)])


func _delta_text(delta: float, format: String) -> String:
	if is_zero_approx(delta):
		return "[color=#%s]=[/color]" % SAME.to_html(false)
	var color := UP if delta > 0 else DOWN
	return "[color=#%s]%s %s[/color]" % [color.to_html(false), "▲" if delta > 0 else "▼", (format % absf(delta))]


func _delta_text_stat(stat: StringName, delta: float) -> String:
	if is_zero_approx(delta):
		return "[color=#%s]=[/color]" % SAME.to_html(false)
	var color := UP if delta > 0 else DOWN
	return "[color=#%s]%s %s[/color]" % [color.to_html(false), "▲" if delta > 0 else "▼", Stat.format_amount(stat, StatModifier.Op.FLAT, absf(delta)).trim_prefix("+")]


## Lo que suma todo el equipo puesto, en una línea.
func _summary_text() -> String:
	var totals := {}
	for modifier in _progression.inventory.build_modifiers():
		totals[modifier.stat] = float(totals.get(modifier.stat, 0.0)) + modifier.value
	if totals.is_empty():
		return "Tu equipo aún no suma estadísticas."
	var parts: PackedStringArray = []
	for stat: StringName in totals:
		parts.append("%s %s" % [Stat.display_name(stat), Stat.format_amount(stat, StatModifier.Op.FLAT, totals[stat])])
	var text := "Tu equipo suma: " + " · ".join(parts)
	var counts := _progression.inventory.set_counts()
	var sets: PackedStringArray = []
	for id: StringName in counts:
		sets.append("%s %d/6" % [GearSetCatalog.get_default().find(id).display_name, int(counts[id])])
	if not sets.is_empty():
		text += "\nConjuntos: " + " · ".join(sets)
	return text


func _on_sell() -> void:
	sell_selected()


func _on_action() -> void:
	if _selected_slot >= 0:
		unequip_selected()
	else:
		equip_selected()


func _show_problem(problem: String) -> void:
	if problem.is_empty():
		return
	_detail_note.text = problem
	_detail_note.add_theme_color_override("font_color", DOWN)


func _flash_slot(slot: int) -> void:
	var tile: ItemTile = _slot_tiles.get(slot)
	if tile == null:
		return
	tile.pivot_offset = tile.size * 0.5
	tile.scale = Vector2(1.15, 1.15)
	create_tween().tween_property(tile, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
