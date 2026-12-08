class_name CharacterProgression
extends RefCounted
## El héroe en juego: une perfil, experiencia, talentos y estadísticas.
## Es la única puerta para modificar la progresión; la escena y la interfaz
## llaman aquí y escuchan sus señales. No sabe nada de nodos ni de guardado.

## Algo persistente ha cambiado (XP, nivel, talentos).
signal changed
## Una subida de nivel: nuevo nivel, puntos de talento recibidos y funciones desbloqueadas.
signal leveled_up(new_level: int, talent_points: int, unlocked: Array[StringName])
signal talents_changed

const DEFAULT_CONFIG := "res://resources/progression/progression_config.tres"
const DEFAULT_RULES := "res://resources/progression/attribute_rules.tres"
const DEFAULT_CATALOG := "res://resources/progression/talents/catalog.tres"
const DEFAULT_BASE_STATS := "res://resources/stats/player_base_stats.tres"

const SOURCE_TALENTS := &"talents"

var profile: CharacterProfile
var config: ProgressionConfig
var catalog: TalentCatalog
var experience: ExperienceSystem
var talents: TalentTree
var stats: CharacterStats


static func create(character: CharacterProfile, progression_config: ProgressionConfig = null, talent_catalog: TalentCatalog = null, base_stats: StatBlock = null, rules: AttributeRules = null) -> CharacterProgression:
	var progression := CharacterProgression.new()
	progression.profile = character
	progression.config = progression_config if progression_config else load(DEFAULT_CONFIG) as ProgressionConfig
	progression.catalog = talent_catalog if talent_catalog else load(DEFAULT_CATALOG) as TalentCatalog
	var block := base_stats if base_stats else load(DEFAULT_BASE_STATS) as StatBlock
	var attribute_rules := rules if rules else load(DEFAULT_RULES) as AttributeRules
	progression.experience = ExperienceSystem.new(character, progression.config)
	progression.talents = TalentTree.new(character, progression.catalog, progression.config)
	progression.talents.sanitize()
	progression.stats = CharacterStats.new(block, attribute_rules, character.level)
	progression.stats.set_source(SOURCE_TALENTS, progression.talents.build_modifiers())
	progression.experience.leveled_up.connect(progression._on_leveled_up)
	# Conexiones a métodos (no lambdas): una lambda que capture `progression`
	# crearía un ciclo de referencias y nunca se liberaría.
	progression.experience.xp_changed.connect(progression._on_xp_changed)
	progression.talents.changed.connect(progression._on_talents_changed)
	return progression


func grant_xp(amount: int, source: StringName = ExperienceSystem.SOURCE_ENEMY) -> int:
	return experience.add_xp(amount, source)


## "" si se invirtió; si no, el motivo.
func invest_talent(id: StringName) -> String:
	var problem := talents.check_invest(id)
	if problem.is_empty():
		talents.invest(id)
	return problem


func reset_talents() -> int:
	return talents.reset()


func is_feature_unlocked(feature: StringName) -> bool:
	return config.is_unlocked(feature, profile.level)


func _on_xp_changed(_xp: int, _next: int) -> void:
	changed.emit()


func _on_leveled_up(new_level: int) -> void:
	stats.set_level(new_level)
	var points := config.talent_points_at(new_level) - config.talent_points_at(new_level - 1)
	changed.emit()
	leveled_up.emit(new_level, points, config.features_unlocked_between(new_level - 1, new_level))


func _on_talents_changed() -> void:
	stats.set_source(SOURCE_TALENTS, talents.build_modifiers())
	changed.emit()
	talents_changed.emit()
