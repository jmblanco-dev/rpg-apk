class_name HeroPanel
extends Control
## Esquina superior izquierda: retrato, nombre, nivel y experiencia.
## Tocarlo abre la ficha (señal `pressed`). Sólo lee la progresión: no calcula nada.

signal pressed

const PANEL_SIZE := Vector2(360, 108)
const PORTRAIT_CENTER := Vector2(50, 50)
const PORTRAIT_RADIUS := 42.0
const XP_BAR := Rect2(112, 58, 224, 12)

var _player: Player
var _portrait: HeroPortrait
var _xp_shown: float = 0.0
var _xp_target: float = 0.0
var _level_pop: float = 0.0
var _xp_glow: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	size = PANEL_SIZE
	custom_minimum_size = PANEL_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(false)


func bind(player: Player) -> void:
	_player = player
	_portrait = HeroPortrait.new()
	add_child(_portrait)
	_portrait.rendered.connect(queue_redraw)
	_portrait.show_hero(HeroAppearance.for_profile(player.progression.profile), player.equipment.get_weapon_data())
	player.level.xp_changed.connect(_on_xp_changed)
	player.progression.leveled_up.connect(_on_leveled_up)
	player.progression.changed.connect(queue_redraw)
	_xp_target = player.level.get_progress()
	_xp_shown = _xp_target
	queue_redraw()


## Animación de subida de nivel (la llama también el HUD tras el aviso).
func play_level_up() -> void:
	_level_pop = 1.0
	_xp_glow = 1.0
	set_process(true)


func _on_xp_changed(_xp: int, _next: int) -> void:
	_xp_target = _player.level.get_progress()
	_xp_glow = maxf(_xp_glow, 0.6)
	set_process(true)


func _on_leveled_up(_level: int, _rewards: LevelRewards) -> void:
	# La barra se vacía y vuelve a llenarse con lo que sobra.
	_xp_shown = 0.0
	_xp_target = _player.level.get_progress()
	play_level_up()


func _process(delta: float) -> void:
	_xp_shown = move_toward(_xp_shown, _xp_target, delta * maxf(0.4, absf(_xp_target - _xp_shown) * 4.0))
	_level_pop = maxf(0.0, _level_pop - delta * 1.4)
	_xp_glow = maxf(0.0, _xp_glow - delta * 1.8)
	queue_redraw()
	if is_equal_approx(_xp_shown, _xp_target) and _level_pop <= 0.0 and _xp_glow <= 0.0:
		set_process(false)


func _gui_input(event: InputEvent) -> void:
	var tap: bool = (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
		or (event is InputEventScreenTouch and event.pressed)
	if tap:
		accept_event()
		pressed.emit()


func _draw() -> void:
	if _player == null:
		return
	var progression := _player.progression
	# Placa del nombre, detrás del retrato.
	HudArt.plate(self, Rect2(PORTRAIT_CENTER.x, 16, PANEL_SIZE.x - PORTRAIT_CENTER.x, 68), 16, 1.0)
	var name_text := progression.profile.display_name
	UiStyle.text(self, Vector2(112, 47), name_text, 22, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 150, 7)
	# Experiencia: barra fina con números.
	var xp_color := UiStyle.XP.lerp(Color.WHITE, _xp_glow * 0.5)
	UiStyle.bar(self, XP_BAR, xp_color, _xp_shown, -1.0, Color.WHITE, 2.5)
	var xp_label := "MÁX" if progression.experience.is_max_level() else "%d / %d" % [_player.level.xp, _player.level.xp_to_next()]
	UiStyle.text(self, Vector2(XP_BAR.position.x, 47), xp_label, 14, Color(0.86, 0.82, 1.0), HORIZONTAL_ALIGNMENT_RIGHT, XP_BAR.size.x, 5)

	# Retrato con aro dorado.
	var pop := 1.0 + 0.12 * sin(_level_pop * PI)
	var r := PORTRAIT_RADIUS * pop
	draw_circle(PORTRAIT_CENTER, r, Color(0.22, 0.18, 0.34))
	draw_circle(PORTRAIT_CENTER + Vector2(0, r * 0.35), r * 0.9, Color(0.3, 0.25, 0.45))
	if _portrait:
		HudArt.circle_texture(self, _portrait.get_texture(), PORTRAIT_CENTER, r - 3.0, Rect2(0.08, 0.02, 0.84, 0.84))
	HudArt.gold_ring(self, PORTRAIT_CENTER, r, 7.0)
	if _level_pop > 0.0:
		draw_arc(PORTRAIT_CENTER, r + 8.0 + 26.0 * (1.0 - _level_pop), 0.0, TAU, 48, Color(UiStyle.GOLD, _level_pop), 6.0, true)

	# Nivel: escudete bajo el retrato.
	var badge := Rect2(PORTRAIT_CENTER.x - 30, PORTRAIT_CENTER.y + r - 12, 60, 28)
	draw_style_box(UiStyle.box(Color(UiStyle.INK, 0.4), 14), Rect2(badge.position + Vector2(0, 3), badge.size))
	draw_style_box(UiStyle.box(HudArt.GOLD_DARK, 14, UiStyle.INK, 3), badge)
	draw_style_box(UiStyle.box(UiStyle.GOLD, 11), Rect2(badge.position + Vector2(3, 3), Vector2(badge.size.x - 6, badge.size.y * 0.5)))
	UiStyle.text(self, Vector2(badge.position.x, badge.end.y - 7), "NV %d" % _player.level.level, 17, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, badge.size.x, 6)

	# Puntos sin gastar: punto rojo con «!».
	if progression.has_unspent_points():
		var dot := PORTRAIT_CENTER + Vector2(r * 0.74, -r * 0.74)
		draw_circle(dot, 13.0, UiStyle.INK)
		draw_circle(dot, 10.0, Color(1.0, 0.32, 0.3))
		UiStyle.text(self, dot + Vector2(-12, 6), "!", 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 24, 0)
