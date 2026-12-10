extends SceneTree
## Genera los materiales (resources/economy/) y las tablas de botín de los enemigos.
##   Godot --headless --path . -s res://tools/items/make_loot.gd

const MATERIALS := [
	["iron_ore", "Mineral de hierro", "Lo usa Bram para subir de nivel armas y armaduras.", Color(0.72, 0.74, 0.82), &"ore"],
	["slime_gel", "Gel de limo", "Pegajoso y elástico. Sirve para afinar piezas ligeras.", Color(0.45, 0.9, 0.45), &"drop"],
	["spore_dust", "Polvo de esporas", "Brilla en la oscuridad. Sirve para afinar piezas mágicas.", Color(0.8, 0.55, 1.0), &"orb"],
	["royal_essence", "Esencia real", "Gelatina dorada del Rey Limo. Bram la usa para ascender y fabricar armas avanzadas de la arena.", Color(1.0, 0.82, 0.3), &"gem"],
]

## enemigo → [oro mín, oro máx, materiales, probabilidad de equipo]
const TABLES := {
	"slime": [2, 5, [{"id": &"slime_gel", "chance": 0.45, "min": 1, "max": 1}, {"id": &"iron_ore", "chance": 0.15, "min": 1, "max": 1}], 0.07],
	"spore_caster": [3, 7, [{"id": &"spore_dust", "chance": 0.45, "min": 1, "max": 2}, {"id": &"iron_ore", "chance": 0.15, "min": 1, "max": 1}], 0.09],
	# La esencia del jefe no va aquí: se entrega fija por victoria (BossRewards).
	"slime_king": [8, 12, [{"id": &"slime_gel", "chance": 1.0, "min": 3, "max": 5}, {"id": &"iron_ore", "chance": 1.0, "min": 2, "max": 3}], 1.0],
}


func _initialize() -> void:
	var catalog := MaterialCatalog.new()
	for entry: Array in MATERIALS:
		var material := MaterialData.new()
		material.id = StringName(entry[0])
		material.display_name = entry[1]
		material.description = entry[2]
		material.color = entry[3]
		material.icon = entry[4]
		var path := "res://resources/economy/materials/%s.tres" % entry[0]
		ResourceSaver.save(material, path)
		catalog.materials.append(load(path) as MaterialData)
	ResourceSaver.save(catalog, MaterialCatalog.DEFAULT_PATH)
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
