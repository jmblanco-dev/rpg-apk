class_name EquipmentTab
extends HBoxContainer
## Pestaña «Equipo»: el héroe con sus seis ranuras, la mochila y el detalle del
## objeto elegido comparado con lo que llevas puesto. Equipar y quitar sólo
## llaman a CharacterProgression; el jugador, la vista previa y el guardado escuchan.

const TILE := Vector2(92, 92)
const BAG_TILE := Vector2(82, 82)
const BAG_COLUMNS := 7
## Ancho de la columna de la pieza elegida (v0.75.0).
const DETAIL_WIDTH := 340.0
## Ancho de la tarjeta del héroe; en pantallas estrechas baja hasta DOLL_MIN_WIDTH.
const DOLL_WIDTH := 450.0
const DOLL_MIN_WIDTH := 276.0
const LEFT_SLOTS := [GearSlot.Slot.HEAD, GearSlot.Slot.CHEST, GearSlot.Slot.LEGS, GearSlot.Slot.FEET]
const RIGHT_SLOTS := [GearSlot.Slot.WEAPON, GearSlot.Slot.HANDS, GearSlot.Slot.NECK, GearSlot.Slot.RING]
const UP := Color(0.45, 0.92, 0.45)
const DOWN := Color(1.0, 0.42, 0.38)
const SAME := Color(0.72, 0.72, 0.84)

var preview: HeroPreview
## Filtro de la mochila: una ranura (GearSlot) o -1 = todo.
var filter_slot: int = -1
## Orden de la mochila.
enum Sort { QUALITY, LEVEL, NEWEST }
const SORT_NAMES := {Sort.QUALITY: "Calidad", Sort.LEVEL: "Nivel", Sort.NEWEST: "Nuevas"}
const FILTER_SLOTS := [GearSlot.Slot.WEAPON, GearSlot.Slot.HEAD, GearSlot.Slot.CHEST, GearSlot.Slot.HANDS, GearSlot.Slot.LEGS, GearSlot.Slot.FEET, GearSlot.Slot.NECK, GearSlot.Slot.RING]
var sort_mode: Sort = Sort.QUALITY
## Sección de la mochila: piezas o materiales.
enum BagView { GEAR, MATERIALS }
const VIEW_TITLES := {BagView.GEAR: "Equipo y armas", BagView.MATERIALS: "Materiales"}
const MATERIAL_TILE := Vector2(116, 96)
var bag_view: BagView = BagView.GEAR
var _views: Control
var _tools: Control
var _bag_scroll: ScrollContainer
var _materials_scroll: ScrollContainer
var _materials_box: VBoxContainer
var _selected_material: MaterialData
var _material_icon: Control
var _filters: Dictionary = {}
var _all_filter: Button
var _sort_button: Button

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
var _lock: Button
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

## Pieza elegida en el detalle (null si ninguna). Lo leen las guías (Guides).
func selected_item() -> GearItem:
	return _selected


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


## Vende lo elegido de la mochila. Las piezas Épicas o mejores y las que usa un Set
## guardado piden un segundo toque; las que tienen candado no se venden.
## Devuelve el oro recibido (0 si no se vendió todavía o no se pudo).
func sell_selected(confirmed: bool = false) -> int:
	if _selected == null or _selected_slot >= 0:
		return 0
	if _selected.locked:
		_show_problem("Tiene candado: quítaselo para venderla.")
		return 0
	var saved_in := str(_progression.inventory.saved_uids().get(_selected.uid, ""))
	if (_selected.quality >= WeaponQuality.Grade.EPIC or not saved_in.is_empty()) and not confirmed and not _sell_armed:
		_sell_armed = true
		_sell.text = "¿Seguro? +%d" % _selected.sell_value()
		if not saved_in.is_empty():
			_show_problem("Está en tu set «%s»: si la vendes, ese set se queda sin ella." % saved_in)
		return 0
	var gold := _progression.sell_item(_selected)
	_sell_armed = false
	if gold > 0:
		Sfx.play(Sfx.UI_TAP)
		_selected = null
		_selected_slot = -1
	return gold


