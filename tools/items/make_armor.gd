extends SceneTree
## Genera o ACTUALIZA resources/items/armor/*.tres, el catálogo y los conjuntos. Ejecutar:
##   Godot --headless --path . -s res://tools/items/make_armor.gd
## Valores para calidad común y nivel 1; calidad y nivel los hacen crecer.
##
## No destruye nada (antes recreaba cada pieza y el catálogo desde cero):
## - De las piezas de ITEMS sólo escribe lo que define aquí: nombre, ranura, texto,
##   modificadores, `unique` y el icono (forma y material). Lo que se puso a mano en el
##   .tres (`look`, `dye`, `growth_per_level`, `icon`) se conserva.
## - Las piezas nuevas con entrada en WEAR reciben de ahí su aspecto (prenda, tinte, ribete y
##   brillo); TRIMS sólo pone el ribete de los conjuntos que ya existían.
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
	["ether_circlet", "Diadema del eterista", S.HEAD, "Un aro fino que zumba con el Éter.", [["max_energy", 10.0], ["intellect", 2.0]]],
	["ether_robe", "Túnica del eterista", S.CHEST, "Tela tejida con hilos de luz.", [["max_health", 14.0], ["magic_damage", 0.04]]],
	["ether_leggings", "Calzas del eterista", S.LEGS, "Bordados que brillan al conjurar.", [["max_health", 10.0], ["max_energy", 8.0]]],
	["ether_slippers", "Zapatillas del eterista", S.FEET, "Apenas tocan el suelo.", [["move_speed", 0.2], ["max_energy", 6.0]]],
	["ether_amulet", "Amuleto del eterista", S.NECK, "Un cristal de Éter puro.", [["magic_damage", 0.05], ["max_energy", 6.0]]],
	["ether_ring", "Anillo del eterista", S.RING, "Late al ritmo de quien lo lleva.", [["effect_power", 0.04]]],
	# Furia del berserker (daño físico y vida; aspecto de Bárbaro). Sin botas.
	["berserker_pelt", "Piel de oso del berserker", S.HEAD, "Un oso blanco de las cumbres. Dicen que aún gruñe.", [["max_health", 12.0], ["physical_damage", 0.03]]],
	["berserker_harness", "Arnés del berserker", S.CHEST, "Correas y pieles: nada que frene el brazo.", [["max_health", 18.0], ["defense", 2.0]]],
	["berserker_bracers", "Brazales del berserker", S.HANDS, "Cuero crudo atado con tendones.", [["physical_damage", 0.04], ["impact", 0.06]]],
	["berserker_breeches", "Calzones del berserker", S.LEGS, "Piel gruesa, cosida a mano.", [["max_health", 10.0], ["max_stamina", 6.0]]],
	["berserker_fang", "Colmillo del berserker", S.NECK, "El colmillo del primer oso que venció.", [["physical_damage", 0.04], ["max_health", 8.0]]],
	["berserker_band", "Aro del berserker", S.RING, "Hierro batido en frío, sin adornos.", [["physical_damage", 0.03], ["crit_damage", 0.05]]],
	# Paso del montaraz (movimiento y cadencia; aspecto de Explorador). Sin casco.
	["strider_tunic", "Jubón del montaraz", S.CHEST, "Lana teñida con hojas de otoño.", [["max_health", 16.0], ["max_stamina", 8.0]]],
	["strider_gloves", "Guantes del montaraz", S.HANDS, "Dos dedos libres para la cuerda.", [["attack_speed", 0.03], ["crit_chance", 0.02]]],
	["strider_breeches", "Calzas del montaraz", S.LEGS, "No hacen ruido ni entre zarzas.", [["max_health", 10.0], ["max_stamina", 8.0]]],
	["strider_boots", "Botas del montaraz", S.FEET, "Hechas para caminos que no están en el mapa.", [["move_speed", 0.25], ["stamina_regen", 1.5]]],
	["strider_charm", "Amuleto del montaraz", S.NECK, "Una pluma de halcón atada con cuerda de arco.", [["physical_damage", 0.05], ["stamina_regen", 1.5]]],
	["strider_ring", "Anillo del montaraz", S.RING, "Madera de tejo pulida por el uso.", [["crit_chance", 0.03], ["agility", 1.0]]],
	# --- Conjuntos avanzados del Bosque (docs/EQUIPMENT.md §7c): casco, pechera, guantes,
	# pantalones, botas y anillo; el collar queda libre. Fuente fija (SetRewards).
	# Guardia de Asta (Caballero, espada y escudo).
	["antler_helm", "Yelmo de Asta", S.HEAD, "Lleva la cornamenta del Ciervo de Ceniza. Aún humea en las puntas.", [["defense", 4.0], ["max_health", 12.0]]],
	["antler_plate", "Coraza de Asta", S.CHEST, "Placas de hueso unidas con raíz viva: se cierran solas tras cada golpe.", [["defense", 6.0], ["health_regen", 0.4]]],
	["antler_gauntlets", "Guanteletes de Asta", S.HANDS, "Nudillos de hueso que guardan el calor de una brasa.", [["defense", 3.0], ["max_health", 8.0]]],
	["antler_greaves", "Grebas de Asta", S.LEGS, "Hueso tallado por el agua de la ciénaga.", [["defense", 4.0], ["max_health", 10.0]]],
	["antler_sabatons", "Escarpes de Asta", S.FEET, "Pisan como pezuñas: firmes y sin ruido.", [["defense", 2.0], ["max_stamina", 8.0]]],
	["antler_signet", "Sello de Asta", S.RING, "Un anillo de hueso con una brasa dentro que no se apaga.", [["max_health", 14.0], ["health_regen", 0.3]]],
	# Ceniza Viva (Bárbaro, mandoble).
	["cinder_skull", "Cráneo de Ceniza Viva", S.HEAD, "La piel de un oso que ardió y siguió andando.", [["max_health", 12.0], ["physical_damage", 0.03]]],
	["cinder_harness", "Arnés de Ceniza Viva", S.CHEST, "Las correas brillan cuando sube la sangre.", [["max_health", 18.0], ["health_regen", 0.3]]],
	["cinder_bracers", "Brazales de Ceniza Viva", S.HANDS, "Ceniza prensada que cruje al cerrar el puño.", [["physical_damage", 0.04], ["impact", 0.06]]],
	["cinder_breeches", "Calzones de Ceniza Viva", S.LEGS, "Tiznados para siempre.", [["max_health", 12.0], ["max_stamina", 6.0]]],
	["cinder_boots", "Botas de Ceniza Viva", S.FEET, "Dejan una huella negra que reverdece al rato.", [["move_speed", 0.15], ["max_health", 8.0]]],
	["cinder_band", "Aro de Ceniza Viva", S.RING, "Hierro quemado con una veta de brasa.", [["physical_damage", 0.04], ["max_health", 8.0]]],
	# Acecho de Corteza (Pícaro, dagas).
	["bark_hood", "Capucha de Corteza", S.HEAD, "Tejida con fibra del árbol más viejo del templo.", [["crit_chance", 0.02], ["max_health", 8.0]]],
	["bark_jerkin", "Jubón de Corteza", S.CHEST, "Corteza tan fina que se dobla como el cuero.", [["max_health", 14.0], ["crit_damage", 0.08]]],
	["bark_wraps", "Vendas de Corteza", S.HANDS, "Tiras de líber que agarran sin resbalar.", [["crit_chance", 0.02], ["attack_speed", 0.03]]],
	["bark_leggings", "Calzas de Corteza", S.LEGS, "Del color del tronco al que te arrimas.", [["max_health", 10.0], ["max_stamina", 6.0]]],
	["bark_boots", "Botas de Corteza", S.FEET, "Suela de musgo: ni una hoja se queja.", [["move_speed", 0.25], ["stamina_regen", 1.0]]],
	["bark_ring", "Anillo de Corteza", S.RING, "Un aro de raíz con un brote que nunca termina de abrir.", [["crit_chance", 0.02], ["max_health", 8.0]]],
	# Manto de Savia (Arcanista, bastón).
	["sap_hat", "Sombrero de Savia", S.HEAD, "Una gota de savia cuelga del ala y nunca cae.", [["max_energy", 10.0], ["max_health", 8.0]]],
	["sap_robe", "Túnica de Savia", S.CHEST, "Hilos de ámbar cosidos en tela de hoja.", [["max_health", 14.0], ["magic_damage", 0.05]]],
	["sap_sleeves", "Mangas de Savia", S.HANDS, "El Éter sube por ellas como por un tallo.", [["magic_damage", 0.04], ["effect_power", 0.04]]],
	["sap_leggings", "Calzas de Savia", S.LEGS, "Bordadas con las vetas de una hoja de higuera.", [["max_health", 10.0], ["max_energy", 8.0]]],
	["sap_slippers", "Zapatillas de Savia", S.FEET, "Donde pisan, la hierba se endereza.", [["move_speed", 0.2], ["mana_regen", 0.2]]],
	["sap_ring", "Anillo de Savia", S.RING, "Ámbar con una semilla dentro.", [["effect_power", 0.04], ["max_health", 8.0]]],
	# Senda del Musgo (Explorador, arco).
	["moss_hood", "Capucha de Musgo", S.HEAD, "Huele a lluvia. Los pájaros no se asustan de quien la lleva.", [["crit_chance", 0.02], ["max_health", 8.0]]],
	["moss_tunic", "Jubón de Musgo", S.CHEST, "Liquen claro que cambia de tono con la luz.", [["max_health", 14.0], ["max_stamina", 8.0]]],
	["moss_gloves", "Guantes de Musgo", S.HANDS, "La cuerda no corta a quien los lleva.", [["attack_speed", 0.03], ["crit_chance", 0.02]]],
	["moss_breeches", "Calzas de Musgo", S.LEGS, "Frescas incluso al sol.", [["max_health", 10.0], ["max_stamina", 6.0]]],
	["moss_boots", "Botas de Musgo", S.FEET, "No dejan huella en la tierra mojada.", [["move_speed", 0.25], ["stamina_regen", 1.0]]],
	["moss_ring", "Anillo de Musgo", S.RING, "Piedra de río cubierta de verdín vivo.", [["physical_damage", 0.04], ["max_health", 8.0]]],
	# Únicas de la región 1 (cofres legendarios, docs/REGION1.md): no salen al azar.
	["stag_pendant", "Colgante del Ciervo", S.NECK, "Una astilla de asta de ceniza que aún guarda calor. Lo soltó el guardián del fragmento.", [["max_health", 26.0], ["defense", 3.0], ["physical_damage", 0.04]]],
	["shard_ring", "Anillo de las esquirlas", S.RING, "Doce astillas de cristal engarzadas en un aro de raíz.", [["crit_chance", 0.03], ["max_energy", 8.0], ["effect_power", 0.04]]],
	["dawn_mirror", "Espejo del Alba", S.NECK, "Un espejo del tamaño de una moneda. No refleja a quien lo mira: refleja el amanecer.", [["max_health", 24.0], ["crit_chance", 0.03], ["effect_power", 0.05], ["max_energy", 8.0]]],
	["eternal_seed", "Semilla eterna", S.NECK, "Una semilla de higuera que nunca se seca. Late despacio, como un corazón.", [["max_health", 20.0], ["stamina_regen", 3.0], ["magic_damage", 0.04]]],
]
## Piezas únicas (no entran en el botín al azar). Las de los conjuntos avanzados también lo
## son: se añaden solas (ADVANCED_SETS).
const UNIQUE := ["stag_pendant", "shard_ring", "eternal_seed", "dawn_mirror"]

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
	"eternal_seed": [&"pendant", "GOLD"], "dawn_mirror": [&"sun", "CRYSTAL"],
	"berserker_pelt": [&"cap", "FUR"], "berserker_harness": [&"vest", "FUR"],
	"berserker_bracers": [&"wraps", "FUR"], "berserker_breeches": [&"pants", "FUR"],
	"berserker_fang": [&"pendant", "FUR"], "berserker_band": [&"band", "FUR"],
	"strider_tunic": [&"tunic", "AUTUMN"], "strider_gloves": [&"glove", "AUTUMN"],
	"strider_breeches": [&"pants", "AUTUMN"], "strider_boots": [&"boots", "AUTUMN"],
	"strider_charm": [&"pendant", "AUTUMN"], "strider_ring": [&"band", "AUTUMN"],
	"antler_helm": [&"helm", "ANTLER"], "antler_plate": [&"plate", "ANTLER"],
	"antler_gauntlets": [&"gauntlet", "ANTLER"], "antler_greaves": [&"greaves", "ANTLER"],
	"antler_sabatons": [&"heavy_boots", "ANTLER"], "antler_signet": [&"signet", "ANTLER"],
	"cinder_skull": [&"cap", "CINDER"], "cinder_harness": [&"vest", "CINDER"],
	"cinder_bracers": [&"wraps", "CINDER"], "cinder_breeches": [&"pants", "CINDER"],
	"cinder_boots": [&"boots", "CINDER"], "cinder_band": [&"band", "CINDER"],
	"bark_hood": [&"hood", "BARK"], "bark_jerkin": [&"vest", "BARK"],
	"bark_wraps": [&"wraps", "BARK"], "bark_leggings": [&"leggings", "BARK"],
	"bark_boots": [&"boots", "BARK"], "bark_ring": [&"gem_ring", "BARK"],
	"sap_hat": [&"hat", "SAP"], "sap_robe": [&"robe", "SAP"],
	"sap_sleeves": [&"glove", "SAP"], "sap_leggings": [&"leggings", "SAP"],
	"sap_slippers": [&"slippers", "SAP"], "sap_ring": [&"gem_ring", "SAP"],
	"moss_hood": [&"hood", "MOSS"], "moss_tunic": [&"tunic", "MOSS"],
	"moss_gloves": [&"glove", "MOSS"], "moss_breeches": [&"pants", "MOSS"],
	"moss_boots": [&"boots", "MOSS"], "moss_ring": [&"gem_ring", "MOSS"],
}

