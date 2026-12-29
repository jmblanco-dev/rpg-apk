class_name EnemyBarsOverlay
extends Control
## Barras de vida de enemigos proyectadas sobre la pantalla, más una flecha
## sobre el objetivo actual. Sólo se dibujan enemigos heridos o el objetivo,
## para no saturar la pantalla.

var camera: Camera3D
var combat: PlayerCombat
## La barra grande de arriba: el jefe que enseña no repite la suya (v1.0.1).
var boss_bar: BossHealthBar

const WIDTH := 66.0
const HEIGHT := 9.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


## Todo lo de `_draw` va en un solo lote (CanvasBatch): menos llamadas de dibujo.
var _batch := CanvasBatch.new(self)


func _draw() -> void:
	_batch.begin()
	_draw_batched()
	_batch.flush()


func _draw_batched() -> void:
	if camera == null:
		return
	var target: Enemy = combat.target if combat else null
	for node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Enemy
		if enemy == null or not enemy.is_alive():
			continue
		var ratio := enemy.health.get_ratio()
		var is_target := enemy == target
		var status := enemy.status
		var afflicted := status != null and status.any()
		if ratio >= 1.0 and not is_target and not afflicted:
			continue
		var anchor := enemy.global_position + Vector3(0, enemy.get_bar_height(), 0)
		if camera.is_position_behind(anchor):
			continue
		var point := camera.unproject_position(anchor)
		var is_boss := boss_bar != null and boss_bar.visible and boss_bar.boss == enemy
		var rect := Rect2(point.x - WIDTH * 0.5, point.y - HEIGHT, WIDTH, HEIGHT)
		if not is_boss:
			UiStyle.bar(_batch, rect, Color(1.0, 0.3, 0.28) if is_target else Color(1.0, 0.55, 0.3), ratio, -1.0, Color.WHITE, 2.5)
		if afflicted:
			_draw_status(status, Vector2(rect.position.x, rect.end.y + 3.0))
		if is_target:
			var bob := sin(Time.get_ticks_msec() * 0.008) * 3.0
			var tip := Vector2(point.x, rect.position.y - 8.0 + bob)
			var arrow := PackedVector2Array([tip, tip + Vector2(-11, -14), tip + Vector2(11, -14)])
			var outline := PackedVector2Array([tip + Vector2(0, 4), tip + Vector2(-16, -17), tip + Vector2(16, -17)])
			_batch.draw_colored_polygon(outline, UiStyle.INK)
			_batch.draw_colored_polygon(arrow, UiStyle.GOLD)


## Estados de las sendas (v1.0), bajo la barra: un punto del color del estado por carga
## (Quemadura 1, Escarcha hasta 3, Veneno hasta 5, Brecha hasta 3). Congelado: los tres
## puntos de Escarcha llenos en blanco. Se apagan cuando al estado le queda menos de 1 s.
func _draw_status(status: EnemyStatus, origin: Vector2) -> void:
	const PIP := 4.0
	const STEP := 10.0
	var x := origin.x + PIP + 1.0
	var y := origin.y + PIP + 1.0
	for kind: int in EnemyStatus.KINDS:
		var count := status.stacks(kind)
		var color: Color = EnemyStatus.COLORS[kind]
		if kind == EnemyStatus.Kind.CHILL and status.is_frozen():
			count = EnemyStatus.MAX_STACKS[kind]
			color = Color.WHITE
		elif count > 0 and status.time_left(kind) < 1.0:
			color = color.darkened(0.35)
		for i in count:
			_batch.draw_circle(Vector2(x, y), PIP + 1.5, UiStyle.INK)
			_batch.draw_circle(Vector2(x, y), PIP, color)
			x += STEP
		if count > 0:
			x += 4.0
