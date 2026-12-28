class_name EnemyData
extends Resource
## Definición de un tipo de enemigo. Todo el ajuste de diseño vive aquí.

## Rango: decide si el HUD lo muestra arriba (subjefes y jefes) o sólo con la barra sobre su cabeza.
enum Rank { NORMAL, ELITE, BOSS }

@export var id: StringName
@export var display_name: String = ""
@export var rank: Rank = Rank.NORMAL

@export_group("Vida y cuerpo")
@export var max_health: int = 40
## Nivel del héroe para el que se ajustaron vida y daño (EnemyScaling).
@export var base_level: int = 1
## Vida que gana con el nivel, además del escalado normal (v1.0, EnemyScaling): la vida se
## multiplica por `level_health` × su nivel. Con 0,75, ×1,5 a nivel 2, ×3,75 a nivel 5 y ×9
## a nivel 12. La llevan los enemigos comunes de una región; 0 = sin ella (jefes, prólogo).
@export_range(0.0, 2.0, 0.05) var level_health: float = 0.0
@export var body_radius: float = 0.55
## Altura de la barra de vida sobre el suelo.
@export var bar_height: float = 1.35
## 0 = inamovible, 1 = retroceso normal.
@export var knockback_scale: float = 1.0
## Tamaño del modelo (los jefes son versiones grandes). La colisión va en la escena.
@export var model_scale: float = 1.0

@export_group("Movimiento")
@export var move_speed: float = 2.8
@export var aggro_range: float = 12.0

@export_group("Ataque")
@export var attack_damage: int = 14
## Distancia a la que inicia el ataque.
@export var attack_trigger_range: float = 3.4
## Tiempo de aviso (telegrafía) antes de atacar: la ventana para esquivar.
@export var attack_windup: float = 0.75
@export var attack_duration: float = 0.36
@export var impact_radius: float = 1.35
@export var attack_knockback: float = 7.0
@export var attack_cooldown: float = 1.4
@export var recover_time: float = 0.75

@export_group("A distancia")
## Distancia que intenta mantener con el jugador (0 = cuerpo a cuerpo).
@export var preferred_distance: float = 0.0
@export var projectile_speed: float = 9.0
@export var projectile_radius: float = 0.35
@export var projectile_range: float = 13.0

@export_group("Recompensa")
@export var xp_reward: int = 10
## Botín (oro, materiales, equipo). null = no suelta nada.
@export var loot: LootTable

@export_group("Visual")
@export var body_color: Color = Color(0.4, 0.85, 0.42)
@export var accent_color: Color = Color(0.3, 0.65, 0.25)


## Jefe de grupo (v0.54.0): el miembro más fuerte de un campamento. Mismo tipo y mismo
## id (las misiones de bajas lo cuentan igual), pero más grande, con corona de brasas, más
## vida y daño, y rango ELITE (barra arriba con su nombre y botín de subjefe).
@export var leader: bool = false
## Élite con rasgo (v0.77.0, EliteAffix): vacío = ninguno.
@export var affix: StringName = &""

const LEADER_HEALTH := 2.6
const LEADER_DAMAGE := 1.4
const LEADER_XP := 3.5
const LEADER_SCALE := 1.3


## Subjefe o jefe: el HUD lo destaca arriba al centro.
func is_important() -> bool:
	return rank != Rank.NORMAL


## Copia convertida en jefe de grupo con ese nombre.
func as_leader(title: String) -> EnemyData:
	var copy := duplicate() as EnemyData
	copy.leader = true
	copy.rank = Rank.ELITE
	copy.display_name = title
	copy.max_health = roundi(max_health * LEADER_HEALTH)
	copy.attack_damage = roundi(attack_damage * LEADER_DAMAGE)
	copy.xp_reward = roundi(xp_reward * LEADER_XP)
	copy.model_scale = model_scale * LEADER_SCALE
	copy.body_radius = body_radius * LEADER_SCALE
	copy.bar_height = bar_height * LEADER_SCALE
	copy.knockback_scale = 0.0
	copy.body_color = body_color.darkened(0.12)
	copy.accent_color = accent_color.lightened(0.15)
	return copy
