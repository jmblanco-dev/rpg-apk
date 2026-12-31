class_name TidePlay
extends RefCounted
## La subida de la Torre de la Marea (v1.4, fase 1; reglas en TideTower, sala en
## TideBuilder). Se empieza en el pedestal y siempre desde el piso 1. Cada piso son varias
## oleadas, o un jefe cada cinco; al vaciarlo hay un respiro y sube el siguiente. Caer acaba
## la subida; también se puede uno retirar por la puerta. La marca es cuántos pisos se
## superaron y, a igualdad, en cuánto tiempo.
##
## Aquí los enemigos no dan experiencia ni botín (main.gd) y caer no cuesta nada: es un
## modo de reto, fuera de la economía de la región.

const COLOR := Color(0.55, 0.82, 1.0)
const FLAG_SEEN := "tide_seen"
## Respiro entre pisos y entre oleadas.
const REST := 4.0
const WAVE_GAP := 1.2
## Vida que devuelve vencer a un jefe (fracción).
const BOSS_HEAL := 0.3

var director: RegionDirector
var tide: TideBuilder
var running := false
var floor := 0
var wave := -1
## Pisos superados y el tiempo en que se superó el último.
var cleared := 0
var cleared_time := 0.0
var time := 0.0
var result: TideResult
## Fase 2: la semana de esta subida, su regla, las bendiciones tomadas y la elección abierta.
var week := 0
var rule: StringName = &""
var blessings: Array[StringName] = []
var choice: TideBlessing
var _sign: Label3D
const BUFF := &"tide"
var _waves: Array = []
var _wait := 0.0
var _tick := 0.0


func _init(owner: RegionDirector) -> void:
	director = owner


func setup() -> void:
	if director.place != RegionOne.TIDE:
		return
	tide = director.arena as TideBuilder
	tide.exit_door.interactable.interacted.connect(func(_who: Player) -> void: _on_door())
	tide.altar.interacted.connect(func(_who: Player) -> void: start())
	tide.board.interacted.connect(func(_who: Player) -> void: open_board())
	tide.show_running(false)
	# El cartel de la sala dice la regla de la semana.
	var now := TideTower.rule_of(TideTower.week())
	tide._sign(RegionOne.TIDE_ALTAR + Vector3(0, 3.6, 0), TideTower.rule_name(now), COLOR)
	_sign = tide.get_child(tide.get_child_count() - 1) as Label3D
	tide.altar.prompt = "Empezar la subida"


func process(delta: float) -> void:
	if tide == null or result != null:
		return
	var hud := director.hud
	if hud == null:
		return
	hud.game_over_enabled = false
	if not director.story.flag(FLAG_SEEN, false) and hud.dialogue:
		director.story.set_flag(FLAG_SEEN, true)
		hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, "Aquí se queda la Marea gris cuando baja… Toca el pedestal y sube mientras aguantes. Si caes, no pierdes nada."))
	var player := director.player
	if player.health.is_dead:
		finish(false)
		return
	if not running or choice != null:
		return
	time += delta
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.25
		_show_status()
	if living() > 0:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	wave += 1
	if wave >= _waves.size():
		_floor_cleared()
		return
	_spawn_wave()
	_wait = WAVE_GAP


## Enemigos vivos en la sala (también los que invoca un jefe).
func living() -> int:
	var count := 0
	for node in director.spawner.get_children():
		var enemy := node as Enemy
		if enemy and enemy.is_alive():
			count += 1
	return count


func start() -> void:
	if running or tide == null or director.player.health.is_dead:
		return
	running = true
	floor = 0
	cleared = 0
	cleared_time = 0.0
	time = 0.0
	week = TideTower.week()
	rule = TideTower.rule_of(week)
	blessings.clear()
	_apply_buffs()
	if _sign:
		_sign.visible = false
	director.hud.show_toast("%s: %s" % [TideTower.rule_name(rule), TideTower.rule_text(rule).to_lower()], COLOR, 4.0)
	tide.show_running(true)
	tide.exit_door.interactable.prompt = "Retirarse de la subida"
	Sfx.play(Sfx.BOSS_DIE)
	_next_floor(1.6)


## Acaba la subida: apunta la marca y enseña la tarjeta. `retired`: se fue por su pie.
func finish(retired: bool) -> void:
	if result != null:
		return
	var was_running := running
	running = false
	for node in director.spawner.get_children():
		var enemy := node as Enemy
		if enemy and retired:
			enemy.queue_free()
	var hud := director.hud
	hud.notice.release()
	var story := director.story
	var before_floor := TideTower.best_floor(story)
	var before_time := TideTower.best_time(story)
	var record := was_running and TideTower.record(story, cleared, cleared_time)
	var week_before := TideTower.week_floor(story)
	var week_record := was_running and TideTower.record_week(story, cleared, cleared_time)
	var reward := TideTower.claim(director.player.progression, story, cleared) if was_running else {}
	var titles: Array[String] = TideTower.claim_titles(director.player.progression, cleared) if was_running else ([] as Array[String])
	if choice:
		choice.queue_free()
		choice = null
	GameSession.save_now()
	result = TideResult.new()
	hud.add_child(result)
	result.open({
		"retired": retired, "floors": cleared, "time": cleared_time, "record": record,
		"reached": floor, "best_floor": before_floor, "best_time": before_time,
		"weapon": _weapon_name(), "level": director.player.level.level,
		"rule": TideTower.rule_name(rule), "blessings": TideTower.describe_blessings(blessings),
		"week_record": week_record and week_before > 0 and not record,
		"week_floor": TideTower.week_floor(story), "week_time": TideTower.week_time(story),
		"titles": ", ".join(PackedStringArray(titles)),
		"reward": TideTower.describe_reward(reward), "rewards_left": TideTower.rewards_left(story),
		"reset": WeeklyBoss.countdown_text(WeeklyBoss.seconds_to_reset(WeeklyBoss.local_now())),
	})
	result.chosen.connect(func(again: bool) -> void: director.main.leave_tide(again))


