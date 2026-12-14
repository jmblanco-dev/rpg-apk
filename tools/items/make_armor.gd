extends SceneTree
## Genera o ACTUALIZA resources/items/armor/*.tres, el catálogo y los conjuntos. Ejecutar:
##   Godot --headless --path . -s res://tools/items/make_armor.gd
## Valores para calidad común y nivel 1; calidad y nivel los hacen crecer.
##
## No destruye nada (antes recreaba cada pieza y el catálogo desde cero):
## - De las piezas de ITEMS sólo escribe lo que define aquí: nombre, ranura, texto,
##   modificadores, `unique` y el icono (forma y material). Lo que se puso a mano en el
##   .tres (`look`, `dye`, `growth_per_level`, `icon`) se conserva.
## - El catálogo mantiene las piezas que no están en ITEMS (los trajes iniciales de cada
##   clase: apprentice_*, squire_*, rogue_*, scout_*, hide_*, bear_hat) y su orden; las
##   nuevas se añaden al final.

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
	# Guardián de piedra (defensa). Sin anillo.
	["stone_helm", "Yelmo del guardián", S.HEAD, "Piedra tallada que aún recuerda la montaña.", [["defense", 5.0], ["max_health", 10.0]]],
	["stone_plate", "Coraza del guardián", S.CHEST, "Losas de piedra unidas con raíces.", [["defense", 7.0], ["max_health", 16.0]]],
	["stone_gauntlets", "Guanteletes del guardián", S.HANDS, "Pesados como un muro, igual de firmes.", [["defense", 3.0], ["max_health", 8.0]]],
	["stone_greaves", "Grebas del guardián", S.LEGS, "Nadie mueve a quien las lleva.", [["defense", 5.0], ["max_health", 8.0]]],
	["stone_boots", "Botas del guardián", S.FEET, "Suela de roca: pisan fuerte.", [["defense", 2.0], ["max_stamina", 8.0]]],
	["stone_pendant", "Colgante del guardián", S.NECK, "Un guijarro que nunca se enfría.", [["max_health", 18.0]]],
	# Filo del duelista (crítico). Sin collar.
	["duelist_hood", "Capucha del duelista", S.HEAD, "Ensombrece los ojos y afila la mirada.", [["crit_chance", 0.02], ["max_health", 6.0]]],
	["duelist_vest", "Jubón del duelista", S.CHEST, "Cuero fino que no estorba al girar.", [["defense", 3.0], ["crit_damage", 0.06]]],
	["duelist_wraps", "Vendas del duelista", S.HANDS, "Muñecas libres para el golpe exacto.", [["crit_chance", 0.02], ["physical_damage", 0.03]]],
	["duelist_trousers", "Calzas del duelista", S.LEGS, "Ceñidas para moverse sin ruido.", [["max_health", 8.0], ["crit_damage", 0.05]]],
	["duelist_boots", "Botas del duelista", S.FEET, "Un paso adelante, siempre.", [["move_speed", 0.25], ["max_stamina", 4.0]]],
	["duelist_band", "Sortija del duelista", S.RING, "Un sello de torneo con una muesca por victoria.", [["crit_chance", 0.03]]],
	# Manto del eterista (magia). Sin guantes.
	["ether_circlet", "Diadema del eterista", S.HEAD, "Un aro fino que zumba con el Éter.", [["max_energy", 10.0], ["intellect", 1.0]]],
	["ether_robe", "Túnica del eterista", S.CHEST, "Tela tejida con hilos de luz.", [["max_health", 12.0], ["magic_damage", 0.04]]],
	["ether_leggings", "Calzas del eterista", S.LEGS, "Bordados que brillan al conjurar.", [["max_health", 8.0], ["max_energy", 8.0]]],
	["ether_slippers", "Zapatillas del eterista", S.FEET, "Apenas tocan el suelo.", [["move_speed", 0.2], ["max_energy", 6.0]]],
	["ether_amulet", "Amuleto del eterista", S.NECK, "Un cristal de Éter puro.", [["magic_damage", 0.05], ["max_energy", 6.0]]],
	["ether_ring", "Anillo del eterista", S.RING, "Late al ritmo de quien lo lleva.", [["effect_power", 0.04]]],
	# Únicas de la región 1 (cofres legendarios, docs/REGION1.md): no salen al azar.
	["stag_pendant", "Colgante del Ciervo", S.NECK, "Una astilla de asta de ceniza que aún guarda calor. Lo soltó el guardián del fragmento.", [["max_health", 26.0], ["defense", 3.0], ["physical_damage", 0.04]]],
	["shard_ring", "Anillo de las esquirlas", S.RING, "Doce astillas de cristal engarzadas en un aro de raíz.", [["crit_chance", 0.03], ["max_energy", 8.0], ["effect_power", 0.04]]],
	["eternal_seed", "Semilla eterna", S.NECK, "Una semilla de higuera que nunca se seca. Late despacio, como un corazón.", [["max_health", 20.0], ["stamina_regen", 3.0], ["magic_damage", 0.04]]],
]
## Piezas únicas (no entran en el botín al azar).
const UNIQUE := ["stag_pendant", "shard_ring", "eternal_seed"]

