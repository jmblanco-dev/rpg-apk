class_name QuickFusion
extends RefCounted
## Fusión en bloque (Forja de Bram): muchas fusiones de un toque, con las mismas reglas
## y el mismo precio que a mano (GearForge.fuse). Sólo gasta piezas que sobran
## (GearSpares): nunca lo puesto, lo que tiene candado, lo afinado, lo que usa un Set
## guardado ni la mejor copia de un arma, un conjunto o una pasiva.
##
## Dos usos:
##   - plan_spares: funde de tres en tres lo que sobra, por ranura, de Común a Poco
##     común y de ahí a Rara. No hace Épicas: en Épica el modelo decide el conjunto y la
##     pasiva, y eso lo elige el jugador.
##   - plan_raise: sube UNA pieza elegida hasta Épica (o hasta donde llegue el material),
##     fabricando por el camino las piezas intermedias que falten.
## Un plan no cambia nada: `run` lo ejecuta paso a paso. Cada fusión es atómica; si una
## falla, las anteriores quedan hechas y se dice cuántas.

## Una fusión: `base` sube de calidad y se gastan las otras dos.
class Step:
	extends RefCounted
	var base: GearItem
	var partners: Array[GearItem] = []
	## Calidad de las tres antes de fundirse.
	var quality: int = 0
	var gold: int = 0


class Plan:
	extends RefCounted
	var steps: Array[Step] = []
	var gold: int = 0
	## Piezas que desaparecen (dos por fusión).
	var consumed: Array[GearItem] = []
	## Fusiones que se quedan fuera porque no llega el oro (sólo plan_spares).
	var unpaid: int = 0
	## Piezas de la mochila que podrían haber entrado y no se tocan: GearSpares.Keep → nº.
	var kept: Dictionary = {}
	## Sólo plan_raise: la pieza, hasta qué calidad llega y hasta cuál se quería.
	var target: GearItem
	var reach: int = -1
	var goal: int = -1

	func is_empty() -> bool:
		return steps.is_empty()

	## Fusiones de esa ranura que parten de esa calidad.
	func count(slot: int, quality: int) -> int:
		var total := 0
		for step in steps:
			if step.quality == quality and step.base.slot() == slot:
				total += 1
		return total

	## Fusiones que parten de esa calidad (en todas las ranuras).
	func count_at(quality: int) -> int:
		var total := 0
		for step in steps:
			if step.quality == quality:
				total += 1
		return total


class Outcome:
	extends RefCounted
	## Fusiones hechas.
	var done: int = 0
	var gold: int = 0
	## "" si se hizo todo; si no, por qué se paró.
	var problem: String = ""


# --- Fundir lo que sobra ---------------------------------------------------------

## Funde de tres en tres las piezas que sobran por debajo de `up_to` (por defecto Rara:
## gasta Comunes y Poco comunes). Las Poco comunes recién hechas entran en la siguiente
## tanda. Se para donde no llegue el oro.
static func plan_spares(progression: CharacterProgression, up_to: int = WeaponQuality.Grade.RARE) -> Plan:
	var plan := Plan.new()
	var inventory := progression.inventory
	up_to = clampi(up_to, WeaponQuality.Grade.UNCOMMON, mini(WeaponQuality.Grade.RARE, GearForge.quality_cap(progression)))
	plan.goal = up_to
	var ctx := GearSpares.context(inventory)
	# Calidad que tendrá cada pieza según avanza el plan (nada se toca hasta `run`).
	var quality := {}
	var piles := {}
	for item in inventory.bag:
		if item.quality >= up_to or GearForge.is_advanced(item):
			continue
		var reason := GearSpares.keep_reason(item, ctx)
		if reason != GearSpares.Keep.NONE:
			plan.kept[reason] = int(plan.kept.get(reason, 0)) + 1
			continue
		if not piles.has(item.slot()):
			piles[item.slot()] = []
		(piles[item.slot()] as Array).append(item)
		quality[item] = item.quality
	var budget := progression.wallet.gold()
	for grade in range(WeaponQuality.Grade.COMMON, up_to):
		var cost: int = GearForge.FUSION_GOLD[grade]
		for slot in GearSlot.all():
			var pool: Array = piles.get(slot, [])
			var pile: Array[GearItem] = []
			for item: GearItem in pool:
				if quality[item] == grade:
					pile.append(item)
			pile.sort_custom(_base_first)
			while pile.size() >= WeaponQuality.FUSION_COST:
				if cost > budget:
					@warning_ignore("integer_division")
					plan.unpaid += pile.size() / WeaponQuality.FUSION_COST
					break
				var step := Step.new()
				step.base = pile.pop_front()
				for i in WeaponQuality.FUSION_COST - 1:
					step.partners.append(pile.pop_back())
				step.quality = grade
				step.gold = cost
				_add(plan, step)
				budget -= cost
				quality[step.base] = grade + 1
				for partner in step.partners:
					pool.erase(partner)
				# Con base «con nombre» el resultado es una copia mejor de ese modelo: se
				# queda (la que se guardaba pasará a sobrar), no sigue de material.
				if GearSpares.is_named(step.base):
					pool.erase(step.base)
	return plan