## Aspecto de las piezas nuevas: id → [prenda (Wardrobe.LOOKS), tinte, ribete, brillo del ribete
## y, si los lleva, adorno (assets/armor/<id>.glb) y color de la capa].
## El alfa de los dos colores es su fuerza. Collar y anillo no llevan (se pintan con su icono).
const WHITE_FUR := Color(0.9, 0.88, 0.84, 0.85)
const WAR_PAINT := Color(0.72, 0.2, 0.2, 0.85)
const AUTUMN := Color(0.84, 0.6, 0.24, 0.8)
const PINE := Color(0.22, 0.36, 0.26, 0.85)
const BONE := Color(0.93, 0.87, 0.73, 0.9)
const EMBER := Color(1.0, 0.5, 0.2, 0.95)
const LAVA := Color(1.0, 0.3, 0.12, 0.95)
const ASH := Color(0.3, 0.28, 0.31, 0.9)
const BARK := Color(0.36, 0.24, 0.18, 0.9)
const DARK_BARK := Color(0.2, 0.13, 0.1, 0.9)
const LEAF := Color(0.62, 1.0, 0.5, 0.95)
const DEEP_TEAL := Color(0.1, 0.27, 0.36, 0.9)
const AMBER := Color(1.0, 0.76, 0.3, 0.95)
const LICHEN := Color(0.95, 0.92, 0.8, 0.9)
const DEW := Color(0.4, 0.82, 1.0, 0.95)
const WEAR := {
	"berserker_pelt": [&"bear_hat", WHITE_FUR, WAR_PAINT, 0.0], "berserker_harness": [&"barbarian_hide", WHITE_FUR, WAR_PAINT, 0.0],
	"berserker_bracers": [&"barbarian_arms", WHITE_FUR, WAR_PAINT, 0.0], "berserker_breeches": [&"barbarian_legs", WHITE_FUR, WAR_PAINT, 0.0],
	"strider_tunic": [&"ranger_tunic", AUTUMN, PINE, 0.0], "strider_gloves": [&"ranger_arms", AUTUMN, PINE, 0.0],
	"strider_breeches": [&"ranger_legs", PINE, AUTUMN, 0.0], "strider_boots": [&"ranger_feet", PINE, AUTUMN, 0.0],
	"antler_helm": [&"knight_helm", BONE, EMBER, 0.9, &"antler_crown"], "antler_plate": [&"knight_plate", BONE, EMBER, 0.9, &"antler_mantle"],
	"antler_gauntlets": [&"knight_arms", BONE, EMBER, 0.9], "antler_greaves": [&"knight_legs", BONE, EMBER, 0.9],
	"antler_sabatons": [&"knight_feet", BONE, EMBER, 0.9],
	"cinder_skull": [&"bear_hat", ASH, LAVA, 1.0, &"cinder_horns"], "cinder_harness": [&"barbarian_hide", ASH, LAVA, 1.0, &"cinder_mantle"],
	"cinder_bracers": [&"barbarian_arms", ASH, LAVA, 1.0], "cinder_breeches": [&"barbarian_legs", ASH, LAVA, 1.0],
	"cinder_boots": [&"barbarian_feet", ASH, LAVA, 1.0],
	# El pícaro es medio cuero: con el ribete lima en brazos, piernas y capa era todo verde.
	# Ahí el cuero va de corteza oscura y la hoja queda para la capucha, el jubón y los adornos.
	"bark_hood": [&"hood_mask", BARK, LEAF, 0.8, &"bark_crest"], "bark_jerkin": [&"rogue_vest", BARK, LEAF, 0.8, &"bark_mantle", DARK_BARK],
	"bark_wraps": [&"rogue_arms", BARK, DARK_BARK, 0.0], "bark_leggings": [&"rogue_legs", BARK, DARK_BARK, 0.0],
	"bark_boots": [&"rogue_feet", BARK, DARK_BARK, 0.0],
	"sap_hat": [&"wizard_hat", DEEP_TEAL, AMBER, 0.9, &"sap_crown"], "sap_robe": [&"mage_robe", DEEP_TEAL, AMBER, 0.9, &"sap_mantle"],
	"sap_sleeves": [&"mage_arms", DEEP_TEAL, AMBER, 0.9], "sap_leggings": [&"mage_legs", DEEP_TEAL, AMBER, 0.9],
	"sap_slippers": [&"mage_feet", DEEP_TEAL, AMBER, 0.9],
	"moss_hood": [&"hood", LICHEN, DEW, 0.8, &"moss_crown"], "moss_tunic": [&"ranger_tunic", LICHEN, DEW, 0.8, &"moss_mantle"],
	"moss_gloves": [&"ranger_arms", LICHEN, DEW, 0.8], "moss_breeches": [&"ranger_legs", LICHEN, DEW, 0.8],
	"moss_boots": [&"ranger_feet", LICHEN, DEW, 0.8],
}

