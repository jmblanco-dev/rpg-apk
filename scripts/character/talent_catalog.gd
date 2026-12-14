class_name TalentCatalog
extends Resource
## Lista de talentos disponibles (resources/progression/talents/catalog.tres),
## generada por tools/progression/make_talents.gd.

@export var talents: Array[TalentData] = []

## Puntos que cuesta llenar una rama (todas iguales). Es también el total de puntos de
## talento al nivel máximo (ProgressionConfig): sólo se puede completar una.
const BRANCH_POINTS := 42
const PATHS: Array[int] = [TalentData.Path.SWORD_SHIELD, TalentData.Path.GREATSWORD, TalentData.Path.DAGGERS, TalentData.Path.STAFF, TalentData.Path.BOW]

@export_group("Ramas")
## Texto de cada rama en la pantalla de talentos (clave: TalentData.Path).
@export var path_descriptions: Dictionary = {
	TalentData.Path.SWORD_SHIELD: "Tanque equilibrado: guardia, aturdimientos y aguante.",
	TalentData.Path.GREATSWORD: "Golpes lentos y demoledores, impulso y furia.",
	TalentData.Path.DAGGERS: "Velocidad, críticos y golpes por la espalda.",
	TalentData.Path.STAFF: "Magia elemental, control y maná.",
	TalentData.Path.BOW: "Distancia, precisión y movilidad.",
}
## Icono de cada rama (UiIcons).
@export var path_icons: Dictionary = {
	TalentData.Path.SWORD_SHIELD: &"shield",
	TalentData.Path.GREATSWORD: &"sword",
	TalentData.Path.DAGGERS: &"agility",
	TalentData.Path.STAFF: &"orb",
	TalentData.Path.BOW: &"crosshair",
}

var _by_id: Dictionary = {}


func find(id: StringName) -> TalentData:
	if _by_id.size() != talents.size():
		_by_id.clear()
		for talent in talents:
			if talent:
				_by_id[talent.id] = talent
	return _by_id.get(id)


func in_path(path: int) -> Array[TalentData]:
	var result: Array[TalentData] = []
	for talent in talents:
		if talent and int(talent.path) == path:
			result.append(talent)
	return result


func path_description(path: int) -> String:
	return str(path_descriptions.get(path, ""))


func path_icon(path: int) -> StringName:
	return path_icons.get(path, &"burst")


## Niveles del árbol de una rama: los umbrales de puntos distintos, ordenados.
func path_tiers(path: int) -> Array[int]:
	var tiers: Array[int] = []
	for talent in in_path(path):
		if not talent.required_path_points in tiers:
			tiers.append(talent.required_path_points)
	tiers.sort()
	return tiers


func path_max_ranks(path: int) -> int:
	var total := 0
	for talent in in_path(path):
		total += talent.max_rank * talent.cost
	return total
