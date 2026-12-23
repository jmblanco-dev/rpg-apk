class_name TalentCatalog
extends Resource
## Lista de talentos disponibles (resources/progression/talents/catalog.tres),
## generada por tools/progression/make_talents.gd.

@export var talents: Array[TalentData] = []
## v1.0: las sendas de cada rama (dos por arma) y las formas de habilidad que dan sus nodos.
@export var sendas: Array[SendaData] = []
@export var forms: Array[SkillVariant] = []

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


## Los nodos de esa rama que dan una forma de senda. Se guarda: PlayerSkill.get_skill lo
## pregunta en cada fotograma (el botón del HUD) y recorrer los 90 talentos no hace falta.
var _form_nodes: Dictionary = {}

func form_nodes(path: int) -> Array:
	if not _form_nodes.has(path):
		var nodes: Array[TalentData] = []
		for talent in talents:
			if talent and int(talent.path) == path and talent.unlocks_form != &"":
				nodes.append(talent)
		_form_nodes[path] = nodes
	return _form_nodes[path]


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


## Puntos que cuesta llenar una rama: su tronco más UNA senda (sólo se sigue una; las dos
## de una rama cuestan lo mismo, lo comprueba un test).
func path_max_ranks(path: int) -> int:
	var total := 0
	var counted: StringName = &""
	for talent in in_path(path):
		if talent.senda != &"":
			if counted == &"":
				counted = talent.senda
			if talent.senda != counted:
				continue
		total += talent.max_rank * talent.cost
	return total


func senda(id: StringName) -> SendaData:
	for entry in sendas:
		if entry and entry.id == id:
			return entry
	return null


## Las sendas de una rama, en el orden de sus carriles (arriba, abajo).
func sendas_of(path: int) -> Array[SendaData]:
	var result: Array[SendaData] = []
	for entry in sendas:
		if entry and int(entry.path) == path:
			result.append(entry)
	result.sort_custom(func(a: SendaData, b: SendaData) -> bool: return a.lane < b.lane)
	return result


func form(id: StringName) -> SkillVariant:
	for entry in forms:
		if entry and entry.id == id:
			return entry
	return null


## Puntos de una senda entera.
func senda_points(id: StringName) -> int:
	var total := 0
	for talent in talents:
		if talent and talent.senda == id:
			total += talent.max_rank * talent.cost
	return total
