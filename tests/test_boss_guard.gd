extends "res://tests/test_case.gd"
## v1.0: freno de ráfagas de los jefes (BossGuard).


## La Tormenta arcana (seis meteoros seguidos) ya no quita media vida al Draco.
func test_ultimate_burst_is_softened() -> void:
	var guard := BossGuard.new(0.15)
	var max_health := 3000
	var health := max_health
	for i in 6:
		health -= guard.limit(250, health, max_health)
		guard.tick(0.14, max_health)
	var lost := max_health - health
	assert_true(lost < max_health * 0.3, "pierde menos del 30 %% (%d)" % lost)
	assert_true(lost > max_health * 0.15, "pero la ulti sigue pegando fuerte (%d)" % lost)


## El daño normal de un héroe (~4 % por segundo) nunca nota el freno.
func test_normal_damage_is_untouched() -> void:
	var guard := BossGuard.new(0.25)
	var max_health := 1500
	var health := max_health
	for i in 60:
		var hit := 30
		assert_eq(guard.limit(hit, health, max_health), hit, "golpe %d entero" % i)
		health -= hit
		guard.tick(0.5, max_health)


## Un golpe no se salta el umbral de fase: se queda justo en él (y eso cuenta como cruzarlo).
func test_phase_floor_stops_a_single_hit() -> void:
	var guard := BossGuard.new(1.0)
	var taken := guard.limit(900, 1000, 1000, 0.6)
	assert_eq(1000 - taken, 600, "se queda en el 60 %")
	assert_true((1000 - taken) / 1000.0 <= 0.6, "y la fase puede empezar")
	var guard2 := BossGuard.new(1.0)
	assert_eq(guard2.limit(50, 2983, 2983, 0.25), 50, "lejos del umbral no cambia nada")
	assert_true(float(2983 - guard2.limit(5000, 2983, 2983, 0.25)) / 2983.0 <= 0.25, "con vida impar también cruza")


## Sólo los jefes grandes llevan freno; los normales y los subjefes pequeños, no.
func test_only_big_bosses_get_a_guard() -> void:
	for path in ["slime_king", "ash_stag", "withered_root", "sylvaryn"]:
		var data := load("res://resources/enemies/%s.tres" % path) as EnemyData
		assert_true(data.rank == EnemyData.Rank.BOSS and data.max_health >= EnemyBrain.GUARD_MIN_HEALTH, "%s lleva freno" % path)
	for path in ["gel_guard", "ash_wolf", "root_wraith"]:
		var data := load("res://resources/enemies/%s.tres" % path) as EnemyData
		assert_false(data.rank == EnemyData.Rank.BOSS and data.max_health >= EnemyBrain.GUARD_MIN_HEALTH, "%s sin freno" % path)
