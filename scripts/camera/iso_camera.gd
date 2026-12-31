class_name IsoCamera
extends Camera3D
## Cámara isométrica ortográfica con seguimiento suave, anticipación en la
## dirección de movimiento y sacudida por "trauma".
##
## v0.96.0: se veían sólo unos 6 m por delante (los enemigos aparecían casi encima). Ahora
## ve un poco más de mundo, se adelanta más hacia donde camina el héroe (más hacia arriba y
## abajo de la pantalla, que es lo corto en un móvil apaisado) y en combate se corre hacia
## el objetivo para que quepan los dos.

@export var target: Node3D
@export var pitch_degrees: float = -48.0
@export var yaw_degrees: float = 45.0
@export var distance: float = 30.0
## Altura visible en metros. En pantallas más anchas se ve más mundo en horizontal.
@export var view_height: float = 12.0
@export var follow_sharpness: float = 6.0
@export var look_ahead: float = 2.0
## Multiplica la anticipación cuando se camina hacia arriba o abajo de la pantalla.
@export var vertical_ahead: float = 1.6
## En combate, fracción del camino hacia el objetivo que se corre el encuadre (hasta
## `frame_max` m) si está a menos de `frame_range` m.
@export var frame_share: float = 0.35
@export var frame_max: float = 2.6
@export var frame_range: float = 11.0
## Un jefe alto por encima del héroe en pantalla se salía por arriba, bajo su barra de vida
## (v1.0.1): el encuadre sube esta fracción de su altura, hasta `boss_lift_max` m.
@export var boss_lift: float = 0.6
@export var boss_lift_max: float = 2.0
@export var max_shake_offset: float = 0.35

var _focus: Vector3 = Vector3.ZERO
var _look_ahead_offset: Vector3 = Vector3.ZERO
var _trauma: float = 0.0
## Acercamiento breve (v0.70.0, `punch`): fracción de view_height que se quita, a dónde
## va y cuánto se sostiene (en tiempo real: también durante la cámara lenta).
var _zoom := 0.0
var _zoom_target := 0.0
var _zoom_hold := 0.0
## Vistazo (v1.0.1, `survey`): metros que el encuadre sube por la pantalla y cuánto queda.
const SURVEY_REACH := 4.0
const SURVEY_OPEN := 0.1
var _survey := 0.0
var _survey_hold := 0.0
## Escenas (v1.3, Cutscene): mientras `scene_point` no sea INF, el encuadre va a ese punto
## en vez de seguir al héroe. `scene_zoom` 0.15 = un 15 % más cerca; negativo, se aleja.
var scene_point := Vector3.INF
var scene_zoom := 0.0
var _scene_zoom := 0.0


func _ready() -> void:
	add_to_group(&"game_camera")
	projection = Camera3D.PROJECTION_ORTHOGONAL
	size = view_height
	near = 0.5
	far = 120.0
	rotation_degrees = Vector3(pitch_degrees, yaw_degrees, 0.0)
	if target:
		snap_to_target()


func snap_to_target() -> void:
	_focus = target.global_position
	_place()


## Añade trauma (0..1). La sacudida es proporcional al cuadrado del trauma.
func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


## Acerca la cámara un momento: `amount` 0.1 = un 10 % más cerca, `hold` segundos (reales).
func punch(amount: float, hold: float = 0.35) -> void:
	_zoom_target = maxf(_zoom_target, amount)
	_zoom_hold = maxf(_zoom_hold, hold)


## Desde un mirador: el encuadre se asoma un momento hacia lo lejos y se abre un poco. Se
## corta en cuanto hay un enemigo a la vista del héroe; el jugador no pierde el control.
func survey(hold: float = 1.8) -> void:
	_survey_hold = hold


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.01)
	if _zoom_hold > 0.0:
		_zoom_hold -= real
		if _zoom_hold <= 0.0:
			_zoom_target = 0.0
	if _zoom == _zoom_target and _zoom == 0.0 and _survey == 0.0 and _scene_zoom == 0.0 and scene_zoom == 0.0 and size == view_height:
		return
	# Entra deprisa y sale despacio.
	var sharp := 14.0 if _zoom_target > _zoom else 3.5
	_zoom = lerpf(_zoom, _zoom_target, 1.0 - exp(-sharp * real))
	if absf(_zoom - _zoom_target) < 0.001:
		_zoom = _zoom_target
	_scene_zoom = lerpf(_scene_zoom, scene_zoom, 1.0 - exp(-3.0 * real))
	if absf(_scene_zoom - scene_zoom) < 0.001:
		_scene_zoom = scene_zoom
	size = view_height * (1.0 - _zoom + SURVEY_OPEN * _survey - _scene_zoom)


