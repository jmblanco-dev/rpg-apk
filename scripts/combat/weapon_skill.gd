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

@export_group("Estados y senda")
## v1.0 (docs/TALENTS.md). Estado que deja en los enemigos que golpea (EnemyStatus.Kind;
## -1: ninguno) y cuántas cargas de golpe.
@export var status: int = -1
@export var status_stacks: int = 1
## Congela de verdad a los que golpea estos segundos (EnemyStatus.freeze), en vez de aturdir.
@export var freeze_time: float = 0.0
## Al lanzarla carga la regla de la senda del héroe (SendaRules.on_skill_charge): la
## Sentencia del Juicio, el Golpe desde la sombra, las espinas del Baluarte…
@export var rule_charge: bool = false

## Si es una variante de maestría (SkillVariant), su id; vacío en la original.
var variant_id: StringName = &""
## Si es la forma de una senda, la senda (SendaData.id); vacío si no. Lo pone SkillVariant.
var form_senda: StringName = &""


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
