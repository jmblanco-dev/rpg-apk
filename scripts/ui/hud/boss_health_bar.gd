class_name BossHealthBar
extends Control
## Barra de jefe (arriba al centro, más grande y ornamentada que la del enemigo
## normal). Todavía no hay jefes: está lista para `show_boss(enemigo, nombre,
## fases)`. Las fases son las fracciones de vida en las que cambia de fase
## (p. ej. [0.66, 0.33]); se marcan sobre la barra.

signal phase_reached(phase: int)

const SIZE := Vector2(640, 96)
const BAR := Rect2(40, 38, 560, 24)
const TRAIL := Color(1.0, 0.9, 0.6)

var boss: Enemy
var title: String = ""
## v0.76.0: el sobrenombre bajo la barra («Señor del lodo gris»).
var epithet: String = ""
var phases: PackedFloat32Array = PackedFloat32Array()
## Fase actual: 0 al empezar, +1 cada vez que la vida cruza una marca.
var phase: int = 0

var _shown: float = 1.0
var _trail: float = 1.0
var _trail_wait: float = 0.0
var _intro: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = SIZE
	size = SIZE
	visible = false
	set_process(false)


func show_boss(enemy: Enemy, boss_name: String = "", phase_marks: PackedFloat32Array = PackedFloat32Array()) -> void:
	hide_boss()
	boss = enemy
	title = boss_name if boss_name != "" else enemy.data.display_name
	epithet = BossPhase.epithet(enemy.data.id)
	# Todo jefe tiene la segunda fase a la mitad (BossPhase): se marca aunque no se pida.
	if phase_marks.is_empty() and enemy.boss_phase:
		phase_marks = PackedFloat32Array([BossPhase.RATIO])
	phases = phase_marks
	phases.sort()
	phases.reverse()
	phase = 0
	_shown = enemy.health.get_ratio()
	_trail = _shown
	_intro = 1.0
	enemy.health.health_changed.connect(_on_health_changed)
	enemy.health.damaged.connect(_on_damaged)
	enemy.died.connect(_on_died)
	_update_phase()
	visible = true
	set_process(true)


func hide_boss() -> void:
	if boss and is_instance_valid(boss) and boss.health.health_changed.is_connected(_on_health_changed):
		boss.health.health_changed.disconnect(_on_health_changed)
		boss.health.damaged.disconnect(_on_damaged)
		boss.died.disconnect(_on_died)
	boss = null
	visible = false
	set_process(false)


func is_active() -> bool:
	return boss != null


func _on_health_changed(_current: int, _maximum: int) -> void:
	_update_phase()
	set_process(true)


func _on_damaged(_amount: int, _source: Vector3) -> void:
	_trail_wait = 0.5
	set_process(true)


func _on_died(_enemy: Enemy) -> void:
	await get_tree().create_timer(1.5).timeout
	hide_boss()


func _update_phase() -> void:
	if boss == null:
		return
	var ratio := boss.health.get_ratio()
	var reached := 0
	for mark in phases:
		if ratio <= mark:
			reached += 1
	if reached > phase:
		phase = reached
		phase_reached.emit(phase)


func _process(delta: float) -> void:
	if boss == null or not is_instance_valid(boss):
		hide_boss()
		return
	_shown = lerpf(_shown, boss.health.get_ratio(), 1.0 - exp(-12.0 * delta))
	if _trail_wait > 0.0:
		_trail_wait -= delta
	elif _trail > _shown:
		_trail = maxf(_shown, _trail - delta * 0.4)
	_trail = maxf(_trail, _shown)
	_intro = maxf(0.0, _intro - delta * 1.5)
	queue_redraw()
	if _intro <= 0.0 and absf(_trail - _shown) < 0.001 and absf(_shown - boss.health.get_ratio()) < 0.001:
		set_process(false)


## Todo lo de `_draw` va en un solo lote (CanvasBatch): menos llamadas de dibujo.
var _batch := CanvasBatch.new(self)


func _draw() -> void:
	_batch.begin()
	_draw_batched()
	_batch.flush()


func _draw_batched() -> void:
	if boss == null:
		return
	var grow := 1.0 - _intro
	var bar := Rect2(BAR.position + Vector2(BAR.size.x * 0.5 * (1.0 - grow), 0), Vector2(BAR.size.x * grow, BAR.size.y))
	HudArt.plate(_batch, Rect2(16, 4, SIZE.x - 32, (SIZE.y - 8) if epithet != "" else 70.0), 20, 0.92)
	# Cuernos dorados a los lados: distinguen al jefe del enemigo normal.
	for side in [-1.0, 1.0]:
		var base := Vector2(SIZE.x * 0.5 + side * (SIZE.x * 0.5 - 18), BAR.get_center().y)
		var horn := PackedVector2Array([base + Vector2(0, -16), base + Vector2(side * 20, -26), base + Vector2(side * 10, 0), base + Vector2(side * 20, 26), base + Vector2(0, 16)])
		var outline := PackedVector2Array()
		for p in horn:
			outline.append(base + (p - base) * 1.25)
		_batch.draw_colored_polygon(outline, UiStyle.INK)
		_batch.draw_colored_polygon(horn, UiStyle.GOLD)
	UiStyle.text(_batch, Vector2(0, 30), title.to_upper(), 22, Color(1.0, 0.84, 0.5), HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 8)
	if bar.size.x > 4.0:
		var enraged := boss and is_instance_valid(boss) and boss.boss_phase and boss.boss_phase.phase >= 2
		UiStyle.bar(_batch, bar, Color(1.0, 0.36, 0.12) if enraged else Color(0.86, 0.18, 0.22), _shown, _trail, TRAIL, 4.0)
	if epithet != "":
		UiStyle.text(_batch, Vector2(0, 84), "· %s ·" % epithet, 15, Color(0.86, 0.8, 0.95), HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 5)
	for i in phases.size():
		var x := BAR.position.x + BAR.size.x * phases[i]
		HudArt.diamond(_batch, Vector2(x, BAR.get_center().y), 6.0, Color(0.4, 0.36, 0.5) if i < phase else UiStyle.GOLD)
