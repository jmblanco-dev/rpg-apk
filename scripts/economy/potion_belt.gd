class_name PotionBelt
extends RefCounted
## Pociones de vida y de maná (v0.62.0) y las mejoras de la botica de la Plaza.
##
## La vida y el maná se regeneran despacio y siempre al mismo ritmo. Para recuperar más
## deprisa hay pociones, con un tope de cuántas se llevan. Se compran con oro en la botica,
## junto a la forja de Bram, y no se reponen solas. También se puede descansar en una
## hoguera. La botica vende además mejoras, también con oro: cuánto cura cada poción
## (Potencia), cuántas se llevan (Capacidad) y cuánto hay que esperar entre una y otra
## (Destilado).
##
## Vive dentro del perfil (`profile.supplies`) y lo reescribe en cada cambio:
##   {"potions": {"health": 3, "mana": 2}, "upgrades": {"potency": 1}}
## Una partida anterior (sin `supplies`) empieza con el cinturón lleno.

signal changed

const HEALTH := &"health"
const MANA := &"mana"
const KINDS: Array[StringName] = [HEALTH, MANA]

const POTENCY := &"potency"
const CAPACITY := &"capacity"
const DISTILL := &"distill"
const UPGRADES: Array[StringName] = [POTENCY, CAPACITY, DISTILL]

## Fracción del máximo que devuelve cada poción, por nivel de Potencia.
const HEAL_BY_POTENCY: Array[float] = [0.35, 0.45, 0.55, 0.65]
const MANA_BY_POTENCY: Array[float] = [0.4, 0.5, 0.6, 0.7]
## Pociones de cada tipo que se llevan, por nivel de Capacidad.
const CAPACITY_BY_LEVEL: Array[int] = [3, 4, 5]
## Segundos entre dos pociones del mismo tipo, por nivel de Destilado.
const COOLDOWN_BY_LEVEL: Array[float] = [8.0, 6.0]
## Oro por poción.
const PRICE := 20
## Oro de cada nivel de cada mejora (el índice es el nivel que se compra − 1).
const UPGRADE_PRICES := {
	&"potency": [150, 400, 900],
	&"capacity": [300, 800],
	&"distill": [600],
}
## Nombre, descripción e icono de cada mejora (presentación).
const UPGRADE_INFO := {
	&"potency": ["Potencia", "Cada poción cura y devuelve más.", &"heart"],
	&"capacity": ["Capacidad", "Llevas una poción más de cada tipo.", &"potion"],
	&"distill": ["Destilado", "Se espera menos entre una poción y otra.", &"clock"],
}

var _profile: CharacterProfile
var _counts: Dictionary = {}
var _levels: Dictionary = {}


func _init(profile: CharacterProfile) -> void:
	_profile = profile
	var data := profile.supplies
	var raw_upgrades: Variant = data.get("upgrades", {})
	for id in UPGRADES:
		var value := int((raw_upgrades as Dictionary).get(String(id), 0)) if raw_upgrades is Dictionary else 0
		_levels[id] = clampi(value, 0, max_level(id))
	var raw_potions: Variant = data.get("potions", null)
	for kind in KINDS:
		var amount := capacity()
		if raw_potions is Dictionary:
			amount = int((raw_potions as Dictionary).get(String(kind), 0))
		_counts[kind] = clampi(amount, 0, capacity())
	_store()


# --- Consultas -----------------------------------------------------------------------

func count(kind: StringName) -> int:
	return int(_counts.get(kind, 0))


func capacity() -> int:
	return CAPACITY_BY_LEVEL[level(CAPACITY)]


func missing(kind: StringName) -> int:
	return maxi(0, capacity() - count(kind))


## Fracción del máximo (vida o maná) que devuelve una poción de `kind`.
func potency(kind: StringName) -> float:
	var table := HEAL_BY_POTENCY if kind == HEALTH else MANA_BY_POTENCY
	return table[level(POTENCY)]


func cooldown() -> float:
	return COOLDOWN_BY_LEVEL[level(DISTILL)]


func level(upgrade: StringName) -> int:
	return int(_levels.get(upgrade, 0))


func max_level(upgrade: StringName) -> int:
	return (UPGRADE_PRICES.get(upgrade, []) as Array).size()


func is_maxed(upgrade: StringName) -> bool:
	return level(upgrade) >= max_level(upgrade)


## Oro del siguiente nivel de la mejora; -1 si ya está al máximo.
func upgrade_price(upgrade: StringName) -> int:
	if is_maxed(upgrade):
		return -1
	return int(UPGRADE_PRICES[upgrade][level(upgrade)])


## Oro para llenar el cinturón (de un tipo, o de los dos si `kind` es vacío).
func refill_price(kind: StringName = &"") -> int:
	var total := 0
	for k in KINDS:
		if kind == &"" or kind == k:
			total += missing(k) * PRICE
	return total


# --- Cambios -------------------------------------------------------------------------

## Gasta una poción. false si no quedan.
func consume(kind: StringName) -> bool:
	if count(kind) <= 0:
		return false
	_counts[kind] = count(kind) - 1
	_changed()
	return true


## Compra hasta `amount` pociones de `kind` (sin pasar del tope ni del oro que haya).
## Devuelve cuántas se compraron.
func buy(kind: StringName, amount: int, wallet: Wallet) -> int:
	var affordable := wallet.gold() / PRICE
	var bought := mini(mini(amount, missing(kind)), affordable)
	if bought <= 0:
		return 0
	if not wallet.pay(Wallet.Cost.make(bought * PRICE)):
		return 0
	_counts[kind] = count(kind) + bought
	_changed()
	return bought


## Llena los dos tipos con el oro que haya (primero vida). Devuelve cuántas se compraron.
func refill(wallet: Wallet) -> int:
	var bought := 0
	for kind in KINDS:
		bought += buy(kind, missing(kind), wallet)
	return bought


## Compra el siguiente nivel de la mejora. false si está al máximo o no hay oro.
func upgrade(id: StringName, wallet: Wallet) -> bool:
	var price := upgrade_price(id)
	if price < 0 or not wallet.pay(Wallet.Cost.make(price)):
		return false
	_levels[id] = level(id) + 1
	_changed()
	return true


func to_dict() -> Dictionary:
	var potions := {}
	for kind in KINDS:
		potions[String(kind)] = count(kind)
	var upgrades := {}
	for id in UPGRADES:
		if level(id) > 0:
			upgrades[String(id)] = level(id)
	return {"potions": potions, "upgrades": upgrades}


func _changed() -> void:
	_store()
	changed.emit()


func _store() -> void:
	_profile.supplies = to_dict()
