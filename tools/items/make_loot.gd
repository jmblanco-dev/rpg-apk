extends SceneTree
## Genera los materiales (resources/economy/) y las tablas de botín de los enemigos.
## OJO: también reescribe los cofres de la tienda (resources/economy/chests/) con los
## valores de este archivo, y esos se ajustaron después a mano (garantía y pesos de la
## fase B): tras ejecutarlo, revisa `git diff resources/economy/chests` y descarta lo que
## no quieras cambiar.
##   Godot --headless --path . -s res://tools/items/make_loot.gd

const MATERIALS := [
	["iron_ore", "Mineral de hierro", "Lo usa Bram para subir de nivel armas y armaduras.", Color(0.72, 0.74, 0.82), &"ore"],
	["slime_gel", "Gel de limo", "Pegajoso y elástico. Sirve para afinar piezas ligeras.", Color(0.45, 0.9, 0.45), &"drop"],
	["spore_dust", "Polvo de esporas", "Brilla en la oscuridad. Sirve para afinar piezas mágicas.", Color(0.8, 0.55, 1.0), &"orb"],
	["wild_fragment", "Fragmento comodín", "Bram lo funde en lugar de la esencia de cualquier jefe. Sale en cofres, en poca cantidad.", Color(0.85, 0.95, 1.0), &"gem"],
	["sylvaryn_scale", "Escama de Sylvaryn", "Escama de musgo que suelta Sylvaryn, el Draco Guardián del Bosque, al calmarse. Bram la usa para ascender y fabricar las armas y los conjuntos avanzados del Bosque.", Color(0.5, 0.92, 0.45), &"gem"],
]

## enemigo → [oro mín, oro máx, materiales, probabilidad de equipo]
const TABLES := {
	"slime": [2, 5, [{"id": &"slime_gel", "chance": 0.45, "min": 1, "max": 1}, {"id": &"iron_ore", "chance": 0.15, "min": 1, "max": 1}], 0.07],
	"spore_caster": [3, 7, [{"id": &"spore_dust", "chance": 0.45, "min": 1, "max": 2}, {"id": &"iron_ore", "chance": 0.15, "min": 1, "max": 1}], 0.09],
	# La esencia del jefe no va aquí: se entrega fija por victoria (BossRewards).
	"slime_king": [8, 12, [{"id": &"slime_gel", "chance": 1.0, "min": 3, "max": 5}, {"id": &"iron_ore", "chance": 1.0, "min": 2, "max": 3}], 1.0],
}


## Cofres de gemas: [id, nombre, descripción, color, gemas, prob. de pieza, pesos de calidad,
##  oro mín, oro máx, materiales mín, máx, prob. de fragmento, fragmentos, calidad garantizada, garantía tras]
const CHESTS := [
	["adventurer", "Cofre de aventurero", "Equipo útil para el camino.", Color(0.55, 0.8, 1.0), 10, 0.7, [0, 70, 28, 2, 0, 0], 40, 80, 2, 4, 0.0, 0, 2, 6],
	["magic", "Cofre mágico", "Piezas Raras y Épicas; a veces, un fragmento comodín.", Color(0.75, 0.5, 1.0), 30, 0.85, [0, 0, 75, 25, 0, 0], 120, 200, 4, 7, 0.1, 1, 3, 8],
	["legendary", "Cofre legendario", "Siempre una pieza Épica o mejor.", Color(1.0, 0.75, 0.3), 80, 1.0, [0, 0, 0, 85, 15, 0], 0, 0, 0, 0, 0.3, 2, 4, 6],
]


func _initialize() -> void:
	var catalog := MaterialCatalog.new()
	for entry: Array in MATERIALS:
		var material := MaterialData.new()
		material.id = StringName(entry[0])
		material.display_name = entry[1]
		material.description = entry[2]
		material.color = entry[3]
		material.icon = entry[4]
		# Esencias de jefe y fragmentos: ascenso. Lo demás: mejora.
		if entry[0] in ["wild_fragment", "sylvaryn_scale"]:
			material.group = MaterialData.Group.ASCENSION
		var path := "res://resources/economy/materials/%s.tres" % entry[0]
		ResourceSaver.save(material, path)
		catalog.materials.append(load(path) as MaterialData)
	ResourceSaver.save(catalog, MaterialCatalog.DEFAULT_PATH)
	var chests := ChestCatalog.new()
	for spec: Array in CHESTS:
		var chest := ChestData.new()
		chest.id = StringName(spec[0])
		chest.display_name = spec[1]
		chest.description = spec[2]
		chest.color = spec[3]
		chest.cost_gems = spec[4]
		chest.gear_chance = spec[5]
		chest.quality_weights = PackedFloat32Array(spec[6])
		chest.gold_min = spec[7]
		chest.gold_max = spec[8]
		chest.materials_min = spec[9]
		chest.materials_max = spec[10]
		chest.fragment_chance = spec[11]
		chest.fragments = spec[12]
		chest.pity_quality = spec[13]
		chest.pity_after = spec[14]
		var chest_path := "res://resources/economy/chests/%s.tres" % spec[0]
		ResourceSaver.save(chest, chest_path)
		chests.chests.append(load(chest_path) as ChestData)
	ResourceSaver.save(chests, ChestCatalog.DEFAULT_PATH)
	for enemy_id: String in TABLES:
		var spec: Array = TABLES[enemy_id]
		var table := LootTable.new()
		table.gold_min = spec[0]
		table.gold_max = spec[1]
		var mats: Array[Dictionary] = []
		for m: Dictionary in spec[2]:
			mats.append(m)
		table.materials = mats
		table.gear_chance = spec[3]
		var table_path := "res://resources/economy/loot/%s.tres" % enemy_id
		ResourceSaver.save(table, table_path)
		var enemy_path := "res://resources/enemies/%s.tres" % enemy_id
		var enemy := load(enemy_path) as EnemyData
		enemy.loot = load(table_path) as LootTable
		ResourceSaver.save(enemy, enemy_path)
	print("botín: %d materiales, %d tablas" % [catalog.materials.size(), TABLES.size()])
	quit()
