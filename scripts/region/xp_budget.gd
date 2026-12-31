class_name XpBudget
extends RefCounted
## Cuánta experiencia da la región 1 por tramos (v0.54.0), para ajustar el ritmo sin tocar
## la curva (ProgressionConfig.xp_to_next es de docs/PENDING.md: «curva fina de XP»).
##
## Tramos: prólogo (el claro), bosque (todo lo del exterior hasta abrir el templo, con la
## cueva), templo y vuelta con Rama, (v0.59.0) la vuelta con el cántaro: las Raíces hondas,
## y (v0.60.0) las secundarias del final y la Prueba de la Penumbra. En cada tramo cuenta sus misiones, sus jefes, los
## enemigos de la historia y sus campamentos `1 + sweeps` veces (descansar en una fogata
## o morir los hace volver). Los jefes de grupo dan EnemyData.LEADER_XP veces más.
##
## Lo usa el test del ritmo y tools/region/xp_budget.gd (la tabla de docs/REGION1.md).

## Pasadas de más por los campamentos en cada tramo: lo normal jugando es volver a pasar
## por media región después de descansar (0,5 = la mitad de los campamentos otra vez).
const FOREST_SWEEPS := 0.5
const CAVE_SWEEPS := 0.5
const TEMPLE_SWEEPS := 0.5

const NAMES := {&"slime": "dim_slime", &"spore": "dim_spore", &"wolf": "ash_wolf", &"beetle": "armored_beetle", &"shroom": "hop_shroom", &"wraith": "root_wraith", &"sentinel": "ash_sentinel"}
## v0.73.0: el sello de raíces abre el templo: cuenta con él.
const TEMPLE_QUESTS := [&"r1_seal", &"r1_temple", &"r1_heart"]
## v0.60.0: las secundarias nuevas (SideQuests) van en su propio tramo, el último.
const LATE_QUESTS := [&"r1_canal", &"r1_lookouts", &"r1_dusk"]


static func xp_of(id: String) -> int:
	return (load("res://resources/enemies/%s.tres" % id) as EnemyData).xp_reward


## XP de una pasada por los campamentos de esas claves de RegionOne.CAMPS.
static func camps_xp(keys: Array) -> int:
	var total := 0
	for key: String in keys:
		for camp: Dictionary in RegionOne.CAMPS.get(key, []):
			var members: Array = camp["members"]
			for k in members.size():
				var xp := xp_of(NAMES[members[k]])
				if k == 0 and camp.has("leader"):
					xp = roundi(xp * EnemyData.LEADER_XP)
				total += xp
	return total


