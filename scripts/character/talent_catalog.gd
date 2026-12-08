class_name TalentCatalog
extends Resource
## Lista de talentos disponibles (resources/progression/talents/catalog.tres).

@export var talents: Array[TalentData] = []

@export_group("Ramas")
## Texto de cada rama en la pantalla de talentos (clave: TalentData.Path).
@export var path_descriptions: Dictionary = {
	TalentData.Path.OFFENSIVE: "Daño, golpes críticos y agresividad.",
	TalentData.Path.DEFENSIVE: "Vida, resistencia y supervivencia.",
	TalentData.Path.MYSTIC: "Poder mágico, energía y efectos arcanos.",
}
## Icono de cada rama (UiIcons).
@export var path_icons: Dictionary = {
	TalentData.Path.OFFENSIVE: &"sword",
	TalentData.Path.DEFENSIVE: &"shield",
	TalentData.Path.MYSTIC: &"orb",
}

var _by_id: Dictionary = {}


func find(id: StringName) -> TalentData:
	if _by_id.size() != talents.size():
		_by_id.clear()
		for talent in talents:
			if talent:
				_by_id[talent.id] = talent
	return _by_id.get(id)


func in_path(path: TalentData.Path) -> Array[TalentData]:
	var result: Array[TalentData] = []
	for talent in talents:
		if talent and talent.path == path:
			result.append(talent)
	return result


func path_description(path: TalentData.Path) -> String:
	return str(path_descriptions.get(path, ""))


func path_icon(path: TalentData.Path) -> StringName:
	return path_icons.get(path, &"burst")


## Niveles del árbol de una rama: los umbrales de puntos distintos, ordenados.
func path_tiers(path: TalentData.Path) -> Array[int]:
	var tiers: Array[int] = []
	for talent in in_path(path):
		if not talent.required_path_points in tiers:
			tiers.append(talent.required_path_points)
	tiers.sort()
	return tiers


func path_max_ranks(path: TalentData.Path) -> int:
	var total := 0
	for talent in in_path(path):
		total += talent.max_rank
	return total
