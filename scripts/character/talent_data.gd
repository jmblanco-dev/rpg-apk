class_name TalentData
extends Resource
## Definición de un talento (dato de diseño, un .tres por talento; los genera
## tools/progression/make_talents.gd).
##
## Sistema de personaje (v0.46.0): una rama por arma, todas con el mismo coste
## (TalentCatalog.BRANCH_POINTS). Tipos de nodo:
##   - pasivo de arma: sus modificadores sólo valen con un arma de su rama equipada;
##   - general (`general`): vale con cualquier arma (las primeras filas, para híbridos);
##   - de habilidad (`unlocks_skill`): desbloquea una habilidad de esa arma (SkillCatalog);
##   - de variante (`unlocks_variant`, prompt 5): abre la variante de la habilidad inicial
##     del arma (MasteryConfig.variants). Antes la abría la maestría 3; ahora la maestría
##     sólo mejora (daño y recarga) y desbloquear es cosa del árbol de talentos.
##   - de senda (`senda`, v1.0, docs/TALENTS.md): cada rama se bifurca en dos sendas. Su
##     primer nodo es la «regla» (SendaData.rule_talent: cambia el golpe básico, SendaRules);
##     los de forma (`unlocks_form`) transforman una habilidad.
## Algunos pasivos piden puntos de atributo (`required_attributes`): sin ellos no
## se pueden aprender y, si se reinician los atributos, quedan inactivos.

## Una rama por arma. Los valores coinciden con WeaponData.Style.
enum Path { SWORD_SHIELD, GREATSWORD, DAGGERS, STAFF, BOW }

@export var id: StringName
@export var display_name: String = ""
## Texto de ambientación. El efecto numérico se genera desde los modificadores.
@export_multiline var description: String = ""
@export var path: Path = Path.SWORD_SHIELD
## Icono dibujado por UiIcons (sword, crosshair, burst, heart, shield, wind, orb, drop, rune…).
@export var icon: StringName = &"sword"
@export var max_rank: int = 5
## Fila en el árbol de su rama (0 arriba, 1 centro, 2 abajo). La columna la marca el
## requisito de puntos en la rama (cada umbral es un escalón del árbol).
@export_range(0, 2) var tree_column: int = 1
## Puntos por rango.
@export var cost: int = 1
## Vale con cualquier arma equipada (si no, sólo con un arma de su rama).
@export var general: bool = false
## Habilidad que desbloquea (id de SkillCatalog); vacío si es un pasivo.
@export var unlocks_skill: StringName = &""
## Variante de habilidad que abre (id de SkillVariant); vacío si no abre ninguna.
@export var unlocks_variant: StringName = &""
## Senda a la que pertenece (SendaData.id, v1.0); vacío: tronco de la rama, vale con las dos.
## Aprender un nodo de una senda cierra la otra senda de esa rama (TalentTree.check_invest).
@export var senda: StringName = &""
## Forma de habilidad que da (id de un SkillVariant de TalentCatalog.forms): mientras el
## nodo está activo, esa habilidad se lanza transformada, sin elegir nada.
@export var unlocks_form: StringName = &""

@export_group("Requisitos")
@export var required_level: int = 1
## Puntos ya invertidos en OTROS talentos de este mismo camino.
@export var required_path_points: int = 0
## Talentos que deben tener al menos un rango.
@export var required_talents: Array[StringName] = []
## Atributo → valor base mínimo (inicial + puntos asignados, sin equipo), p. ej. {&"strength": 30}.
@export var required_attributes: Dictionary = {}

@export_group("Efecto")
## Efecto de UN rango. El total es efecto × rango.
@export var modifiers_per_rank: Array[StatModifier] = []


func modifiers_for_rank(rank: int) -> Array[StatModifier]:
	var result: Array[StatModifier] = []
	if rank <= 0:
		return result
	for modifier in modifiers_per_rank:
		if modifier:
			result.append(modifier.scaled(rank))
	return result


func is_skill_node() -> bool:
	return unlocks_skill != &""


func is_variant_node() -> bool:
	return unlocks_variant != &""


func is_senda_node() -> bool:
	return senda != &""


func is_form_node() -> bool:
	return unlocks_form != &""


## Vale con un arma de este tipo (WeaponData.Style) equipada.
func applies_to(style: int) -> bool:
	return general or int(path) == style


## "+4 % daño físico" (por rango) o el total para un rango concreto.
func describe_effect(rank: int = 1) -> String:
	if is_skill_node():
		var skill := SkillCatalog.get_default().find(unlocks_skill)
		return "Desbloquea «%s»" % (skill.display_name if skill else String(unlocks_skill))
	if is_variant_node():
		var mastery := load(CharacterProgression.DEFAULT_MASTERY) as MasteryConfig
		var variant := mastery.find_variant(unlocks_variant) if mastery else null
		return "Abre la variante «%s»" % (variant.display_name if variant else String(unlocks_variant))
	var parts: PackedStringArray = []
	for modifier in modifiers_for_rank(maxi(1, rank)):
		parts.append(modifier.describe())
	return ", ".join(parts)


## «Requiere 30 de Fuerza» (vacío si no pide atributos).
func describe_requirements() -> String:
	var parts: PackedStringArray = []
	for attribute: StringName in required_attributes:
		parts.append("%d de %s" % [int(required_attributes[attribute]), Stat.display_name(attribute)])
	return "Requiere " + " y ".join(parts) if not parts.is_empty() else ""


static func path_name(value: int) -> String:
	match value:
		Path.SWORD_SHIELD:
			return "Espada y escudo"
		Path.GREATSWORD:
			return "Mandoble"
		Path.DAGGERS:
			return "Dagas"
		Path.STAFF:
			return "Bastón"
	return "Arco"
