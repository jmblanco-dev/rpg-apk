class_name VitalsPanel
extends Control
## Arriba a la izquierda, junto al retrato (encima de la placa de HeroPanel):
## vida, resistencia y, si el arma la usa, energía. Debajo, las cargas de la pasiva.
## La resistencia (esquiva) y la energía (habilidades mágicas) son recursos
## distintos con barras distintas. Sólo se redibuja mientras algo cambia.

## Por debajo de esta fracción la vida se considera baja.
const LOW_HEALTH := 0.3
const HP_TRAIL := Color(1.0, 0.62, 0.55)
## Barras en coordenadas del panel (mismo origen que HeroPanel).
const HP_RECT := Rect2(112, 40, 236, 20)
const STAMINA_RECT := Rect2(112, 66, 176, 9)
const ENERGY_RECT := Rect2(112, 80, 176, 8)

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
## v1.0: la senda activa y las cargas de su regla (SendaRules.charge), para su fila.
var _senda: SendaData
var _senda_charge := Vector2i.ZERO
var _time: float = 0.0


func _ready() -> void:
	# Los toques pasan a HeroPanel (abre la ficha).
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = Vector2.ZERO
	size = HeroPanel.PANEL_SIZE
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
	var senda := _player.sendas.current()
	var charge := _player.sendas.charge()
	if senda != _senda or charge != _senda_charge:
		_senda = senda
		_senda_charge = charge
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


func _on_healed(amount: int) -> void:
	# La regeneración cura de punto en punto: sólo destella una curación de verdad.
	if amount < 3:
		return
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


## Todo lo de `_draw` va en un solo lote (CanvasBatch): menos llamadas de dibujo.
var _batch := CanvasBatch.new(self)


func _draw() -> void:
	_batch.begin()
	_draw_batched()
	_batch.flush()


func _draw_batched() -> void:
	if _player == null:
		return
	var shake := Vector2(sin(_time * 90.0), cos(_time * 70.0)) * 3.0 * _hurt

	# Vida.
	var low := is_low_health()
	var pulse := 0.5 + 0.5 * sin(_time * 7.0) if low else 0.0
	var hp_rect := Rect2(HP_RECT.position + shake, HP_RECT.size)
	if low:
		_batch.draw_style_box(UiStyle.box(Color(UiStyle.HP_LOW, 0.25 + 0.3 * pulse), 16), hp_rect.grow(6.0))
	var hp_color := UiStyle.HP if not low else UiStyle.HP_LOW.lerp(Color(1.0, 0.55, 0.5), pulse * 0.5)
	hp_color = hp_color.lerp(Color(0.6, 1.0, 0.6), _heal_flash * 0.6).lerp(Color.WHITE, _hurt * 0.35)
	UiStyle.bar(_batch, hp_rect, hp_color, _hp, _hp_trail, HP_TRAIL)
	var hp_text := "%d / %d" % [_player.health.current, _player.health.max_health]
	UiStyle.text(_batch, Vector2(hp_rect.position.x, hp_rect.position.y + 16), hp_text, 16, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, hp_rect.size.x, 6)
	HudArt.diamond(_batch, Vector2(hp_rect.end.x + 5, hp_rect.get_center().y), 5.0)

	# El mago (bastón) no usa resistencia: su esquiva gasta maná (v0.64.0) y la barra de
	# energía sube a su sitio, más gruesa.
	var blink := _player.dodge.uses_blink()
	var energy_rect := Rect2(STAMINA_RECT.position, Vector2(STAMINA_RECT.size.x, 11)) if blink else ENERGY_RECT
	var below := STAMINA_RECT.end.y
	if blink:
		_draw_energy(energy_rect)
		below = energy_rect.end.y
	else:
		below = _draw_stamina()
		if _uses_energy:
			_draw_energy(energy_rect)
			below = energy_rect.end.y
	_draw_passive(below)