## Icono de cada pieza: [forma, material].
const LOOKS := {
	"leather_cap": [&"cap", "LEATHER"], "iron_helm": [&"helm", "IRON"],
	"traveler_tunic": [&"tunic", "CLOTH"], "chain_mail": [&"mail", "IRON"],
	"leather_gloves": [&"glove", "LEATHER"], "duelist_gloves": [&"glove", "SILK"],
	"traveler_pants": [&"pants", "CLOTH"], "iron_greaves": [&"greaves", "IRON"],
	"worn_boots": [&"boots", "LEATHER"], "swift_boots": [&"slippers", "CLOTH"],
	"copper_ring": [&"band", "COPPER"], "ember_ring": [&"signet", "EMBER"],
	"glow_amulet": [&"pendant", "CRYSTAL"], "sun_amulet": [&"sun", "GOLD"],
	"stone_helm": [&"helm", "STONE"], "stone_plate": [&"plate", "STONE"],
	"stone_gauntlets": [&"gauntlet", "STONE"], "stone_greaves": [&"greaves", "STONE"],
	"stone_boots": [&"heavy_boots", "STONE"], "stone_pendant": [&"medallion", "STONE"],
	"duelist_hood": [&"hood", "SILK"], "duelist_vest": [&"vest", "SILK"],
	"duelist_wraps": [&"wraps", "SILK"], "duelist_trousers": [&"leggings", "SILK"],
	"duelist_boots": [&"boots", "SILK"], "duelist_band": [&"signet", "SILK"],
	"ether_circlet": [&"circlet", "ETHER"], "ether_robe": [&"robe", "ETHER"],
	"ether_leggings": [&"leggings", "ETHER"], "ether_slippers": [&"slippers", "ETHER"],
	"ether_amulet": [&"pendant", "ETHER"], "ether_ring": [&"gem_ring", "ETHER"],
	"stag_pendant": [&"medallion", "EMBER"], "shard_ring": [&"gem_ring", "CRYSTAL"],
	"eternal_seed": [&"pendant", "GOLD"],
}

## [id, nombre, descripción, color, piezas, bonus 2, bonus 4, bonus 6]
const SETS := [
	["stone_guardian", "Guardián de piedra", "Para aguantar en primera línea.", Color(0.62, 0.75, 0.95),
		["stone_helm", "stone_plate", "stone_gauntlets", "stone_greaves", "stone_boots", "stone_pendant"],
		[["max_health", 25.0]], [["defense", 8.0]], [["damage_taken", -0.1], ["max_health", 40.0]]],
	["duelist_edge", "Filo del duelista", "Golpes certeros y rápidos.", Color(1.0, 0.7, 0.35),
		["duelist_hood", "duelist_vest", "duelist_wraps", "duelist_trousers", "duelist_boots", "duelist_band"],
		[["crit_chance", 0.04]], [["crit_damage", 0.2]], [["attack_speed", 0.1], ["crit_chance", 0.06]]],
	["ether_mantle", "Manto del eterista", "Más Éter y hechizos más fuertes.", Color(0.72, 0.55, 1.0),
		["ether_circlet", "ether_robe", "ether_leggings", "ether_slippers", "ether_amulet", "ether_ring"],
		[["max_energy", 20.0]], [["magic_damage", 0.1]], [["effect_power", 0.15], ["magic_damage", 0.1]]],
]


func _initialize() -> void:
	var existing := load(ArmorCatalog.DEFAULT_PATH) as ArmorCatalog if ResourceLoader.exists(ArmorCatalog.DEFAULT_PATH) else null
	var generated := {}
	for entry: Array in ITEMS:
		var path := "res://resources/items/armor/%s.tres" % entry[0]
		var item := load(path) as ArmorData if ResourceLoader.exists(path) else ArmorData.new()
		item.id = StringName(entry[0])
		item.display_name = entry[1]
		item.slot = entry[2]
		item.description = entry[3]
		var mods: Array[StatModifier] = []
		for pair: Array in entry[4]:
			mods.append(StatModifier.make(StringName(pair[0]), pair[1], F))
		item.modifiers = mods
		item.unique = entry[0] in UNIQUE
		var look: Array = LOOKS.get(entry[0], [])
		if not look.is_empty():
			item.icon_shape = look[0]
			item.icon_material = ItemIcon.Fabric[look[1]]
		ResourceSaver.save(item, path)
		generated[item.id] = load(path) as ArmorData
	var catalog := ArmorCatalog.new()
	var items: Array[ArmorData] = []
	if existing:
		for old: ArmorData in existing.items:
			if old:
				items.append(generated.get(old.id, old))
				generated.erase(old.id)
	for id: StringName in generated:
		items.append(generated[id])
	catalog.items = items
	ResourceSaver.save(catalog, ArmorCatalog.DEFAULT_PATH)
	print("armadura: %d piezas" % catalog.items.size())
	var sets := GearSetCatalog.new()
	for entry: Array in SETS:
		var gear_set := GearSet.new()
		gear_set.id = StringName(entry[0])
		gear_set.display_name = entry[1]
		gear_set.description = entry[2]
		gear_set.color = entry[3]
		var pieces: Array[StringName] = []
		for piece: String in entry[4]:
			pieces.append(StringName(piece))
		gear_set.pieces = pieces
		gear_set.bonus_2 = _mods(entry[5])
		gear_set.bonus_4 = _mods(entry[6])
		gear_set.bonus_6 = _mods(entry[7])
		var path := "res://resources/items/sets/%s.tres" % entry[0]
		ResourceSaver.save(gear_set, path)
		sets.sets.append(load(path) as GearSet)
	ResourceSaver.save(sets, GearSetCatalog.DEFAULT_PATH)
	print("conjuntos: %d" % sets.sets.size())
	quit()


func _mods(pairs: Array) -> Array[StatModifier]:
	var mods: Array[StatModifier] = []
	for pair: Array in pairs:
		mods.append(StatModifier.make(StringName(pair[0]), pair[1], F))
	return mods
