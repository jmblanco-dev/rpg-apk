class_name ExperienceSystem
extends RefCounted
## Experiencia y nivel del héroe. Opera sobre el perfil (los datos persistentes)
## con las reglas de ProgressionConfig. Sin dependencias de escena.

signal xp_changed(xp: int, xp_to_next: int)
signal leveled_up(new_level: int)

## Origen de la experiencia (estadísticas, recompensas distintas en el futuro).
const SOURCE_ENEMY := &"enemy"
const SOURCE_QUEST := &"quest"
const SOURCE_DUNGEON := &"dungeon"

var profile: CharacterProfile
var config: ProgressionConfig


func _init(character: CharacterProfile, progression_config: ProgressionConfig) -> void:
	profile = character
	config = progression_config
	sanitize()


var level: int:
	get:
		return profile.level

var xp: int:
	get:
		return profile.xp


func xp_to_next() -> int:
	return config.xp_to_next(profile.level)


func get_progress() -> float:
	var need := xp_to_next()
	return 1.0 if need <= 0 else clampf(float(profile.xp) / need, 0.0, 1.0)


func is_max_level() -> bool:
	return profile.level >= config.max_level


## Suma experiencia y sube los niveles que correspondan (pueden ser varios).
## Devuelve cuántos niveles se han subido.
func add_xp(amount: int, _source: StringName = SOURCE_ENEMY) -> int:
	if amount <= 0 or is_max_level():
		return 0
	var gained := 0
	profile.xp += amount
	while not is_max_level() and profile.xp >= xp_to_next():
		profile.xp -= xp_to_next()
		profile.level += 1
		gained += 1
		leveled_up.emit(profile.level)
	if is_max_level():
		profile.xp = 0
	xp_changed.emit(profile.xp, xp_to_next())
	return gained


## Corrige datos fuera de rango (p. ej. si se cambió la curva o el nivel máximo).
func sanitize() -> void:
	profile.level = clampi(profile.level, 1, config.max_level)
	profile.xp = maxi(0, profile.xp)
	if is_max_level():
		profile.xp = 0
	else:
		# Si la curva se abarató, el exceso se convierte en niveles al ganar la próxima XP.
		profile.xp = mini(profile.xp, xp_to_next() * 4)
