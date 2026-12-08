class_name StatusPanel
extends Control
## Panel superior izquierdo: insignia de nivel con anillo de experiencia,
## barra de vida (con "rastro" del daño reciente) y barra de resistencia.

const HP_TRAIL := Color(1.0, 0.92, 0.6)

@export var origin: Vector2 = Vector2(26, 22)
@export var health_width: float = 280.0
@export var stamina_width: float = 220.0

var _player: Player
var _hp: float = 1.0
var _hp_trail: float = 1.0
var _trail_wait: float = 0.0
var _stamina: float = 1.0
var _energy: float = 1.0
var _xp: float = 0.0
var _stamina_flash: float = 0.0
var _level_pop: float = 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func bind(player: Player) -> void:
	_player = player
	player.health.damaged.connect(func(_amount: int, _source: Vector3) -> void: _trail_wait = 0.45)
	player.dodge.dodge_failed.connect(func() -> void: _stamina_flash = 1.0)
	player.level.leveled_up.connect(func(_level: int) -> void: _level_pop = 1.0)


func _process(delta: float) -> void:
	if _player == null:
		return
	var smooth := 1.0 - exp(-14.0 * delta)
	_hp = lerpf(_hp, _player.health.get_ratio(), smooth)
	if _trail_wait > 0.0:
		_trail_wait -= delta
	elif _hp_trail > _hp:
		_hp_trail = maxf(_hp, _hp_trail - delta * 0.6)
	if _hp_trail < _hp:
		_hp_trail = _hp
	_stamina = lerpf(_stamina, _player.stamina / _player.get_max_stamina(), smooth)
	_energy = lerpf(_energy, _player.energy / _player.get_max_energy(), smooth)
	_xp = lerpf(_xp, _player.level.get_progress(), smooth)
	_stamina_flash = maxf(0.0, _stamina_flash - delta * 2.5)
	_level_pop = maxf(0.0, _level_pop - delta * 1.5)
	queue_redraw()


func _draw() -> void:
	if _player == null:
		return
	# Insignia de nivel con anillo de experiencia.
	var badge := origin + Vector2(40, 40)
	var r := 33.0 * (1.0 + 0.18 * _level_pop)
	draw_circle(badge + Vector2(0, 4), r + 12.0, Color(UiStyle.INK, 0.35))
	draw_circle(badge, r + 12.0, UiStyle.INK)
	draw_arc(badge, r + 6.0, 0.0, TAU, 48, Color(0.24, 0.2, 0.3), 7.0, true)
	if _xp > 0.005:
		draw_arc(badge, r + 6.0, -PI * 0.5, -PI * 0.5 + TAU * _xp, 48, UiStyle.XP, 7.0, true)
	draw_circle(badge, r + 1.5, UiStyle.GOLD.darkened(0.25))
	draw_circle(badge, r - 2.0, UiStyle.GOLD)
	draw_circle(badge, r - 6.0, Color(0.3, 0.2, 0.48))
	draw_circle(badge + Vector2(0, -r * 0.3), r * 0.55, Color(1, 1, 1, 0.08))
	UiStyle.text(self, badge + Vector2(-40, -12), "NV", 13, UiStyle.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 80, 5)
	UiStyle.text(self, badge + Vector2(-40, 19), str(_player.level.level), 30, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 80, 9)
	# Aviso de puntos sin gastar (la insignia abre la ficha).
	var progression := _player.progression
	if progression.has_unspent_points():
		var dot := badge + Vector2(r * 0.78, -r * 0.78)
		var pulse := 1.0 + 0.12 * sin(Time.get_ticks_msec() * 0.008)
		draw_circle(dot, 14.0 * pulse, UiStyle.INK)
		draw_circle(dot, 10.5 * pulse, Color(1.0, 0.32, 0.3))
		UiStyle.text(self, dot + Vector2(-12, 6), "!", 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 24, 0)

	# Vida.
	var bar_x := origin.x + 100.0
	var hp_rect := Rect2(bar_x, origin.y + 12.0, health_width, 26.0)
	var hp_color := UiStyle.HP if _hp > 0.3 else UiStyle.HP_LOW
	UiStyle.bar(self, hp_rect, hp_color, _hp, _hp_trail, HP_TRAIL)
	var hp_text := "%d / %d" % [_player.health.current, _player.health.max_health]
	UiStyle.text(self, Vector2(hp_rect.position.x, hp_rect.position.y + 20), hp_text, 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, hp_rect.size.x, 7)

	# Resistencia, con marcas del coste de esquiva.
	var stamina_rect := Rect2(bar_x, origin.y + 50.0, stamina_width, 12.0)
	var stamina_color := UiStyle.STAMINA.lerp(UiStyle.HP_LOW, _stamina_flash)
	UiStyle.bar(self, stamina_rect, stamina_color, _stamina, -1.0, Color.WHITE, 3.0)
	var cost_ratio := _player.dodge.get_stamina_cost() / _player.get_max_stamina()
	var mark := cost_ratio
	while mark < 0.999:
		var x := stamina_rect.position.x + stamina_rect.size.x * mark
		draw_line(Vector2(x, stamina_rect.position.y), Vector2(x, stamina_rect.end.y), UiStyle.INK, 3.0)
		mark += cost_ratio

	# Energía (habilidades mágicas).
	var energy_rect := Rect2(bar_x, stamina_rect.end.y + 6.0, stamina_width, 10.0)
	UiStyle.bar(self, energy_rect, UiStyle.ENERGY, _energy, -1.0, Color.WHITE, 3.0)
	var weapon := _player.equipment.get_weapon_data()
	for skill: WeaponSkill in ([weapon.skill, weapon.ultimate] if weapon else []):
		if skill and skill.energy_cost > 0.0:
			var cost := skill.get_energy_cost(_player.stats) / _player.get_max_energy()
			if cost < 1.0:
				var x := energy_rect.position.x + energy_rect.size.x * cost
				draw_line(Vector2(x, energy_rect.position.y - 2), Vector2(x, energy_rect.end.y + 2), Color.WHITE, 2.0)

	# Cargas de la pasiva del arma (Impulso, Sobrecarga…).
	var passive := weapon.passive if weapon else null
	if passive and passive.get_max_stacks() > 0:
		var stacks := passive.get_display_stacks(_player.combat)
		var maximum := passive.get_max_stacks()
		var y := energy_rect.end.y + 16.0
		UiStyle.text(self, Vector2(bar_x, y + 6), passive.display_name.to_upper(), 13, UiStyle.GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
		var pip_x := bar_x + 108.0
		for i in maximum:
			var center := Vector2(pip_x + i * 19.0, y)
			draw_circle(center, 7.5, UiStyle.INK)
			draw_circle(center, 5.0, UiStyle.GOLD if i < stacks else Color(0.3, 0.27, 0.38))
