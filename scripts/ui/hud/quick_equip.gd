class_name QuickEquip
extends Control
## Oferta de equipar al momento (v0.73.0): al recoger una pieza mejor que la que llevas
## (de un cofre o de un botín), entra por la izquierda bajo los avisos de botín con su nombre y un
## botón «Equipar». Fuera de combate se pone sin abrir la ficha; en combate lo dice y la
## oferta sigue hasta que se va sola.

const SIZE := Vector2(330, 74)
const STAY := 8.0
const SLIDE := 0.28

var progression: CharacterProgression
var item: GearItem
var _age := 0.0
var _button: Button
var _batch := CanvasBatch.new(self)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = SIZE
	size = SIZE
	_button = UiStyle.make_button("Equipar", UiStyle.GOLD, Vector2(112, 50), 18)
	_button.name = "Equip"
	_button.position = Vector2(SIZE.x - 122, 12)
	_button.pressed.connect(equip)
	add_child(_button)
	visible = false
	set_process(false)


## ¿Merece la pena ofrecerla? Ranura vacía, más calidad, o igual calidad y más nivel
## (en armas, además, del mismo tipo y con más daño: cambiar de tipo es otra decisión).
static func is_upgrade(candidate: GearItem, current: GearItem) -> bool:
	if candidate == null:
		return false
	if current == null:
		return true
	if candidate.is_weapon():
		return candidate.weapon.style == current.weapon.style and candidate.weapon_damage() > current.weapon_damage()
	return candidate.quality > current.quality or (candidate.quality == current.quality and candidate.level > current.level)


## Ofrece la mejor de las piezas recién recogidas, si alguna mejora lo puesto.
func offer(items: Array[GearItem]) -> void:
	if progression == null:
		return
	var best: GearItem = null
	for candidate in items:
		if not progression.inventory.owns(candidate) or not is_upgrade(candidate, progression.inventory.get_equipped(candidate.slot())):
			continue
		if best == null or candidate.quality > best.quality:
			best = candidate
	if best == null:
		return
	item = best
	_age = 0.0
	visible = true
	_button.disabled = false
	set_process(true)


func equip() -> String:
	if item == null or progression == null:
		return "nada"
	var problem := progression.equip_item(item)
	var hud := get_parent()
	while hud and not hud.has_method("show_toast"):
		hud = hud.get_parent()
	if problem.is_empty():
		Sfx.play(Sfx.UI_TAP)
		if hud:
			hud.call("show_toast", "Equipado: %s" % item.display_name(), item.color(), 1.8)
		_close()
	elif hud:
		hud.call("show_toast", problem, Color(1.0, 0.75, 0.45), 1.8)
	return problem


func _close() -> void:
	item = null
	visible = false
	set_process(false)


func _process(delta: float) -> void:
	_age += delta
	if _age > STAY + SLIDE or item == null or not progression.inventory.owns(item):
		_close()
		return
	queue_redraw()


func _draw() -> void:
	if item == null:
		return
	var enter := clampf(_age / SLIDE, 0.0, 1.0)
	var leave := clampf((_age - STAY) / SLIDE, 0.0, 1.0)
	var shown := (1.0 - pow(1.0 - enter, 3.0)) * (1.0 - leave * leave)
	var shift := -(1.0 - shown) * (SIZE.x + 24.0)
	_button.position.x = SIZE.x - 122 + shift
	_batch.begin()
	var rect := Rect2(Vector2(shift, 0), SIZE)
	HudArt.plate(_batch, rect, 14, 1.0)
	var color := item.color()
	_batch.draw_rect(Rect2(rect.position + Vector2(8, 10), Vector2(5, SIZE.y - 20)), color)
	HudArt.diamond(_batch, rect.position + Vector2(10.5, SIZE.y * 0.5), 6.0, color.lightened(0.3))
	UiStyle.text(_batch, rect.position + Vector2(24, 24), "▲ MEJOR QUE LO TUYO", 14, Color(0.55, 1.0, 0.5), HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 160, 4)
	UiStyle.text(_batch, rect.position + Vector2(24, 52), item.display_name(), 19, color.lightened(0.25), HORIZONTAL_ALIGNMENT_LEFT, SIZE.x - 160, 5)
	# La barra de tiempo que le queda.
	var left := 1.0 - clampf(_age / STAY, 0.0, 1.0)
	_batch.draw_rect(Rect2(rect.position + Vector2(20, SIZE.y - 9), Vector2((SIZE.x - 40) * left, 3)), Color(color, 0.7))
	_batch.flush()
