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
var _identity: Control
## Dónde está el pulgar de las pestañas, en segmentos: se desliza hasta la elegida.
var _thumb_at := 0.0
var _thumb_tween: Tween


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
	var slide := _tabs.is_visible_in_tree() and _tab != tab and modulate.a >= 1.0
	_tab = tab
	if _thumb_tween:
		_thumb_tween.kill()
	if slide:
		_thumb_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_thumb_tween.tween_method(func(value: float) -> void:
			_thumb_at = value
			_tabs.queue_redraw(), _thumb_at, float(tab), 0.18)
	else:
		_thumb_at = float(tab)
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
	_identity.queue_redraw()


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
	SafeAreaFrame.pad(margin, 30, 14)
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
	_identity = Control.new()
	_identity.custom_minimum_size = Vector2(210, 58)
	_identity.draw.connect(_draw_identity)
	header.add_child(_identity)

	var tabs_holder := CenterContainer.new()
	tabs_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(tabs_holder)
	_tabs = Control.new()
	_tabs.custom_minimum_size = Vector2(640, 58)
	_tabs.mouse_filter = Control.MOUSE_FILTER_STOP
	_tabs.draw.connect(_draw_tabs)
	_tabs.gui_input.connect(_on_tabs_input)
	tabs_holder.add_child(_tabs)

	_pill = Control.new()
	_pill.custom_minimum_size = Vector2(226, 50)
	_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pill.draw.connect(_draw_pill)
	header.add_child(_pill)
	var close_button := Button.new()
	close_button.flat = true
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.custom_minimum_size = Vector2(58, 58)
	close_button.draw.connect(func() -> void:
		var center := close_button.size * 0.5 - Vector2(0, 3)
		var down := 1.0 if close_button.button_pressed else 0.0
		UiStyle.round_button(close_button, center, 22.0, Color(0.92, 0.36, 0.42), down)
		var at := center + Vector2(0, 6.0 * down - 2.0)
		for side: float in [-1.0, 1.0]:
			UiStyle.icon_line(close_button, PackedVector2Array([at + Vector2(-8, -8 * side), at + Vector2(8, 8 * side)]), Color.WHITE, 4.5))
	close_button.button_down.connect(close_button.queue_redraw)
	close_button.pressed.connect(close)
	header.add_child(close_button)

	# Filo bajo la cabecera: la separa del contenido sin otra caja.
	var rule := Control.new()
	rule.custom_minimum_size.y = 3
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.draw.connect(func() -> void:
		var half := rule.size.x * 0.5
		for i in 12:
			var t := i / 12.0
			var alpha := 0.55 * (1.0 - t) * (1.0 - t)
			rule.draw_rect(Rect2(half + half * t, 1, half / 12.0 + 1.0, 1.5), Color(UiStyle.GOLD, alpha))
			rule.draw_rect(Rect2(half - half * t - half / 12.0, 1, half / 12.0 + 1.0, 1.5), Color(UiStyle.GOLD, alpha)))
	column.add_child(rule)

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


## Medallón de nivel con el aro de experiencia, nombre y cuánto falta para subir.
func _draw_identity() -> void:
	var experience := _progression.experience
	var center := Vector2(29, _identity.size.y * 0.5)
	_identity.draw_circle(center + Vector2(0, 3), 28.0, Color(UiStyle.INK, 0.45))
	_identity.draw_circle(center, 28.0, UiStyle.INK)
	_identity.draw_circle(center, 24.5, Color(0.2, 0.16, 0.34))
	_identity.draw_arc(center, 24.5, 0.0, TAU, 40, Color(0.09, 0.07, 0.16), 5.0, true)
	var ratio := 1.0 if experience.is_max_level() else experience.get_progress()
	if ratio > 0.005:
		_identity.draw_arc(center, 24.5, -PI * 0.5, -PI * 0.5 + TAU * ratio, 40, UiStyle.GOLD, 5.0, true)
	UiStyle.text(_identity, center + Vector2(-30, 8), str(_progression.profile.level), 22, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 60, 7)
	var room := _identity.size.x - 66.0
	UiStyle.text_fit(_identity, Vector2(66, 25), _progression.profile.display_name, 24, 16, room, Color.WHITE, 8)
	var detail := "Nivel máximo" if experience.is_max_level() else "Nivel %d · %d %%" % [_progression.profile.level, roundi(ratio * 100.0)]
	UiStyle.text(_identity, Vector2(66, 46), detail, 14, UiStyle.GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, 5)


## Pestañas: control segmentado con un pulgar dorado que se desliza hasta la elegida. La
## elegida va con el texto oscuro grabado; las demás, en lavanda; la cerrada, con candado.
func _draw_tabs() -> void:
	var rect := Rect2(Vector2.ZERO, _tabs.size)
	var count := TAB_TITLES.size()
	UiStyle.segmented(_tabs, rect, count, _thumb_at, UiStyle.GOLD)
	for tab: Tab in TAB_TITLES:
		var segment := UiStyle.segment_rect(rect, count, tab)
		var middle := segment.get_center()
		var active := tab == _tab
		var open := is_tab_open(_progression, tab)
		# Icono + nombre, centrados juntos en el segmento.
		var title: String = TAB_TITLES[tab]
		var left := middle.x - (UiStyle.text_width(title, 21) + 32.0) * 0.5
		if not open:
			UiIcons.padlock(_tabs, Vector2(left + 10.0, middle.y), 9.0, Color(0.5, 0.47, 0.62))
			UiStyle.text(_tabs, Vector2(left + 32.0, middle.y + 8), title, 21, Color(0.44, 0.42, 0.55), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
		elif active:
			UiIcons.draw(_tabs, TAB_ICONS[tab], Vector2(left + 10.0, middle.y), 11.0, UiStyle.ON_LIGHT)
			UiStyle.text_on_light(_tabs, Vector2(left + 32.0, middle.y + 8), title, 21)
		else:
			UiIcons.draw(_tabs, TAB_ICONS[tab], Vector2(left + 10.0, middle.y), 10.0, Color(0.66, 0.62, 0.84))
			UiStyle.text(_tabs, Vector2(left + 32.0, middle.y + 8), title, 21, Color(0.8, 0.78, 0.92), HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
		# Separador fino entre dos pestañas sin elegir.
		if tab > 0 and not active and tab - 1 != _tab:
			_tabs.draw_rect(Rect2(segment.position.x - 1.0, rect.size.y * 0.3, 2.0, rect.size.y * 0.4), Color(1, 1, 1, 0.08))
		if _tab_has_points(tab):
			var dot := Vector2(segment.end.x - 18, segment.position.y + 13)
			_tabs.draw_circle(dot, 8.5, UiStyle.INK)
			_tabs.draw_circle(dot, 6.0, Color(1.0, 0.34, 0.32))
			_tabs.draw_circle(dot - Vector2(1.5, 1.8), 2.0, Color(1, 1, 1, 0.75))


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
