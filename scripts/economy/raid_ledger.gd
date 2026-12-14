class_name RaidLedger
extends RefCounted
## Incursión: lo que el héroe gana desde que sale de la Plaza (prompt de combate, v0.48).
##
## Al salir de la Plaza se guarda una foto de la cartera (oro y materiales) en las
## marcas de la historia, así que dura entre mapas y al cerrar la app. Lo ganado en la
## incursión es lo que hay ahora por encima de esa foto: botín de enemigos, cofres,
## secretos y recompensas, todo junto.
##
## Al morir se pierde DEATH_LOSS (30 %) de lo ganado, redondeando hacia abajo.
## Nunca equipo ni gemas. Si se reaparece en una hoguera, la incursión sigue (otra
## muerte vuelve a costar un 30 % de lo que quede). Volver a la Plaza la cierra.
## El prólogo no es una incursión (aún no se ha estado en la Plaza): sin penalización.

const FLAG := "raid_start"
const DEATH_LOSS := 0.3


static func is_active(story: StoryProgress) -> bool:
	return story.flag(FLAG, null) is Dictionary


## Empieza una incursión (si no hay una en curso) con la cartera de ahora.
static func begin(story: StoryProgress, wallet: Wallet) -> void:
	if is_active(story):
		return
	var materials := {}
	var held := wallet.materials()
	for id: StringName in held:
		materials[String(id)] = int(held[id])
	story.set_flag(FLAG, {"gold": wallet.gold(), "materials": materials})


static func clear(story: StoryProgress) -> void:
	story.profile.story["flags"].erase(FLAG)


## Lo ganado en la incursión (oro y materiales por encima de la foto inicial).
static func gains(story: StoryProgress, wallet: Wallet) -> Wallet.Cost:
	var start: Variant = story.flag(FLAG, null)
	if not start is Dictionary:
		return Wallet.Cost.new()
	var start_materials: Dictionary = start.get("materials", {})
	var materials := {}
	var held := wallet.materials()
	for id: StringName in held:
		var gained := int(held[id]) - int(start_materials.get(String(id), 0))
		if gained > 0:
			materials[id] = gained
	return Wallet.Cost.make(wallet.gold() - int(start.get("gold", 0)), materials)


## Lo que costaría morir ahora (DEATH_LOSS de lo ganado).
static func death_penalty(story: StoryProgress, wallet: Wallet) -> Wallet.Cost:
	var gained := gains(story, wallet)
	var materials := {}
	for id: StringName in gained.materials:
		materials[id] = floori(int(gained.materials[id]) * DEATH_LOSS)
	return Wallet.Cost.make(floori(gained.gold * DEATH_LOSS), materials)


## Cobra la penalización de muerte y la devuelve (vacía si no hay incursión).
static func apply_death(story: StoryProgress, wallet: Wallet) -> Wallet.Cost:
	var cost := death_penalty(story, wallet)
	wallet.pay(cost)
	return cost


## Texto corto para la pantalla de derrota.
static func describe(cost: Wallet.Cost) -> String:
	var parts: PackedStringArray = []
	if cost.gold > 0:
		parts.append("%d de oro" % cost.gold)
	var count := 0
	for id: StringName in cost.materials:
		count += int(cost.materials[id])
	if count > 0:
		parts.append("%d materiales" % count)
	return ", ".join(parts)
