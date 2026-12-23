class_name WeeklyBoss
extends RefCounted
## El Draco Guardián de cada región (v0.82.0): un jefe que se puede volver a luchar siempre
## pero sólo da premio una vez por semana. Su premio son las escamas con las que Bram
## asciende y fabrica el arma avanzada de la región (la da el jefe del templo, BossRewards)
## y las piezas de sus conjuntos avanzados (SetRewards).
##
## Historia (docs/STORY.md §9b): los Lumenari criaron un Draco bajo cada cristal; su sueño
## era el cerrojo de la Noche. Cada semana sube la Marea gris y el Draco despierta poseído:
## al calmarlo suelta escamas limpias.
##
## La semana empieza el lunes a las 00:00 (hora del móvil). Se guarda en la historia:
## `weekly_<id>` = semana cobrada, `weekly_<id>_wins` = victorias.

const DRAGONS := {
	WorldRegions.FOREST: {
		"id": &"sylvaryn", "name": "Sylvaryn", "title": "el Draco de Musgo",
		"essence": &"sylvaryn_scale", "after": &"ash_stag", "quest": &"r1_dragon",
	},
}

## Premio de cada semana: escamas, oro y una pieza. Ascender el arma a Legendaria pide 12
## escamas y las seis piezas del conjunto avanzado, 24 (GearForge): con 10 por semana,
## todo en unas cuatro semanas (con 6, que era lo de antes de los conjuntos, eran seis).
const ESSENCE_PER_WEEK := 10
const GOLD_PER_WEEK := 900
## Probabilidad de que la pieza semanal sea Legendaria (si no, Épica).
const LEGENDARY_CHANCE := 0.25
const WEEK := 7 * 24 * 3600
## El 1 de enero de 1970 fue jueves: +3 días para que las semanas empiecen en lunes.
const MONDAY_SHIFT := 3 * 24 * 3600


static func dragon(region: StringName) -> Dictionary:
	return DRAGONS.get(region, {})


static func region_of(dragon_id: StringName) -> StringName:
	for region: StringName in DRAGONS:
		if DRAGONS[region]["id"] == dragon_id:
			return region
	return &""


static func is_dragon(enemy_id: StringName) -> bool:
	return region_of(enemy_id) != &""


## Nombre del material de mejora de una región («Escama de Sylvaryn»).
static func essence_name(region: StringName) -> String:
	var info := dragon(region)
	if info.is_empty():
		return "su material"
	var material := MaterialCatalog.get_default().find(info["essence"])
	return material.display_name if material else String(info["essence"])


## En plural («Escamas de Sylvaryn»): la primera palabra lleva la «s».
static func essence_plural(region: StringName) -> String:
	var name := essence_name(region)
	var space := name.find(" ")
	return name + "s" if space < 0 else name.substr(0, space) + "s" + name.substr(space)


## «1 Escama de Sylvaryn», «6 Escamas de Sylvaryn».
static func essence_count(region: StringName, amount: int) -> String:
	return "%d %s" % [amount, essence_name(region) if amount == 1 else essence_plural(region)]


# --- Tiempo -------------------------------------------------------------------------------

## Ahora en segundos locales (la semana cambia el lunes a medianoche del móvil).
static func local_now() -> int:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0))
	return int(Time.get_unix_time_from_system()) + bias * 60


## Número de semana (lunes a domingo) de un instante en segundos locales.
static func week_of(local_seconds: int) -> int:
	return floori(float(local_seconds + MONDAY_SHIFT) / WEEK)


## Segundos que faltan para el próximo lunes a las 00:00.
static func seconds_to_reset(local_seconds: int) -> int:
	return (week_of(local_seconds) + 1) * WEEK - MONDAY_SHIFT - local_seconds


## «3 d 4 h», «5 h 12 min» o «8 min».
static func countdown_text(seconds: int) -> String:
	var days := seconds / 86400
	var hours := (seconds / 3600) % 24
	var minutes := (seconds / 60) % 60
	if days > 0:
		return "%d d %d h" % [days, hours]
	if hours > 0:
		return "%d h %d min" % [hours, minutes]
	return "%d min" % maxi(1, minutes)


# --- Estado -------------------------------------------------------------------------------

## ¿Se puede luchar contra él? Tras vencer al jefe del templo de su región.
static func is_unlocked(progression: CharacterProgression, region: StringName) -> bool:
	var info := dragon(region)
	return not info.is_empty() and BossRewards.wins(progression, info["after"]) > 0


static func wins(story: StoryProgress, region: StringName) -> int:
	var info := dragon(region)
	return 0 if info.is_empty() else int(story.flag("weekly_%s_wins" % info["id"], 0))


## ¿Queda el premio de esta semana?
static func reward_ready(progression: CharacterProgression, story: StoryProgress, region: StringName, now: int = -1) -> bool:
	if not is_unlocked(progression, region):
		return false
	var info := dragon(region)
	var week := week_of(local_now() if now < 0 else now)
	return int(story.flag("weekly_%s" % info["id"], -1)) != week


## «Disponible» o «Vuelve en 3 d 4 h» (mapa y Codex).
static func status_text(progression: CharacterProgression, story: StoryProgress, region: StringName, now: int = -1) -> String:
	if not is_unlocked(progression, region):
		return "Dormido"
	var at := local_now() if now < 0 else now
	if reward_ready(progression, story, region, at):
		return "Disponible"
	return "Vuelve en %s" % countdown_text(seconds_to_reset(at))


## Registra una victoria. Devuelve el premio de la semana (aún sin dar: lo da quien llama
## con `progression.collect_loot`), o null si ya se cobró esta semana (sólo práctica).
static func claim(progression: CharacterProgression, story: StoryProgress, region: StringName, now: int = -1, rng: RandomNumberGenerator = null) -> LootRoll.Drop:
	var info := dragon(region)
	if info.is_empty() or not is_unlocked(progression, region):
		return null
	var ready := reward_ready(progression, story, region, now)
	story.set_flag("weekly_%s_wins" % info["id"], wins(story, region) + 1)
	if not ready:
		return null
	story.set_flag("weekly_%s" % info["id"], week_of(local_now() if now < 0 else now))
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var drop := LootRoll.Drop.new()
	drop.gold = GOLD_PER_WEEK
	drop.materials[info["essence"]] = ESSENCE_PER_WEEK
	var grade := WeaponQuality.Grade.LEGENDARY if rng.randf() < LEGENDARY_CHANCE else WeaponQuality.Grade.EPIC
	var pool := guardian_pool()
	var item := GearItem.create(pool[rng.randi_range(0, pool.size() - 1)], grade, "", progression.profile.level)
	if item:
		drop.gear.append(item)
	return drop


## Piezas «del guardián» para el premio semanal: armaduras que dan vida o la regeneran
## (las de un Draco que cura el bosque). Si no hubiera, cualquier pieza de botín.
static func guardian_pool() -> Array[StringName]:
	var pool: Array[StringName] = []
	for armor in ArmorCatalog.get_default().items:
		if armor.unique:
			continue
		for modifier in armor.modifiers:
			if modifier.stat in [Stat.MAX_HEALTH, Stat.HEALTH_REGEN, Stat.VITALITY]:
				pool.append(armor.id)
				break
	return pool if not pool.is_empty() else LootRoll.all_gear_ids()
