class_name BossPhase
extends Node
## Segunda fase de los jefes (v0.76.0). Enemy lo añade a todo jefe (EnemyData.Rank.BOSS).
## Con la vida a la mitad (RATIO):
##   - Se nota: destello rojo, onda, temblor, rugido y el aviso «¡X se enfurece!». Las IA
##     que ya se enfurecían (Raíz Apagada, Ciervo) siguen igual; ahora se ve.
##   - Lluvia de golpes: cada `every` s, `rain` círculos en el suelo alrededor del héroe
##     (uno justo debajo) que se llenan y estallan. Se esquivan saliendo del círculo.
##   - Algunos llaman a su séquito (los limos) una vez.
## Tus estadísticas: 72 min y ninguna caída; los jefes caían en 20–40 s. Esto les da un
## momento propio sin subirles la vida.

const RATIO := 0.5
const RAIN_FIRST := 2.5
const RAIN_RADIUS := 1.7
const RAIN_DELAY := 1.15
const RAIN_SPREAD := 3.6
const RAIN_DAMAGE := 0.75
const ENRAGE_COLOR := Color(1.0, 0.35, 0.25)

## id → {epithet, rain (círculos), every (s), minion (escena), minions}
const BOSSES := {
	&"gel_guard": {"epithet": "Guardián del claro", "rain": 2, "every": 9.0, "minion": "res://scenes/enemies/dim_slime.tscn", "minions": 2},
	&"withered_root": {"epithet": "Corazón seco del bosque", "rain": 3, "every": 8.0},
	&"slime_king": {"epithet": "Señor del lodo gris", "rain": 3, "every": 8.0, "minion": "res://scenes/enemies/slime.tscn", "minions": 2},
	&"ash_stag": {"epithet": "Guardián de la ceniza", "rain": 4, "every": 7.0},
}

signal phase_changed(phase: int)

var enemy: Enemy
var phase := 1
var config: Dictionary = {}
var _rain_timer := RAIN_FIRST
var _strikes: Array[Dictionary] = []


static func epithet(id: StringName) -> String:
	return str(BOSSES.get(id, {}).get("epithet", ""))


func setup(owner_enemy: Enemy) -> void:
	enemy = owner_enemy
	config = BOSSES.get(enemy.data.id, {})
	name = "BossPhase"
	# v1.0: un jefe que no está en la tabla (Sylvaryn, con sus tres fases propias) no
	# recibe la fase genérica: antes le caía la lluvia por defecto y un «¡se enfurece!» al
	# 50 %, entre sus propios cambios de fase del 60 % y el 25 %.
	if config.is_empty():
		set_physics_process(false)


func _physics_process(delta: float) -> void:
	_tick_strikes(delta)
	if enemy == null or not enemy.is_alive() or enemy.dormant:
		return
	if phase == 1:
		if enemy.health.get_ratio() <= RATIO:
			enter_phase_two()
		return
	var player := _player()
	if player == null or TargetFinder.flat_distance(player.global_position, enemy.global_position) > enemy.data.aggro_range * 1.6:
		return
	_rain_timer -= delta
	if _rain_timer <= 0.0:
		_rain_timer = float(config.get("every", 8.0))
		rain(player.global_position)


func enter_phase_two() -> void:
	if phase >= 2:
		return
	phase = 2
	_rain_timer = RAIN_FIRST
	var at := enemy.global_position
	if enemy.model.has_method("flash"):
		enemy.model.call("flash", Color(ENRAGE_COLOR, 0.55), 0.35)
	CombatFX.shockwave(at, Color(ENRAGE_COLOR, 0.9), 6.5, 0.6)
	CombatFX.burst(at + Vector3(0, enemy.data.bar_height * 0.6, 0), Color(1.6, 0.5, 0.35), 26, 6.0, 0.14, 0.6, -6.0, 180.0)
	CombatFX.shake(0.45)
	Sfx.play(Sfx.BOSS_DIE, -4.0)
	GameSettings.vibrate(GameSettings.Haptic.BIG_KILL)
	var hud: Variant = get_tree().current_scene.get(&"hud") if get_tree().current_scene else null
	if hud and hud is Node and (hud as Node).has_method(&"show_toast"):
		hud.show_toast("¡%s se enfurece!" % enemy.data.display_name, ENRAGE_COLOR, 2.2)
	_call_minions()
	MechanicTips.notify(&"boss_rain")
	phase_changed.emit(phase)


