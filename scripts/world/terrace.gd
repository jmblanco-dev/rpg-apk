class_name Terrace
extends RefCounted
## Un llano elevado (v0.85.0): una loma de tierra, una cornisa de la cueva o la grada del
## templo. Arriba es plano a `height` metros; se sube por escaleras (peldaños que se ven y se
## pisan uno a uno, sin botón de trepar) y se puede bajar por un tobogán de tierra que no se
## sube (Ground, TerraceBuilder).
##
## Las rampas salen de un lado del rectángulo de arriba: `side` dice cuál (SOUTH = +Z, el
## más cercano a la cámara; NORTH = −Z; EAST = +X; WEST = −X), `offset` mueve su centro a lo
## largo de ese lado, `width` es el ancho y `run` lo que avanza hacia fuera.

enum Side { SOUTH, NORTH, EAST, WEST }

## Alto de cada peldaño (más o menos): sale un número entero de peldaños.
const STEP_RISE := 0.26

var rect: Rect2
var height := 1.0
## Alto del suelo sobre el que se levanta (v1.0.2): 0 en el valle; el de la meseta si está
## encima de una. `height` se mide desde aquí.
var base := 0.0
## [{side, offset, width, run, slide}]
var ramps: Array[Dictionary] = []


static func make(top: Rect2, rise: float) -> Terrace:
	var terrace := Terrace.new()
	terrace.rect = top
	terrace.height = rise
	return terrace


func add_stairs(side: int, offset: float, width: float, run: float) -> Terrace:
	ramps.append({"side": side, "offset": offset, "width": width, "run": run, "slide": false})
	return self


func add_slide(side: int, offset: float, width: float, run: float) -> Terrace:
	ramps.append({"side": side, "offset": offset, "width": width, "run": run, "slide": true})
	return self


## v1.0: un hueco en el borde sin rampa (por ahí se sale a un puente: el tronco del
## semillero de la Peña del Alba). No baja: sin escalera ni tobogán y sin pared.
func add_opening(side: int, offset: float, width: float) -> Terrace:
	ramps.append({"side": side, "offset": offset, "width": width, "run": 0.0, "slide": false, "opening": true})
	return self


## v1.0.2: una escala vertical (Ladder). No abre hueco en el borde ni cambia el alto del
## suelo: se sube con el botón de acción y los enemigos no la usan. `rope`: de cuerda,
## recogida arriba hasta que se suelta desde allí (un atajo); `id`, para guardarlo.
func add_ladder(side: int, offset: float, rope: bool = false, id: StringName = &"") -> Terrace:
	ramps.append({"side": side, "offset": offset, "width": 1.0, "run": 0.0, "slide": false, "ladder": true, "rope": rope, "id": id})
	return self


static func is_opening(ramp: Dictionary) -> bool:
	return ramp.get("opening", false)


static func is_ladder(ramp: Dictionary) -> bool:
	return ramp.get("ladder", false)


## ¿Es una rampa de verdad (escalinata o tobogán), con su hueco en el borde y su suelo?
static func is_ramp(ramp: Dictionary) -> bool:
	return not ramp.get("opening", false) and not ramp.get("ladder", false)


## Punto del borde donde va una escala (XZ) y hacia dónde mira (hacia fuera).
func ladder_point(ramp: Dictionary) -> Vector2:
	var offset: float = ramp["offset"]
	match int(ramp["side"]):
		Side.SOUTH:
			return Vector2(rect.get_center().x + offset, rect.end.y)
		Side.NORTH:
			return Vector2(rect.get_center().x + offset, rect.position.y)
		Side.EAST:
			return Vector2(rect.end.x, rect.get_center().y + offset)
	return Vector2(rect.position.x, rect.get_center().y + offset)


func steps() -> int:
	return maxi(2, roundi(height / STEP_RISE))


## Rectángulo que ocupa una rampa en el suelo.
func ramp_rect(ramp: Dictionary) -> Rect2:
	var width: float = ramp["width"]
	var run: float = ramp["run"]
	var offset: float = ramp["offset"]
	match int(ramp["side"]):
		Side.SOUTH:
			return Rect2(rect.get_center().x + offset - width * 0.5, rect.end.y, width, run)
		Side.NORTH:
			return Rect2(rect.get_center().x + offset - width * 0.5, rect.position.y - run, width, run)
		Side.EAST:
			return Rect2(rect.end.x, rect.get_center().y + offset - width * 0.5, run, width)
	return Rect2(rect.position.x - run, rect.get_center().y + offset - width * 0.5, run, width)


## Hacia fuera de la loma por esa rampa (lo que es «bajar»).
static func outward(side: int) -> Vector2:
	match side:
		Side.SOUTH:
			return Vector2(0, 1)
		Side.NORTH:
			return Vector2(0, -1)
		Side.EAST:
			return Vector2(1, 0)
	return Vector2(-1, 0)


## 0 al pie de la rampa, 1 arriba.
func ramp_progress(ramp: Dictionary, point: Vector2) -> float:
	var area := ramp_rect(ramp)
	var run: float = ramp["run"]
	var along: float
	match int(ramp["side"]):
		Side.SOUTH:
			along = area.end.y - point.y
		Side.NORTH:
			along = point.y - area.position.y
		Side.EAST:
			along = area.end.x - point.x
		_:
			along = point.x - area.position.x
	return clampf(along / run, 0.0, 1.0)


## Alto del suelo en `point` (XZ), o -1 si no es de esta loma.
func height_at(point: Vector2) -> float:
	if rect.has_point(point):
		return base + height
	for ramp in ramps:
		if not is_ramp(ramp) or not ramp_rect(ramp).has_point(point):
			continue
		var t := ramp_progress(ramp, point)
		if ramp["slide"]:
			return base + height * t
		# Peldaños: cada uno es un escalón plano (se ve subir uno a uno).
		var count := steps()
		return base + height * ceilf(t * count - 0.001) / count
	return -1.0


## La rampa de tobogán bajo `point`, o {} si no hay.
func slide_at(point: Vector2) -> Dictionary:
	for ramp in ramps:
		if ramp["slide"] and ramp_rect(ramp).has_point(point):
			return ramp
	return {}


## ¿Toca esta loma (arriba o en una rampa), con margen?
func covers(point: Vector2, margin: float = 0.0) -> bool:
	if rect.grow(margin).has_point(point):
		return true
	for ramp in ramps:
		if is_ramp(ramp) and ramp_rect(ramp).grow(margin).has_point(point):
			return true
	return false
