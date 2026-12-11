class_name QuestCatalog
extends Resource
## Todas las misiones del juego (generado con tools/story/make_quests.gd).

const DEFAULT_PATH := "res://resources/story/quest_catalog.tres"

@export var quests: Array[QuestData] = []

static var _default: QuestCatalog


static func get_default() -> QuestCatalog:
	if _default == null:
		_default = load(DEFAULT_PATH) as QuestCatalog
	return _default


func find(id: StringName) -> QuestData:
	for quest in quests:
		if quest.id == id:
			return quest
	return null
