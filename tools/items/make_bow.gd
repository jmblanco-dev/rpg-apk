extends SceneTree
## Genera el arco (resources/weapons/hunter_bow.tres) y lo añade al catálogo.
##   Godot --headless --path . -s res://tools/items/make_bow.gd
## Sistema de personaje 4/4 (v0.46.0): Agilidad 80 % · Intelecto 20 %, crítico por
## Agilidad. Ataque básico: flecha física a distancia. Pasiva: Lejanía (más daño
## cuanto más lejos está el enemigo). Habilidades iniciales: Disparo perforante
## (estándar) y Lluvia de flechas (ulti); las otras tres, en su rama de talentos
## (tools/progression/make_talents.gd).

const PATH := "res://resources/weapons/hunter_bow.tres"
const CATALOG := "res://resources/weapons/catalog.tres"


func _initialize() -> void:
	var bow := WeaponData.new()
	bow.variant_id = &"hunter_bow"
	bow.family_id = &"bow"
	bow.display_name = "Arco de cazador"
	bow.description = "Flechas rápidas desde lejos. Cuanto más lejos está tu presa, más duele."
	bow.style = WeaponData.Style.BOW
	bow.scaling_text = "Agilidad"
	bow.base_damage = 11
	bow.damage_per_level = 2
	bow.attacks_per_second = 1.6
	bow.attack_range = 9.0
	bow.arc_degrees = 30.0
	bow.knockback = 2.0
	bow.damage_type = WeaponData.DamageType.PHYSICAL
	bow.attack_move_multiplier = 0.75
	bow.combo_length = 0
	var arrow := ProjectileData.new()
	arrow.speed = 24.0
	arrow.max_distance = 10.0
	arrow.hit_radius = 0.45
	arrow.explosion_radius = 0.0
	arrow.size = 0.2
	arrow.color = Color(1.0, 0.85, 0.5)
	arrow.elongated = true
	arrow.arrow_model = true
	bow.projectile = arrow

	var passive := DistancePassive.new()
	passive.display_name = "Lejanía"
	passive.description = "Hasta +35 % de daño cuanto más lejos está el enemigo (máximo a 9 m)."
	bow.passive = passive

	var pierce := ShotSkill.new()
	pierce.display_name = "Disparo perforante"
	pierce.description = "Una flecha cargada que atraviesa a todos los enemigos en línea."
	pierce.icon = WeaponSkill.Icon.ARROW
	pierce.color = Color(1.0, 0.8, 0.4)
	pierce.cooldown = 6.0
	pierce.stamina_cost = 15.0
	pierce.damage_multiplier = 2.2
	pierce.knockback = 5.0
	pierce.cast_time = 0.35
	var heavy := ProjectileData.new()
	heavy.speed = 30.0
	heavy.max_distance = 14.0
	heavy.hit_radius = 0.7
	heavy.size = 0.32
	heavy.color = Color(1.0, 0.8, 0.4)
	heavy.pierce = true
	heavy.hit_once = true
	heavy.elongated = true
	heavy.arrow_model = true
	heavy.tick_interval = 0.03
	pierce.projectile = heavy
	pierce.clip = &"Ranged_Magic_Shoot"
	pierce.clip_contact = 0.35
	pierce.clip_total = 0.6
	bow.skill = pierce

	var rain := BurstSkill.new()
	rain.display_name = "Lluvia de flechas"
	rain.description = "Una lluvia de flechas cae sobre tu objetivo: mucho daño en área y los deja aturdidos."
	rain.icon = WeaponSkill.Icon.METEOR
	rain.color = Color(1.0, 0.7, 0.35)
	rain.fx_color = Color(1.0, 0.75, 0.4)
	rain.cooldown = 16.0
	rain.damage_multiplier = 3.2
	rain.knockback = 3.0
	rain.radius = 3.5
	rain.forward_offset = 7.0
	rain.at_target = true
	rain.stun_time = 0.8
	# 0.8 s de lanzamiento: el aviso en el suelo da tiempo a verlo (y a los enemigos no).
	rain.cast_time = 0.8
	rain.recover = 0.25
	rain.falling_arrows = 12
	rain.icon = WeaponSkill.Icon.ARROW
	rain.clip = &"Ranged_Magic_Raise"
	rain.clip_contact = 0.8
	rain.clip_total = 1.05
	bow.ultimate = rain

	bow.blade_color = Color(0.62, 0.42, 0.25)
	bow.accent_color = Color(0.5, 0.33, 0.2)
	bow.slash_color = Color(1.0, 0.85, 0.5)
	bow.hit_weight = 0.7
	var error := ResourceSaver.save(bow, PATH)
	if error != OK:
		push_error("No se pudo guardar el arco (%d)" % error)
	var catalog := load(CATALOG) as WeaponCatalog
	var saved := load(PATH) as WeaponData
	var present := false
	for weapon in catalog.weapons:
		if weapon.variant_id == saved.variant_id:
			present = true
	if not present:
		# Detrás de los básicos, antes de las avanzadas.
		var index := 0
		for weapon in catalog.weapons:
			if not weapon.advanced:
				index += 1
		catalog.weapons.insert(index, saved)
		ResourceSaver.save(catalog, CATALOG)
	print("Arco guardado; armas en el catálogo: %d" % catalog.weapons.size())
	quit()