## Ribete de los conjuntos que ya existían (su prenda y su tinte están en el .tres).
const TRIMS := {
	"stone_": Color(0.36, 0.56, 0.95, 0.85),
	"duelist_": Color(1.0, 0.8, 0.32, 0.85),
	"ether_": Color(0.72, 0.5, 1.0, 0.85),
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
		[["max_energy", 20.0]], [["magic_damage", 0.12]], [["effect_power", 0.15], ["magic_damage", 0.12]]],
	["berserker_fury", "Furia del berserker", "Golpes pesados y mucha vida.", Color(0.95, 0.9, 0.86),
		["berserker_pelt", "berserker_harness", "berserker_bracers", "berserker_breeches", "berserker_fang", "berserker_band"],
		[["physical_damage", 0.06]], [["max_health", 30.0]], [["physical_damage", 0.1], ["impact", 0.2]]],
	["strider_step", "Paso del montaraz", "Moverse sin parar de disparar.", Color(0.95, 0.72, 0.3),
		["strider_tunic", "strider_gloves", "strider_breeches", "strider_boots", "strider_charm", "strider_ring"],
		[["move_speed", 0.3]], [["max_stamina", 20.0]], [["attack_speed", 0.12], ["physical_damage", 0.1]]],
]

const W := WeaponData.Style
const T := GearPassive.Trigger
## Conjuntos avanzados del Bosque: como SETS, más [arma, efecto de 6 piezas].
## Efecto: [id, nombre, disparador, fracción de vida que cura (Épica, Legendaria, Mítica),
##  enfriamientos, sólo por debajo de esta vida (0 = siempre), color].
const FOREST := &"forest"
const FOREST_ESSENCE := &"sylvaryn_scale"
const ADVANCED_SETS := [
	["antler_guard", "Guardia de Asta", "La cornamenta del Ciervo de Ceniza, hecha armadura. Cada golpe que para la cierra un poco más.", Color(1.0, 0.82, 0.55),
		["antler_helm", "antler_plate", "antler_gauntlets", "antler_greaves", "antler_sabatons", "antler_signet"],
		[["max_health", 30.0]], [["health_regen", 1.0]], [["damage_taken", -0.1]],
		W.SWORD_SHIELD, ["antler_mend", "Savia de asta", T.BLOCK, [0.04, 0.05, 0.06], [8, 7, 6], 0.0, Color(1.0, 0.82, 0.55)]],
	["living_cinder", "Ceniza Viva", "Ceniza que no termina de apagarse. Cuanto peor va la pelea, más arde.", Color(1.0, 0.42, 0.2),
		["cinder_skull", "cinder_harness", "cinder_bracers", "cinder_breeches", "cinder_boots", "cinder_band"],
		[["max_health", 30.0]], [["physical_damage", 0.12]], [["health_regen", 0.6]],
		W.GREATSWORD, ["cinder_blood", "Brasa viva", T.HIT, [0.02, 0.025, 0.03], [2, 2, 2], 0.5, Color(1.0, 0.42, 0.2)]],
	["bark_stalker", "Acecho de Corteza", "Corteza del árbol más viejo del templo. Quien no se deja tocar, se cura solo.", Color(0.62, 1.0, 0.5),
		["bark_hood", "bark_jerkin", "bark_wraps", "bark_leggings", "bark_boots", "bark_ring"],
		[["max_health", 25.0]], [["crit_chance", 0.06]], [["crit_damage", 0.24]],
		W.DAGGERS, ["bark_step", "Paso de corteza", T.DODGE, [0.03, 0.04, 0.05], [6, 5.5, 5], 0.0, Color(0.62, 1.0, 0.5)]],
	["sap_mantle", "Manto de Savia", "Tela de hoja y ámbar del corazón del templo. Cada conjuro te devuelve algo de lo que gastas.", Color(1.0, 0.76, 0.3),
		["sap_hat", "sap_robe", "sap_sleeves", "sap_leggings", "sap_slippers", "sap_ring"],
		[["max_health", 25.0]], [["magic_damage", 0.12]], [["mana_regen", 0.6], ["magic_damage", 0.08]],
		W.STAFF, ["sap_bloom", "Brote de savia", T.SKILL, [0.04, 0.05, 0.06], [8, 7, 6], 0.0, Color(1.0, 0.76, 0.3)]],
	["moss_trail", "Senda del Musgo", "Liquen claro y musgo empapado de rocío del bosque que vuelve. Quien acierta sin parar no se cansa.", Color(0.55, 0.88, 1.0),
		["moss_hood", "moss_tunic", "moss_gloves", "moss_breeches", "moss_boots", "moss_ring"],
		[["max_health", 25.0]], [["attack_speed", 0.1]], [["physical_damage", 0.08]],
		W.BOW, ["moss_dew", "Rocío de musgo", T.HIT, [0.015, 0.02, 0.025], [3, 3, 3], 0.0, Color(0.55, 0.88, 1.0)]],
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
		item.unique = entry[0] in UNIQUE or _advanced_ids().has(entry[0])
		if WEAR.has(entry[0]):
			var wear: Array = WEAR[entry[0]]
			item.look = wear[0]
			item.dye = wear[1]
			item.trim = wear[2]
			item.glow = wear[3]
			# Las piezas nuevas se tiñen con su color exacto; las de conjunto avanzado con
			# adorno, además lo llevan (assets/armor/<adorno>.glb).
			item.true_dye = true
			item.ornament = wear[4] if wear.size() > 4 else &""
			item.cape = wear[5] if wear.size() > 5 else Color(1, 1, 1, 0)
		for prefix: String in TRIMS:
			if String(entry[0]).begins_with(prefix) and item.look != &"":
				item.trim = TRIMS[prefix]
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
	for entry: Array in SETS + ADVANCED_SETS:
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
		if entry.size() > 8:
			gear_set.advanced = true
			gear_set.region = FOREST
			gear_set.essence_id = FOREST_ESSENCE
			gear_set.style = entry[8]
			gear_set.effect = _effect(entry[9])
		var path := "res://resources/items/sets/%s.tres" % entry[0]
		ResourceSaver.save(gear_set, path)
		sets.sets.append(load(path) as GearSet)
	ResourceSaver.save(sets, GearSetCatalog.DEFAULT_PATH)
	print("conjuntos: %d" % sets.sets.size())
	quit()


## Ids de todas las piezas de los conjuntos avanzados.
func _advanced_ids() -> Array:
	var ids: Array = []
	for entry: Array in ADVANCED_SETS:
		ids.append_array(entry[4])
	return ids


## Efecto de 6 piezas: una pasiva que cura (sin `item_id`: no es de ninguna pieza).
func _effect(spec: Array) -> GearPassive:
	var passive := GearPassive.new()
	passive.id = StringName(spec[0])
	passive.display_name = spec[1]
	passive.trigger = spec[2]
	passive.effect = GearPassive.Effect.HEAL
	passive.values = PackedFloat32Array(spec[3])
	passive.cooldowns = PackedFloat32Array(spec[4])
	passive.below_health = spec[5]
	passive.color = spec[6]
	return passive


func _mods(pairs: Array) -> Array[StatModifier]:
	var mods: Array[StatModifier] = []
	for pair: Array in pairs:
		mods.append(StatModifier.make(StringName(pair[0]), pair[1], F))
	return mods
