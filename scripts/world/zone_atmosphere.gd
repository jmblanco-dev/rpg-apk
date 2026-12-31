class_name ZoneAtmosphere
extends RefCounted
## Luz y ambiente de cada lugar: color del sol y de la luz ambiente, ajuste de color
## y una niebla de profundidad suave. Sólo cambia valores del Environment y del sol
## que ya existen en la escena (nada de efectos de pantalla nuevos): coste cero en móvil.
##
## La niebla es por profundidad (FOG_MODE_DEPTH) con la cámara ortográfica: el
## suelo de la parte de arriba de la pantalla está más lejos, así que se tiñe un poco
## y el mapa gana fondo; lo de abajo y el héroe quedan limpios. El fondo toma el color
## de la niebla para que el borde del mapa se funda con él.
##
## Decisiones: la Plaza conserva el aspecto que ya tenía (sólo algo más cálida); el
## bosque y el claro, más frescos y verdosos; el santuario, gris ceniza con el sol bajo.

## Gradación de color propia de cada lugar (v0.70.0, `adjustment_color_correction`): una
## curva por canal que tiñe las sombras (`shade`, en torno al 25 % de brillo) y las luces
## (`light`, en torno al 75 %): sombras frías en todos, luces cálidas en la Plaza y las
## dunas, verdosas en el bosque. `clouds`: cuánto oscurecen las sombras de nubes
## (CloudShadows); 0 = bajo techo, sin nubes.
##
## Profundidad (m) donde empieza y acaba la niebla: la cámara está a 30 m del foco.
const FOG_BEGIN := 30.0
const FOG_END := 44.0

const ZONES := {
	StoryProgress.PLAZA: {
		"sun": Color(1.0, 0.94, 0.84), "sun_energy": 0.72,
		"ambient": Color(0.72, 0.71, 0.84), "ambient_energy": 0.56,
		"contrast": 1.04, "saturation": 1.1, "brightness": 1.0,
		"fog": Color(0.62, 0.78, 0.62), "fog_amount": 0.35,
		"clouds": 0.3, "shade": Vector3(-0.015, -0.005, 0.035), "light": Vector3(0.025, 0.012, -0.02),
	},
	StoryProgress.FOREST: {
		"sun": Color(0.93, 0.96, 0.9), "sun_energy": 0.66,
		"ambient": Color(0.62, 0.72, 0.78), "ambient_energy": 0.58,
		"contrast": 1.05, "saturation": 1.02, "brightness": 0.98,
		"fog": Color(0.5, 0.62, 0.6), "fog_amount": 0.45,
		"clouds": 0.26, "shade": Vector3(-0.02, 0.005, 0.03), "light": Vector3(0.0, 0.02, -0.01),
	},
	StoryProgress.CLEARING: {
		"sun": Color(0.95, 0.95, 0.92), "sun_energy": 0.66,
		"ambient": Color(0.66, 0.7, 0.78), "ambient_energy": 0.58,
		"contrast": 1.05, "saturation": 1.0, "brightness": 0.98,
		"fog": Color(0.56, 0.62, 0.62), "fog_amount": 0.42,
		"clouds": 0.22, "shade": Vector3(-0.015, -0.005, 0.03), "light": Vector3(0.0, 0.0, 0.0),
	},
	## Región 1 · cueva de raíces: oscura y verdosa, con la luz de las setas.
	RegionOne.CAVE: {
		"sun": Color(0.6, 0.66, 0.72), "sun_energy": 0.32,
		"ambient": Color(0.42, 0.5, 0.56), "ambient_energy": 0.62,
		"contrast": 1.08, "saturation": 0.96, "brightness": 0.94,
		"fog": Color(0.12, 0.14, 0.16), "fog_amount": 0.6,
		"clouds": 0.0, "shade": Vector3(-0.02, 0.01, 0.03), "light": Vector3(-0.01, 0.02, 0.0),
	},
	## Región 1 · templo: piedra fría y luz de tragaluz.
	RegionOne.TEMPLE: {
		"sun": Color(0.95, 0.92, 0.82), "sun_energy": 0.5,
		"ambient": Color(0.58, 0.62, 0.6), "ambient_energy": 0.6,
		"contrast": 1.06, "saturation": 0.98, "brightness": 0.97,
		"fog": Color(0.3, 0.33, 0.32), "fog_amount": 0.5,
		"clouds": 0.0, "shade": Vector3(-0.01, -0.005, 0.02), "light": Vector3(0.02, 0.012, -0.01),
	},
	## Región 1 · Hondonada del Draco (v0.82.0): penumbra verdosa bajo las raíces.
	RegionOne.LAIR: {
		"sun": Color(0.85, 0.9, 0.78), "sun_energy": 0.55,
		"ambient": Color(0.55, 0.63, 0.55), "ambient_energy": 0.66,
		"contrast": 1.06, "saturation": 0.98, "brightness": 0.98,
		"fog": Color(0.2, 0.25, 0.2), "fog_amount": 0.4,
		"clouds": 0.0, "shade": Vector3(-0.02, 0.01, 0.02), "light": Vector3(-0.01, 0.02, 0.0),
	},
	## Región 1 · gruta de la cascada (v1.0): roca azulada y luz de agua.
	RegionOne.GROTTO: {
		"sun": Color(0.7, 0.82, 0.95), "sun_energy": 0.4,
		"ambient": Color(0.5, 0.6, 0.72), "ambient_energy": 0.66,
		"contrast": 1.07, "saturation": 1.0, "brightness": 0.96,
		"fog": Color(0.12, 0.16, 0.22), "fog_amount": 0.5,
		"clouds": 0.0, "shade": Vector3(-0.02, 0.0, 0.04), "light": Vector3(-0.01, 0.01, 0.02),
	},
	## Torre de la Marea (v1.4): piedra azulada y luz fría de marea.
	RegionOne.TIDE: {
		"sun": Color(0.82, 0.88, 1.0), "sun_energy": 0.85,
		"ambient": Color(0.6, 0.66, 0.8), "ambient_energy": 1.0,
		"contrast": 1.07, "saturation": 1.0, "brightness": 0.97,
		"fog": Color(0.08, 0.11, 0.2), "fog_amount": 0.5,
		"clouds": 0.0, "shade": Vector3(-0.02, 0.0, 0.05), "light": Vector3(-0.01, 0.01, 0.03),
	},
	## Región 1 · Túmulo de ceniza (v1.2): a oscuras; la luz la ponen la llama y los pebeteros.
	RegionOne.BARROW: {
		"sun": Color(0.6, 0.66, 0.8), "sun_energy": 0.07,
		"ambient": Color(0.34, 0.36, 0.48), "ambient_energy": 0.34,
		"contrast": 1.08, "saturation": 0.96, "brightness": 0.96,
		"fog": Color(0.03, 0.03, 0.05), "fog_amount": 0.6,
		"clouds": 0.0, "shade": Vector3(-0.02, -0.01, 0.03), "light": Vector3(0.03, 0.01, -0.02),
	},
	## Región 1 · Molino hundido (v1.2): piedra mojada, luz fría de agua y faroles cálidos.
	RegionOne.MILL: {
		"sun": Color(0.8, 0.88, 0.98), "sun_energy": 0.55,
		"ambient": Color(0.6, 0.68, 0.76), "ambient_energy": 0.8,
		"contrast": 1.07, "saturation": 1.0, "brightness": 0.97,
		"fog": Color(0.12, 0.16, 0.22), "fog_amount": 0.5,
		"clouds": 0.0, "shade": Vector3(-0.02, 0.0, 0.04), "light": Vector3(0.0, 0.01, 0.01),
	},
	## Región 1 · Cámara del Alba (v1.2): piedra clara y luz de amanecer.
	RegionOne.DAWN: {
		"sun": Color(1.0, 0.86, 0.72), "sun_energy": 0.45,
		"ambient": Color(0.72, 0.6, 0.56), "ambient_energy": 0.7,
		"contrast": 1.06, "saturation": 1.04, "brightness": 0.98,
		"fog": Color(0.24, 0.16, 0.16), "fog_amount": 0.45,
		"clouds": 0.0, "shade": Vector3(0.02, 0.0, 0.02), "light": Vector3(0.02, 0.01, -0.01),
	},
	## Región 2 · Dunas Doradas (fase D): sol bajo y frío, arena apagada y polvo gris.
	WorldRegions.DUNES_LOCATION: {
		"sun": Color(1.0, 0.92, 0.8), "sun_energy": 0.7,
		"ambient": Color(0.74, 0.7, 0.72), "ambient_energy": 0.56,
		"contrast": 1.05, "saturation": 0.98, "brightness": 1.0,
		"fog": Color(0.7, 0.64, 0.58), "fog_amount": 0.45,
		"clouds": 0.34, "shade": Vector3(0.0, -0.015, 0.03), "light": Vector3(0.035, 0.012, -0.03),
	},
}


