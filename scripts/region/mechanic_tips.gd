class_name MechanicTips
extends RefCounted
## Consejos de primera vez (v0.76.0): la primera vez que aparece una mecánica nueva, Lumo
## la explica en una frase y sale un cartel «CONSEJO». Una sola vez por partida (marca
## `tip_<id>` en la historia). Tus estadísticas: en el piso 2 del templo se tiró de la
## palanca de los bloques tres veces en 22 s; nadie explicaba cómo se empujan.
##
## Los dispara cualquiera con `MechanicTips.notify(id)`; el RegionDirector activo (o
## `story`/`hud` puestos a mano en los tests) los enseña.

const TIPS := {
	&"blocks": ["Bloques de piedra", "Anda contra un bloque un momento (o rueda contra él) para empujarlo una casilla. Si te equivocas, la palanca deshace el último empujón.", "Esos bloques se empujan: camina contra ellos sin soltar. ¡Piensa antes de empujar!"],
	&"armor": ["Coraza", "Los acorazados paran casi todo el daño. Rompe su coraza con la savia del cántaro y luego golpea.", "¡Rebota! Esa coraza se ablanda con savia."],
	&"elite": ["Élites", "Un aura de color marca a un élite: Veloz, Acorazado (su escudo para un golpe), Venenoso (no pises sus charcos), Divisor (se parte en dos) o Vampírico (se cura al pegarte). Dan más experiencia y mejor botín.", ""],
	&"leader": ["Jefe de grupo", "Los jefes de grupo marcan un anillo naranja antes de su golpe fuerte: sal de él o rueda a tiempo.", "¡Ojo al anillo naranja! Va a golpear el suelo."],
	&"boss_rain": ["Segunda fase", "A media vida los jefes se enfurecen: los círculos rojos del suelo estallan al llenarse. No te quedes dentro.", "¡Se ha enfadado! Mira el suelo: los círculos rojos van a estallar."],
}
const COLOR := Color(0.55, 0.95, 1.0)
## Los que salen en mitad de un combate: sólo el cartel.
const IN_COMBAT := [&"armor", &"leader", &"boss_rain", &"elite"]

## Lo pone el RegionDirector al entrar (y lo quita al salir).
static var story: StoryProgress
static var hud: Node


static func key(id: StringName) -> String:
	return "tip_%s" % id


static func seen(id: StringName) -> bool:
	return story != null and bool(story.flag(key(id), false))


## Enseña el consejo si es la primera vez. Devuelve true si se enseñó.
static func notify(id: StringName) -> bool:
	if story == null or not TIPS.has(id) or seen(id):
		return false
	story.set_flag(key(id), true)
	var tip: Array = TIPS[id]
	if hud and is_instance_valid(hud):
		hud.show_notice("CONSEJO · " + String(tip[0]).to_upper(), tip[1], COLOR, 5.5)
		# En plena pelea Lumo calla: su globo taparía los avisos del suelo.
		if not id in IN_COMBAT:
			hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, tip[2]))
	return true