## Pone o quita el candado de la pieza elegida (puesta o de la mochila). Devuelve cómo
## queda. Con candado no se vende ni se gasta como material en la forja.
func toggle_lock() -> bool:
	if _selected == null:
		return false
	var item := _selected
	_progression.inventory.set_locked(item, not item.locked)
	_refresh_detail()
	return item.locked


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


## Cambia entre «Equipo y armas» y «Materiales».
func set_bag_view(view: BagView) -> void:
	if view == bag_view:
		return
	bag_view = view
	_selected_material = null
	Sfx.play(Sfx.UI_TAP)
	if view == BagView.GEAR:
		_select_slot_item(GearSlot.Slot.WEAPON)
	_queue_refresh()


## Elige un material (muestra su descripción en el detalle).
func select_material(material: MaterialData) -> void:
	_selected_material = material
	_refresh_detail()
	_refresh_materials_selection()


func get_material_tiles() -> Array[Control]:
	var tiles: Array[Control] = []
	if _materials_box:
		for node in _materials_box.find_children("Material_*", "", true, false):
			tiles.append(node as Control)
	return tiles


func set_filter(slot: int) -> void:
	filter_slot = slot
	_queue_refresh()


func cycle_sort() -> void:
	sort_mode = ((sort_mode + 1) % Sort.size()) as Sort
	_queue_refresh()


