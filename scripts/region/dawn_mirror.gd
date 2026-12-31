class_name DawnMirror
extends RefCounted
## El Espejo del Alba (v1.2): las doce esquirlas del Bosque son los trozos de un espejo que
## los Lumenari rompieron al cerrar el templo. Datos puros: dónde está el marco, qué pide
## cada esquirla, el acertijo con que Sefi la describe, el eco que guarda y qué se gana al
## encajar 4, 8 y 12. Lo juega ShardTrials; las posiciones siguen en RegionOne.SHARDS.

## Esquirlas encajadas que dan premio → logro (GemRewards) que lo guarda.
const TIERS := {4: &"r1_mirror_4", 8: &"r1_mirror_8", 12: &"r1_all_shards"}
## Vida máxima que da cada uno de los dos primeros escalones.
const TIER_HEALTH := 0.05
## Pruebas del exterior: esquirla → qué hay que hacer para soltarla.
##   &"flame": llevar la llama de `source` al pebetero `target` en `time` s sin rodar.
##   &"race": tocar la piedra de `start`; la esquirla queda libre `time` s.
##   &"fight": tocar la piedra de `start`; salen `waves` y al vencerlas queda libre.
## Las que no están aquí no tienen jaula: lo difícil es llegar (altura, cántaro, savia).
const TRIALS := {
	&"shard_alcove": {"kind": &"flame", "source": Vector3(78.0, 0.0, -25.0), "target": Vector3(101.0, 0.0, -36.6), "time": 6.0},
	&"shard_thorns": {"kind": &"race", "start": Vector3(27.0, 0.0, 17.0), "time": 7.0},
	&"shard_stumps": {"kind": &"fight", "start": Vector3(18.0, 0.0, 41.6), "levels": Vector2i(8, 9),
		"waves": [[[&"wolf", ""], [&"wolf", ""], [&"shroom", ""]], [[&"wraith", RegionOne.LEADER_WRAITH], [&"wraith", ""], [&"beetle", ""]]]},
}

## Esquirlas del bosque tras un paso del cántaro (SapSpots): sólo se alcanzan con su raíz.
const SAP_GUARDED := {&"shard_fig": &"sd_bend"}

## Esquirlas del templo que dependen de la savia de su piso: true = sólo anegado (un
## reflejo sobre la savia), false = sólo en seco (en el lecho del estanque).
const SAP_SHARDS := {&"shard_torches": false, &"shard_blocks": true}

## Acertijo de Sefi (no dice el sitio: lo describe).
const RIDDLES := {
	&"shard_village": "«Donde el oeste se acaba hay un balcón de piedra sin puerta: se entra trepando, y no por el primer peldaño que veas.»",
	&"shard_pool": "«Sube por donde sube el molinero y no mires el agua que cae: mira la que todavía no ha caído.»",
	&"shard_fig": "«El río dobla el codo para guardarse algo. Sólo una raíz bien regada le hace de puente.»",
	&"shard_deep": "«Más abajo que la sima, donde late un corazón de raíz, algo brilla que no es savia.»",
	&"shard_alcove": "«En la Cresta hay un pebetero que nadie enciende. La llama está cerca… para quien no ruede.»",
	&"shard_thorns": "«Una piedra canta junto al árbol muerto, y mientras canta las espinas sueltan lo que guardan. Corre.»",
	&"shard_stumps": "«Los tocones hacen corro alrededor de algo. Llama a la piedra del corro y sabrás por qué nadie se sienta.»",
	&"shard_ledge": "«Donde duermen los de la ceniza, las espinas guardan un rincón. Quien entra pierde la luz; lo que brilla allí no la necesita.»",
	&"shard_fall": "«Bajo la rueda que ya no muele, el agua elige brazo. Dale el del poniente y la balsa te lleva.»",
	&"shard_torches": "«En el primer piso del templo duerme una bajo la savia. Con el estanque lleno, ni la verás.»",
	&"shard_blocks": "«En el segundo piso hay una que sólo existe en el reflejo: sin savia no hay espejo, y sin espejo no hay esquirla.»",
	&"shard_light": "«En lo alto, la luz rebota de espejo en espejo hasta abrir una reja. Detrás, junto a la sima, espera la última.»",
}

