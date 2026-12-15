class_name WeaponFusion
extends RefCounted
## Reglas de fusión de armas.
##
## Regla fundamental: exactamente WeaponQuality.FUSION_COST (3) armas con el
## MISMO variant_id y el MISMO grado producen 1 arma del grado inmediatamente
## superior. La cantidad nunca varía con el grado. La operación es atómica.

enum FusionError {
	OK,
	WRONG_COUNT,          ## No son exactamente 3 armas.
	INVALID_ITEM,         ## Algún elemento es nulo, no es un arma o no tiene datos.
	DUPLICATE_ITEM,       ## La misma instancia aparece más de una vez.
	DIFFERENT_VARIANT,    ## Distinto variant_id (aunque sean de la misma familia).
	DIFFERENT_QUALITY,    ## Distinto grado.
	MAX_QUALITY,          ## Ya son Míticas.
	QUALITY_CAP,          ## El resultado pasaría del tope de la región (GearForge.quality_cap).
	NOT_IN_INVENTORY,     ## Alguna no pertenece al inventario.
	TRANSACTION_FAILED,   ## El inventario rechazó el cambio (no se ha perdido nada).
}


class FusionResult:
	extends RefCounted
	var error: FusionError = FusionError.OK
	var weapon: WeaponInstance = null

	func is_ok() -> bool:
		return error == FusionError.OK


## Comprueba si las armas pueden fusionarse. No modifica nada.
## `cap`: calidad máxima del resultado (GearForge.quality_cap); -1 = sin tope.
static func validate(items: Array, inventory: WeaponInventory = null, cap: int = -1) -> FusionError:
	if items.size() != WeaponQuality.FUSION_COST:
		return FusionError.WRONG_COUNT
	var seen: Array[WeaponInstance] = []
	for item in items:
		var weapon := item as WeaponInstance
		if weapon == null or weapon.data == null or not WeaponQuality.is_valid(weapon.quality):
			return FusionError.INVALID_ITEM
		if seen.has(weapon):
			return FusionError.DUPLICATE_ITEM
		seen.append(weapon)
	var first := seen[0]
	for weapon in seen:
		if weapon.get_variant_id() != first.get_variant_id():
			return FusionError.DIFFERENT_VARIANT
		if weapon.quality != first.quality:
			return FusionError.DIFFERENT_QUALITY
	if WeaponQuality.is_max(first.quality):
		return FusionError.MAX_QUALITY
	if cap >= 0 and first.quality + 1 > cap:
		return FusionError.QUALITY_CAP
	if inventory != null:
		for weapon in seen:
			if not inventory.has(weapon):
				return FusionError.NOT_IN_INVENTORY
	return FusionError.OK


## Fusiona tres armas del inventario. Si devuelve error, el inventario
## queda exactamente como estaba.
static func fuse(inventory: WeaponInventory, items: Array, cap: int = -1) -> FusionResult:
	var result := FusionResult.new()
	result.error = validate(items, inventory, cap)
	if result.error != FusionError.OK:
		return result
	var first := items[0] as WeaponInstance
	var fused := WeaponInstance.create(first.data, WeaponQuality.next_grade(first.quality), _result_level(items))
	if not inventory.apply_transaction(items, [fused]):
		result.error = FusionError.TRANSACTION_FAILED
		return result
	result.weapon = fused
	return result


## Grupos de 3 armas fusionables, útil para la futura interfaz de fusión.
static func find_fusable_groups(inventory: WeaponInventory) -> Array[Array]:
	var buckets := {}
	for weapon in inventory.get_all():
		if weapon.data == null or WeaponQuality.is_max(weapon.quality):
			continue
		var key := "%s|%d" % [weapon.get_variant_id(), weapon.quality]
		if not buckets.has(key):
			buckets[key] = []
		buckets[key].append(weapon)
	var groups: Array[Array] = []
	for key: String in buckets:
		var bucket: Array = buckets[key]
		var index := 0
		while index + WeaponQuality.FUSION_COST <= bucket.size():
			groups.append(bucket.slice(index, index + WeaponQuality.FUSION_COST))
			index += WeaponQuality.FUSION_COST
	return groups


## Decisión de diseño: el arma resultante conserva el nivel más alto de las
## tres, para que el jugador no pierda la inversión en mejoras.
static func _result_level(items: Array) -> int:
	var best := 1
	for item in items:
		best = maxi(best, (item as WeaponInstance).level)
	return best


static func error_message(error: FusionError) -> String:
	match error:
		FusionError.OK: return "Fusión correcta."
		FusionError.WRONG_COUNT: return "Se necesitan exactamente %d armas." % WeaponQuality.FUSION_COST
		FusionError.INVALID_ITEM: return "Hay un arma no válida."
		FusionError.DUPLICATE_ITEM: return "No se puede usar la misma arma dos veces."
		FusionError.DIFFERENT_VARIANT: return "Las armas deben ser exactamente la misma variante."
		FusionError.DIFFERENT_QUALITY: return "Las armas deben tener la misma calidad."
		FusionError.MAX_QUALITY: return "Las armas míticas no pueden fusionarse."
		FusionError.QUALITY_CAP: return "Por ahora no se puede subir más de calidad."
		FusionError.NOT_IN_INVENTORY: return "Alguna arma no está en el inventario."
		FusionError.TRANSACTION_FAILED: return "No se pudo completar la fusión."
	return "Error desconocido."
