class_name ZoneLight
extends Node
## Luz que cambia con el sitio y con el momento.
##
## v0.91.0, luz de cada paraje: el Bosque es un solo mapa con nueve parajes y tenía una
## sola luz (ZoneAtmosphere). Este nodo mira en qué paraje está el héroe y lleva poco a poco
## el color del sol, la luz ambiente, la niebla y la gradación hacia el tono de ese paraje;
## entre parajes vuelve al del Bosque.
##
## v0.92.0, luz del momento (en todas las escenas):
## - **Penumbra**: donde el color no ha vuelto, sombras violáceas, niebla lila y más
##   contraste (pregunta a la arena `penumbra_at(punto)`, si la tiene).
## - **Jefe**: mientras hay un jefe vivo en la barra de jefe, la luz se cierra: menos luz
##   ambiente, niebla oscura, sombras más frías y más contraste.
## - **Victoria**: al caer ese jefe, un golpe de luz dorada que se apaga en unos segundos.
##
## Decisiones: sólo cambia colores, la fuerza de la luz ambiente y el contraste. La
## saturación, el brillo y la fuerza del sol los anima RestoreWave (vuelve a sus valores de
## reposo): no se tocan. Coste: unas asignaciones por fotograma, nada que dibujar; la rampa
## de la gradación se rehace sólo cuando cambia.

## Tono de cada paraje del Bosque: sol, luz ambiente, fuerza de la luz ambiente, niebla
## (también el fondo) y la gradación de color (`shade`/`light`, como en ZoneAtmosphere: es lo
## que más se nota, porque el sombreado toon apenas usa la luz ambiente). Lo que no
## aparece toma el valor del Bosque.
const LOOKS := {
	# La aldea: más cálida, como la Plaza.
	&"village": {"sun": Color(1.0, 0.94, 0.82), "ambient": Color(0.7, 0.7, 0.76), "fog": Color(0.6, 0.66, 0.54),
		"shade": Vector3(-0.015, -0.005, 0.03), "light": Vector3(0.03, 0.015, -0.025)},
	# Bosque marchito: luz de polvo, amarillenta.
	&"withered": {"sun": Color(1.0, 0.93, 0.78), "ambient": Color(0.68, 0.68, 0.66), "fog": Color(0.6, 0.6, 0.48),
		"shade": Vector3(0.0, -0.005, 0.01), "light": Vector3(0.035, 0.02, -0.04)},
	# Cascada gris: fría y azulada por el agua.
	&"waterfall": {"sun": Color(0.86, 0.93, 1.0), "ambient": Color(0.58, 0.7, 0.86), "ambient_energy": 0.62, "fog": Color(0.48, 0.6, 0.72),
		"shade": Vector3(-0.03, 0.0, 0.05), "light": Vector3(-0.02, 0.01, 0.03)},
	# Claro de la higuera: dorado, el sol entra limpio.
	&"fig_glade": {"sun": Color(1.0, 0.95, 0.8), "ambient": Color(0.7, 0.72, 0.7), "fog": Color(0.6, 0.66, 0.5),
		"shade": Vector3(-0.01, 0.0, 0.02), "light": Vector3(0.03, 0.025, -0.03)},
	# Hondonada húmeda: verde de bruma, la luz rebota más.
	&"hollow": {"sun": Color(0.88, 0.97, 0.88), "ambient": Color(0.58, 0.74, 0.68), "ambient_energy": 0.66, "fog": Color(0.52, 0.68, 0.6),
		"shade": Vector3(-0.025, 0.015, 0.02), "light": Vector3(-0.01, 0.025, 0.005)},
	# Cresta de ceniza: gris tibio.
	&"ridge": {"sun": Color(0.96, 0.88, 0.8), "ambient": Color(0.66, 0.64, 0.68), "fog": Color(0.6, 0.55, 0.53),
		"shade": Vector3(0.01, -0.01, 0.02), "light": Vector3(0.02, -0.005, -0.02)},
	# Ciénaga de raíces: verde oscuro y cerrado.
	&"marsh": {"sun": Color(0.8, 0.9, 0.78), "ambient": Color(0.48, 0.64, 0.58), "ambient_energy": 0.54, "fog": Color(0.34, 0.47, 0.4),
		"shade": Vector3(-0.035, 0.01, 0.0), "light": Vector3(-0.025, 0.015, -0.02)},
}

