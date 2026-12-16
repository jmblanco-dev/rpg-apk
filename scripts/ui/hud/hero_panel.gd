class_name HeroPanel
extends Control
## Esquina superior izquierda: retrato con la experiencia como anillo, nivel y
## nombre, sobre una placa donde VitalsPanel pinta vida, resistencia y energía.
## Tocarlo abre la ficha (señal `pressed`). Sólo lee la progresión: no calcula nada.

signal pressed

const PANEL_SIZE := Vector2(372, 118)
const PORTRAIT_CENTER := Vector2(54, 54)
const PORTRAIT_RADIUS := 40.0
## Anillo de experiencia, justo por fuera del aro dorado.
const XP_RING_WIDTH := 6.0
## Borde derecho del título (a la derecha del nombre, alineado con la barra de vida).
const TITLE_RIGHT := 362.0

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
	_show_portrait()
	# El retrato lleva el casco y la ropa puestos: se rehace al cambiar de equipo.
	player.progression.inventory.slot_changed.connect(func(_slot: int) -> void: _show_portrait())
	player.level.xp_changed.connect(_on_xp_changed)
	player.progression.leveled_up.connect(_on_leveled_up)
	player.progression.changed.connect(queue_redraw)
	_xp_target = player.level.get_progress()
	_xp_shown = _xp_target
	queue_redraw()


func _show_portrait() -> void:
	_portrait.show_hero(HeroAppearance.for_profile(_player.progression.profile), _player.equipment.get_weapon_data(), Wardrobe.outfit(_player.progression.inventory))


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
	var tap: bool = UiStyle.is_press(event)
	if tap:
		accept_event()
		pressed.emit()


## Todo lo de `_draw` va en un solo lote (CanvasBatch): menos llamadas de dibujo.
var _batch := CanvasBatch.new(self)


func _draw() -> void:
	_batch.begin()
	_draw_batched()
	_batch.flush()


func _draw_batched() -> void:
	if _player == null:
		return
	var progression := _player.progression
	# Placa detrás del nombre y de las barras (VitalsPanel).
	HudArt.plate(_batch, Rect2(PORTRAIT_CENTER.x, 8, PANEL_SIZE.x - PORTRAIT_CENTER.x, 96), 16, 1.0)
	# Título elegido (logros, prompt 4): a la derecha del nombre, más pequeño y dorado.
	var title := progression.profile.title
	var name_width := 200.0
	if title != "":
		# El título ocupa lo que deja el nombre (hasta el borde de la barra) y encoge si no cabe.
		name_width = minf(UiStyle.font().get_string_size(progression.profile.display_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x, 130.0)
		var room := TITLE_RIGHT - (112.0 + name_width + 12.0)
		var size := 13
		while size > 10 and UiStyle.font().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > room:
			size -= 1
		UiStyle.text(_batch, Vector2(TITLE_RIGHT - room, 30), title, size, UiStyle.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, room, 4)
	UiStyle.text(_batch, Vector2(112, 31), progression.profile.display_name, 20, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, name_width + 2.0, 6)

	# Retrato con aro dorado.
	var pop := 1.0 + 0.12 * sin(_level_pop * PI)
	var r := PORTRAIT_RADIUS * pop
	_batch.draw_circle(PORTRAIT_CENTER, r + XP_RING_WIDTH + 4.0, UiStyle.INK)
	_batch.draw_circle(PORTRAIT_CENTER, r, Color(0.22, 0.18, 0.34))
	_batch.draw_circle(PORTRAIT_CENTER + Vector2(0, r * 0.35), r * 0.9, Color(0.3, 0.25, 0.45))
	if _portrait:
		HudArt.circle_texture(_batch, _portrait.get_texture(), PORTRAIT_CENTER, r - 3.0, Rect2(0.08, 0.02, 0.84, 0.84))
	HudArt.gold_ring(_batch, PORTRAIT_CENTER, r, 6.0, false)
	# Experiencia: anillo que se llena en el sentido del reloj desde arriba.
	var ring_r := r + 3.0 + XP_RING_WIDTH * 0.5
	_batch.draw_arc(PORTRAIT_CENTER, ring_r, 0.0, TAU, 56, Color(0.2, 0.16, 0.32), XP_RING_WIDTH, true)
	var xp_ratio := 1.0 if progression.experience.is_max_level() else _xp_shown
	if xp_ratio > 0.001:
		var xp_color := UiStyle.XP.lerp(Color.WHITE, _xp_glow * 0.6)
		_batch.draw_arc(PORTRAIT_CENTER, ring_r, -PI * 0.5, -PI * 0.5 + TAU * xp_ratio, 56, xp_color, XP_RING_WIDTH, true)
	if _level_pop > 0.0:
		_batch.draw_arc(PORTRAIT_CENTER, r + 10.0 + 26.0 * (1.0 - _level_pop), 0.0, TAU, 48, Color(UiStyle.GOLD, _level_pop), 6.0, true)

	# Nivel: escudete bajo el retrato.
	var badge := Rect2(PORTRAIT_CENTER.x - 30, PORTRAIT_CENTER.y + r - 6, 60, 28)
	_batch.draw_style_box(UiStyle.box(Color(UiStyle.INK, 0.4), 14), Rect2(badge.position + Vector2(0, 3), badge.size))
	_batch.draw_style_box(UiStyle.box(HudArt.GOLD_DARK, 14, UiStyle.INK, 3), badge)
	_batch.draw_style_box(UiStyle.box(UiStyle.GOLD, 11), Rect2(badge.position + Vector2(3, 3), Vector2(badge.size.x - 6, badge.size.y * 0.5)))
	UiStyle.text(_batch, Vector2(badge.position.x, badge.end.y - 7), "NV %d" % _player.level.level, 17, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, badge.size.x, 6)

	# Puntos sin gastar: punto rojo con «!».
	if progression.has_unspent_points():
		var dot := PORTRAIT_CENTER + Vector2(r * 0.74, -r * 0.74)
		_batch.draw_circle(dot, 13.0, UiStyle.INK)
		_batch.draw_circle(dot, 10.0, Color(1.0, 0.32, 0.3))
		UiStyle.text(_batch, dot + Vector2(-12, 6), "!", 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 24, 0)
