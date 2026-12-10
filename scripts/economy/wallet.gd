class_name Wallet
extends RefCounted
## Cartera del héroe: oro, gemas y materiales (docs/EQUIPMENT.md §8). Es el único
## punto por el que se gana o se gasta: así una tienda o un pago real futuros
## serían otra capa que llama aquí, sin tocar las reglas.
##
## Vive dentro del perfil (`profile.wallet`) y lo reescribe en cada cambio:
##   {"gold": 120, "gems": 0, "materials": {"slime_gel": 4}}

signal changed

const MAX_AMOUNT := 999_999_999


## Lo que cuesta algo. Vacío = gratis.
class Cost:
	extends RefCounted
	var gold: int = 0
	var gems: int = 0
	## id de material → cantidad
	var materials: Dictionary = {}

	static func make(gold_amount: int, material_amounts: Dictionary = {}, gem_amount: int = 0) -> Cost:
		var cost := Cost.new()
		cost.gold = maxi(0, gold_amount)
		cost.gems = maxi(0, gem_amount)
		for id: Variant in material_amounts:
			if int(material_amounts[id]) > 0:
				cost.materials[StringName(str(id))] = int(material_amounts[id])
		return cost


var _profile: CharacterProfile
var _gold: int = 0
var _gems: int = 0
var _materials: Dictionary = {}


func _init(profile: CharacterProfile) -> void:
	_profile = profile
	var data := profile.wallet
	_gold = clampi(int(data.get("gold", 0)), 0, MAX_AMOUNT)
	_gems = clampi(int(data.get("gems", 0)), 0, MAX_AMOUNT)
	var raw: Variant = data.get("materials", {})
	if raw is Dictionary:
		for id: Variant in raw:
			var amount := clampi(int(raw[id]), 0, MAX_AMOUNT)
			if amount > 0:
				_materials[StringName(str(id))] = amount
	_store()


func gold() -> int:
	return _gold


func gems() -> int:
	return _gems


func material(id: StringName) -> int:
	return int(_materials.get(id, 0))


## id → cantidad de los materiales que se tienen.
func materials() -> Dictionary:
	return _materials.duplicate()


func add_gold(amount: int) -> void:
	if amount > 0:
		_gold = mini(MAX_AMOUNT, _gold + amount)
		_changed()


func add_gems(amount: int) -> void:
	if amount > 0:
		_gems = mini(MAX_AMOUNT, _gems + amount)
		_changed()


func add_material(id: StringName, amount: int) -> void:
	if amount > 0 and id != &"":
		_materials[id] = mini(MAX_AMOUNT, material(id) + amount)
		_changed()


func can_afford(cost: Cost) -> bool:
	if cost == null:
		return true
	if _gold < cost.gold or _gems < cost.gems:
		return false
	for id: StringName in cost.materials:
		if material(id) < int(cost.materials[id]):
			return false
	return true


## Cobra todo o nada. false (sin cambiar nada) si no alcanza.
func pay(cost: Cost) -> bool:
	if not can_afford(cost):
		return false
	if cost == null:
		return true
	_gold -= cost.gold
	_gems -= cost.gems
	for id: StringName in cost.materials:
		var left := material(id) - int(cost.materials[id])
		if left > 0:
			_materials[id] = left
		else:
			_materials.erase(id)
	_changed()
	return true


func to_dict() -> Dictionary:
	var stored := {}
	for id: StringName in _materials:
		stored[String(id)] = _materials[id]
	return {"gold": _gold, "gems": _gems, "materials": stored}


func _changed() -> void:
	_store()
	changed.emit()


func _store() -> void:
	_profile.wallet = to_dict()
