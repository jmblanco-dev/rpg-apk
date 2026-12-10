extends SceneTree
## Genera resources/items/armor/*.tres y el catálogo. Ejecutar:
##   Godot --headless --path . -s res://tools/items/make_armor.gd
## Valores para calidad común y nivel 1; calidad y nivel los hacen crecer.

const S := GearSlot.Slot
const F := StatModifier.Op.FLAT

const ITEMS := [
	["leather_cap", "Gorro de cuero", S.HEAD, "Cuero curtido de Brilloria. Ligero y cómodo.", [["defense", 2.0], ["max_health", 12.0]]],
	["iron_helm", "Yelmo de hierro", S.HEAD, "Pesado, pero aguanta golpes que tumbarían a otro.", [["defense", 4.0], ["max_health", 6.0]]],
	["traveler_tunic", "Túnica de viajero", S.CHEST, "Ropa de camino con refuerzos en los hombros.", [["defense", 3.0], ["max_health", 18.0]]],
	["chain_mail", "Cota de malla", S.CHEST, "Anillas de hierro bien remachadas.", [["defense", 6.0], ["max_health", 10.0]]],
	["leather_gloves", "Guantes de cuero", S.HANDS, "Agarre firme para golpes más certeros.", [["physical_damage", 0.03], ["crit_chance", 0.01]]],
	["duelist_gloves", "Guantes de duelista", S.HANDS, "Finos y flexibles: la mano vuela.", [["crit_chance", 0.02], ["attack_speed", 0.03]]],
	["traveler_pants", "Pantalones de viaje", S.LEGS, "Lona gruesa con rodilleras de cuero.", [["max_health", 10.0], ["defense", 2.0]]],
	["iron_greaves", "Grebas de hierro", S.LEGS, "Protegen las piernas sin frenar el paso.", [["defense", 4.0], ["max_health", 6.0]]],
	["worn_boots", "Botas gastadas", S.FEET, "Han recorrido muchos caminos y aún aguantan.", [["move_speed", 0.15], ["max_stamina", 6.0]]],
	["swift_boots", "Botas ligeras", S.FEET, "Suela fina para moverse rápido y esquivar más.", [["move_speed", 0.3], ["stamina_regen", 2.0]]],
	["copper_ring", "Anillo de cobre", S.RING, "Un aro sencillo que afina la puntería.", [["crit_chance", 0.02]]],
	["ember_ring", "Anillo de ascuas", S.RING, "Guarda el calor de una forja antigua.", [["physical_damage", 0.04]]],
	["glow_amulet", "Amuleto de luz", S.NECK, "Un fragmento de cristal que late con el Éter.", [["max_energy", 10.0], ["magic_damage", 0.03]]],
	["sun_amulet", "Amuleto solar", S.NECK, "Da fuerzas cuando el combate se alarga.", [["max_health", 15.0], ["stamina_regen", 2.0]]],
]


func _initialize() -> void:
	var catalog := ArmorCatalog.new()
	for entry: Array in ITEMS:
		var item := ArmorData.new()
		item.id = StringName(entry[0])
		item.display_name = entry[1]
		item.slot = entry[2]
		item.description = entry[3]
		var mods: Array[StatModifier] = []
		for pair: Array in entry[4]:
			mods.append(StatModifier.make(StringName(pair[0]), pair[1], F))
		item.modifiers = mods
		var path := "res://resources/items/armor/%s.tres" % entry[0]
		ResourceSaver.save(item, path)
		catalog.items.append(load(path) as ArmorData)
	ResourceSaver.save(catalog, ArmorCatalog.DEFAULT_PATH)
	print("armadura: %d piezas" % catalog.items.size())
	quit()
