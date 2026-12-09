class_name Hud
extends CanvasLayer
## Interfaz de juego. Conecta los controles con el jugador y muestra
## avisos (subida de nivel, ayuda inicial, derrota).

signal restart_requested

@onready var enemy_bars: EnemyBarsOverlay = $EnemyBars
@onready var status_panel: StatusPanel = $StatusPanel
@onready var joystick: TouchJoystick = $Joystick
@onready var attack_button: AttackButton = $AttackButton
@onready var dodge_button: DodgeButton = $DodgeButton
@onready var skill_button: SkillButton = $SkillButton
@onready var main_skill_button: SkillButton = $MainSkillButton

var _player: Player
var _vignette: TextureRect
var _toast: Label
var _counter: Label
var _counter_pill: Control
var _perf: PerfMonitor
var _pill_pressed := false
var _pill_serial := 0
var _game_over: Control
var _kills: int = 0
## Por ranura: ¿estaba en enfriamiento el frame anterior? (para el destello de "lista").
var _skill_was_cooling: Array[bool] = [false, false]


func _ready() -> void:
	_build_vignette()
	_build_labels()


func bind(player: Player, camera: Camera3D) -> void:
	_player = player
	enemy_bars.camera = camera
	enemy_bars.combat = player.combat
	status_panel.bind(player)
	dodge_button.pressed.connect(player.request_dodge)
	player.dodge.dodge_failed.connect(dodge_button.flash_denied)
	dodge_button.anchor = attack_button
	skill_button.anchor = attack_button
	main_skill_button.anchor = attack_button
	attack_button.pressed.connect(player.set_attack_pressed.bind(true))
	attack_button.released.connect(player.set_attack_pressed.bind(false))
	skill_button.pressed.connect(player.request_skill.bind(PlayerSkill.Slot.SECONDARY))
	main_skill_button.pressed.connect(player.request_skill.bind(PlayerSkill.Slot.MAIN))
	player.skills.skill_failed.connect(_on_skill_failed)
	player.health.damaged.connect(_on_player_damaged)
	player.progression.leveled_up.connect(_on_hero_leveled_up)
	_build_profile_button()
	player.died.connect(_on_player_died)
	var hint := "Joystick para moverte\nBotón grande para atacar" if OS.has_feature("mobile") else "WASD mover · J atacar · ESPACIO rodar\nE secundaria · Q principal · C ficha"
	show_toast(hint, Color(1, 1, 1), 3.5)


## Abre la ficha del héroe (pausa el juego). No hace nada si ya hay algo en pausa.
func open_character_sheet(tab: CharacterSheet.Tab = CharacterSheet.Tab.HERO) -> CharacterSheet:
	if _player == null or _player.health.is_dead or get_tree().paused:
		return null
	var sheet := CharacterSheet.new()
	add_child(sheet)
	sheet.open(_player.progression, tab)
	return sheet


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(InputSetup.CHARACTER) and not event.is_echo():
		get_viewport().set_input_as_handled()
		open_character_sheet()


func show_update(info: UpdateChecker.ReleaseInfo) -> void:
	if _player and _player.health.is_dead:
		return
	var dialog := UpdateDialog.new()
	add_child(dialog)
	dialog.open(info)


