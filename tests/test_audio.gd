extends "res://tests/test_case.gd"
## Sistema de sonido (Sfx + SoundBank) con un sonido sintético de silencio.


func _tone() -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = 8000
	var samples := PackedByteArray()
	samples.resize(8000)  # 1 s de silencio
	wav.data = samples
	return wav


func _bank() -> SoundBank:
	var bank := SoundBank.new()
	for row: Array in [[&"hit", 0.05, 2, false], [&"tap", 0.0, 1, false], [&"song", 0.0, 1, true]]:
		var event := SoundEvent.new()
		event.id = row[0]
		event.streams = [_tone()]
		event.min_interval = row[1]
		event.max_voices = row[2]
		event.is_music = row[3]
		bank.events.append(event)
	var empty := SoundEvent.new()
	empty.id = &"silent"
	bank.events.append(empty)
	return bank


func before_each() -> void:
	Sfx.use_bank(_bank())


func test_plays_known_events_only() -> void:
	assert_true(Sfx.play(&"hit"), "un evento con sonido suena")
	assert_false(Sfx.play(&"nope"), "un evento desconocido no hace nada")
	assert_false(Sfx.play(&"silent"), "un evento sin archivos no hace nada")
	assert_false(Sfx.play(&"song"), "la música no se reproduce como efecto")


func test_min_interval_and_voices() -> void:
	assert_true(Sfx.play(&"hit"))
	assert_false(Sfx.play(&"hit"), "dos golpes en el mismo instante: uno")
	assert_eq(Sfx.played.get(&"hit", 0), 1)
	assert_true(Sfx.play(&"tap"))
	Sfx._last_play.erase(&"tap")
	assert_false(Sfx.play(&"tap"), "máximo de voces alcanzado")


func test_effects_go_through_sfx_bus() -> void:
	Sfx.play(&"hit")
	var buses := Sfx._pool.map(func(p: AudioStreamPlayer) -> StringName: return p.bus)
	assert_true(buses.has(GameSettings.SFX_BUS), "sale por el bus de efectos (volumen de Ajustes)")
	assert_true(AudioServer.get_bus_index(GameSettings.SFX_BUS) >= 0)


func test_project_bank_covers_every_event() -> void:
	var bank := load(Sfx.BANK_PATH) as SoundBank
	assert_true(bank != null, "existe el banco de sonidos")
	for id: StringName in [Sfx.SWING, Sfx.HIT, Sfx.CRIT, Sfx.BLOCK, Sfx.DODGE, Sfx.HURT, Sfx.ENEMY_DIE,
			Sfx.BOSS_DIE, Sfx.SKILL, Sfx.SKILL_FAIL, Sfx.LEVEL_UP, Sfx.MASTERY_UP, Sfx.PLAYER_DIE,
			Sfx.UI_TAP, Sfx.UI_OPEN, Sfx.UI_CLOSE, Sfx.MUSIC_TITLE, Sfx.MUSIC_FIELD,
			Sfx.FLAME_LIGHT, Sfx.SEAL_OPEN, Sfx.LOCK_OPEN, Sfx.ITEM_GET]:
		assert_true(bank.find(id) != null and not bank.find(id).streams.is_empty(), "el banco define %s" % id)
	assert_true(bank.find(Sfx.MUSIC_FIELD).is_music and not bank.find(Sfx.HIT).is_music)
	Sfx.use_bank(null)


func test_weapon_events_fall_back_to_generic() -> void:
	var specific := SoundEvent.new()
	specific.id = &"hit_staff"
	specific.streams = [_tone()]
	specific.pitch = 1.5
	specific.pitch_jitter = 0.0
	Sfx.bank.events.append(specific)
	assert_eq(Sfx.weapon_event(&"hit", &"staff"), &"hit_staff", "el bastón usa su propio golpe")
	assert_eq(Sfx.weapon_event(&"hit", &"sword"), &"hit", "sin variante propia: el genérico")
	assert_eq(Sfx.weapon_event(&"hit", &""), &"hit", "sin arma: el genérico")
	assert_true(Sfx.play_weapon(&"hit", &"staff"))
	var player: AudioStreamPlayer = Sfx._pool.filter(func(p: AudioStreamPlayer) -> bool: return p.get_meta(&"event", &"") == &"hit_staff")[0]
	assert_eq(player.pitch_scale, 1.5, "se aplica el tono base del evento")


func test_project_bank_has_weapon_sounds() -> void:
	var bank := load(Sfx.BANK_PATH) as SoundBank
	for family: String in ["greatsword", "dagger", "staff"]:
		for base: String in ["swing", "hit", "crit"]:
			var event := bank.find(StringName("%s_%s" % [base, family]))
			assert_true(event != null and not event.streams.is_empty(), "el banco define %s_%s" % [base, family])
	assert_true(bank.find(&"swing_greatsword").streams[0] is AudioStreamWAV, "el tajo del mandoble es sintetizado")
	Sfx.use_bank(null)


