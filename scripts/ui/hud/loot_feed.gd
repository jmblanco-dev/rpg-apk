class_name LootFeed
extends Control
## Avisos de objetos recogidos (izquierda, bajo el panel del héroe): icono,
## nombre y cantidad. Se van solos. Un solo nodo dibuja todas las filas (sin
## crear ni destruir nodos); con más de MAX_ROWS se descarta la más antigua.
## Preparado para oro, materiales, armas y equipo: el llamador elige icono y color.

const MAX_ROWS := 4
const ROW_SIZE := Vector2(300, 44)
const ROW_GAP := 8.0
const LIFETIME := 2.8
const SLIDE_TIME := 0.22
const FADE_TIME := 0.4

## Colores por rareza o tipo, para quien no quiera elegir uno.
const GOLD := Color(1.0, 0.8, 0.28)
const MATERIAL := Color(0.5, 0.85, 0.55)
const WEAPON := Color(1.0, 0.55, 0.34)
const EQUIPMENT := Color(0.45, 0.75, 1.0)

## Filas activas: {name, amount, icon, color, age}. La más reciente al final.
var rows: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(ROW_SIZE.x, MAX_ROWS * (ROW_SIZE.y + ROW_GAP))
	size = custom_minimum_size
	set_process(false)


## Avisa de que se ha recogido `amount` de `item_name`. Si la última fila es del
## mismo objeto y aún está visible, suma la cantidad en vez de añadir otra.
func notify(item_name: String, amount: int = 1, icon: StringName = &"burst", color: Color = GOLD) -> void:
	if not rows.is_empty():
		var last: Dictionary = rows[rows.size() - 1]
		if last["name"] == item_name and float(last["age"]) < LIFETIME - FADE_TIME:
			last["amount"] = int(last["amount"]) + amount
			last["age"] = minf(float(last["age"]), SLIDE_TIME)
			queue_redraw()
			return
	rows.append({"name": item_name, "amount": amount, "icon": icon, "color": color, "age": 0.0})
	while rows.size() > MAX_ROWS:
		rows.pop_front()
	set_process(true)


func clear() -> void:
	rows.clear()
	queue_redraw()
	set_process(false)


func _process(delta: float) -> void:
	for row in rows:
		row["age"] = float(row["age"]) + delta
	while not rows.is_empty() and float(rows[0]["age"]) >= LIFETIME:
		rows.pop_front()
	queue_redraw()
	if rows.is_empty():
		set_process(false)


## Todo lo de `_draw` va en un solo lote (CanvasBatch): menos llamadas de dibujo.
var _batch := CanvasBatch.new(self)


func _draw() -> void:
	_batch.begin()
	_draw_batched()
	_batch.flush()


func _draw_batched() -> void:
	for i in rows.size():
		var row := rows[i]
		var age := float(row["age"])
		var slide := clampf(age / SLIDE_TIME, 0.0, 1.0)
		var eased := 1.0 - pow(1.0 - slide, 3.0)
		var alpha := clampf((LIFETIME - age) / FADE_TIME, 0.0, 1.0) * slide
		var y := i * (ROW_SIZE.y + ROW_GAP)
		var rect := Rect2(Vector2(-40.0 * (1.0 - eased), y), ROW_SIZE)
		var color: Color = row["color"]
		HudArt.plate(_batch, rect, 12, alpha)
		_batch.draw_style_box(UiStyle.box(Color(color, 0.85 * alpha), 3), Rect2(rect.position + Vector2(6, 8), Vector2(5, rect.size.y - 16)))
		UiIcons.medallion(_batch, row["icon"], rect.position + Vector2(34, rect.size.y * 0.5), 15.0, Color(color, alpha))
		var room := rect.size.x - 58.0 - 14.0 - 10.0 - UiStyle.text_width("x%d" % int(row["amount"]), 20)
		UiStyle.text_fit(_batch, rect.position + Vector2(58, 29), str(row["name"]), 17, 13, room, Color(1, 1, 1, alpha), 6)
		UiStyle.text(_batch, rect.position + Vector2(0, 30), "x%d" % int(row["amount"]), 20, Color(color.lightened(0.3), alpha), HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - 14, 7)