## Momentos (v0.92.0): se mezclan encima del tono del sitio con su peso.
## Penumbra: frío violáceo; la niebla lila funde el fondo con la ceniza.
const GLOOM := {"ambient": Color(0.56, 0.6, 0.72), "fog": Color(0.38, 0.4, 0.5), "contrast": 1.1,
	"shade": Vector3(-0.015, -0.015, 0.045), "light": Vector3(-0.025, -0.01, 0.01)}
## Jefe: la luz se cierra. Mezclado al 100 % sobre cualquier sitio.
## Las luces bajan (todo se ve más oscuro, con un deje rojizo) y las sombras se enfrían.
const BOSS := {"ambient": Color(0.5, 0.5, 0.62), "ambient_energy": 0.42, "fog": Color(0.22, 0.2, 0.28), "contrast": 1.14,
	"shade": Vector3(-0.055, -0.06, -0.01), "light": Vector3(-0.03, -0.075, -0.075)}
## Victoria: luz dorada y abierta.
const VICTORY := {"sun": Color(1.0, 0.92, 0.72), "ambient": Color(0.84, 0.78, 0.62), "ambient_energy": 0.78, "fog": Color(0.74, 0.68, 0.5),
	"contrast": 1.0, "shade": Vector3(0.035, 0.025, -0.01), "light": Vector3(0.1, 0.07, -0.03)}
## Cuánto dura el golpe de luz de la victoria (s).
const VICTORY_TIME := 3.5

## Metros, pasado el borde del paraje, en los que su tono se desvanece.
const EDGE := 8.0
## Lo rápido que se va al tono nuevo (por segundo): unos dos segundos de transición.
const RATE := 1.4
## Cada cuánto, como mucho, se rehace la gradación (s): una rampa de 256 px.
const GRADE_STEP := 0.1
## Al empezar o acabar un jefe, algo más rápido.
const MOOD_RATE := 2.2

var player: Node3D
var environment: Environment
var sun: DirectionalLight3D
## Con parajes (sólo el Bosque).
var places := false
## Arena con `penumbra_at(punto) -> float` (claro y Bosque) o null.
var arena: Node
## Barra de jefe del HUD: un jefe vivo en ella = pelea de jefe.
var boss_bar: BossHealthBar
var _base: Dictionary
## Tono que se ve ahora (se acerca al objetivo cada fotograma).
var _now: Dictionary
## Peso actual de cada momento (0..1).
var _gloom := 0.0
var _boss := 0.0
var _victory := 0.0
var _watched_boss: Enemy
## Gradación: editar el Gradient en su sitio no llega a la pantalla (el Environment no
## vuelve a leer la textura), así que se pone una nueva cuando el cambio se nota, como
## mucho cada GRADE_STEP segundos.
var _grade_wait := 0.0
var _grade_shade := Vector3.INF
var _grade_light := Vector3.INF


static func create(player_: Node3D, environment_: Environment, sun_: DirectionalLight3D, base: Dictionary, places_: bool = true) -> ZoneLight:
	var light := ZoneLight.new()
	light.name = "ZoneLight"
	light.player = player_
	light.environment = environment_
	light.sun = sun_
	light.places = places_
	light._base = {"sun": base["sun"], "ambient": base["ambient"], "ambient_energy": base["ambient_energy"], "fog": base["fog"],
		"contrast": base["contrast"], "shade": base["shade"], "light": base["light"]}
	light._now = light.target_at(player_.global_position if player_ and player_.is_inside_tree() else Vector3.INF)
	return light


func _ready() -> void:
	if arena and arena.has_method(&"penumbra_at") and is_instance_valid(player):
		_gloom = arena.penumbra_at(player.global_position)
		_now = target_at(player.global_position)
	_apply()