## Círculos que se llenan y estallan: uno bajo el héroe, el resto alrededor.
func rain(center: Vector3) -> void:
	var count := int(config.get("rain", 3))
	var arena := enemy.get_parent()
	for k in count:
		var at := center
		if k > 0:
			var angle := TAU * k / maxf(1.0, count - 1.0) + randf() * 0.6
			at += Vector3(cos(angle), 0, sin(angle)) * randf_range(RAIN_SPREAD * 0.55, RAIN_SPREAD)
		at.y = Ground.height_at(at)
		var marker := CombatFX.create_ground_marker(RAIN_RADIUS, Color(ENRAGE_COLOR, 0.9), CombatFX.Marker.DANGER)
		marker.name = "BossStrike"
		arena.add_child(marker)
		marker.global_position = at + Vector3(0, 0.05, 0)
		marker.scale = Vector3(RAIN_RADIUS, 1, RAIN_RADIUS)
		marker.set_instance_shader_parameter(&"tint", Color(ENRAGE_COLOR, 0.9))
		marker.set_instance_shader_parameter(&"fill", 0.02)
		_strikes.append({"marker": marker, "at": at, "time": RAIN_DELAY + k * 0.12, "total": RAIN_DELAY + k * 0.12})


func strikes_pending() -> int:
	return _strikes.size()


func _tick_strikes(delta: float) -> void:
	if _strikes.is_empty():
		return
	# v1.0: muerto el jefe, sus círculos pendientes se apagan sin estallar (antes podían
	# pegar durante la cámara lenta de la victoria).
	if enemy == null or not is_instance_valid(enemy) or not enemy.is_alive():
		for strike in _strikes:
			if is_instance_valid(strike["marker"]):
				(strike["marker"] as Node).queue_free()
		_strikes.clear()
		return
	var still: Array[Dictionary] = []
	for strike in _strikes:
		var marker := strike["marker"] as MeshInstance3D
		if not is_instance_valid(marker):
			continue
		strike["time"] = float(strike["time"]) - delta
		marker.set_instance_shader_parameter(&"fill", clampf(1.0 - float(strike["time"]) / float(strike["total"]), 0.02, 1.0))
		if float(strike["time"]) > 0.0:
			still.append(strike)
			continue
		var at: Vector3 = strike["at"]
		marker.queue_free()
		CombatFX.burst(at + Vector3(0, 0.3, 0), Color(1.5, 0.55, 0.35), 14, 5.0, 0.12, 0.45, -8.0, 70.0)
		CombatFX.shockwave(at, Color(ENRAGE_COLOR, 0.8), RAIN_RADIUS * 1.2, 0.3)
		var player := _player()
		if player and enemy and is_instance_valid(enemy) and TargetFinder.flat_distance(at, player.global_position) <= RAIN_RADIUS + 0.25:
			player.receive_hit(maxi(1, roundi(enemy.data.attack_damage * RAIN_DAMAGE)), at, 6.0)
	_strikes = still


func _call_minions() -> void:
	var count := int(config.get("minions", 0))
	if count <= 0:
		return
	var scene := load(str(config["minion"])) as PackedScene
	var spawner := get_tree().current_scene.get_node_or_null(^"EnemySpawner") as EnemySpawner if get_tree().current_scene else null
	if scene == null or spawner == null:
		return
	for k in count:
		var angle := TAU * k / count + 0.7
		spawner.spawn_special(scene, 0.0, enemy.global_position + Vector3(cos(angle), 0, sin(angle)) * 3.0, true)


func _player() -> Player:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	return player if player and not player.health.is_dead else null


func _exit_tree() -> void:
	for strike in _strikes:
		if is_instance_valid(strike["marker"]):
			(strike["marker"] as Node).queue_free()
	_strikes.clear()