func register_kill() -> void:
	_kills += 1
	_counter.text = str(_kills)
	var tween := _counter.create_tween()
	_counter.scale = Vector2(1.3, 1.3)
	tween.tween_property(_counter, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(_delta: float) -> void:
	if _player:
		var weapon := _player.equipment.get_weapon_data()
		if weapon:
			attack_button.style = weapon.style
			attack_button.color = WeaponsTab.STYLE_COLORS.get(weapon.style, attack_button.color)
		dodge_button.cooldown_ratio = _player.dodge.get_cooldown_ratio()
		dodge_button.has_stamina = _player.stamina >= _player.dodge.get_stamina_cost()
		_update_skill_button(skill_button, PlayerSkill.Slot.SECONDARY)
		_update_skill_button(main_skill_button, PlayerSkill.Slot.MAIN)


func _update_skill_button(button: SkillButton, slot: PlayerSkill.Slot) -> void:
	var skills := _player.skills
	var skill := skills.get_skill(slot)
	button.skill = skill
	if skill == null:
		return
	button.cooldown_ratio = skills.get_cooldown_ratio(slot)
	button.cooldown_left = skills.get_cooldown_left(slot)
	button.energy_cost = skill.get_energy_cost(_player.stats)
	button.can_afford = skills.has_energy_for_skill(slot) and _player.stamina >= skill.stamina_cost
	var cooling := skills.get_cooldown_left(slot) > 0.0
	if _skill_was_cooling[slot] and not cooling:
		button.flash_ready()
	_skill_was_cooling[slot] = cooling


func _on_skill_failed(reason: String, slot: PlayerSkill.Slot) -> void:
	(main_skill_button if slot == PlayerSkill.Slot.MAIN else skill_button).flash_denied()
	if reason in ["Sin energía", "Sin objetivo"]:
		show_toast(reason, UiStyle.ENERGY, 0.6)


# --- Avisos -----------------------------------------------------------------------

func show_toast(text: String, color: Color, duration: float = 1.6) -> void:
	_toast.text = text
	_toast.modulate = Color(color, 0.0)
	_toast.pivot_offset = _toast.size * 0.5
	_toast.scale = Vector2(0.7, 0.7)
	var tween := _toast.create_tween()
	tween.set_parallel(true)
	tween.tween_property(_toast, "modulate:a", 1.0, 0.15)
	tween.tween_property(_toast, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.chain().tween_interval(duration)
	tween.chain().tween_property(_toast, "modulate:a", 0.0, 0.4)


func _on_hero_leveled_up(level: int, rewards: LevelRewards) -> void:
	var text := "¡NIVEL %d!" % level
	var gains: PackedStringArray = []
	if rewards.attribute_points > 0:
		gains.append("+%d atributos" % rewards.attribute_points)
	if &"talents" in rewards.unlocked:
		gains.append("¡talentos desbloqueados!")
	elif rewards.talent_points > 0:
		gains.append("+%d talento%s" % [rewards.talent_points, "" if rewards.talent_points == 1 else "s"])
	if not gains.is_empty():
		text += "\n" + "  ·  ".join(gains)
	show_toast(text, Color(1.0, 0.82, 0.3), 2.0)


## Zona táctil sobre la insignia de nivel: abre la ficha.
func _build_profile_button() -> void:
	var button := Control.new()
	button.name = "ProfileButton"
	button.position = status_panel.origin - Vector2(12, 12)
	button.size = Vector2(104, 104)
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.gui_input.connect(_on_profile_input)
	add_child(button)


func _on_profile_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventScreenTouch and event.pressed):
		open_character_sheet()


func _on_pill_input(event: InputEvent) -> void:
	var pressed: bool
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pressed = event.pressed
	elif event is InputEventScreenTouch:
		pressed = event.pressed
	else:
		return
	if pressed == _pill_pressed:
		return
	_pill_pressed = pressed
	_pill_serial += 1
	if not pressed:
		return
	var serial := _pill_serial
	await get_tree().create_timer(0.7, true, false, true).timeout
	if _pill_pressed and serial == _pill_serial:
		_perf.toggle()
		show_toast("Rendimiento: %s" % ("visible" if PerfMonitor.enabled else "oculto"), Color(0.7, 0.9, 1.0), 1.0)


func _on_player_damaged(_amount: int, _source: Vector3) -> void:
	_vignette.modulate.a = 0.85
	var tween := _vignette.create_tween()
	tween.tween_property(_vignette, "modulate:a", 0.0, 0.5)


func _on_player_died() -> void:
	joystick.visible = false
	dodge_button.visible = false
	attack_button.visible = false
	skill_button.visible = false
	main_skill_button.visible = false
	await get_tree().create_timer(1.0).timeout
	_build_game_over()


func _draw_counter_pill() -> void:
	var rect := Rect2(Vector2.ZERO, _counter_pill.size)
	var radius := int(rect.size.y * 0.5)
	_counter_pill.draw_style_box(UiStyle.box(Color(UiStyle.INK, 0.35), radius), Rect2(rect.position + Vector2(0, 4), rect.size))
	_counter_pill.draw_style_box(UiStyle.box(UiStyle.PANEL, radius, UiStyle.INK, 3), rect)
	# Icono: slime verde con brillo y ojos.
	var center := Vector2(rect.position.x + radius - 2.0, rect.get_center().y)
	var r := radius + 2.0
	_counter_pill.draw_circle(center, r, UiStyle.INK)
	_counter_pill.draw_circle(center, r - 3.5, Color(0.3, 0.72, 0.36))
	_counter_pill.draw_circle(center - Vector2(0, 2), r - 6.0, Color(0.45, 0.9, 0.45))
	_counter_pill.draw_circle(center + Vector2(-7, -8), 3.5, Color(1, 1, 1, 0.85))
	for side in [-1.0, 1.0]:
		_counter_pill.draw_circle(center + Vector2(6.0 * side, 1), 3.2, UiStyle.INK)


# --- Construcción --------------------------------------------------------------

func _build_vignette() -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.85, 0.05, 0.05, 0.0))
	gradient.set_color(1, Color(0.85, 0.05, 0.05, 0.7))
	gradient.add_point(0.55, Color(0.85, 0.05, 0.05, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.05, 1.05)
	texture.width = 256
	texture.height = 256
	_vignette = TextureRect.new()
	_vignette.texture = texture
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.modulate.a = 0.0
	add_child(_vignette)
	move_child(_vignette, 0)
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)


