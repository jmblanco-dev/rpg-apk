class_name CharacterSheet
extends Control
## Ficha del héroe: marco, cabecera y pestañas («Héroe», «Equipo», «Talentos» y «Sets»).
## Pausa el juego mientras está abierta. El contenido de cada pestaña vive en
## HeroTab, EquipmentTab y TalentsTab; ninguna calcula nada: leen y llaman a
## CharacterProgression. Las armas, su maestría y sus habilidades están en el Códice.

signal closed

enum Tab { HERO, EQUIPMENT, TALENTS, SETS }

const TAB_TITLES := {Tab.HERO: "Héroe", Tab.EQUIPMENT: "Equipo", Tab.TALENTS: "Talentos", Tab.SETS: "Sets"}
## Icono de cada pestaña (UiIcons, v0.71.0).
const TAB_ICONS := {Tab.HERO: &"helm", Tab.EQUIPMENT: &"bag", Tab.TALENTS: &"star", Tab.SETS: &"bookmark"}

var hero_tab: HeroTab
var talents_tab: TalentsTab
var equipment_tab: EquipmentTab
var sets_tab: SetsTab

var _progression: CharacterProgression
var _tab: Tab = Tab.HERO
var _tabs: Control
var _pill: Control
var _level_label: Label


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP


func open(progression: CharacterProgression, tab: Tab = Tab.HERO) -> void:
	Sfx.play(Sfx.UI_OPEN)
	_progression = progression
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().paused = true
	_build()
	_progression.changed.connect(_refresh_header)
	show_tab(tab)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.15)


func close() -> void:
	Sfx.play(Sfx.UI_CLOSE)
	get_tree().paused = false
	closed.emit()
	queue_free()


## ¿La historia ya abrió esta pestaña? (Equipo: con el primer botín.)
static func is_tab_open(progression: CharacterProgression, tab: Tab) -> bool:
	return tab != Tab.EQUIPMENT or progression.story.is_unlocked(StoryFeatures.EQUIPMENT)


func show_tab(tab: Tab) -> void:
	if not is_tab_open(_progression, tab):
		Sfx.play(Sfx.SKILL_FAIL)
		return
	_tab = tab
	hero_tab.visible = tab == Tab.HERO
	talents_tab.visible = tab == Tab.TALENTS
	equipment_tab.visible = tab == Tab.EQUIPMENT
	sets_tab.visible = tab == Tab.SETS
	if tab == Tab.TALENTS:
		talents_tab.show_overview()
	_refresh_header()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(InputSetup.CHARACTER):
		get_viewport().set_input_as_handled()
		if _tab == Tab.TALENTS and talents_tab.is_in_branch():
			talents_tab.show_overview()
		else:
			close()


func _refresh_header() -> void:
	_tabs.queue_redraw()
	_pill.queue_redraw()
	_level_label.text = "Nivel %d" % _progression.profile.level


func _tab_has_points(tab: Tab) -> bool:
	if tab == Tab.HERO:
		return _progression.is_feature_unlocked(StoryFeatures.ATTRIBUTES) and _progression.attributes.points_available() > 0
	if tab == Tab.EQUIPMENT or tab == Tab.SETS:
		return false
	return _progression.is_feature_unlocked(&"talents") and _progression.talents.points_available() > 0


# --- Construcción ---------------------------------------------------------------------

func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.03, 0.02, 0.08, 0.78)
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
	frame.color = Color(0.13, 0.11, 0.22)
	frame.radius = 28
	frame.ornate = true
	frame.padding = 18
	margin.add_child(frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	frame.add_child(column)

	# Cabecera: nombre y nivel · pestañas · puntos · cerrar.
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	column.add_child(header)
	var identity := VBoxContainer.new()
	identity.custom_minimum_size.x = 200
	identity.add_theme_constant_override("separation", -4)
	header.add_child(identity)
	identity.add_child(UiStyle.make_label(_progression.profile.display_name, 26, Color.WHITE, 9))
	_level_label = UiStyle.make_label("", 15, UiStyle.GOLD, 5)
	identity.add_child(_level_label)

	var tabs_holder := CenterContainer.new()
	tabs_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(tabs_holder)
	_tabs = Control.new()
	_tabs.custom_minimum_size = Vector2(620, 54)
	_tabs.mouse_filter = Control.MOUSE_FILTER_STOP
	_tabs.draw.connect(_draw_tabs)
	_tabs.gui_input.connect(_on_tabs_input)
	tabs_holder.add_child(_tabs)

	_pill = Control.new()
	_pill.custom_minimum_size = Vector2(236, 50)
	_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pill.draw.connect(_draw_pill)
	header.add_child(_pill)
	var close_button := UiStyle.make_button("✕", Color(0.86, 0.33, 0.38), Vector2(58, 54), 24)
	UiStyle.tighten_button(close_button)
	close_button.pressed.connect(close)
	header.add_child(close_button)

	var body := Control.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)
	hero_tab = HeroTab.new()
	talents_tab = TalentsTab.new()
	equipment_tab = EquipmentTab.new()
	sets_tab = SetsTab.new()
	for tab: Control in [hero_tab, talents_tab, equipment_tab, sets_tab]:
		tab.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		body.add_child(tab)
	hero_tab.setup(_progression)
	talents_tab.setup(_progression)
	equipment_tab.setup(_progression)
	sets_tab.setup(_progression)


