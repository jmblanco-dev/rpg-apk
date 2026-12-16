class_name EnemyTargetPanel
extends Control
## Arriba al centro: nombre y vida del SUBJEFE seleccionado (EnemyData.Rank.ELITE).
## Los enemigos normales sólo llevan su barra sobre la cabeza; los jefes, BossHealthBar.
## Aparece al fijar un objetivo y se desvanece unos segundos después de perderlo.
## Escucha a PlayerCombat (objetivo) y a la vida del enemigo: no calcula nada.

const SIZE := Vector2(420, 62)
const BAR := Rect2(30, 30, 360, 18)
## Segundos visibles tras perder el objetivo.
const LINGER := 2.5
const TRAIL := Color(1.0, 0.9, 0.6)

## El jefe ocupa este sitio: mientras sea true, el panel no se muestra.
var suppressed: bool = false:
	set(value):
		suppressed = value
		_update_visibility()

var enemy: Enemy

var _shown: float = 1.0
var _trail: float = 1.0
var _trail_wait: float = 0.0
var _linger: float = 0.0
var _hit_flash: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = SIZE
	size = SIZE
	modulate.a = 0.0
	visible = false
	set_process(false)


func bind(combat: PlayerCombat) -> void:
	combat.target_changed.connect(set_enemy)
	if combat.target:
		set_enemy(combat.target)


func set_enemy(value: Enemy) -> void:
	if value == enemy:
		return
	if value != null and not value.data.is_important():
		value = null
	if value == null:
		# Se queda un momento mostrando al último.
		_linger = LINGER
		set_process(true)
		return
	_disconnect()
	enemy = value
	enemy.health.health_changed.connect(_on_health_changed)
	enemy.health.damaged.connect(_on_damaged)
	enemy.died.connect(_on_died)
	_shown = enemy.health.get_ratio()
	_trail = _shown
	_linger = 0.0
	_update_visibility()
	set_process(true)


func is_showing() -> bool:
	return visible and enemy != null


func _disconnect() -> void:
	if enemy and is_instance_valid(enemy):
		if enemy.health.health_changed.is_connected(_on_health_changed):
			enemy.health.health_changed.disconnect(_on_health_changed)
			enemy.health.damaged.disconnect(_on_damaged)
			enemy.died.disconnect(_on_died)
	enemy = null


func _on_health_changed(_current: int, _maximum: int) -> void:
	set_process(true)


func _on_damaged(_amount: int, _source: Vector3) -> void:
	_trail_wait = 0.35
	_hit_flash = 1.0
	set_process(true)


func _on_died(_enemy: Enemy) -> void:
	_linger = minf(_linger if _linger > 0.0 else LINGER, 1.2)
	set_process(true)


func _update_visibility() -> void:
	visible = enemy != null and not suppressed


func _process(delta: float) -> void:
	var alive := enemy != null and is_instance_valid(enemy) and enemy.is_alive()
	var ratio := enemy.health.get_ratio() if enemy != null and is_instance_valid(enemy) else 0.0
	_shown = lerpf(_shown, ratio, 1.0 - exp(-16.0 * delta))
	if _trail_wait > 0.0:
		_trail_wait -= delta
	elif _trail > _shown:
		_trail = maxf(_shown, _trail - delta * 0.7)
	_trail = maxf(_trail, _shown)
	_hit_flash = maxf(0.0, _hit_flash - delta * 5.0)
	var fading := _linger > 0.0 or not alive
	if fading:
		_linger = maxf(0.0, _linger - delta)
	var target_alpha := 0.0 if fading and _linger <= 0.0 else 1.0
	modulate.a = move_toward(modulate.a, target_alpha, delta * 5.0)
	queue_redraw()
	if target_alpha == 0.0 and modulate.a <= 0.0:
		_disconnect()
		_update_visibility()
		set_process(false)


## Todo lo de `_draw` va en un solo lote (CanvasBatch): menos llamadas de dibujo.
var _batch := CanvasBatch.new(self)


func _draw() -> void:
	_batch.begin()
	_draw_batched()
	_batch.flush()


func _draw_batched() -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	HudArt.plate(_batch, Rect2(0, 0, SIZE.x, SIZE.y), 18, 0.9, true)
	UiStyle.text(_batch, Vector2(0, 24), enemy.data.display_name, 18, Color(1.0, 0.86, 0.8), HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 6)
	var color := Color(1.0, 0.32, 0.28).lerp(Color.WHITE, _hit_flash * 0.5)
	UiStyle.bar(_batch, BAR, color, _shown, _trail, TRAIL, 3.0)
	var label := "%d / %d" % [enemy.health.current, enemy.health.max_health]
	UiStyle.text(_batch, Vector2(BAR.position.x, BAR.position.y + 15), label, 13, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, BAR.size.x, 5)