func open_quick_sell() -> QuickSellPanel:
	var panel := QuickSellPanel.new()
	panel.name = "QuickSellPanel"
	add_child(panel)
	panel.open(_progression)
	return panel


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
	doll.custom_minimum_size.x = DOLL_WIDTH
	add_child(doll)
	# v1.0: en pantallas estrechas (tableta 4:3) el héroe cede sitio a la mochila: los
	# filtros caben en una fila y la mochila no se queda en tres columnas.
	resized.connect(func() -> void:
		doll.custom_minimum_size.x = clampf(size.x - DETAIL_WIDTH - 500.0, DOLL_MIN_WIDTH, DOLL_WIDTH))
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
	preview.fit_narrow(0.98)  # v1.0.1: en 4:3 el héroe quedaba detrás de las ranuras
	var weapon := _progression.inventory.get_weapon()
	preview.weapon_data = weapon.weapon if weapon else null
	preview.weapon_quality = weapon.quality if weapon else 0
	preview.outfit = Wardrobe.outfit(_progression.inventory)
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
	_summary.custom_minimum_size = Vector2(410, 44)
	# Placa con filete dorado detrás del resumen (v0.71.0).
	var summary_box := UiStyle.box(Color(0.07, 0.05, 0.13, 0.7), 12, Color(UiStyle.GOLD, 0.28), 2).duplicate() as StyleBoxFlat
	summary_box.set_content_margin_all(8)
	_summary.add_theme_stylebox_override("normal", summary_box)
	doll_column.add_child(_summary)

	# Centro: la mochila, a toda la altura (v0.75.0). Antes la ficha de la pieza iba debajo y
	# la lista se quedaba en dos filas y media; ahora la ficha va en su columna a la derecha.
	var right := VBoxContainer.new()
	right.name = "BagColumn"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 10)
	add_child(right)
	var bag_header := HBoxContainer.new()
	bag_header.add_theme_constant_override("separation", 6)
	right.add_child(bag_header)
	_bag_title = UiStyle.make_label("", 18, UiStyle.GOLD, 6)
	_bag_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bag_header.add_child(_bag_title)
	var header_gap := Control.new()
	header_gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag_header.add_child(header_gap)
	_sort_button = UiStyle.make_button("", Color(0.42, 0.38, 0.62), Vector2(96, 42), 14)
	UiStyle.tighten_button(_sort_button)
	_sort_button.name = "Sort"
	_sort_button.pressed.connect(cycle_sort)
	bag_header.add_child(_sort_button)
	var quick := UiStyle.make_button("Venta rápida", Color(0.95, 0.62, 0.3), Vector2(120, 42), 14)
	UiStyle.tighten_button(quick)
	quick.name = "QuickSell"
	quick.pressed.connect(open_quick_sell)
	quick.visible = _progression.story.is_unlocked(StoryFeatures.QUICK_SELL)
	bag_header.add_child(quick)
	_views = Control.new()
	_views.name = "BagViews"
	_views.custom_minimum_size = Vector2(0, 46)
	_views.mouse_filter = Control.MOUSE_FILTER_STOP
	_views.draw.connect(_draw_views)
	_views.gui_input.connect(_on_views_input)
	right.add_child(_views)
	# Filtros por ranura: si no caben en una fila (pantallas 16:9), bajan a la siguiente.
	var tools := HFlowContainer.new()
	_tools = tools
	tools.add_theme_constant_override("h_separation", 3)
	tools.add_theme_constant_override("v_separation", 5)
	right.add_child(tools)
	_all_filter = UiStyle.make_button("Todo", Color(0.4, 0.75, 1.0), Vector2(56, 44), 15)
	UiStyle.tighten_button(_all_filter)
	_all_filter.name = "Filter_all"
	_all_filter.pressed.connect(set_filter.bind(-1))
	tools.add_child(_all_filter)
	for slot: int in FILTER_SLOTS:
		var chip := ItemTile.new()
		chip.name = "Filter_%s" % GearSlot.key(slot)
		chip.slot = slot
		chip.custom_minimum_size = Vector2(37, 44)
		chip.silhouette_alpha = 0.8
		chip.tooltip_text = GearSlot.display_name(slot)
		chip.pressed.connect(set_filter.bind(slot))
		tools.add_child(chip)
		_filters[slot] = chip
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	_bag_scroll = scroll
	_materials_scroll = ScrollContainer.new()
	_materials_scroll.name = "Materials"
	_materials_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_materials_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_materials_scroll.visible = false
	right.add_child(_materials_scroll)
	_materials_box = VBoxContainer.new()
	_materials_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_materials_box.add_theme_constant_override("separation", 8)
	_materials_scroll.add_child(_materials_box)
	_bag_grid = GridContainer.new()
	_bag_grid.name = "Bag"
	_bag_grid.columns = BAG_COLUMNS
	_bag_grid.add_theme_constant_override("h_separation", 10)
	_bag_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(_bag_grid)
	# Tantas columnas como quepan en el ancho que quede.
	scroll.resized.connect(_fit_bag_columns)

	# Derecha: la pieza elegida, a toda la altura (nombre arriba, botones abajo).
	var side := VBoxContainer.new()
	side.name = "DetailColumn"
	side.custom_minimum_size.x = DETAIL_WIDTH
	side.add_theme_constant_override("separation", 10)
	add_child(side)
	wallet_bar = WalletBar.new()
	wallet_bar.name = "Wallet"
	wallet_bar.custom_minimum_size.y = 42
	side.add_child(wallet_bar)
	wallet_bar.show_materials = false
	wallet_bar.show_gems = false
	wallet_bar.setup(_progression.wallet)
	var detail := UiCard.new()
	detail.name = "Detail"
	detail.color = Color(0.19, 0.16, 0.31)
	detail.padding = 14
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(detail)
	var detail_column := VBoxContainer.new()
	detail_column.add_theme_constant_override("separation", 8)
	detail.add_child(detail_column)
	var detail_row := HBoxContainer.new()
	detail_row.add_theme_constant_override("separation", 12)
	detail_column.add_child(detail_row)
	_detail_tile = ItemTile.new()
	_detail_tile.custom_minimum_size = Vector2(96, 96)
	_detail_tile.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_detail_tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail_row.add_child(_detail_tile)
	_material_icon = Control.new()
	_material_icon.name = "MaterialIcon"
	_material_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_material_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_material_icon.draw.connect(func() -> void:
		if _selected_material:
			UiIcons.medallion(_material_icon, _selected_material.icon, _material_icon.size * 0.5, 34.0, _selected_material.color))
	_detail_tile.add_child(_material_icon)
	var title := VBoxContainer.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	title.add_theme_constant_override("separation", 2)
	detail_row.add_child(title)
	_detail_name = UiStyle.make_label("", 22, Color.WHITE, 7)
	_detail_name.name = "ItemName"
	_detail_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_child(_detail_name)
	_detail_kind = UiStyle.make_label("", 14, Color(0.78, 0.78, 0.9), 4)
	_detail_kind.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_child(_detail_kind)
	# Las estadísticas, en su propio desplazamiento por si la pieza trae muchas.
	var stats_scroll := ScrollContainer.new()
	stats_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stats_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_column.add_child(stats_scroll)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 6)
	stats_scroll.add_child(info)
	_detail_stats = RichTextLabel.new()
	_detail_stats.name = "ItemStats"
	_detail_stats.bbcode_enabled = true
	_detail_stats.fit_content = true
	_detail_stats.scroll_active = false
	_detail_stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_stats.add_theme_font_override("normal_font", UiStyle.font())
	_detail_stats.add_theme_font_size_override("normal_font_size", 17)
	_detail_stats.add_theme_color_override("font_outline_color", UiStyle.INK)
	_detail_stats.add_theme_constant_override("outline_size", 5)
	info.add_child(_detail_stats)
	_detail_note = UiStyle.make_label("", 13, Color(0.7, 0.72, 0.86), 4)
	_detail_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(_detail_note)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	detail_column.add_child(actions)
	_action = UiStyle.make_button("Equipar", UiStyle.GOLD, Vector2(0, 58), 21)
	_action.name = "Action"
	_action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_action.pressed.connect(_on_action)
	actions.add_child(_action)
	_lock = UiStyle.make_button("", Color(0.5, 0.46, 0.62), Vector2(58, 58), 17)
	_lock.name = "Lock"
	_lock.pressed.connect(toggle_lock)
	_lock.draw.connect(_draw_lock)
	actions.add_child(_lock)
	_sell = UiStyle.make_button("Vender", Color(0.5, 0.46, 0.62), Vector2(110, 58), 17)
	_sell.name = "Sell"
	_sell.pressed.connect(_on_sell)
	actions.add_child(_sell)
	# v1.0.1: con los márgenes normales, los tres botones ensanchaban el panel y lo sacaban
	# del marco (sobre todo con «¿Seguro? +160»).
	UiStyle.tighten_button(_action)
	UiStyle.tighten_button(_sell)