## Control segmentado: pista oscura y segmento activo dorado.
func _draw_tabs() -> void:
	var rect := Rect2(Vector2.ZERO, _tabs.size)
	var radius := int(rect.size.y * 0.5)
	_tabs.draw_style_box(UiStyle.box(Color(UiStyle.INK, 0.4), radius), Rect2(rect.position + Vector2(0, 3), rect.size))
	_tabs.draw_style_box(UiStyle.box(Color(0.07, 0.05, 0.13), radius, UiStyle.INK, 3), rect)
	var width := rect.size.x / TAB_TITLES.size()
	for tab: Tab in TAB_TITLES:
		var segment := Rect2(Vector2(width * tab, 0), Vector2(width, rect.size.y)).grow(-5.0)
		var active := tab == _tab
		if active:
			UiStyle.card(_tabs, segment, UiStyle.GOLD, int(segment.size.y * 0.5), Color.TRANSPARENT, true)
		var open := is_tab_open(_progression, tab)
		# Icono + nombre, centrados juntos en el segmento.
		var title: String = TAB_TITLES[tab]
		var text_width := UiStyle.font().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
		var left := segment.get_center().x - (text_width + 30.0) * 0.5
		var tint := Color.WHITE if active else (Color(0.7, 0.68, 0.82) if open else Color(0.42, 0.4, 0.52))
		if open:
			UiIcons.draw(_tabs, TAB_ICONS[tab], Vector2(left + 10.0, segment.get_center().y), 10.0, UiStyle.GOLD.lightened(0.4) if active else Color(0.62, 0.58, 0.76))
		else:
			UiIcons.padlock(_tabs, Vector2(left + 10.0, segment.get_center().y), 9.0, Color(0.55, 0.52, 0.66))
		UiStyle.text(_tabs, Vector2(left + 30.0, segment.get_center().y + 8), title, 21, tint, HORIZONTAL_ALIGNMENT_LEFT, -1, 7 if active else 5)
		if _tab_has_points(tab):
			var dot := Vector2(segment.end.x - 14, segment.position.y + 12)
			_tabs.draw_circle(dot, 8, UiStyle.INK)
			_tabs.draw_circle(dot, 5.5, Color(1.0, 0.32, 0.3))


## Rectángulo en pantalla de una pestaña (para las guías, que la resaltan).
func tab_rect(tab: Tab) -> Rect2:
	var width := _tabs.size.x / TAB_TITLES.size()
	return Rect2(_tabs.global_position + Vector2(width * tab, 0), Vector2(width, _tabs.size.y))


func current_tab() -> Tab:
	return _tab


func _on_tabs_input(event: InputEvent) -> void:
	var tapped: bool = UiStyle.is_press(event)
	if tapped:
		var index := clampi(int(event.position.x / (_tabs.size.x / TAB_TITLES.size())), 0, TAB_TITLES.size() - 1)
		show_tab(index as Tab)


func _draw_pill() -> void:
	var rect := Rect2(Vector2(0, 2), _pill.size - Vector2(0, 6))
	if _tab == Tab.EQUIPMENT:
		# v1.0: las gemas (el oro ya sale en la fila de la mochila, junto a la venta).
		UiStyle.counter_pill(_pill, rect, &"gem", "Gemas", _progression.wallet.gems(), ChestScreen.GEM_COLOR)
	elif _tab == Tab.SETS:
		UiStyle.counter_pill(_pill, rect, &"rune", "Sets guardados", _progression.sets.count(), Color(0.45, 0.75, 1.0))
	elif _tab == Tab.HERO:
		UiStyle.counter_pill(_pill, rect, &"burst", "Puntos de atributo", _progression.attributes.points_available(), UiStyle.GOLD)
	else:
		UiStyle.counter_pill(_pill, rect, &"rune", "Puntos de talento", _progression.talents.points_available(), Color(0.74, 0.5, 1.0))
