extends SceneTree
## Genera las armas avanzadas del Bosque (una por estilo; las da el Ciervo de Ceniza y se
## mejoran con escamas de Sylvaryn, v0.82.0) y, con --boss, el Rey Limo y su escena.
## Sólo crea las que aún no existen: las que ya están se ajustaron a mano después (el
## Hachón de brasa mantiene 5 cargas de Impulso aunque el mandoble bajó a 4) y rehacerlas
## desde su arma base lo pisaba. Con --all se rehacen todas. Después hay que regenerar las
## pasivas (y el botín sólo con --boss: make_loot.gd también reescribe los cofres de la
## tienda, lee su aviso):
##   Godot --headless --path . -s res://tools/items/make_advanced.gd
##   Godot --headless --path . -s res://tools/items/make_passives.gd

const REGION := &"forest"
const ESSENCE := &"sylvaryn_scale"

## [id, nombre, descripción, base, color de hoja, color de acento, color del tajo]
const WEAPONS := {
	"knight_sword": ["antler_aegis", "Égida de Asta", "Espada y escudo hechos con la cornamenta que el Ciervo de Ceniza dejó al caer. Aún guarda brasas: lo que golpea, rebota.", Color(0.95, 0.88, 0.72), Color(1.0, 0.55, 0.25), Color(1.0, 0.72, 0.42)],
	"greatsword": ["ember_cleaver", "Hoja de Ceniza Viva", "Un mandoble templado en las brasas del Ciervo de Ceniza. Donde corta, la ceniza vuelve a ser verde.", Color(0.8, 0.76, 0.74), Color(1.0, 0.5, 0.2), Color(1.0, 0.64, 0.32)],
	"twin_daggers": ["bark_fangs", "Colmillos de Corteza", "Dos hojas de corteza viva del templo, rápidas como el salto de un ciervo.", Color(0.58, 0.95, 0.6), Color(1.0, 0.75, 0.35), Color(0.62, 1.0, 0.62)],
	"arcane_staff": ["sap_staff", "Báculo de Savia", "Una rama del corazón del templo con una gota de savia que guarda Éter.", Color(1.0, 0.72, 0.3), Color(0.45, 0.9, 0.4), Color(1.0, 0.82, 0.42)],
	"hunter_bow": ["ivy_bow", "Arco de Hiedra", "Tejo claro del templo abrazado por hiedra viva. La cuerda es un hilo de savia: ni se rompe ni se afloja.", Color(0.93, 0.88, 0.72), Color(0.6, 0.9, 0.3), Color(0.78, 1.0, 0.45)],
}


func _initialize() -> void:
	# v0.82.0: el Rey Limo ya está ajustado a mano (subjefe del templo): sólo con --boss.
	if OS.get_cmdline_user_args().has("--boss"):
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
	var all := OS.get_cmdline_user_args().has("--all")
	var made := 0
	for base_id: String in WEAPONS:
		var spec: Array = WEAPONS[base_id]
		if not all and ResourceLoader.exists("res://resources/weapons/%s.tres" % spec[0]):
			continue
		made += 1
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
	print("armas avanzadas: %d (%d nuevas o rehechas)" % [WEAPONS.size(), made])