## El tablón de marcas de la semana (fase 3).
func open_board() -> TideBoard:
	if running or result != null or director.hud == null:
		return null
	var panel := TideBoard.new()
	director.hud.add_child(panel)
	panel.open(director.story)
	return panel


func _on_door() -> void:
	if running:
		finish(true)
	else:
		director.main.leave_tide(false)


func _weapon_name() -> String:
	var data: WeaponData = director.player.equipment.get_weapon_data()
	return data.display_name if data else ""


func _next_floor(rest: float) -> void:
	floor += 1
	wave = -1
	_wait = rest
	var subtitle := ""
	if TideTower.is_boss_floor(floor):
		_waves = [[[TideTower.boss_of(floor), "boss"]]]
		subtitle = "Jefe: %s" % TideTower.BOSS_NAMES[TideTower.boss_of(floor)]
	else:
		_waves = TideTower.waves_of(floor, week, rule)
		subtitle = "%d oleadas" % _waves.size()
	director.hud.banner.show_ribbon("PISO %d" % floor, subtitle, COLOR, 2.2)
	_show_status()


func _floor_cleared() -> void:
	cleared = floor
	cleared_time = time
	Sfx.play(Sfx.LEVEL_UP)
	CombatFX.burst(Vector3(0, 1.6, 0), COLOR, 22, 4.4, 0.11, 0.8, -2.0, 180.0)
	if TideTower.is_boss_floor(floor):
		var health := director.player.health
		health.heal(roundi(health.max_health * BOSS_HEAL))
		director.hud.boss_bar.hide_boss()
		_offer_blessing()
		return
	_next_floor(REST)


## Tras un jefe: una de tres bendiciones. La subida (y su reloj) espera a la elección.
func _offer_blessing() -> void:
	choice = TideBlessing.new()
	director.hud.add_child(choice)
	choice.open(TideTower.blessing_options(floor, week), floor)
	choice.chosen.connect(take_blessing)


func take_blessing(id: StringName) -> void:
	if choice == null:
		return
	choice.queue_free()
	choice = null
	blessings.append(id)
	_apply_buffs()
	Sfx.play(Sfx.BLOOM_FIG)
	director.hud.show_toast("%s: %s" % [TideTower.blessing_name(id), TideTower.blessing_text(id)], COLOR, 2.6)
	_next_floor(REST)


## Bendiciones y regla de la semana, como un solo efecto que dura la subida.
func _apply_buffs() -> void:
	var modifiers := TideTower.blessing_modifiers(blessings)
	if rule == TideTower.RULE_COLD:
		modifiers.append(StatModifier.make(Stat.DAMAGE_TAKEN, TideTower.COLD_DAMAGE, StatModifier.Op.PERCENT))
	if modifiers.is_empty():
		return
	director.player.add_buff(BUFF, modifiers, 1.0e9)


func _spawn_wave() -> void:
	var members: Array = _waves[wave]
	var level := TideTower.level_of(floor)
	var before := EnemyScaling.zone_levels
	EnemyScaling.zone_levels = Vector2i(level, level)
	for k in members.size():
		var kind: StringName = members[k][0]
		var title: String = members[k][1]
		var at := tide.spawn_point(k, members.size(), floor * 0.7 + wave * 1.3)
		if title == "boss":
			_spawn_boss(kind)
			continue
		var scene: PackedScene = director.spawner.camp_scenes.get(kind)
		if scene == null:
			continue
		var affix: StringName = members[k][2]
		var enemy: Enemy
		if affix != &"":
			enemy = scene.instantiate() as Enemy
			enemy.data = EliteAffix.make_data(enemy.data, affix)
			director.spawner.add_extra(enemy, at)
			CombatFX.spawn_puff(enemy.global_position)
		else:
			enemy = director.spawner.spawn_special(scene, 0.0, at, true, title)
		_quicken(enemy)
	EnemyScaling.zone_levels = before
	if _waves.size() > 1:
		director.hud.show_toast("Oleada %d de %d" % [wave + 1, _waves.size()], COLOR, 1.3)


func _spawn_boss(id: StringName) -> void:
	var scene: PackedScene = load("res://scenes/enemies/%s.tscn" % id)
	var leader := "Centinela de ceniza" if id == &"ash_sentinel" else ""
	var at := Vector3(-3.5, 0, -3.5)
	var boss: Enemy = director.spawner.spawn_special(scene, 0.0, at, true, leader)
	if boss:
		director.hud.boss_bar.show_boss(boss, TideTower.BOSS_NAMES[id])
		_quicken(boss)


## Marea viva: los enemigos andan más rápido (su ficha ya es una copia: va escalada al piso).
func _quicken(enemy: Enemy) -> void:
	if enemy == null or rule != TideTower.RULE_SWIFT:
		return
	enemy.data = enemy.data.duplicate() as EnemyData
	enemy.data.move_speed *= TideTower.SWIFT_SPEED


func _show_status() -> void:
	if not running:
		return
	var what := "Jefe" if TideTower.is_boss_floor(floor) else "Oleada %d de %d" % [clampi(wave + 1, 1, _waves.size()), _waves.size()]
	director.hud.notice.hold("PISO %d · %s" % [floor, TideTower.rule_name(rule).to_upper()], "%s · %s" % [what, TideTower.format_time(time)], COLOR)