static func apply(environment: Environment, sun: DirectionalLight3D, zone: String) -> void:
	if environment == null:
		return
	var look: Dictionary = ZONES.get(zone, ZONES[StoryProgress.PLAZA])
	if sun:
		sun.light_color = look["sun"]
		sun.light_energy = look["sun_energy"]
		sun.set_meta(&"rest_energy", look["sun_energy"])
	# Valores de reposo para el pulso de RestoreWave (vuelve a estos, no a lo que lea).
	environment.set_meta(&"rest_saturation", look["saturation"])
	environment.set_meta(&"rest_brightness", look["brightness"])
	environment.ambient_light_color = look["ambient"]
	environment.ambient_light_energy = look["ambient_energy"]
	environment.adjustment_enabled = true
	environment.adjustment_contrast = look["contrast"]
	environment.adjustment_saturation = look["saturation"]
	environment.adjustment_brightness = look["brightness"]
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = look["fog"]
	environment.fog_light_energy = 1.0
	environment.fog_sun_scatter = 0.0
	environment.fog_density = look["fog_amount"]
	environment.fog_depth_begin = FOG_BEGIN
	environment.fog_depth_end = FOG_END
	environment.fog_depth_curve = 1.6
	environment.fog_sky_affect = 1.0
	environment.background_color = look["fog"]
	environment.adjustment_color_correction = grade_texture(look["shade"], look["light"])


## Cuánto oscurecen las nubes en `zone` (0 = sin nubes).
static func clouds_for(zone: String) -> float:
	var look: Dictionary = ZONES.get(zone, ZONES[StoryProgress.PLAZA])
	return look["clouds"]


## Curva por canal: negro y blanco quedan igual; el 25 % se desplaza `shade` y el 75 %
## `light` (en cada canal por separado: así se tiñen las sombras y las luces).
static func grade_texture(shade: Vector3, light: Vector3) -> GradientTexture1D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	gradient.colors = PackedColorArray([
		Color(0, 0, 0),
		Color(0.25 + shade.x, 0.25 + shade.y, 0.25 + shade.z),
		Color(0.75 + light.x, 0.75 + light.y, 0.75 + light.z),
		Color(1, 1, 1),
	])
	var texture := GradientTexture1D.new()
	texture.gradient = gradient
	texture.width = 256
	return texture
