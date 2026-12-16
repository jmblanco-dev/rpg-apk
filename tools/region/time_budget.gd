extends SceneTree
## Duración estimada de la región 1 por tramos (TimeBudget), junto a la experiencia
## (XpBudget):
##   Godot --headless --path . -s res://tools/region/time_budget.gd


func _init() -> void:
	var minutes := 0.0
	var xp := 0
	var xp_stages := XpBudget.stages()
	var time_stages := TimeBudget.stages()
	print("Tramo | min | acumulado | nivel al acabar")
	for i in time_stages.size():
		minutes += float(time_stages[i][1])
		xp += int(xp_stages[i][1])
		print("%s | %d | %d (%dh %02dmin) | %d" % [time_stages[i][0], roundi(time_stages[i][1]), roundi(minutes), int(minutes) / 60, int(minutes) % 60, XpBudget.level_for(xp).x])
	quit()
