class_name StatBlock
extends Resource
## Valores base del héroe y su crecimiento por nivel (sin atributos ni bonificaciones).
## Las estadísticas finales las calcula CharacterStats con AttributeRules.
## El arma aporta el daño; los atributos y talentos lo modifican.

@export_group("Vida")
@export var max_health: int = 120
@export var health_per_level: int = 15
@export var defense: int = 0
@export var defense_per_level: int = 2

@export_group("Resistencia")
@export var max_stamina: float = 100.0
## Puntos por segundo.
@export var stamina_regen: float = 28.0
## Segundos sin gastar resistencia antes de empezar a regenerar.
@export var stamina_regen_delay: float = 0.7

@export_group("Energía")
## Maná por segundo antes del Intelecto, siempre igual: en combate y fuera (v0.62.0; antes
## 6/s, que llenaba la barra en segundos). Para recuperar más: pociones u hoguera.
@export var energy_regen: float = 1.2

@export_group("Vida")
## Vida por segundo antes de la Vitalidad, siempre igual (v0.62.0).
@export var health_regen: float = 0.6

@export_group("Movimiento")
@export var move_speed: float = 5.6

@export_group("Ataque")
## Crítico antes de la Agilidad (con 5 de AGI al nivel 1 → 12 %).
@export_range(0.0, 1.0) var crit_chance: float = 0.1
@export var crit_multiplier: float = 1.8
