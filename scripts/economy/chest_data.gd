class_name ChestData
extends Resource
## Un tipo de cofre de gemas (docs/EQUIPMENT.md §9). Todo en datos: coste,
## probabilidades, calidades y garantía. Las gemas sólo se ganan jugando.

@export var id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var color: Color = Color(0.6, 0.8, 1.0)
## Diseño del cofre (ChestModel: 0 común … 3 legendario), en el mundo y en la tienda.
@export_range(0, 3) var tier: int = 1
@export var cost_gems: int = 10
## Probabilidad de que salga una pieza de equipo (si no, un lote de materiales).
@export var gear_chance: float = 0.7
## Peso de cada calidad de pieza, de Común a Mítica (0 = no sale).
@export var quality_weights: PackedFloat32Array = PackedFloat32Array([0, 70, 30, 0, 0, 0])
## Lote de materiales: oro y unidades de cada material común.
@export var gold_min: int = 40
@export var gold_max: int = 80
@export var materials_min: int = 2
@export var materials_max: int = 4
## Fragmentos comodín (sustituyen a la esencia de un jefe): probabilidad y cantidad.
@export var fragment_chance: float = 0.0
@export var fragments: int = 1
## Garantía: tras `pity_after` aperturas sin una pieza de calidad `pity_quality`
## o mejor, la siguiente la asegura. 0 = sin garantía.
@export var pity_quality: int = WeaponQuality.Grade.EPIC
@export var pity_after: int = 0


## [texto, probabilidad 0-1] de cada resultado, para enseñarlo antes de abrir.
func odds() -> Array:
	var list: Array = []
	var total := 0.0
	for weight in quality_weights:
		total += maxf(0.0, weight)
	for grade in quality_weights.size():
		if quality_weights[grade] > 0.0 and total > 0.0:
			list.append(["Pieza %s" % WeaponQuality.display_name(grade).to_lower(), gear_chance * quality_weights[grade] / total])
	if gear_chance < 1.0:
		list.append(["Oro y materiales", 1.0 - gear_chance])
	if fragment_chance > 0.0:
		list.append(["+ %d fragmento%s comodín (extra)" % [fragments, "s" if fragments > 1 else ""], fragment_chance])
	return list