func test_impact_ducks_the_swing_tail() -> void:
	var swing := SoundEvent.new()
	swing.id = &"swing_greatsword"
	swing.streams = [_tone()]
	var hit := SoundEvent.new()
	hit.id = &"hit_greatsword"
	hit.streams = [_tone()]
	hit.duck_prefix = &"swing"
	hit.duck_db = -12.0
	Sfx.bank.events.append_array([swing, hit])
	assert_true(Sfx.play(&"swing_greatsword"))
	assert_true(Sfx.play(&"hit_greatsword"))
	assert_eq(Sfx.ducked.get(&"swing_greatsword", 0), 1, "el impacto atenúa el tajo que sigue sonando")
	# (Otro evento propio: los tonos de 1 s de otros tests pueden ocupar las voces de "hit".)
	var plain := SoundEvent.new()
	plain.id = &"thud"
	plain.streams = [_tone()]
	Sfx.bank.events.append(plain)
	assert_true(Sfx.play(&"thud"))
	assert_eq(Sfx.ducked.get(&"swing_greatsword", 0), 1, "un evento sin prefijo no atenúa nada")


func test_blade_sounds_are_tuned_to_the_hit() -> void:
	Sfx.use_bank(null)
	var bank := Sfx._bank()
	for id: StringName in [&"swing", &"hit", &"crit", &"swing_dagger", &"hit_dagger", &"crit_dagger", &"crit_greatsword"]:
		var event := bank.find(id)
		assert_true(event != null and not event.streams.is_empty(), "%s existe" % id)
		for stream in event.streams:
			assert_true(stream.resource_path.get_file().begins_with("gen_"), "%s usa sonido propio (%s)" % [id, stream.resource_path.get_file()])
	for id: StringName in [&"hit", &"crit", &"hit_dagger", &"crit_dagger", &"hit_greatsword", &"crit_greatsword", &"hit_staff"]:
		assert_true(bank.find(id).duck_db <= -24.0, "%s apaga el tajo al golpear" % id)
	# El tajo llega a su máximo antes del golpe (espada: golpea a los 0,2 s).
	assert_true(bank.find(&"swing").streams[0].get_length() < 0.3, "el tajo de espada es corto")
	assert_true(bank.find(&"hit").volume_db > bank.find(&"swing").volume_db, "el golpe suena por encima del tajo")


## Sonido ambiente (v0.50.4): los fondos se repiten sin corte y el bosque gris
## suena distinto del vivo.
func test_ambience_beds_loop() -> void:
	for id in ["amb_forest_grey", "amb_forest_alive", "amb_water", "amb_cave", "amb_temple"]:
		var looped := Ambience.stream(id, true) as AudioStreamWAV
		assert_true(looped != null, "existe %s" % id)
		if looped:
			assert_eq(looped.loop_mode, AudioStreamWAV.LOOP_FORWARD, "%s en bucle" % id)
			assert_true(looped.loop_end > looped.mix_rate * 7, "%s dura ~8 s" % id)
	var once := Ambience.stream("amb_cave") as AudioStreamWAV
	assert_true(once.loop_mode != AudioStreamWAV.LOOP_FORWARD, "la copia en bucle no cambia el original")
	for group: StringName in Ambience.ACCENTS:
		for file: String in Ambience.ACCENTS[group][0]:
			assert_true(Ambience.stream(file) != null, "existe %s" % file)


func test_ambience_follows_forest_life() -> void:
	var ambience := Ambience.new()
	ambience.place = RegionOne.FOREST
	var birds := 0
	ambience.life = 1.0
	for i in 50:
		if ambience._pick_accent()[0] == &"bird":
			birds += 1
	assert_eq(birds, 50, "bosque vivo: pájaros")
	ambience.life = 0.0
	for i in 50:
		assert_true(ambience._pick_accent()[0] != &"bird", "bosque gris: sin pájaros")
	ambience.free()


## v0.75.0: en la gruta de la cascada, gotas con eco; en el templo también suenan.
func test_grotto_and_temple_drip() -> void:
	var ambience := Ambience.new()
	ambience.place = RegionOne.FOREST
	ambience.in_grotto = true
	ambience.life = 1.0
	assert_eq(ambience._pick_accent()[0], &"deep_drip", "en la gruta, gotas aunque el bosque viva")
	ambience.place = RegionOne.TEMPLE
	var drips := 0
	for i in 60:
		if ambience._pick_accent()[0] == &"deep_drip":
			drips += 1
	assert_true(drips > 10 and drips < 50, "el templo mezcla gotas, campanas y piedras (%d)" % drips)
	assert_true(Ambience.stream("grotto_drip_1") != null, "las gotas de la gruta existen")
	ambience.free()
