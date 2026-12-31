class_name ObjectiveArrow
extends Control
## Waypoint en pantalla (región 1, prompt 4): una flecha que gira alrededor del héroe
## hacia el objetivo de la misión seguida, con la distancia en metros. Quien la usa le da
## el punto cada fotograma (`target`); Vector3.INF la oculta (sin objetivo, al llegar o
## en interiores: lo decide RegionDirector.objective_point).

const RING := 92.0
const COLOR := Color(1.0, 0.84, 0.36)

var camera: Camera3D
var player: Node3D
var target := Vector3.INF
## En combate (lo pone el HUD).
var quiet := false
var _pulse := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


## Durante una escena (Cutscene) no se dibuja.
var muted := false


func _process(delta: float) -> void:
	_pulse += delta
	# v1.0.1: en combate se desvanece (caía encima del enemigo) y vuelve al calmarse.
	modulate.a = move_toward(modulate.a, 0.0 if quiet or muted else 1.0, delta * 4.0)
	visible = target != Vector3.INF and camera != null and player != null
	queue_redraw()


## Todo lo de `_draw` va en un solo lote (CanvasBatch): menos llamadas de dibujo.
var _batch := CanvasBatch.new(self)


func _draw() -> void:
	_batch.begin()
	_draw_batched()
	_batch.flush()


func _draw_batched() -> void:
	if not visible or not target.is_finite():
		return
	var origin := camera.unproject_position(player.global_position + Vector3(0, 0.9, 0))
	var aim := camera.unproject_position(target)
	var direction := aim - origin
	if direction.length() < 1.0:
		return
	direction = direction.normalized()
	var tip := origin + direction * (RING + sin(_pulse * 4.0) * 5.0)
	var side := Vector2(-direction.y, direction.x)
	var points := PackedVector2Array([tip + direction * 20.0, tip + side * 14.0, tip - direction * 4.0, tip - side * 14.0])
	var shadow := PackedVector2Array()
	for point in points:
		shadow.append(point + Vector2(0, 3))
	_batch.draw_colored_polygon(shadow, Color(UiStyle.INK, 0.45))
	_batch.draw_colored_polygon(points, COLOR)
	_batch.draw_polyline(points + PackedVector2Array([points[0]]), Color(UiStyle.INK, 0.8), 2.5, true)
	var offset := target - player.global_position
	var meters := roundi(Vector2(offset.x, offset.z).length())
	# La distancia va más allá de la punta, nunca entre la flecha y el héroe: el texto es
	# más ancho que alto, así que a los lados se separa más.
	var label := "%d m" % meters
	var half_width := UiStyle.font().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x * 0.5
	var center := tip + direction * (20.0 + 8.0 + absf(direction.x) * half_width + absf(direction.y) * 11.0)
	UiStyle.text(_batch, center + Vector2(-60, 7), label, 20, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 6)
