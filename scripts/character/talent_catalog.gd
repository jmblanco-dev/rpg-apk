class_name TalentCatalog
extends Resource
## Lista de talentos disponibles (resources/progression/talents/catalog.tres).

@export var talents: Array[TalentData] = []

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