## Eco de cada esquirla: una frase de quien la tuvo en la mano. Juntas cuentan cómo se cerró
## el templo, sin decir quién es la voz de la Penumbra (docs/STORY.md §5 no avanza).
const ECHOES := {
	&"shard_village": "«Lo rompimos entre los doce. Nadie quiso dar el primer golpe; lo dimos a la vez.»",
	&"shard_pool": "«El espejo enseñaba algo más que el alba. Eso fue lo que nos asustó.»",
	&"shard_fig": "«Plantamos tres higueras para que el bosque no nos echara de menos.»",
	&"shard_deep": "«Bajé mi trozo a lo más hondo. Las raíces lo aceptaron sin preguntar.»",
	&"shard_alcove": "«Encendimos fuegos para no ver las sombras. Las sombras siguieron ahí, sólo que más lejos.»",
	&"shard_thorns": "«Las espinas no las pusimos nosotros. Crecieron solas, alrededor de la pena.»",
	&"shard_stumps": "«Aquí nos sentábamos en corro a decidir. Aquel día nadie se sentó.»",
	&"shard_ledge": "«Lo dejé con los que ya no miran. A ellos no les devuelve nada.»",
	&"shard_fall": "«El agua lo ha lavado mil veces y sigue reflejando la misma noche.»",
	&"shard_torches": "«Llenamos el templo de savia para que nadie bajara. Tampoco nosotros.»",
	&"shard_blocks": "«Al Rey le dimos una llave y ninguna explicación.»",
	&"shard_light": "«El último trozo lo guardé yo. Si lees esto, alguien ha tenido más valor que los doce.»",
}

## Lo que se oye en la Cámara del Alba con el espejo entero.
const CHAMBER_SCENE := [
	[&"lumo", "El espejo… está entero. Mira: no refleja la sala. Refleja el bosque al amanecer."],
	[&"lumenari", "«Lo rompimos porque no supimos mirar todo lo que enseñaba.»"],
	[&"lumo", "¿Todo lo que enseñaba? Yo sólo veo el amanecer… y, al fondo, algo que todavía no entiendo."],
	[&"noctra", "Recompones lo que ellos rompieron. Es la primera vez que alguien me devuelve algo."],
	[&"lumo", "¿Lo has oído? No… no sonaba enfadada. Guárdalo bien: creo que este espejo recuerda cosas que el bosque olvidó."],
]
## Lo que dice Lumo ante el marco según cuántas hay puestas (sin esquirlas nuevas).
const FRAME_EMPTY := "Un marco de piedra sin espejo… Tiene doce huecos. ¿Las esquirlas rosadas que brillan por el bosque serán sus trozos?"
const FRAME_WAIT := "Hay %d de doce. Las que faltan no brillan a la vista: pregúntale a Sefi, que colecciona coplas sobre ellas."
const FRAME_WHOLE := "El espejo está entero. La bajada de al lado lleva a la Cámara del Alba."


static func riddle(id: StringName) -> String:
	return RIDDLES.get(id, "")


static func echo(id: StringName) -> String:
	return ECHOES.get(id, "")


## Escalones que se alcanzan al pasar de `before` a `after` esquirlas encajadas.
static func tiers_reached(before: int, after: int) -> Array[int]:
	var list: Array[int] = []
	for count: int in TIERS:
		if before < count and after >= count:
			list.append(count)
	return list


## Vida máxima (fracción) que dan los escalones ya ganados.
static func health_bonus(progression: CharacterProgression) -> float:
	var bonus := 0.0
	for count: int in [4, 8]:
		if GemRewards.has_claimed(progression, TIERS[count]):
			bonus += TIER_HEALTH
	return bonus
