extends SceneTree
## Genera las pasivas de equipo (resources/items/passives/ y el catálogo).
##   Godot --headless --path . -s res://tools/items/make_passives.gd

const T := GearPassive.Trigger
const E := GearPassive.Effect

## [id, nombre, pieza, disparador, efecto, estadística, valores, duraciones, probabilidades, enfriamientos, color]
const PASSIVES := [
	["bulwark", "Bastión", "knight_sword", T.DAMAGED, E.BUFF, "defense", [6, 9, 12], [4, 5, 6], [1, 1, 1], [10, 9, 8], Color(0.5, 0.75, 1.0)],
	["bloodthirst", "Sed de sangre", "greatsword", T.KILL, E.HEAL, "", [0.04, 0.06, 0.08], [0, 0, 0], [1, 1, 1], [3, 2.5, 2], Color(1.0, 0.4, 0.4)],
	["swift_edge", "Filo veloz", "twin_daggers", T.CRIT, E.BUFF, "attack_speed", [0.1, 0.15, 0.2], [3, 3, 3.5], [1, 1, 1], [6, 5, 4], Color(0.5, 1.0, 0.6)],
	["arcane_echo", "Eco arcano", "arcane_staff", T.HIT, E.ENERGY, "", [6, 9, 12], [0, 0, 0], [0.15, 0.2, 0.25], [2, 2, 2], Color(0.6, 0.75, 1.0)],
	["back_step", "Paso atrás", "hunter_bow", T.DODGE, E.BUFF, "physical_damage", [0.06, 0.09, 0.12], [3, 3, 3.5], [1, 1, 1], [6, 6, 5], Color(1.0, 0.85, 0.5)],
	["steady_fist", "Puño firme", "leather_gloves", T.HIT, E.BUFF, "physical_damage", [0.06, 0.09, 0.12], [4, 4, 5], [0.2, 0.2, 0.25], [8, 7, 6], Color(1.0, 0.6, 0.35)],
	["riposte", "Contraataque", "duelist_gloves", T.DODGE, E.BUFF, "crit_chance", [0.15, 0.22, 0.3], [2.5, 2.5, 3], [1, 1, 1], [5, 5, 4], Color(1.0, 0.85, 0.35)],
	["serene_light", "Luz serena", "glow_amulet", T.DAMAGED, E.HEAL, "", [0.05, 0.07, 0.1], [0, 0, 0], [1, 1, 1], [15, 13, 11], Color(0.6, 1.0, 0.8)],
	["solar_flare", "Llamarada", "sun_amulet", T.SKILL, E.BUFF, "magic_damage", [0.08, 0.12, 0.16], [5, 5, 6], [1, 1, 1], [8, 7, 6], Color(1.0, 0.75, 0.3)],
	["light_step", "Paso ligero", "copper_ring", T.KILL, E.BUFF, "move_speed", [0.5, 0.75, 1.0], [3, 3, 4], [1, 1, 1], [4, 4, 3], Color(0.55, 0.95, 0.9)],
	["ember", "Brasa", "ember_ring", T.CRIT, E.BUFF, "crit_damage", [0.1, 0.15, 0.2], [4, 4, 5], [1, 1, 1], [3, 3, 2.5], Color(1.0, 0.5, 0.25)],
	# Armas avanzadas: su habilidad propia, más fuerte que la de un arma normal.
	["antler_guard", "Coraza de asta", "antler_aegis", T.DAMAGED, E.BUFF, "defense", [15, 22, 30], [5, 5, 6], [1, 1, 1], [8, 7, 6], Color(1.0, 0.88, 0.4)],
	["ember_fury", "Furia de ceniza", "ember_cleaver", T.KILL, E.BUFF, "physical_damage", [0.12, 0.18, 0.25], [5, 5, 6], [1, 1, 1], [4, 3, 3], Color(0.7, 1.0, 0.4)],
	["bark_frenzy", "Frenesí de corteza", "bark_fangs", T.CRIT, E.BUFF, "attack_speed", [0.2, 0.28, 0.36], [3, 3, 3.5], [1, 1, 1], [4, 3.5, 3], Color(0.6, 1.0, 0.8)],
	["sap_tide", "Marea de savia", "sap_staff", T.SKILL, E.BUFF, "magic_damage", [0.15, 0.22, 0.3], [6, 6, 7], [1, 1, 1], [8, 7, 6], Color(1.0, 0.85, 0.45)],
	["ivy_lash", "Latigazo de hiedra", "ivy_bow", T.DODGE, E.BUFF, "physical_damage", [0.12, 0.18, 0.24], [3, 3, 3.5], [1, 1, 1], [6, 5.5, 5], Color(0.72, 1.0, 0.45)],
]


func _initialize() -> void:
	var catalog := GearPassiveCatalog.new()
	for spec: Array in PASSIVES:
		var passive := GearPassive.new()
		passive.id = StringName(spec[0])
		passive.display_name = spec[1]
		passive.item_id = StringName(spec[2])
		passive.trigger = spec[3]
		passive.effect = spec[4]
		passive.stat = StringName(spec[5])
		passive.values = PackedFloat32Array(spec[6])
		passive.durations = PackedFloat32Array(spec[7])
		passive.chances = PackedFloat32Array(spec[8])
		passive.cooldowns = PackedFloat32Array(spec[9])
		passive.color = spec[10]
		var path := "res://resources/items/passives/%s.tres" % spec[0]
		ResourceSaver.save(passive, path)
		catalog.passives.append(load(path) as GearPassive)
	ResourceSaver.save(catalog, GearPassiveCatalog.DEFAULT_PATH)
	print("pasivas: %d" % catalog.passives.size())
	quit()