## Orden dentro de un montón: delante, las que harán de base (sin nombre y de más
## nivel: el resultado sigue sirviendo de material); detrás, lo primero que se gasta
## (copias repetidas de algo con nombre y lo de menos nivel).
static func _base_first(a: GearItem, b: GearItem) -> bool:
	var a_named := GearSpares.is_named(a)
	var b_named := GearSpares.is_named(b)
	if a_named != b_named:
		return not a_named
	if a.level != b.level:
		return a.level > b.level
	return a.uid < b.uid


# --- Subir una pieza ---------------------------------------------------------------

## Sube `base` hasta `goal` (por defecto Épica; nunca más que el tope de la región) con
## lo que sobra de su ranura. Si faltan piezas de una calidad, las fabrica con tres de
## la anterior. Si no alcanza para `goal`, llega hasta donde pueda (`reach`).
static func plan_raise(progression: CharacterProgression, base: GearItem, goal: int = WeaponQuality.Grade.EPIC) -> Plan:
	var plan := Plan.new()
	plan.target = base
	plan.goal = mini(goal, GearForge.quality_cap(progression))
	var inventory := progression.inventory
	if base == null or not inventory.owns(base) or GearForge.is_advanced(base):
		return plan
	plan.reach = base.quality
	if base.quality >= plan.goal:
		return plan
	var ctx := GearSpares.context(inventory, base)
	# Lo que sobra de su ranura, por calidad y de menor a mayor nivel.
	var supply := {}
	for grade in range(WeaponQuality.Grade.COMMON, plan.goal):
		supply[grade] = [] as Array[GearItem]
	for item in inventory.bag:
		if item == base or item.slot() != base.slot() or item.quality >= plan.goal or GearForge.is_advanced(item):
			continue
		var reason := GearSpares.keep_reason(item, ctx)
		if reason != GearSpares.Keep.NONE:
			plan.kept[reason] = int(plan.kept.get(reason, 0)) + 1
			continue
		(supply[item.quality] as Array).append(item)
	for grade: int in supply:
		(supply[grade] as Array).sort_custom(func(a: GearItem, b: GearItem) -> bool:
			if a.level != b.level:
				return a.level < b.level
			return a.uid < b.uid)
	for reach in range(plan.goal, base.quality, -1):
		var steps := _raise_steps(base, reach, supply)
		if steps.is_empty():
			continue
		for step in steps:
			_add(plan, step)
		plan.reach = reach
		break
	return plan


## Los pasos para dejar `base` en `reach`, o vacío si el material no llega.
static func _raise_steps(base: GearItem, reach: int, supply: Dictionary) -> Array[Step]:
	var steps: Array[Step] = []
	# Cuántas piezas hay que fabricar de cada calidad, mirando de arriba abajo: cada
	# subida pide 2 de su calidad, y cada pieza que falte pide 3 de la calidad anterior.
	var make := {}
	var missing := 0
	for grade in range(reach - 1, WeaponQuality.Grade.COMMON - 1, -1):
		var demand := (WeaponQuality.FUSION_COST - 1 if grade >= base.quality else 0) + missing * WeaponQuality.FUSION_COST
		missing = maxi(0, demand - (supply[grade] as Array).size())
		make[grade] = missing
	if missing > 0:
		return steps
	var pool := {}
	for grade: int in supply:
		pool[grade] = (supply[grade] as Array).duplicate()
	# Primero el material intermedio, de abajo arriba.
	for grade in range(WeaponQuality.Grade.COMMON, reach - 1):
		for i in int(make[grade + 1]):
			var from: Array = pool[grade]
			var step := Step.new()
			step.base = from.pop_front()
			for n in WeaponQuality.FUSION_COST - 1:
				step.partners.append(from.pop_front())
			step.quality = grade
			step.gold = GearForge.FUSION_GOLD[grade]
			steps.append(step)
			(pool[grade + 1] as Array).append(step.base)
	# Después, la pieza elegida, una calidad cada vez.
	for grade in range(base.quality, reach):
		var from: Array = pool[grade]
		var step := Step.new()
		step.base = base
		for n in WeaponQuality.FUSION_COST - 1:
			step.partners.append(from.pop_front())
		step.quality = grade
		step.gold = GearForge.FUSION_GOLD[grade]
		steps.append(step)
	return steps


# --- Ejecutar ------------------------------------------------------------------------

## Hace las fusiones del plan, en orden. Subir una pieza es todo o nada con el oro: si
## no llega para la cadena entera, no empieza.
static func run(progression: CharacterProgression, plan: Plan) -> Outcome:
	var outcome := Outcome.new()
	if plan == null or plan.is_empty():
		outcome.problem = "No hay nada que fundir."
		return outcome
	if plan.target != null and progression.wallet.gold() < plan.gold:
		outcome.problem = GearForge.missing_text(progression.wallet, Wallet.Cost.make(plan.gold))
		return outcome
	for step in plan.steps:
		var problem := GearForge.fuse(progression, step.base, step.partners)
		if not problem.is_empty():
			outcome.problem = problem
			return outcome
		outcome.done += 1
		outcome.gold += step.gold
	return outcome


static func _add(plan: Plan, step: Step) -> void:
	plan.steps.append(step)
	plan.gold += step.gold
	plan.consumed.append_array(step.partners)
