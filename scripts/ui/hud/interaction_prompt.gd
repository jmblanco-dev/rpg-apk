class_name InteractionPrompt
extends Control
## Botón contextual («Abrir cofre», «Hablar»…). Sólo aparece cuando hay un
## Interactable al alcance del jugador; al pulsarlo llama a su `interact()`.
## Como los botones de acción, gestiona su propio toque para funcionar a la vez
## que el joystick. Busca interactuables unas veces por segundo, no en cada frame.

signal activated(target: Interactable)

const SIZE := Vector2(236, 64)
const SCAN_INTERVAL := 0.15

const KIND_ICONS := {
	Interactable.Kind.GENERIC: &"burst",
	Interactable.Kind.CHEST: &"rune",
	Interactable.Kind.DOOR: &"shield",
	Interactable.Kind.TALK: &"heart",
	Interactable.Kind.GATHER: &"agility",
	Interactable.Kind.DUNGEON: &"sword",
	Interactable.Kind.FORGE: &"ore",
}

var target: Interactable

var _player: Player
var _since_scan: float = 0.0
var _touch_index: int = -1
var _pop: float = 0.0
var _press: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = SIZE
	size = SIZE
	visible = false


func bind(player: Player) -> void:
	_player = player


## Interactúa con el objetivo actual (botón táctil o tecla). Devuelve si hubo algo.
func activate() -> bool:
	if target == null or not is_instance_valid(target) or not target.can_interact(_player):
		return false
	_press = 1.0
	var current := target
	current.interact(_player)
	activated.emit(current)
	scan()
	return true


## Vuelve a buscar el interactuable más cercano.
func scan() -> void:
	if _player == null or _player.health.is_dead:
		_set_target(null)
		return
	_set_target(Interactable.find_nearest(_player, get_tree()))


func _set_target(value: Interactable) -> void:
	# Un objetivo liberado se compara igual que null: se comprueba aparte.
	if value == target and (value == null or is_instance_valid(value)) and visible == (value != null):
		return
	target = value
	visible = target != null
	if target:
		_pop = 1.0
	queue_redraw()


func _process(delta: float) -> void:
	_since_scan += delta
	if _since_scan >= SCAN_INTERVAL:
		_since_scan = 0.0
		scan()
	if _pop > 0.0 or _press > 0.0:
		_pop = maxf(0.0, _pop - delta * 4.0)
		_press = maxf(0.0, _press - delta * 5.0)
		queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible or not event is InputEventScreenTouch:
		return
	var touch := make_input_local(event) as InputEventScreenTouch
	if touch.pressed and _touch_index == -1 and Rect2(Vector2.ZERO, SIZE).grow(10.0).has_point(touch.position):
		_touch_index = touch.index
		get_viewport().set_input_as_handled()
		activate()
	elif not touch.pressed and touch.index == _touch_index:
		_touch_index = -1


## Todo lo de `_draw` va en un solo lote (CanvasBatch): menos llamadas de dibujo.
var _batch := CanvasBatch.new(self)


func _draw() -> void:
	_batch.begin()
	_draw_batched()
	_batch.flush()


func _draw_batched() -> void:
	if target == null or not is_instance_valid(target):
		return
	var scale := 1.0 + 0.12 * sin(_pop * PI) - 0.05 * _press
	var rect := Rect2(SIZE * 0.5 * (1.0 - scale), SIZE * scale)
	var radius := int(rect.size.y * 0.5)
	_batch.draw_style_box(UiStyle.box(Color(UiStyle.INK, 0.4), radius), Rect2(rect.position + Vector2(0, 5), rect.size))
	_batch.draw_style_box(UiStyle.box(HudArt.GOLD_DARK, radius, UiStyle.INK, 4), rect)
	_batch.draw_style_box(UiStyle.box(Color(1.0, 0.78, 0.32), radius - 4), Rect2(rect.position + Vector2(4, 4), Vector2(rect.size.x - 8, rect.size.y * 0.55)))
	var icon: StringName = KIND_ICONS.get(target.kind, &"burst")
	UiIcons.medallion(_batch, icon, Vector2(rect.position.x + radius, rect.get_center().y), radius - 10.0, Color(0.36, 0.3, 0.52))
	# Los textos largos («Hablar con la Abuela Rama») se encogen para caber.
	var room := rect.size.x - radius * 2.0
	var font_size := 21
	while font_size > 13 and UiStyle.font().get_string_size(target.prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > room:
		font_size -= 1
	UiStyle.text(_batch, Vector2(rect.position.x + radius * 1.8, rect.get_center().y + 7), target.prompt, font_size, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, room, 7)