func _physics_process(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	if scene_point != Vector3.INF:
		_focus = _focus.lerp(scene_point, 1.0 - exp(-3.2 * delta))
		_place()
		_apply_shake(delta)
		return
	var desired_ahead := (ahead_offset() + framing_offset()).limit_length(4.6 if _boss_target() else 3.6)
	_look_ahead_offset = _look_ahead_offset.lerp(desired_ahead, 1.0 - exp(-2.5 * delta))
	_survey_hold = maxf(0.0, _survey_hold - delta)
	if framing_offset() != Vector3.ZERO:
		_survey_hold = 0.0
	_survey = lerpf(_survey, 1.0 if _survey_hold > 0.0 else 0.0, 1.0 - exp(-3.0 * delta))
	if _survey_hold <= 0.0 and _survey < 0.002:
		_survey = 0.0
	var ahead := _look_ahead_offset + screen_up() * SURVEY_REACH * _survey
	_focus = _focus.lerp(target.global_position + ahead, 1.0 - exp(-follow_sharpness * delta))
	_place()
	_apply_shake(delta)


## Adelanto hacia donde camina el objetivo: más si es hacia arriba o abajo de la pantalla.
func ahead_offset() -> Vector3:
	if not target is CharacterBody3D:
		return Vector3.ZERO
	var planar := (target as CharacterBody3D).velocity
	planar.y = 0.0
	var speed := planar.length()
	if speed < 0.05:
		return Vector3.ZERO
	var direction := planar / speed
	var vertical := absf(direction.dot(screen_up()))
	var reach := look_ahead * lerpf(1.0, vertical_ahead, vertical * vertical)
	return direction * reach * minf(speed / 5.0, 1.0)


## En combate: el encuadre se corre hacia el objetivo para que quepan el héroe y él.
func framing_offset() -> Vector3:
	var combat: Variant = target.get("combat") if target else null
	if combat == null or not combat.has_valid_target():
		return Vector3.ZERO
	var foe: Node3D = combat.target
	var to_foe := _where(foe) - _where(target)
	to_foe.y = 0.0
	var distance_to := to_foe.length()
	if distance_to < 0.01 or distance_to > frame_range:
		return Vector3.ZERO
	var offset := to_foe / distance_to * minf(distance_to * frame_share, frame_max)
	var boss := _boss_target()
	if boss:
		var above := clampf(to_foe.dot(screen_up()) / 3.0, 0.0, 1.0)
		offset += screen_up() * minf(boss.data.bar_height * boss_lift, boss_lift_max) * above
	return offset


## El objetivo del héroe si es un jefe; si no, null.
func _boss_target() -> Enemy:
	var combat: Variant = target.get("combat") if target else null
	if combat == null or not combat.has_valid_target():
		return null
	var foe := combat.target as Enemy
	return foe if foe and foe.data and foe.data.rank == EnemyData.Rank.BOSS else null


## "Arriba" de la pantalla, en el suelo (sale del ángulo fijo de la cámara).
func screen_up() -> Vector3:
	var up := -Basis.from_euler(Vector3(deg_to_rad(pitch_degrees), deg_to_rad(yaw_degrees), 0.0)).z
	up.y = 0.0
	return up.normalized()


func _where(node: Node3D) -> Vector3:
	return node.global_position if node.is_inside_tree() else node.position


func _place() -> void:
	global_position = _focus + global_basis.z * distance


func _apply_shake(delta: float) -> void:
	if _trauma <= 0.0:
		h_offset = 0.0
		v_offset = 0.0
		return
	var strength := _trauma * _trauma * max_shake_offset
	h_offset = randf_range(-1.0, 1.0) * strength
	v_offset = randf_range(-1.0, 1.0) * strength
	_trauma = maxf(0.0, _trauma - delta * 2.2)
