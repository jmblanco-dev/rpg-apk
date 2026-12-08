extends "res://tests/test_case.gd"
## Animación del héroe (HeroAnimations) y muelle de deformación de enemigos.

const CLIPS := [&"RESET", &"idle", &"run_fwd", &"run_back", &"run_left", &"run_right",
	&"attack_a", &"attack_b", &"finisher", &"skill_secondary", &"skill_main", &"roll", &"hurt", &"death"]
const CONTACT := 0.32 / 0.62

var catalog: WeaponCatalog


func before_each() -> void:
	catalog = WeaponCatalog.get_default()


func _track(anim: Animation, key: String) -> int:
	return anim.find_track(NodePath(HeroAnimations.TRACKS[key]), Animation.TYPE_VALUE)


func test_every_weapon_has_every_clip() -> void:
	for weapon in catalog.weapons:
		var library := HeroAnimations.build_library(weapon, 0.44, CONTACT)
		for clip: StringName in CLIPS:
			assert_true(library.has_animation(clip), "%s tiene %s" % [weapon.variant_id, clip])
		assert_true(library.get_animation(&"idle").loop_mode == Animation.LOOP_LINEAR, "la espera es un bucle")
		assert_true(library.get_animation(&"death").loop_mode == Animation.LOOP_NONE, "la muerte no se repite")


func test_tracks_point_to_model_joints() -> void:
	var model := KnightModel.new()
	model._ready()
	for key: String in HeroAnimations.TRACKS:
		var path := NodePath(HeroAnimations.TRACKS[key])
		var node := model.get_node_or_null(NodePath(path.get_concatenated_names()))
		assert_true(node is Node3D, "la pista %s encuentra su articulación" % path)
	assert_true(model.elbow_r.get_parent() == model.arm_r and model.knee_l.get_parent() == model.leg_l, "codos y rodillas cuelgan de su extremidad")
	assert_true(model.sword.get_parent() == model.elbow_r and model.arm_r.get_parent() == model.chest, "el arma va en la mano y el brazo en el torso")
	model.free()


func test_attack_hits_at_damage_frame() -> void:
	# El brazo llega a la pose de impacto justo cuando el combate aplica el daño.
	for weapon in catalog.weapons:
		var anim := HeroAnimations.build_library(weapon, 0.44, CONTACT).get_animation(&"attack_a")
		var track := _track(anim, "arm_r" if weapon.style != WeaponData.Style.DAGGERS else "arm_r")
		var key := anim.track_find_key(track, CONTACT, Animation.FIND_MODE_APPROX)
		assert_true(key >= 0, "%s: hay fotograma clave en el impacto" % weapon.variant_id)
		var before := anim.value_track_interpolate(track, CONTACT * 0.86) as Vector3
		var at := anim.value_track_interpolate(track, CONTACT) as Vector3
		assert_true(before.distance_to(at) > 0.4, "%s: el golpe recorre el arco justo antes del impacto" % weapon.variant_id)
		var rest := HeroAnimations.rest_pose(weapon.style)
		assert_true((anim.value_track_interpolate(track, 1.0) as Vector3).distance_to(rest["arm_r"]) < 0.001, "%s: acaba en reposo" % weapon.variant_id)


func test_full_turns_finish_before_fade_out() -> void:
	# Las vueltas completas (voltereta, torbellino, tormenta, danza) deben volver
	# a ~0 antes del fundido: si no, la mezcla "desenrolla" el giro hacia atrás.
	for weapon in catalog.weapons:
		var library := HeroAnimations.build_library(weapon, 0.44, CONTACT)
		for clip: StringName in [&"roll", &"finisher", &"skill_secondary", &"skill_main"]:
			var anim := library.get_animation(clip)
			# El remate se estira a la duración del golpe: 0,35 s es más rápido que cualquier arma.
			var fade := PlayerAnimator.FULL_FADE_OUT / (0.35 if clip == &"finisher" else 1.0)
			var at_fade := anim.value_track_interpolate(_track(anim, "body"), anim.length - fade) as Vector3
			assert_true(absf(at_fade.x) < 1.0 and absf(at_fade.y) < 1.0, "%s/%s: el giro ya terminó al empezar el fundido (%s)" % [weapon.variant_id, clip, at_fade])


func test_roll_does_a_full_forward_flip() -> void:
	var anim := HeroAnimations.build_library(catalog.weapons[0], 0.44, CONTACT).get_animation(&"roll")
	var track := _track(anim, "body")
	var peak := 0.0
	for i in 40:
		peak = maxf(peak, (anim.value_track_interpolate(track, anim.length * i / 40.0) as Vector3).x)
	assert_true(peak > TAU * 0.9, "da una vuelta completa hacia delante (máx %f)" % peak)
	assert_true(is_equal_approx(anim.length, 0.44), "dura lo mismo que la esquiva")


func test_squash_spring_bounces_and_settles() -> void:
	var spring := SquashSpring.new(240.0, 9.0)
	spring.kick(Vector3(0.3, -0.3, 0.3))
	var crossed := false
	for i in 30:
		if spring.tick(1.0 / 60.0).y > 0.0:
			crossed = true
	assert_true(crossed, "rebota más allá del reposo (gelatina)")
	for i in 240:
		spring.tick(1.0 / 60.0)
	assert_true(spring.offset.length() < 0.001, "se asienta en reposo")
