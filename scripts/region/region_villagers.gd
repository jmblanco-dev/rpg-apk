class_name RegionVillagers
extends RefCounted
## Vecinos de la aldea de Rama (v0.75.0): tres más aparte de Rama y Sefi. No dan misiones:
## dicen cómo va el bosque. Lo que dicen cambia con el avance de la región, para que la vuelta
## del color se note también en la gente (gris, alguna higuera, las tres, el templo
## abierto y el bosque restaurado). Cada vez que hablas sale la siguiente frase de su etapa.

enum Stage { GREY, WAKING, FIGS, TEMPLE, RESTORED }

## id → [nombre, posición, frases por etapa (Stage → Array de frases)]
const FOLK := {
	&"brezo": ["Brezo", Vector3(88.5, 0.0, 68.0), {
		Stage.GREY: ["Mis hierbas salen grises y no huelen a nada. Ni la menta, fíjate.", "Desde que llegó el gris, guiso sin sal… porque ni la sal sabe."],
		Stage.WAKING: ["¡Esta mañana una hoja de salvia olía! Poquito, pero olía.", "Si ves setas de luz, tráemelas. Digo, a Rama. A mí me dan miedo."],
		Stage.FIGS: ["Tres higueras despiertas. Hoy he llorado pelando cebollas, ¡y de alegría!", "Dicen que el templo se abre con fuego, piedra y luz. Yo me quedo con las hierbas."],
		Stage.TEMPLE: ["¿Has entrado en el templo? Mi abuela decía que allí la luz se guardaba en tarros.", "Ten cuidado ahí dentro. Y come algo, que te veo sin fuerzas."],
		Stage.RESTORED: ["¡Huele a bosque! A tierra mojada, a resina… a todo a la vez.", "Te he guardado un tarro de miel de higo. Bueno, me lo he comido. Pero te lo había guardado."],
	}],
	&"tilo": ["Tilo", Vector3(87.5, 0.0, 81.0), {
		Stage.GREY: ["¡Alto! Soy el guardián de la aldea. Bueno, el aprendiz. Bueno, tengo un palo.", "Los lobos grises dan miedo. Pero yo no tengo miedo. Casi."],
		Stage.WAKING: ["¡Te he visto pelear! ¿Me enseñas a rodar así? ¡Fium!", "Hoy he visto una luciérnaga. ¡Una! La he llamado Chispa."],
		Stage.FIGS: ["Las tres higueras… ¡qué grandes! Me he subido a una. No se lo digas a Rama.", "¿Es verdad que vas a entrar en el templo? ¿Puedo ir? ¿Y si llevo mi palo?"],
		Stage.TEMPLE: ["Cuando sea mayor quiero tener llaves pequeñas. Muchas. Y una grande.", "¿Allí dentro hay monstruos? ¿Grandes? ¿Más que un lobo?"],
		Stage.RESTORED: ["¡Ahora hay cien luciérnagas! Las he llamado a todas Chispa.", "Cuando sea mayor seré como tú. Pero con un palo más grande."],
	}],
	&"cano": ["Abuelo Cano", Vector3(78.5, 0.0, 70.0), {
		Stage.GREY: ["Llevo ochenta inviernos aquí, y nunca vi el bosque tan callado.", "Mi padre hablaba de los Lumenari. Decía que guardaban la luz… y que le tenían miedo a algo."],
		Stage.WAKING: ["La savia vuelve. Despacio, como yo. Pero vuelve.", "Antes de los guardianes las tardes eran más largas, ¿sabes? Eso contaba mi abuelo. Y más tranquilas."],
		Stage.FIGS: ["Las higueras no se secan solas, joven. Algo les quitó la sombra… o algo les sobraba.", "Las llamas de los guardianes no se encienden con fuego. Se encienden con quien las busca."],
		Stage.TEMPLE: ["Los Lumenari cerraron ese templo con miedo, no con odio. Acuérdate de eso ahí dentro.", "Si oyes una voz en la oscuridad, escúchala antes de golpearla. No toda sombra muerde."],
		Stage.RESTORED: ["Ochenta inviernos… y por fin una primavera. Gracias.", "Ahora que hay color, ¿lo notas? El atardecer dura un poquito más. Algo está cambiando."],
	}],
}


static func stage(story: StoryProgress, state: RegionState) -> Stage:
	if story.is_done(&"r1_heart"):
		return Stage.RESTORED
	if story.is_done(&"r1_seal") or story.is_active(&"r1_temple"):
		return Stage.TEMPLE
	var figs := state.figs_restored()
	if figs >= 3:
		return Stage.FIGS
	if figs >= 1:
		return Stage.WAKING
	return Stage.GREY


## La frase número `count` (cuántas veces le has hablado) de su etapa.
static func line(id: StringName, at_stage: Stage, count: int) -> String:
	var lines: Array = FOLK[id][2][at_stage]
	return lines[count % lines.size()]