func _process(delta: float) -> void:
	if not is_instance_valid(player) or environment == null:
		return
	_grade_wait = maxf(_grade_wait - delta, 0.0)
	_update_moments(delta)
	var target := target_at(player.global_position)
	var rate := MOOD_RATE if _boss > 0.01 and _boss < 0.99 else RATE
	var k := 1.0 - exp(-rate * delta)
	for key: String in _now:
		_now[key] = _mix(_now[key], target[key], k)
	_apply()


## Pesos de los momentos: Penumbra donde está el héroe, jefe vivo y victoria que se apaga.
func _update_moments(delta: float) -> void:
	var gloom := 0.0
	if arena and is_instance_valid(arena) and arena.has_method(&"penumbra_at"):
		gloom = arena.penumbra_at(player.global_position)
	_gloom = move_toward(_gloom, gloom, delta * 0.6)
	var fighting := false
	if boss_bar and boss_bar.visible and boss_bar.boss and is_instance_valid(boss_bar.boss):
		if boss_bar.boss.is_alive():
			fighting = true
			_watched_boss = boss_bar.boss
		elif boss_bar.boss == _watched_boss:
			victory()
	elif _watched_boss:
		# La barra se escondió: si fue porque cayó, victoria; si se fue sin caer (huir,
		# las pruebas lo retiran), nada.
		if is_instance_valid(_watched_boss) and not _watched_boss.is_alive():
			victory()
		elif not is_instance_valid(_watched_boss) or not boss_bar.visible:
			_watched_boss = null
	_boss = move_toward(_boss, 1.0 if fighting else 0.0, delta * 0.8)
	_victory = maxf(_victory - delta / VICTORY_TIME, 0.0)


## Golpe de luz dorada (al caer el jefe).
func victory() -> void:
	_watched_boss = null
	_boss = 0.0
	_victory = 1.0
	# Directo, sin esperar a la transición: es un destello.
	for key: String in _now:
		_now[key] = _mix(_now[key], VICTORY.get(key, _now[key]), 0.7)


## Tono que corresponde a un punto: el del paraje más cercano (mezclado con el del Bosque
## en su borde) y encima los momentos con su peso.
func target_at(point: Vector3) -> Dictionary:
	var result := _base.duplicate()
	if places and point != Vector3.INF:
		var best := &""
		var weight := 0.0
		for id: StringName in LOOKS:
			var entry: Array = RegionOne.ZONES[id]
			var center: Vector3 = entry[1]
			var distance := Vector2(point.x - center.x, point.z - center.z).length()
			var w := 1.0 - smoothstep(float(entry[2]), float(entry[2]) + EDGE, distance)
			if w > weight:
				weight = w
				best = id
		if best != &"":
			result = _blend(result, LOOKS[best], weight)
	result = _blend(result, GLOOM, _gloom)
	result = _blend(result, BOSS, _boss)
	return _blend(result, VICTORY, _victory * _victory)


static func _blend(base: Dictionary, look: Dictionary, weight: float) -> Dictionary:
	if weight <= 0.0:
		return base
	var result := base.duplicate()
	for key: String in result:
		if look.has(key):
			result[key] = _mix(result[key], look[key], weight)
	return result


static func _mix(a: Variant, b: Variant, weight: float) -> Variant:
	if a is Color:
		return (a as Color).lerp(b, weight)
	if a is Vector3:
		return (a as Vector3).lerp(b, weight)
	return lerpf(a, b, weight)


func _apply() -> void:
	if environment == null:
		return
	if sun:
		sun.light_color = _now["sun"]
	environment.ambient_light_color = _now["ambient"]
	environment.ambient_light_energy = _now["ambient_energy"]
	environment.fog_light_color = _now["fog"]
	environment.background_color = _now["fog"]
	environment.adjustment_contrast = _now["contrast"]
	# La rampa de 256 px se rehace al tocar el Gradient: sólo cuando el cambio se nota.
	var shade: Vector3 = _now["shade"]
	var light: Vector3 = _now["light"]
	if _grade_wait <= 0.0 and (shade.distance_to(_grade_shade) > 0.002 or light.distance_to(_grade_light) > 0.002):
		_grade_shade = shade
		_grade_light = light
		_grade_wait = GRADE_STEP
		environment.adjustment_color_correction = ZoneAtmosphere.grade_texture(shade, light)