func _fit_bag_columns() -> void:
	var width := _bag_scroll.size.x - 12.0
	var columns := maxi(3, int((width + 10.0) / (BAG_TILE.x + 10.0)))
	if columns != _bag_grid.columns:
		_bag_grid.columns = columns
		_queue_refresh()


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
	var items: Array[GearItem] = []
	for item in inventory.bag:
		if filter_slot < 0 or item.slot() == filter_slot:
			items.append(item)
	match sort_mode:
		Sort.NEWEST:
			items.reverse()
		Sort.LEVEL:
			items.sort_custom(func(a: GearItem, b: GearItem) -> bool:
				if a.level != b.level:
					return a.level > b.level
				return a.quality > b.quality)
		_:
			items.sort_custom(func(a: GearItem, b: GearItem) -> bool:
				if a.quality != b.quality:
					return a.quality > b.quality
				if a.slot() != b.slot():
					return a.slot() < b.slot()
				return a.level > b.level)
	for item: GearItem in items:
		var tile := ItemTile.new()
		tile.name = "Bag_%s" % item.uid
		tile.item = item
		tile.custom_minimum_size = BAG_TILE
		tile.pressed.connect(select_bag_item.bind(item))
		_bag_grid.add_child(tile)
	for i in maxi(0, _bag_grid.columns * 2 - items.size()):
		var empty := ItemTile.new()
		empty.custom_minimum_size = BAG_TILE
		empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
		empty.modulate.a = 0.55
		_bag_grid.add_child(empty)
	_bag_title.text = "Mochila  %d" % inventory.bag.size() if filter_slot < 0 else "%s  %d de %d" % [GearSlot.display_name(filter_slot), items.size(), inventory.bag.size()]
	var gear_view := bag_view == BagView.GEAR
	_tools.visible = gear_view
	_bag_scroll.visible = gear_view
	_materials_scroll.visible = not gear_view
	_views.queue_redraw()
	if not gear_view:
		_bag_title.text = "Materiales  %d" % _material_count()
		_build_materials()
	_all_filter.modulate = Color.WHITE if filter_slot < 0 else Color(1, 1, 1, 0.55)
	for slot: int in _filters:
		(_filters[slot] as ItemTile).selected = filter_slot == slot
	_sort_button.text = "Orden: %s" % SORT_NAMES[sort_mode]
	_summary.text = _summary_text()
	var weapon := inventory.get_weapon()
	preview.set_gear(weapon.weapon if weapon else null, weapon.quality if weapon else 0, Wardrobe.outfit(inventory))
	if _selected and not inventory.owns(_selected):
		_select_slot_item(GearSlot.Slot.WEAPON)
	_refresh_detail()
	_refresh_selection()


