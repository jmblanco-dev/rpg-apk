class_name LootTable
extends Resource
## Lo que puede soltar un enemigo. El azar decide qué cae; los números de cada
## objeto son siempre los diseñados (docs/EQUIPMENT.md §1).

@export var gold_min: int = 2
@export var gold_max: int = 5
## Materiales: [{"id": &"slime_gel", "chance": 0.45, "min": 1, "max": 1}, …]
@export var materials: Array[Dictionary] = []
## Probabilidad de soltar una pieza de equipo (enemigo normal).
@export var gear_chance: float = 0.07
## Piezas posibles (ids de WeaponCatalog o ArmorCatalog). Vacío = cualquiera.
@export var gear_pool: Array[StringName] = []
## Peso de cada calidad, de Común a Mítica.
@export var quality_weights: PackedFloat32Array = PackedFloat32Array([70.0, 24.0, 5.0, 1.0, 0.0, 0.0])