func _make_label(font_size: int, outline: int) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", UiStyle.font())
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_constant_override("outline_size", outline)
	label.add_theme_color_override("font_outline_color", UiStyle.INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label


func _build_labels() -> void:
	_toast = _make_label(42, 16)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_left = -400
	_toast.offset_right = 400
	_toast.offset_top = 110
	_toast.offset_bottom = 230
	_toast.modulate.a = 0.0

	# Contador de bajas: píldora oscura con icono de slime (como los
	# contadores de recursos de los juegos móviles).
	_counter_pill = Control.new()
	_counter_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_counter_pill.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_counter_pill.offset_left = -196
	_counter_pill.offset_right = -28
	_counter_pill.offset_top = 26
	_counter_pill.offset_bottom = 70
	_counter_pill.draw.connect(_draw_counter_pill)
	add_child(_counter_pill)
	_counter = _make_label(28, 10)
	_counter.text = "0"
	_counter.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_counter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_counter.offset_left = -170
	_counter.offset_right = -46
	_counter.offset_top = 26
	_counter.offset_bottom = 70
	_counter.pivot_offset = Vector2(124, 22)

	# Pulsación larga en el contador: panel de rendimiento (para probar en el móvil).
	_counter_pill.mouse_filter = Control.MOUSE_FILTER_STOP
	_counter_pill.gui_input.connect(_on_pill_input)
	_perf = PerfMonitor.new()
	add_child(_perf)


func _build_game_over() -> void:
	_game_over = Control.new()
	_game_over.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_game_over)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.08, 0.0)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game_over.add_child(dim)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game_over.add_child(box)
	var title := Label.new()
	title.text = "HAS CAÍDO"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", UiStyle.font())
	title.add_theme_font_size_override("font_size", 72)
	title.add_theme_constant_override("outline_size", 24)
	title.add_theme_color_override("font_color", Color(1.0, 0.42, 0.38))
	title.add_theme_color_override("font_outline_color", UiStyle.INK)
	box.add_child(title)
	var summary := Label.new()
	summary.text = "Nivel %d  ·  %d slimes derrotados" % [_player.level.level, _kills]
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.add_theme_font_override("font", UiStyle.font())
	summary.add_theme_font_size_override("font_size", 24)
	summary.add_theme_constant_override("outline_size", 9)
	summary.add_theme_color_override("font_outline_color", UiStyle.INK)
	box.add_child(summary)
	var button := Button.new()
	button.text = "Reintentar"
	button.custom_minimum_size = Vector2(280, 84)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_override("font", UiStyle.font())
	button.add_theme_font_size_override("font_size", 32)
	button.add_theme_constant_override("outline_size", 10)
	button.add_theme_color_override("font_outline_color", UiStyle.INK)
	var normal := UiStyle.button_box(Color(1.0, 0.74, 0.2))
	var hover := UiStyle.button_box(Color(1.0, 0.82, 0.38))
	var pressed := UiStyle.button_box(Color(0.95, 0.66, 0.16))
	pressed.border_width_bottom = 4
	pressed.content_margin_top = 15
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(state, Color.WHITE)
	button.pressed.connect(func() -> void: restart_requested.emit())
	box.add_child(button)
	box.modulate.a = 0.0
	var tween := _game_over.create_tween()
	tween.set_parallel(true)
	tween.tween_property(dim, "color:a", 0.65, 0.5)
	tween.tween_property(box, "modulate:a", 1.0, 0.5)
