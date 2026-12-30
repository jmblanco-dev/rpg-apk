class_name DungeonPouch
extends Control
## Bolsa del templo (v0.74.0): bajo el panel del héroe, sólo en el templo. Llaves pequeñas
## (con su número), llave grande, mapa y brújula; lo que aún no tienes sale apagado. Lo
## que se acaba de conseguir da un pequeño salto para que se note.

const SIZE := Vector2(292, 50)
## v1.1: color de la savia en el medidor de nivel (tres barras, una por piso).
const SAP := Color(0.45, 0.9, 0.5)
const SLOT := 46.0
const POP := 0.45
const ITEMS: Array[StringName] = [&"key", &"big_key", &"map", &"compass"]
const COLORS := {&"key": Color(1.0, 0.8, 0.35), &"big_key": Color(1.0, 0.62, 0.3), &"map": Color(0.95, 0.88, 0.7), &"compass": Color(0.55, 0.8, 1.0)}

var state := {}
var _pop := {}
var _batch := CanvasBatch.new(self)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = SIZE
	size = SIZE
	set_process(false)


## Lo que lleva el héroe: {"keys": int, "big": bool, "map": bool, "compass": bool}
## (TempleBuilder.map_state). Lo que cambia respecto a lo anterior da un salto.
func set_state(next: Dictionary) -> void:
	if not state.is_empty():
		for item in ITEMS:
			if _value(next, item) > _value(state, item):
				_pop[item] = 0.0
		if sap_level(next) != sap_level(state):
			_pop[&"sap"] = 0.0
	state = next.duplicate()
	visible = true
	set_process(not _pop.is_empty())
	queue_redraw()


## Hasta qué piso llega la savia (0–3).
static func sap_level(from: Dictionary) -> int:
	return int(from.get("sap", TempleSap.FULL))


func has_item(item: StringName) -> bool:
	return _value(state, item) > 0


static func _value(from: Dictionary, item: StringName) -> int:
	match item:
		&"key":
			return int(from.get("keys", 0))
		&"big_key":
			return 1 if from.get("big", false) else 0
		&"map":
			return 1 if from.get("map", false) else 0
		&"compass":
			return 1 if from.get("compass", false) else 0
	return 0


func _process(delta: float) -> void:
	for item in _pop.keys():
		_pop[item] += delta
		if _pop[item] >= POP:
			_pop.erase(item)
	if _pop.is_empty():
		set_process(false)
	queue_redraw()


func _draw() -> void:
	_batch.begin()
	HudArt.plate(_batch, Rect2(Vector2.ZERO, SIZE), 14, 0.92)
	for i in ITEMS.size():
		var item := ITEMS[i]
		var center := Vector2(14.0 + SLOT * 0.5 + i * (SLOT + 10.0), SIZE.y * 0.5)
		var owned := has_item(item)
		var grow := 1.0
		if _pop.has(item):
			grow += sin(clampf(_pop[item] / POP, 0.0, 1.0) * PI) * 0.35
		var color: Color = COLORS[item] if owned else Color(0.42, 0.4, 0.5)
		UiIcons.draw(_batch, item, center + (Vector2(-6, 0) if item == &"key" else Vector2.ZERO), 14.0 * grow, color)
		if item == &"key":
			UiStyle.text(_batch, center + Vector2(4, 9), "%d" % _value(state, item), 20, Color.WHITE if owned else Color(0.6, 0.6, 0.7), HORIZONTAL_ALIGNMENT_LEFT, 30.0, 5)
	# Nivel de la savia: tres barras, la de abajo es el piso 1.
	var level := sap_level(state)
	var grow_sap := 1.0 + (sin(clampf(_pop[&"sap"] / POP, 0.0, 1.0) * PI) * 0.3 if _pop.has(&"sap") else 0.0)
	var origin := Vector2(SIZE.x - 34.0, SIZE.y * 0.5)
	for floor_ in 3:
		var bar := Vector2(20.0, 8.0) * grow_sap
		var at := origin + Vector2(-bar.x * 0.5, (1 - floor_) * 11.0 * grow_sap - bar.y * 0.5)
		_batch.draw_rect(Rect2(at - Vector2(1.5, 1.5), bar + Vector2(3, 3)), UiStyle.INK)
		_batch.draw_rect(Rect2(at, bar), SAP if floor_ < level else Color(0.3, 0.3, 0.36))
	_batch.flush()