## [[nombre del tramo, XP del tramo], …] en orden de juego.
static func stages() -> Array:
	var quest_xp := {"prologue": 0, "forest": 0, "temple": 0, "late": 0}
	for quest in QuestCatalog.get_default().quests:
		var id := String(quest.id)
		if id.begins_with("prologue_"):
			quest_xp["prologue"] += quest.reward_xp
		elif quest.id in TEMPLE_QUESTS:
			quest_xp["temple"] += quest.reward_xp
		elif quest.id in LATE_QUESTS:
			quest_xp["late"] += quest.reward_xp
		elif id.begins_with("forest_") or id.begins_with("r1_"):
			quest_xp["forest"] += quest.reward_xp
	var prologue: int = quest_xp["prologue"] + xp_of("gel_guard")
	var clearing := ClearingBuilder.new()
	for camp: Dictionary in clearing.camp_layout():
		for member: StringName in camp["members"]:
			prologue += xp_of(NAMES[member])
	clearing.free()
	var forest: int = quest_xp["forest"] + xp_of("withered_root")
	forest += roundi(camps_xp([RegionOne.FOREST]) * (1 + FOREST_SWEEPS))
	forest += roundi(camps_xp([RegionOne.CAVE]) * (1 + CAVE_SWEEPS))
	# Historia: las alimañas del nido y dos apagados por foco de Penumbra.
	for k in RegionOne.VERMIN_COUNT:
		forest += xp_of(NAMES[RegionDirector.VERMIN_MEMBERS[k % RegionDirector.VERMIN_MEMBERS.size()]])
	forest += RegionOne.CORRUPTION.size() * 2 * xp_of("root_wraith")
	# v0.75.0: los encuentros hechos a mano (RegionEncounters), una vez.
	forest += encounters_xp()
	var temple: int = quest_xp["temple"] + xp_of("slime_king") + xp_of("ash_stag")
	temple += roundi(camps_xp(["temple_1", "temple_2", "temple_3"]) * (1 + TEMPLE_SWEEPS))
	# Salas de reto del templo (v0.55.0): una vez.
	for id: StringName in TempleLayout.CHALLENGES:
		var challenge: Array = TempleLayout.CHALLENGES[id]
		temple += waves_xp(challenge[2], challenge[3] if challenge.size() > 3 else {})
	# v0.59.0, con el cántaro fuera del templo: las Raíces hondas (sus guardianes, una vez
	# y media, y su sala de reto, una vez). Los sitios del bosque sólo dan cofres.
	var sap := roundi(camps_xp([RegionOne.camp_key(RegionOne.CAVE, 1)]) * (1 + CAVE_SWEEPS))
	sap += waves_xp(CaveDepths.WAVES, CaveDepths.LEADERS)
	# v0.60.0: el canal, los miradores y la Prueba de la Penumbra (sus oleadas, una vez).
	var late: int = quest_xp["late"] + dusk_xp()
	# v1.2: el Molino hundido (sus dos campamentos y la sala de la muela, una vez).
	late += camps_xp([RegionOne.MILL]) + pairs_xp(MillPlay.WAVES)
	# v1.2: el Túmulo de ceniza (campamentos, emboscadas y el Centinela con su escolta).
	late += camps_xp([RegionOne.BARROW]) + pairs_xp(BarrowPlay.AMBUSHES.values()) + pairs_xp(BarrowPlay.GUARD)
	# v1.2: los dos santuarios de combate (Shrines), una vez.
	for id: StringName in Shrines.SHRINES:
		late += pairs_xp(Shrines.SHRINES[id].get("waves", []))
	return [["Prólogo", prologue], ["Bosque y cueva", forest], ["Templo y Rama", temple], ["Cántaro y Raíces hondas", sap], ["Secundarias y la Prueba", late]]


## XP de los encuentros hechos a mano del bosque (RegionEncounters: [tipo, jefe]).
static func encounters_xp() -> int:
	var total := 0
	for id: StringName in RegionEncounters.LIST:
		for member: Array in RegionEncounters.LIST[id]["members"]:
			var xp := xp_of(NAMES[member[0]])
			total += roundi(xp * EnemyData.LEADER_XP) if member[1] != "" else xp
	return total


## XP de la Prueba de la Penumbra (SideQuests.DUSK_WAVES: [tipo, jefe]).
static func dusk_xp() -> int:
	return pairs_xp(SideQuests.DUSK_WAVES)


## XP de unas oleadas de pares [tipo, jefe de grupo].
static func pairs_xp(waves: Array) -> int:
	var total := 0
	for wave: Array in waves:
		for member: Array in wave:
			var xp := xp_of(NAMES[member[0]])
			total += roundi(xp * EnemyData.LEADER_XP) if member[1] != "" else xp
	return total


## XP de unas oleadas (la primera de cada oleada con jefe de grupo da más).
static func waves_xp(waves: Array, leaders: Dictionary) -> int:
	var total := 0
	for w in waves.size():
		var wave: Array = waves[w]
		for k in wave.size():
			var xp := xp_of(NAMES[wave[k]])
			total += roundi(xp * EnemyData.LEADER_XP) if k == 0 and leaders.has(w) else xp
	return total


## Nivel (y XP sobrante) con `total` de experiencia desde el nivel 1.
static func level_for(total: int) -> Vector2i:
	var config := load("res://resources/progression/progression_config.tres") as ProgressionConfig
	var level := 1
	while total >= config.xp_to_next(level):
		total -= config.xp_to_next(level)
		level += 1
	return Vector2i(level, total)
