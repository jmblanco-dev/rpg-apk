extends SceneTree
## Genera el jefe de la arena (Rey Limo), su escena y las armas avanzadas de la
## región (una por estilo). Después hay que regenerar el botín y las pasivas:
##   Godot --headless --path . -s res://tools/items/make_advanced.gd
##   Godot --headless --path . -s res://tools/items/make_loot.gd
##   Godot --headless --path . -s res://tools/items/make_passives.gd

const REGION := &"arena"
const ESSENCE := &"royal_essence"

## [id, nombre, descripción, base, color de hoja, color de acento, color del tajo]
const WEAPONS := {
	"knight_sword": ["royal_aegis", "Égida real", "Espada y escudo bañados en la gelatina dorada del Rey Limo. Lo que golpea, rebota.", Color(1.0, 0.92, 0.55), Color(0.45, 0.95, 0.45), Color(1.0, 0.9, 0.5)],
	"greatsword": ["royal_cleaver", "Cuchilla del Rey", "Un mandoble que cortó la corona del Rey Limo. Todavía tiembla.", Color(0.65, 1.0, 0.5), Color(1.0, 0.8, 0.3), Color(0.7, 1.0, 0.5)],
	"twin_daggers": ["royal_fangs", "Colmillos de gel", "Dos hojas translúcidas, rápidas como un salto de limo.", Color(0.55, 1.0, 0.75), Color(1.0, 0.85, 0.35), Color(0.6, 1.0, 0.8)],
	"arcane_staff": ["royal_scepter", "Cetro gelatinoso", "El cetro del Rey Limo. Su núcleo dorado guarda Éter.", Color(1.0, 0.85, 0.45), Color(0.5, 1.0, 0.55), Color(1.0, 0.9, 0.5)],
}


func _initialize() -> void:
	_make_boss()
	_make_weapons()
	quit()


func _make_boss() -> void:
	var boss := EnemyData.new()
	var path := "res://resources/enemies/slime_king.tres"
	if ResourceLoader.exists(path):
		boss = load(path) as EnemyData
	boss.id = &"slime_king"
	boss.display_name = "Rey Limo"
	boss.rank = EnemyData.Rank.BOSS
	boss.max_health = 900
	boss.body_radius = 1.35
	boss.bar_height = 3.2
	boss.knockback_scale = 0.12
	boss.model_scale = 2.4
	boss.move_speed = 2.4
	boss.aggro_range = 40.0
	boss.attack_damage = 26
	boss.attack_trigger_range = 6.0
	boss.attack_windup = 1.05
	boss.attack_duration = 0.5
	boss.impact_radius = 2.9
	boss.attack_knockback = 12.0
	boss.attack_cooldown = 2.0
	boss.recover_time = 1.0
	boss.xp_reward = 220
	boss.body_color = Color(0.5, 0.9, 0.38)
	boss.accent_color = Color(1.0, 0.78, 0.25)
	ResourceSaver.save(boss, path)
	# Escena: la del limo con sus datos y una colisión acorde a su tamaño.
	var scene := FileAccess.get_file_as_string("res://scenes/enemies/slime.tscn")
	scene = scene.replace("res://resources/enemies/slime.tres", path)
	scene = scene.replace("height = 1.0\nradius = 0.55", "height = 2.4\nradius = 1.35")
	scene = scene.replace("transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0.5, 0)", "transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1.2, 0)")
	scene = scene.replace('[node name="Slime"', '[node name="SlimeKing"')
	var file := FileAccess.open("res://scenes/enemies/slime_king.tscn", FileAccess.WRITE)
	file.store_string(scene)
	file.close()
	print("jefe: Rey Limo")


func _make_weapons() -> void:
	var catalog := load(WeaponCatalog.DEFAULT_PATH) as WeaponCatalog
	for base_id: String in WEAPONS:
		var spec: Array = WEAPONS[base_id]
		var base := load("res://resources/weapons/%s.tres" % base_id) as WeaponData
		var weapon := base.duplicate(false) as WeaponData
		weapon.variant_id = StringName(spec[0])
		weapon.display_name = spec[1]
		weapon.description = spec[2]
		weapon.base_damage = roundi(base.base_damage * 1.35)
		weapon.damage_per_level = base.damage_per_level + 1
		weapon.advanced = true
		weapon.region = REGION
		weapon.essence_id = ESSENCE
		weapon.blade_color = spec[3]
		weapon.accent_color = spec[4]
		weapon.slash_color = spec[5]
		# Modelo propio (tools/blender/<id>.py → assets/weapons/<id>.glb), si lo tiene.
		var model_path := "res://assets/weapons/%s.glb" % spec[0]
		weapon.model = load(model_path) as PackedScene if ResourceLoader.exists(model_path) else null
		var shield_path := "res://assets/weapons/%s_shield.glb" % spec[0]
		weapon.offhand_model = load(shield_path) as PackedScene if ResourceLoader.exists(shield_path) else null
		var path := "res://resources/weapons/%s.tres" % spec[0]
		ResourceSaver.save(weapon, path)
		if catalog.find(weapon.variant_id) == null:
			catalog.weapons.append(load(path) as WeaponData)
	ResourceSaver.save(catalog, WeaponCatalog.DEFAULT_PATH)
	print("armas avanzadas: %d" % WEAPONS.size())
