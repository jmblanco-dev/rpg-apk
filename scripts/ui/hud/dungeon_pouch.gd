class_name DungeonPouch
extends Control
## Bolsa del templo (v0.74.0): bajo el panel del héroe, sólo en el templo. Llaves pequeñas
## (con su número), llave grande, mapa y brújula; lo que aún no tienes sale apagado. Lo
## que se acaba de conseguir da un pequeño salto para que se note.

const SIZE := Vector2(250, 50)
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
	state = next.duplicate()
	visible = true
	set_process(not _pop.is_empty())
	queue_redraw()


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
	_batch.flush()
