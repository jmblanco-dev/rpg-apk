class_name VitalsPanel
extends Control
## Abajo a la izquierda, a la derecha del joystick: vida, resistencia y, si el
## arma la usa, energía. Encima, las cargas de la pasiva del arma.
## La resistencia (esquiva) y la energía (habilidades mágicas) son recursos
## distintos con barras distintas. Sólo se redibuja mientras algo cambia.

## Por debajo de esta fracción la vida se considera baja.
const LOW_HEALTH := 0.3
const PANEL_SIZE := Vector2(420, 112)
const HP_WIDTH := 360.0
const SUB_WIDTH := 270.0
const HP_TRAIL := Color(1.0, 0.62, 0.55)

## Distancia desde el borde izquierdo del marco (deja sitio al joystick en reposo).
@export var left_offset: float = 268.0

var _player: Player
var _hp: float = 1.0
var _hp_target: float = 1.0
var _hp_trail: float = 1.0
var _trail_wait: float = 0.0
var _hurt: float = 0.0
var _heal_flash: float = 0.0
var _stamina: float = 1.0
var _stamina_target: float = 1.0
var _stamina_flash: float = 0.0
var _energy: float = 1.0
var _energy_target: float = 1.0
var _uses_energy: bool = false
var _stacks: int = 0
var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 0.0
	anchor_right = 0.0
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = left_offset
	offset_right = left_offset + PANEL_SIZE.x
	offset_top = -PANEL_SIZE.y
	offset_bottom = 0.0
	set_process(false)


func bind(player: Player) -> void:
	_player = player
	player.health.health_changed.connect(_on_health_changed)
	player.health.damaged.connect(_on_damaged)
	player.health.healed.connect(_on_healed)
	player.stamina_changed.connect(_on_stamina_changed)
	player.energy_changed.connect(_on_energy_changed)
	player.dodge.dodge_failed.connect(_on_dodge_failed)
	player.equipment.weapon_changed.connect(func(_weapon: WeaponInstance) -> void: _refresh_weapon())
	_hp_target = player.health.get_ratio()
	_hp = _hp_target
	_hp_trail = _hp_target
	_stamina_target = player.stamina / player.get_max_stamina()
	_stamina = _stamina_target
	_energy_target = player.energy / player.get_max_energy()
	_energy = _energy_target
	_refresh_weapon()


func is_low_health() -> bool:
	return _player != null and not _player.health.is_dead and _player.health.get_ratio() <= LOW_HEALTH


func uses_energy() -> bool:
	return _uses_energy


## Llamado por el HUD unas veces por segundo: las cargas de la pasiva no tienen señal.
func poll() -> void:
	if _player == null:
		return
	var passive := _passive()
	var stacks := passive.get_display_stacks(_player.combat) if passive else 0
	if stacks != _stacks:
		_stacks = stacks
		queue_redraw()
	# La energía se sigue a mano en algunos sitios (tests, efectos): se resincroniza.
	var energy := _player.energy / _player.get_max_energy()
	if not is_equal_approx(energy, _energy_target):
		_energy_target = energy
		_wake()


func _refresh_weapon() -> void:
	var weapon := _player.equipment.get_weapon_data()
	_uses_energy = false
	if weapon:
		for skill: WeaponSkill in [weapon.skill, weapon.ultimate]:
			if skill and skill.energy_cost > 0.0:
				_uses_energy = true
	queue_redraw()


func _passive() -> WeaponPassive:
	var weapon := _player.equipment.get_weapon_data()
	var passive := weapon.passive if weapon else null
	return passive if passive and passive.get_max_stacks() > 0 else null


func _on_health_changed(current: int, maximum: int) -> void:
	_hp_target = float(current) / float(maxi(1, maximum))
	_wake()


func _on_damaged(_amount: int, _source: Vector3) -> void:
	_trail_wait = 0.45
	_hurt = 1.0
	_wake()


func _on_healed(_amount: int) -> void:
	_heal_flash = 1.0
	_wake()


func _on_dodge_failed() -> void:
	_stamina_flash = 1.0
	_wake()


func _on_stamina_changed(current: float, maximum: float) -> void:
	_stamina_target = current / maxf(1.0, maximum)
	_wake()


func _on_energy_changed(current: float, maximum: float) -> void:
	_energy_target = current / maxf(1.0, maximum)
	_wake()


func _wake() -> void:
	set_process(true)


func _process(delta: float) -> void:
	_time += delta
	var smooth := 1.0 - exp(-14.0 * delta)
	_hp = lerpf(_hp, _hp_target, smooth)
	if _trail_wait > 0.0:
		_trail_wait -= delta
	elif _hp_trail > _hp:
		_hp_trail = maxf(_hp, _hp_trail - delta * 0.6)
	_hp_trail = maxf(_hp_trail, _hp)
	_stamina = lerpf(_stamina, _stamina_target, smooth)
	_energy = lerpf(_energy, _energy_target, smooth)
	_hurt = maxf(0.0, _hurt - delta * 4.0)
	_heal_flash = maxf(0.0, _heal_flash - delta * 2.5)
	_stamina_flash = maxf(0.0, _stamina_flash - delta * 2.5)
	queue_redraw()
	var settled := absf(_hp - _hp_target) < 0.001 and absf(_hp_trail - _hp) < 0.001 \
		and absf(_stamina - _stamina_target) < 0.001 and absf(_energy - _energy_target) < 0.001 \
		and _hurt <= 0.0 and _heal_flash <= 0.0 and _stamina_flash <= 0.0
	# Con la vida baja sigue latiendo.
	if settled and not is_low_health():
		_hp = _hp_target
		_stamina = _stamina_target
		_energy = _energy_target
		set_process(false)