func _draw_stamina() -> float:
	var stamina_color := UiStyle.STAMINA.lerp(UiStyle.HP_LOW, _stamina_flash)
	if _stamina_target > _stamina + 0.002:
		stamina_color = stamina_color.lightened(0.15)
	UiStyle.bar(_batch, STAMINA_RECT, stamina_color, _stamina, -1.0, Color.WHITE, 2.5)
	var cost_ratio := _player.dodge.get_stamina_cost() / _player.get_max_stamina()
	if cost_ratio > 0.02:
		var mark := cost_ratio
		while mark < 0.999:
			var x := STAMINA_RECT.position.x + STAMINA_RECT.size.x * mark
			_batch.draw_line(Vector2(x, STAMINA_RECT.position.y), Vector2(x, STAMINA_RECT.end.y), UiStyle.INK, 2.5)
			mark += cost_ratio
	UiStyle.text(_batch, Vector2(STAMINA_RECT.end.x + 7, STAMINA_RECT.end.y + 2), "%d" % floori(_player.stamina), 13, Color(0.8, 0.94, 1.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
	return STAMINA_RECT.end.y


## Energía, con la marca del coste de cada habilidad (y del parpadeo, en ese color).
func _draw_energy(rect: Rect2) -> void:
	var color := UiStyle.ENERGY.lerp(UiStyle.HP_LOW, _stamina_flash) if _player.dodge.uses_blink() else UiStyle.ENERGY
	UiStyle.bar(_batch, rect, color, _energy, -1.0, Color.WHITE, 2.5)
	var weapon := _player.equipment.get_weapon_data()
	if weapon:
		for skill: WeaponSkill in [weapon.skill, weapon.ultimate]:
			if skill and skill.energy_cost > 0.0:
				var cost := skill.get_energy_cost(_player.stats) / _player.get_max_energy()
				if cost < 1.0:
					var x := rect.position.x + rect.size.x * cost
					_batch.draw_line(Vector2(x, rect.position.y - 2), Vector2(x, rect.end.y + 2), Color.WHITE, 2.0)
	if _player.dodge.uses_blink():
		var blink_cost := _player.dodge.get_energy_cost() / _player.get_max_energy()
		if blink_cost < 1.0:
			var bx := rect.position.x + rect.size.x * blink_cost
			_batch.draw_line(Vector2(bx, rect.position.y), Vector2(bx, rect.end.y), UiStyle.INK, 2.5)
	UiStyle.text(_batch, Vector2(rect.end.x + 7, rect.end.y + 3), "%d" % floori(_player.energy), 13, Color(0.9, 0.82, 1.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)


## Cargas de la pasiva del arma (Impulso, Sobrecarga…), debajo de las barras.
func _draw_passive(below: float) -> void:
	var passive := _passive()
	var y := below + 13.0
	var x := HP_RECT.position.x
	if passive:
		var label := passive.display_name.to_upper()
		UiStyle.text(_batch, Vector2(x, y + 5), label, 12, UiStyle.GOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
		x += UiStyle.font().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 14.0
		for i in passive.get_max_stacks():
			HudArt.diamond(_batch, Vector2(x + i * 17.0, y), 4.5, UiStyle.GOLD if i < _stacks else Color(0.3, 0.27, 0.38))
		x += passive.get_max_stacks() * 17.0 + 6.0
	_draw_senda(Vector2(x, y))


## La senda que sigue con este arma (v1.0), en su color, y las cargas de su regla si las
## tiene: la Sentencia o el Golpe desde la sombra listos, las flechas del Ojo de halcón,
## las que faltan para la de zarza. En la misma fila que la pasiva del arma, a su derecha:
## debajo no cabe en la placa.
func _draw_senda(at: Vector2) -> void:
	if _senda == null:
		return
	var label := _senda.display_name.to_upper()
	var color := _senda.color.lightened(0.15)
	UiStyle.text(_batch, Vector2(at.x, at.y + 5), label, 12, color, HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
	var pip_x := at.x + UiStyle.font().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 14.0
	for i in _senda_charge.y:
		HudArt.diamond(_batch, Vector2(pip_x + i * 17.0, at.y), 4.5, color if i < _senda_charge.x else Color(0.3, 0.27, 0.38))