func _material_count() -> int:
	var total := 0
	for material in MaterialCatalog.get_default().materials:
		total += _progression.wallet.material(material.id)
	return total


## Materiales por grupo (Mejora, Ascenso). Los que aún no tienes salen apagados.
func _build_materials() -> void:
	for child in _materials_box.get_children():
		_materials_box.remove_child(child)
		child.queue_free()
	var catalog := MaterialCatalog.get_default()
	for group: int in MaterialData.GROUP_NAMES:
		var grid := GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		for material in catalog.materials:
			if material.group == group:
				grid.add_child(_material_tile(material))
		if grid.get_child_count() == 0:
			grid.free()
			continue
		var hint := "Subir de nivel y afinar piezas" if group == MaterialData.Group.UPGRADE else "Subir de calidad y fabricar armas avanzadas"
		var header := HBoxContainer.new()
		header.add_theme_constant_override("separation", 10)
		header.add_child(UiStyle.make_label(MaterialData.GROUP_NAMES[group].to_upper(), 17, UiStyle.GOLD, 6))
		header.add_child(UiStyle.make_label(hint, 13, SAME, 4))
		_materials_box.add_child(header)
		_materials_box.add_child(grid)
	_refresh_materials_selection()


func _material_tile(material: MaterialData) -> Control:
	var tile := Control.new()
	tile.name = "Material_%s" % material.id
	tile.custom_minimum_size = MATERIAL_TILE
	tile.mouse_filter = Control.MOUSE_FILTER_STOP
	tile.set_meta(&"material", material)
	tile.gui_input.connect(func(event: InputEvent) -> void:
		if UiStyle.is_press(event):
			select_material(material))
	tile.draw.connect(func() -> void:
		var amount := _progression.wallet.material(material.id)
		var owned := amount > 0
		var selected := _selected_material == material
		var rect := Rect2(Vector2.ZERO, tile.size)
		tile.draw_style_box(UiStyle.box(Color(UiStyle.INK, 0.4), 14), Rect2(rect.position + Vector2(0, 3), rect.size))
		tile.draw_style_box(UiStyle.box(Color(0.24, 0.2, 0.36) if owned else Color(0.17, 0.15, 0.25), 14, UiStyle.GOLD if selected else UiStyle.INK, 4 if selected else 3), rect)
		UiIcons.medallion(tile, material.icon, Vector2(rect.size.x * 0.5, 40), 22.0, material.color if owned else Color(0.45, 0.43, 0.55), owned)
		UiStyle.text(tile, Vector2(0, 22), "×%d" % amount, 15, Color.WHITE if owned else SAME.darkened(0.3), HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - 8, 5)
		var name_width := rect.size.x - 8
		var name_size := 13 if UiStyle.font().get_string_size(material.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x <= name_width else 11
		UiStyle.text(tile, Vector2(4, rect.size.y - 10), material.display_name, name_size, Color(material.color).lightened(0.35) if owned else SAME.darkened(0.2), HORIZONTAL_ALIGNMENT_CENTER, name_width, 4))
	return tile


func _refresh_materials_selection() -> void:
	for tile in get_material_tiles():
		tile.queue_redraw()


## Control segmentado de las secciones de la mochila.
func _draw_views() -> void:
	var rect := Rect2(Vector2.ZERO, _views.size)
	var radius := int(rect.size.y * 0.5)
	_views.draw_style_box(UiStyle.box(Color(0.07, 0.05, 0.13), radius, UiStyle.INK, 3), rect)
	var width := rect.size.x / VIEW_TITLES.size()
	for view: BagView in VIEW_TITLES:
		var segment := Rect2(Vector2(width * view, 0), Vector2(width, rect.size.y)).grow(-4.0)
		var active := view == bag_view
		if active:
			UiStyle.card(_views, segment, Color(0.4, 0.75, 1.0), int(segment.size.y * 0.5), Color.TRANSPARENT, true)
		UiStyle.text(_views, Vector2(segment.position.x, segment.get_center().y + 7), VIEW_TITLES[view], 18, Color.WHITE if active else Color(0.7, 0.68, 0.82), HORIZONTAL_ALIGNMENT_CENTER, segment.size.x, 6 if active else 4)


func _on_views_input(event: InputEvent) -> void:
	if UiStyle.is_press(event):
		set_bag_view(clampi(int(event.position.x / (_views.size.x / VIEW_TITLES.size())), 0, VIEW_TITLES.size() - 1) as BagView)


func _refresh_selection() -> void:
	for slot: int in _slot_tiles:
		(_slot_tiles[slot] as ItemTile).selected = _selected_slot == slot
	for tile in get_bag_tiles():
		tile.selected = _selected_slot < 0 and tile.item != null and tile.item == _selected


## Detalle de un material: grupo, cantidad y para qué sirve. No se equipa ni se vende.
func _refresh_material_detail() -> void:
	_detail_tile.item = null
	_detail_tile.slot = -1
	_action.visible = false
	_sell.visible = false
	var material := _selected_material
	if material == null:
		_detail_name.text = "Materiales"
		_detail_name.add_theme_color_override("font_color", Color(0.8, 0.8, 0.9))
		_detail_kind.text = "Se guardan sin ocupar sitio en la mochila"
		_detail_stats.text = ""
		_detail_note.text = "Toca un material para ver para qué sirve. Bram los usa en la forja."
		return
	var amount := _progression.wallet.material(material.id)
	_detail_name.text = material.display_name
	_detail_name.add_theme_color_override("font_color", material.color.lightened(0.3))
	_detail_kind.text = "Material de %s" % material.group_name().to_lower()
	_detail_stats.text = "Tienes [color=#%s]%d[/color]" % [(UiStyle.GOLD if amount > 0 else SAME).to_html(false), amount]
	_detail_note.text = material.description


func _select_slot_item(slot: int) -> void:
	_selected_slot = slot
	_selected = _progression.inventory.get_equipped(slot)


func _refresh_detail() -> void:
	_detail_note.remove_theme_color_override("font_color")
	_material_icon.visible = bag_view == BagView.MATERIALS
	_material_icon.queue_redraw()
	if bag_view == BagView.MATERIALS:
		_refresh_material_detail()
		return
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
		_lock.visible = false
		return
	_detail_name.text = item.display_name()
	_detail_name.add_theme_color_override("font_color", item.color().lightened(0.25))
	var kind := GearSlot.display_name(item.slot())
	if item.weapon:
		kind = WeaponsTab.style_name(item.weapon.style) + (" avanzada" if item.weapon.advanced else "")
	_detail_kind.text = "%s · %s · Nv.\u00a0%d%s" % [kind, item.quality_name(), item.level, "  ·\u00a0Puesto" if _selected_slot >= 0 else ""]
	var saved_in := str(_progression.inventory.saved_uids().get(item.uid, ""))
	if item.locked:
		_detail_kind.text += "  ·\u00a0Con candado"
	if not saved_in.is_empty() and _selected_slot < 0:
		_detail_kind.text += "  ·\u00a0En tu set «%s»" % saved_in
	var current: GearItem = null if _selected_slot >= 0 else _progression.inventory.get_equipped(item.slot())
	_detail_stats.text = _stats_text(item, current)
	_detail_note.text = item.description()
	if item.locked:
		_detail_note.text = "Con candado: no se vende ni se gasta en la forja. " + _detail_note.text
	if item.weapon:
		var mastery := _progression.mastery
		var style := item.weapon.style
		var mastery_line := "Maestría %d%s" % [mastery.level(style), " (máx.)" if mastery.is_max_level(style) else " · %d %%" % roundi(mastery.get_progress(style) * 100.0)]
		if HeroOrigin.affinity(_progression.profile.get_look()) == style:
			mastery_line += " · afín a tu clase (+25 %)"
		_detail_note.text = mastery_line + ". Habilidades y versiones, en el Códice. " + _detail_note.text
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
	_sell.disabled = item.locked
	_lock.visible = true
	var lock_color := UiStyle.GOLD.darkened(0.1) if item.locked else Color(0.5, 0.46, 0.62)
	_lock.add_theme_stylebox_override("normal", UiStyle.button_box(lock_color))
	_lock.add_theme_stylebox_override("hover", UiStyle.button_box(lock_color.lightened(0.12)))
	_lock.queue_redraw()


## Estadísticas del objeto con la diferencia frente a lo puesto (▲ mejora, ▼ empeora).
func _stats_text(item: GearItem, current: GearItem) -> String:
	var lines: PackedStringArray = []
	if item.weapon:
		var damage := item.weapon_damage()
		var line := "Daño por golpe  [b]%d[/b]" % damage
		if current:
			line += "  " + _delta_text(damage - current.weapon_damage(), "%d")
		lines.append(line)
		lines.append("%.1f ataques/s · %s" % [item.weapon.attacks_per_second, WeaponScaling.describe(item.weapon.style)])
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
	if gear_set == null or not _progression.story.is_unlocked(StoryFeatures.SETS):
		return
	var count := int(_progression.inventory.set_counts().get(gear_set.id, 0))
	var header := "[color=#%s]◈ %s  %d/6[/color]" % [gear_set.color.to_html(false), gear_set.display_name, count]
	if not GearSet.counts(item):
		header += "[color=#%s]  (desde Épica)[/color]" % SAME.to_html(false)
	lines.append(header)
	for threshold in GearSet.THRESHOLDS:
		var lit := count >= threshold
		lines.append("[font_size=14][color=#%s]  %d piezas: %s[/color][/font_size]" % [(gear_set.color.lightened(0.3) if lit else SAME.darkened(0.2)).to_html(false), threshold, gear_set.describe_bonus(threshold)])
	if gear_set.effect:
		# El efecto de 6 piezas: encendido sólo si está activo de verdad (las seis y su arma).
		var active := false
		var tier := WeaponQuality.Grade.EPIC
		for entry: Dictionary in _progression.inventory.set_effects():
			if entry["passive"] == gear_set.effect:
				active = true
				tier = WeaponQuality.Grade.EPIC + int(entry["tier"])
		lines.append("[font_size=14][color=#%s]  ✦ %s[/color][/font_size]" % [(gear_set.color.lightened(0.3) if active else SAME.darkened(0.2)).to_html(false), gear_set.describe_effect(tier)])
	var source := SetRewards.source_text(item.id)
	if not source.is_empty():
		lines.append("[font_size=13][color=#%s]  Sale de: %s. Se asciende con %s.[/color][/font_size]" % [SAME.to_html(false), source, WeeklyBoss.essence_plural(gear_set.region)])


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


## El candado del botón: cerrado y oscuro si está puesto; abierto y claro si no.
func _draw_lock() -> void:
	var on := _selected != null and _selected.locked
	var center := _lock.size * 0.5 + Vector2(0, 3)
	var color := UiStyle.INK if on else Color(1, 1, 1, 0.8)
	if on:
		UiIcons.padlock(_lock, center, 10.0, color)
	else:
		# Abierto: el arco, levantado y girado hacia un lado.
		_lock.draw_arc(center + Vector2(5.5, -8.5), 5.5, PI, TAU, 12, color, 2.6)
		_lock.draw_line(center + Vector2(0, -8.5), center + Vector2(0, -3.0), color, 2.6)
		_lock.draw_rect(Rect2(center + Vector2(-8.5, -3.0), Vector2(17, 13)), color)
		_lock.draw_circle(center + Vector2(0, 3.0), 2.0, UiStyle.INK)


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
