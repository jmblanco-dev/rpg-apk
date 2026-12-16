extends SceneTree
## Tabla de experiencia de la región 1 por tramos (XpBudget):
##   Godot --headless --path . -s res://tools/region/xp_budget.gd


func _init() -> void:
	var total := 0
	print("Tramo | XP | acumulado | nivel al acabar")
	for stage: Array in XpBudget.stages():
		total += int(stage[1])
		var level := XpBudget.level_for(total)
		print("%s | %d | %d | %d (+%d)" % [stage[0], stage[1], total, level.x, level.y])
	print("Campamentos del bosque: %d (una pasada %d XP); cueva %d XP" % [RegionOne.CAMPS[RegionOne.FOREST].size(), XpBudget.camps_xp([RegionOne.FOREST]), XpBudget.camps_xp([RegionOne.CAVE])])
	quit()
