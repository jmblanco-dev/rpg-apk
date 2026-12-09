extends "res://tests/test_case.gd"
## Animación del héroe (clips de KayKit en HeroClips) y muelle de deformación de enemigos.

var catalog: WeaponCatalog


func before_each() -> void:
	catalog = WeaponCatalog.get_default()


func test_every_weapon_has_its_clips() -> void:
	for weapon in catalog.weapons:
		for clip in HeroClips.clips_for(weapon):
			assert_true(HeroClips.has(clip), "%s tiene %s" % [weapon.variant_id, clip])
	var library := HeroClips.library()
	assert_true(library.get_animation(HeroClips.idle(WeaponData.Style.SWORD_SHIELD)).loop_mode == Animation.LOOP_LINEAR, "la espera es un bucle")
	assert_true(library.get_animation(HeroClips.RUN).loop_mode == Animation.LOOP_LINEAR, "correr es un bucle")
	assert_true(library.get_animation(HeroClips.DEATH).loop_mode == Animation.LOOP_NONE, "la muerte no se repite")


func test_clips_drive_the_character_skeleton() -> void:
	# Las pistas apuntan a huesos que existen en todos los personajes elegibles.
	var anim := HeroClips.library().get_animation(HeroClips.RUN)
	for look in HeroAppearance.ids():
		var character := HeroAppearance.by_id(look).model_scene.instantiate()
		var skeleton := character.get_node_or_null(HeroClips.SKELETON) as Skeleton3D
		assert_true(skeleton != null, "%s tiene el esqueleto Rig_Medium" % look)
		if skeleton:
			for track in anim.get_track_count():
				var path := anim.track_get_path(track)
				assert_true(skeleton.find_bone(path.get_concatenated_subnames()) >= 0, "%s: el hueso %s existe" % [look, path])
			for bone: String in HeroClips.UPPER_BONES:
				assert_true(skeleton.find_bone(bone) >= 0, "%s: hueso del tren superior %s" % [look, bone])
		character.free()


func test_root_does_not_move_the_character() -> void:
	# El desplazamiento lo hace la física: ningún clip traslada la raíz.
	var library := HeroClips.library()
	var root := NodePath(HeroClips.SKELETON + ":root")
	for clip in library.get_animation_list():
		var anim := library.get_animation(clip)
		assert_eq(anim.find_track(root, Animation.TYPE_POSITION_3D), -1, "%s no traslada la raíz" % clip)


func test_attacks_hit_at_damage_frame() -> void:
	# El clip se encaja para que su impacto caiga cuando el combate aplica el daño.
	for weapon in catalog.weapons:
		var clips := HeroClips.attacks(weapon.style)
		clips.append(HeroClips.finisher(weapon.style))
		for duration: float in [0.2, 0.45, 0.8]:
			var contact_at := duration * 0.32 / 0.62
			for clip in clips:
				var fitted := PlayerAnimator.fit(clip, contact_at, duration)
				var speed: float = fitted[0]
				var offset: float = fitted[1]
				var span: float = fitted[2]
				var lands := (HeroClips.contact(clip) - offset) / speed
				assert_true(absf(lands - contact_at) < 0.03 or speed <= PlayerAnimator.MIN_SPEED + 0.001, "%s/%s (%.2f s): golpea a %.3f s, el daño a %.3f s" % [weapon.variant_id, clip, duration, lands, contact_at])
				assert_true(speed <= PlayerAnimator.MAX_SPEED + 0.001 and offset >= 0.0, "%s: velocidad y desfase válidos" % clip)
				assert_true(offset + span <= HeroClips.length(clip) + 0.001 and span > HeroClips.contact(clip) - offset, "%s: el tramo incluye el golpe y no se sale del clip" % clip)


func test_contacts_are_inside_clips() -> void:
	for weapon in catalog.weapons:
		for clip in HeroClips.attacks(weapon.style) + [HeroClips.finisher(weapon.style)]:
			var contact := HeroClips.contact(clip)
			assert_true(contact > 0.05 and contact < HeroClips.length(clip), "%s: impacto dentro del clip (%.2f)" % [clip, contact])


func test_skills_have_a_clip_and_duration() -> void:
	for weapon in catalog.weapons:
		for skill: WeaponSkill in [weapon.skill, weapon.ultimate]:
			if skill == null:
				continue
			var spec := HeroClips.skill(skill)
			assert_true(HeroClips.has(spec["clip"]), "%s: %s existe" % [skill.display_name, spec["clip"]])
			assert_true(float(spec["total"]) > 0.2, "%s dura algo" % skill.display_name)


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
