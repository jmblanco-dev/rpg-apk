class_name StoryFeatures
extends RefCounted
## Funciones que se abren por hitos de la historia (docs/STORY.md §13).
## Lo que no está abierto no aparece en el menú; cada apertura la anuncia Lumo.

const SECONDARY_SKILL := &"secondary_skill"
const MAIN_SKILL := &"main_skill"
const EQUIPMENT := &"equipment"
const ATTRIBUTES := &"attributes"
const TALENTS := &"talents"
const FORGE := &"forge"
const TUNING := &"tuning"
const FUSION := &"fusion"
const CODEX := &"codex"
const SETS := &"sets"
const SHOP := &"shop"
const QUICK_SELL := &"quick_sell"
const MAP := &"map"
const PORTALS := &"portals"

## Hito → funciones que abre.
const MILESTONES := {
	# v0.84.0: cada guía sale cuando pasa lo que enseña. La habilidad, tras varios golpes
	# (antes con la primera baja, aún aprendiendo a pegar); los atributos, al subir de nivel
	# por primera vez (antes con el jefe del prólogo, junto a los talentos).
	&"first_hits": [SECONDARY_SKILL],
	&"first_loot": [EQUIPMENT],
	&"first_level": [ATTRIBUTES],
	&"prologue_subboss": [MAIN_SKILL],
	&"prologue_boss": [TALENTS],
	&"reach_plaza": [FORGE],
	&"first_rare": [TUNING],
	&"fusion_ready": [FUSION],
	&"mastery_3": [CODEX],
	&"first_set_piece": [SETS],
	&"first_gems": [SHOP],
	&"bag_many": [QUICK_SELL],
	&"map_charted": [MAP],
	&"chapter1_done": [PORTALS],
}

## Función → [nombre, lo que dice Lumo al abrirse].
const INFO := {
	SECONDARY_SKILL: ["Habilidad secundaria", "¡Tu arma guarda un truco! Pulsa el botón pequeño para usar su habilidad."],
	MAIN_SKILL: ["Habilidad principal", "Ya brillas lo bastante para el golpe fuerte de tu arma: el botón grande con su icono."],
	EQUIPMENT: ["Equipo", "¡Algo ha caído! Mira el Inventario en el menú: lo que te pones se ve en ti."],
	ATTRIBUTES: ["Atributos", "Al subir de nivel ganas puntos: repártelos en tu ficha de héroe."],
	TALENTS: ["Talentos", "¡Talentos! Con sus puntos cambias cómo luchas: están en tu ficha."],
	FORGE: ["Forja de Bram", "Bram ha encendido su forja: allí se mejora el equipo."],
	TUNING: ["Afinación", "Una pieza Rara tiene huecos: Bram puede afinarlos a tu gusto."],
	FUSION: ["Fusión", "Tres piezas de la misma ranura y calidad se funden en una mejor. Pregúntale a Bram."],
	CODEX: ["Códice", "Dominas tu arma: en el Códice ves cuánto mejora cada habilidad y eliges sus variantes."],
	SETS: ["Conjuntos", "¡Una pieza de conjunto! Desde Épica, 2, 4 y 6 piezas dan bonificaciones."],
	SHOP: ["Tienda", "¡Gemas! Se gastan en cofres en la Tienda del menú."],
	QUICK_SELL: ["Venta rápida", "Llevas muchas cosas: la venta rápida vacía la mochila de lo que no usas."],
	MAP: ["Mapa", "Lumo apunta lo que vais viendo: toca el minimapa para ver el mapa grande."],
	PORTALS: ["Portales", "¡Los portales de la Plaza despiertan! Pronto llevarán a otras regiones grises."],
}


static func display_name(feature: StringName) -> String:
	return INFO[feature][0] if INFO.has(feature) else String(feature)


static func lumo_line(feature: StringName) -> String:
	return INFO[feature][1] if INFO.has(feature) else ""


static func all_features() -> Array[StringName]:
	var result: Array[StringName] = []
	for milestone: StringName in MILESTONES:
		for feature: StringName in MILESTONES[milestone]:
			result.append(feature)
	return result


## Hito que abre la función (o &"").
static func milestone_for(feature: StringName) -> StringName:
	for milestone: StringName in MILESTONES:
		if feature in MILESTONES[milestone]:
			return milestone
	return &""
