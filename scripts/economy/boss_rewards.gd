class_name BossRewards
extends RefCounted
## Recompensas fijas de los jefes de región (docs/EQUIPMENT.md §6). Aparte de su botín:
## - Primera victoria: el arma avanzada de su región, Épica, del estilo afín a la clase (o
##   del arma que se lleva). Se registra y no se repite.
## v0.82.0: el jefe principal del templo (Ciervo de Ceniza) da el arma del Bosque; las
## escamas para mejorarla salen del Draco semanal de la región (WeeklyBoss), no de repetir
## al jefe (que no vuelve).

## Jefe → región y nombre (el material de mejora de cada región está en WeeklyBoss).
const BOSSES := {
	&"ash_stag": {"region": WorldRegions.FOREST, "name": "Ciervo de Ceniza"},
}


class Reward:
	extends RefCounted
	var first: bool = false
	var weapon: GearItem
	var essence_id: StringName
	var essence: int = 0


static func is_boss(boss_id: StringName) -> bool:
	return BOSSES.has(boss_id)


static func wins(progression: CharacterProgression, boss_id: StringName) -> int:
	return int(progression.profile.boss_kills.get(String(boss_id), 0))


## ¿Se ha vencido a algún jefe de la región? (Bram puede fabricar sus armas.)
static func region_unlocked(progression: CharacterProgression, region: StringName) -> bool:
	for boss_id: StringName in BOSSES:
		if BOSSES[boss_id]["region"] == region and wins(progression, boss_id) > 0:
			return true
	return false


## Armas avanzadas de una región.
static func region_weapons(region: StringName) -> Array[WeaponData]:
	var list: Array[WeaponData] = []
	for weapon in WeaponCatalog.get_default().weapons:
		if weapon.advanced and weapon.region == region:
			list.append(weapon)
	return list


## La que se entrega en la primera victoria (v1.0): del estilo del arma que lleva (es el
## que está usando), si la región tiene avanzada de ese estilo; si no, la afín a su clase.
static func first_weapon(progression: CharacterProgression, region: StringName) -> WeaponData:
	var options := region_weapons(region)
	var worn_item := progression.inventory.get_weapon()
	if worn_item and worn_item.weapon:
		for weapon in options:
			if weapon.style == worn_item.weapon.style:
				return weapon
	var style := HeroOrigin.affinity(progression.profile.get_look())
	for weapon in options:
		if weapon.style == style:
			return weapon
	return options[0] if not options.is_empty() else null


## Registra la victoria y entrega lo que toque (el arma, sólo la primera vez). null si no
## es un jefe de región.
static func claim(progression: CharacterProgression, boss_id: StringName) -> Reward:
	if not is_boss(boss_id):
		return null
	var info: Dictionary = BOSSES[boss_id]
	var count := wins(progression, boss_id) + 1
	progression.profile.boss_kills[String(boss_id)] = count
	var reward := Reward.new()
	if count == 1:
		var data := first_weapon(progression, info["region"])
		if data:
			reward.first = true
			# Al nivel del héroe (v1.0): a nivel 1 el trofeo del jefe era peor que el arma
			# que ya llevaba y ponerlo al día costaba ~1 300 de oro y 54 de hierro.
			reward.weapon = GearItem.create(data.variant_id, WeaponQuality.Grade.EPIC, "", maxi(1, progression.profile.level))
			# Única: entra aunque la mochila esté llena.
			progression.inventory.add(reward.weapon)
	return reward


## Nombre del jefe que da las armas de una región ("" si no hay).
static func boss_name_for(region: StringName) -> String:
	for boss_id: StringName in BOSSES:
		if BOSSES[boss_id]["region"] == region:
			return BOSSES[boss_id]["name"]
	return ""
