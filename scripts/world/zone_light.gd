class_name ZoneLight
extends Node
## Luz de cada paraje del Bosque (v0.91.0). El Bosque es un solo mapa con nueve parajes y
## una sola luz (ZoneAtmosphere): la Cascada se veía igual que la Ciénaga. Este nodo mira
## en qué paraje está el héroe y lleva poco a poco el color del sol, la luz ambiente y la
## niebla hacia el tono de ese paraje; entre parajes vuelve al del Bosque.
##
## Decisiones: sólo cambia colores y la fuerza de la luz ambiente. La saturación, el brillo
## y la fuerza del sol los anima RestoreWave (vuelve a sus valores de reposo): no se tocan.
## Coste: unas pocas asignaciones por fotograma, nada que dibujar.

## Tono de cada paraje: sol, luz ambiente, fuerza de la luz ambiente, niebla (también el
## fondo) y la gradación de color (`shade`/`light`, como en ZoneAtmosphere: es lo que más
## se nota, porque el sombreado toon apenas usa la luz ambiente). Lo que no aparece toma
## el valor del Bosque.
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
## Metros, pasado el borde del paraje, en los que su tono se desvanece.
const EDGE := 8.0
## Lo rápido que se va al tono nuevo (por segundo): unos dos segundos de transición.
const RATE := 1.4

var player: Node3D
var environment: Environment
var sun: DirectionalLight3D
var _base: Dictionary
## Tono que se ve ahora (se acerca al del paraje cada fotograma).
var _sun_color: Color
var _ambient: Color
var _ambient_energy: float
var _fog: Color
var _shade: Vector3
var _light: Vector3
## Gradación que se edita en su sitio (la del Environment): sólo se rehace al cambiar.
var _grade: Gradient
var _grade_shade := Vector3.INF
var _grade_light := Vector3.INF


static func create(player_: Node3D, environment_: Environment, sun_: DirectionalLight3D, base: Dictionary) -> ZoneLight:
	var light := ZoneLight.new()
	light.name = "ZoneLight"
	light.player = player_
	light.environment = environment_
	light.sun = sun_
	light._base = {"sun": base["sun"], "ambient": base["ambient"], "ambient_energy": base["ambient_energy"], "fog": base["fog"],
		"shade": base["shade"], "light": base["light"]}
	var start := light.target_at(player_.global_position if player_ and player_.is_inside_tree() else Vector3.INF)
	light._sun_color = start["sun"]
	light._ambient = start["ambient"]
	light._ambient_energy = start["ambient_energy"]
	light._fog = start["fog"]
	light._shade = start["shade"]
	light._light = start["light"]
	if environment_ and environment_.adjustment_color_correction is GradientTexture1D:
		light._grade = (environment_.adjustment_color_correction as GradientTexture1D).gradient
	return light


func _ready() -> void:
	_apply()


func _process(delta: float) -> void:
	if not is_instance_valid(player) or environment == null:
		return
	var target := target_at(player.global_position)
	var k := 1.0 - exp(-RATE * delta)
	_sun_color = _sun_color.lerp(target["sun"], k)
	_ambient = _ambient.lerp(target["ambient"], k)
	_ambient_energy = lerpf(_ambient_energy, target["ambient_energy"], k)
	_fog = _fog.lerp(target["fog"], k)
	_shade = _shade.lerp(target["shade"], k)
	_light = _light.lerp(target["light"], k)
	_apply()


## Tono que corresponde a un punto: el del paraje más cercano, mezclado con el del
## Bosque en su borde.
func target_at(point: Vector3) -> Dictionary:
	var best := &""
	var weight := 0.0
	if point != Vector3.INF:
		for id: StringName in LOOKS:
			var entry: Array = RegionOne.ZONES[id]
			var center: Vector3 = entry[1]
			var distance := Vector2(point.x - center.x, point.z - center.z).length()
			var w := 1.0 - smoothstep(float(entry[2]), float(entry[2]) + EDGE, distance)
			if w > weight:
				weight = w
				best = id
	var result := _base.duplicate()
	if best == &"":
		return result
	var look: Dictionary = LOOKS[best]
	for key: String in result:
		if look.has(key):
			if key == "ambient_energy":
				result[key] = lerpf(result[key], look[key], weight)
			elif look[key] is Vector3:
				result[key] = (result[key] as Vector3).lerp(look[key], weight)
			else:
				result[key] = (result[key] as Color).lerp(look[key], weight)
	return result


func _apply() -> void:
	if environment == null:
		return
	if sun:
		sun.light_color = _sun_color
	environment.ambient_light_color = _ambient
	environment.ambient_light_energy = _ambient_energy
	environment.fog_light_color = _fog
	environment.background_color = _fog
	# La rampa de 256 px se rehace al tocar el Gradient: sólo cuando el cambio se nota.
	if _grade and (_shade.distance_to(_grade_shade) > 0.001 or _light.distance_to(_grade_light) > 0.001):
		_grade_shade = _shade
		_grade_light = _light
		_grade.set_color(1, Color(0.25 + _shade.x, 0.25 + _shade.y, 0.25 + _shade.z))
		_grade.set_color(2, Color(0.75 + _light.x, 0.75 + _light.y, 0.75 + _light.z))
