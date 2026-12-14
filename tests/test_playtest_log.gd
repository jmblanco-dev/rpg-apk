extends "res://tests/test_case.gd"
## Registro de partida (PlaytestLog): el resumen que se copia desde Ajustes.


func _sample() -> Dictionary:
	return {"format": PlaytestLog.FORMAT, "version": "0.50.4", "device": "Pixel", "screen": "2340×1080", "quality": "alta",
		"created": "2026-12-14 20:00", "play_s": 1830.0, "loads": 4,
		"zones": {"Bosque": {"s": 100, "fps_sum": 5500, "fps_min": 24, "low_s": 10, "hitches": 3, "causes": {"golpe": 2, "?": 1}}},
		"quests": {"r1_seeds": {"title": "Semillas perdidas", "t": 60.0, "lv": 2, "deaths": 1, "done_t": 660.0, "done_lv": 4},
			"r1_temple": {"title": "El templo", "t": 700.0, "lv": 4, "deaths": 2}},
		"levels": [{"t": 120.0, "lv": 3, "zone": "Bosque"}],
		"milestones": [],
		"deaths": [{"t": 400.0, "lv": 3, "zone": "Bosque", "at": [10.0, -20.0], "by": "Lobo de ceniza"}],
		"events": [{"t": 900.0, "lv": 4, "zone": "Templo · piso 1", "kind": "puzzle antorchas", "detail": "orden equivocado"}]}


func test_summary_reads_well() -> void:
	var text := PlaytestLog.summary(_sample())
	assert_true(text.contains("Bosque — 1 min 40 s: media 55 FPS, mínimo 24, 10 % bajo 30, 3 tirones (golpe ×2"), "rendimiento por lugar")
	assert_true(text.contains("Semillas perdidas: 1 min 00 s → 11 min 00 s (10 min 00 s), nv 2→4, 1 muertes"), "misión acabada con su duración")
	assert_true(text.contains("El templo: empezada en 11 min 40 s (nv 4), sin acabar, 2 muertes"), "misión en curso")
	assert_true(text.contains("nv 3 en 2 min 00 s"), "niveles")
	assert_true(text.contains("por Lobo de ceniza"), "quién te mató")
	assert_true(text.contains("puzzle antorchas — orden equivocado"), "fallos de puzzle")


func test_empty_log_says_so() -> void:
	assert_true(PlaytestLog.summary({}).begins_with("Aún no hay nada"))


func test_clock() -> void:
	assert_eq(PlaytestLog.clock(42.0), "42 s")
	assert_eq(PlaytestLog.clock(95.0), "1 min 35 s")
	assert_eq(PlaytestLog.clock(3725.0), "1 h 02 min")
