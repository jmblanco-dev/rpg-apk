class_name WeaponSkill
extends Resource
## Habilidad de un arma (secundaria o principal, con enfriamiento).
## Es un dato compartido: `start()` crea un SkillAction con el estado de UNA
## ejecución, y PlayerSkill lo avanza cada frame de física.

## Icono del botón (lo dibuja SkillButton).
enum Icon { SHIELD, QUAKE, DAGGERS, ORB, LEAP, STORM, EXECUTE, METEOR, NOVA, DASH, ARROW, BEAM, ROAR, AURA }

## Identificador de las habilidades desbloqueables (SkillCatalog). Vacío en las
## iniciales de cada arma (WeaponData.skill / ultimate).
@export var id: StringName = &""
## Tipo de arma (WeaponData.Style) y ranura (0 estándar, 1 ulti) de las desbloqueables.
@export var style: int = 0
@export_range(0, 1) var slot: int = 0
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var icon: Icon = Icon.SHIELD
@export var color: Color = Color(1.0, 0.75, 0.3)
@export var cooldown: float = 6.0
## Energía (la ajusta Coste de hechizos) y resistencia que gasta.
@export var energy_cost: float = 0.0
@export var stamina_cost: float = 0.0
## Daño respecto al daño del arma.
@export var damage_multiplier: float = 1.5
@export var knockback: float = 8.0

@export_group("Animación")
## Clip del héroe (HeroClips). Vacío: lo decide HeroClips según la clase de la habilidad.
@export var clip: StringName = &""
## Segundos de juego en los que hace efecto (sincroniza el clip) y duración de la animación.
@export var clip_contact: float = 0.0
@export var clip_total: float = 0.6
## > 0: repite el tramo del impacto cada `clip_period` segundos (habilidades largas).
@export var clip_period: float = 0.0

## Si es una variante de maestría (SkillVariant), su id; vacío en la original.
var variant_id: StringName = &""


## "" si se puede empezar ahora; si no, el motivo (p. ej. "Sin objetivo").
## Enfriamiento, energía y resistencia ya los comprueba PlayerSkill.
func can_start(_player: Player) -> String:
	return ""


func start(_player: Player) -> SkillAction:
	return SkillAction.new()


func is_variant() -> bool:
	return variant_id != &""


func get_energy_cost(stats: CharacterStats) -> float:
	return energy_cost * stats.get_value(Stat.SPELL_COST)