func _draw() -> void:
	if _player == null:
		return
	var shake := Vector2(sin(_time * 90.0), cos(_time * 70.0)) * 4.0 * _hurt
	var bottom := PANEL_SIZE.y
	# Energía (sólo si el arma la usa), abajo del todo.
	var energy_rect := Rect2()
	if _uses_energy:
		energy_rect = Rect2(48, bottom - 12, SUB_WIDTH, 9)
		bottom = energy_rect.position.y - 6
	var stamina_rect := Rect2(48, bottom - 12, SUB_WIDTH, 12)
	var hp_rect := Rect2(48, stamina_rect.position.y - 12 - 24, HP_WIDTH, 24)

	# Vida.
	var low := is_low_health()
	var pulse := 0.5 + 0.5 * sin(_time * 7.0) if low else 0.0
	var hp_rect_shaken := Rect2(hp_rect.position + shake, hp_rect.size)
	if low:
		draw_style_box(UiStyle.box(Color(UiStyle.HP_LOW, 0.25 + 0.3 * pulse), 18), hp_rect_shaken.grow(8.0))
	var hp_color := UiStyle.HP if not low else UiStyle.HP_LOW.lerp(Color(1.0, 0.55, 0.5), pulse * 0.5)
	hp_color = hp_color.lerp(Color(0.6, 1.0, 0.6), _heal_flash * 0.6).lerp(Color.WHITE, _hurt * 0.35)
	UiStyle.bar(self, hp_rect_shaken, hp_color, _hp, _hp_trail, HP_TRAIL)
	var hp_text := "%d / %d" % [_player.health.current, _player.health.max_health]
	UiStyle.text(self, Vector2(hp_rect_shaken.position.x, hp_rect_shaken.position.y + 19), hp_text, 18, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, hp_rect.size.x, 7)
	UiIcons.medallion(self, &"heart", Vector2(22, hp_rect.get_center().y) + shake, 18.0, UiStyle.HP_LOW if low else Color(1.0, 0.4, 0.42))
	HudArt.diamond(self, Vector2(hp_rect.end.x + 6, hp_rect.get_center().y) + shake, 6.0)

	# Resistencia, con marcas del coste de cada esquiva.
	var stamina_color := UiStyle.STAMINA.lerp(UiStyle.HP_LOW, _stamina_flash)
	if _stamina_target > _stamina + 0.002:
		stamina_color = stamina_color.lightened(0.15)
	UiStyle.bar(self, stamina_rect, stamina_color, _stamina, -1.0, Color.WHITE, 3.0)
	var cost_ratio := _player.dodge.get_stamina_cost() / _player.get_max_stamina()
	if cost_ratio > 0.02:
		var mark := cost_ratio
		while mark < 0.999:
			var x := stamina_rect.position.x + stamina_rect.size.x * mark
			draw_line(Vector2(x, stamina_rect.position.y), Vector2(x, stamina_rect.end.y), UiStyle.INK, 3.0)
			mark += cost_ratio
	UiIcons.draw(self, &"stamina", Vector2(30, stamina_rect.get_center().y), 9.0, UiStyle.STAMINA)
	UiStyle.text(self, Vector2(stamina_rect.end.x + 8, stamina_rect.end.y + 2), "%d / %d" % [floori(_player.stamina), roundi(_player.get_max_stamina())], 14, Color(0.8, 0.94, 1.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 5)

	# Energía, con la marca del coste de cada habilidad.
	if _uses_energy:
		UiStyle.bar(self, energy_rect, UiStyle.ENERGY, _energy, -1.0, Color.WHITE, 3.0)
		var weapon := _player.equipment.get_weapon_data()
		for skill: WeaponSkill in [weapon.skill, weapon.ultimate]:
			if skill and skill.energy_cost > 0.0:
				var cost := skill.get_energy_cost(_player.stats) / _player.get_max_energy()
				if cost < 1.0:
					var x := energy_rect.position.x + energy_rect.size.x * cost
					draw_line(Vector2(x, energy_rect.position.y - 2), Vector2(x, energy_rect.end.y + 2), Color.WHITE, 2.0)
		UiIcons.draw(self, &"energy", Vector2(30, energy_rect.get_center().y), 8.0, UiStyle.ENERGY)
		UiStyle.text(self, Vector2(energy_rect.end.x + 8, energy_rect.end.y + 3), "%d / %d" % [floori(_player.energy), roundi(_player.get_max_energy())], 13, Color(0.9, 0.82, 1.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 5)

	# Cargas de la pasiva del arma (Impulso, Sobrecarga…), encima de la vida.
	var passive := _passive()
	if passive:
		var y := hp_rect.position.y - 16.0
		UiStyle.text(self, Vector2(48, y + 6), passive.display_name.to_upper(), 13, UiStyle.GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
		var pip_x := 48.0 + UiStyle.font().get_string_size(passive.display_name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 18.0
		for i in passive.get_max_stacks():
			HudArt.diamond(self, Vector2(pip_x + i * 20.0, y), 5.5, UiStyle.GOLD if i < _stacks else Color(0.3, 0.27, 0.38))
