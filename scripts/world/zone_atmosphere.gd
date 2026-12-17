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

## Profundidad (m) donde empieza y acaba la niebla: la cámara está a 30 m del foco.
const FOG_BEGIN := 30.0
const FOG_END := 44.0

const ZONES := {
	StoryProgress.PLAZA: {
		"sun": Color(1.0, 0.94, 0.84), "sun_energy": 0.72,
		"ambient": Color(0.72, 0.71, 0.84), "ambient_energy": 0.56,
		"contrast": 1.04, "saturation": 1.1, "brightness": 1.0,
		"fog": Color(0.62, 0.78, 0.62), "fog_amount": 0.35,
	},
	StoryProgress.FOREST: {
		"sun": Color(0.93, 0.96, 0.9), "sun_energy": 0.66,
		"ambient": Color(0.62, 0.72, 0.78), "ambient_energy": 0.58,
		"contrast": 1.05, "saturation": 1.02, "brightness": 0.98,
		"fog": Color(0.5, 0.62, 0.6), "fog_amount": 0.45,
	},
	StoryProgress.CLEARING: {
		"sun": Color(0.95, 0.95, 0.92), "sun_energy": 0.66,
		"ambient": Color(0.66, 0.7, 0.78), "ambient_energy": 0.58,
		"contrast": 1.05, "saturation": 1.0, "brightness": 0.98,
		"fog": Color(0.56, 0.62, 0.62), "fog_amount": 0.42,
	},
	## Región 1 · cueva de raíces: oscura y verdosa, con la luz de las setas.
	RegionOne.CAVE: {
		"sun": Color(0.6, 0.66, 0.72), "sun_energy": 0.32,
		"ambient": Color(0.42, 0.5, 0.56), "ambient_energy": 0.62,
		"contrast": 1.08, "saturation": 0.96, "brightness": 0.94,
		"fog": Color(0.12, 0.14, 0.16), "fog_amount": 0.6,
	},
	## Región 1 · templo: piedra fría y luz de tragaluz.
	RegionOne.TEMPLE: {
		"sun": Color(0.95, 0.92, 0.82), "sun_energy": 0.5,
		"ambient": Color(0.58, 0.62, 0.6), "ambient_energy": 0.6,
		"contrast": 1.06, "saturation": 0.98, "brightness": 0.97,
		"fog": Color(0.3, 0.33, 0.32), "fog_amount": 0.5,
	},
	## Región 2 · Dunas Doradas (fase D): sol bajo y frío, arena apagada y polvo gris.
	WorldRegions.DUNES_LOCATION: {
		"sun": Color(1.0, 0.92, 0.8), "sun_energy": 0.7,
		"ambient": Color(0.74, 0.7, 0.72), "ambient_energy": 0.56,
		"contrast": 1.05, "saturation": 0.98, "brightness": 1.0,
		"fog": Color(0.7, 0.64, 0.58), "fog_amount": 0.45,
	},
	StoryProgress.SANCTUARY: {
		"sun": Color(1.0, 0.86, 0.74), "sun_energy": 0.6,
		"ambient": Color(0.68, 0.65, 0.72), "ambient_energy": 0.6,
		"contrast": 1.08, "saturation": 0.94, "brightness": 0.97,
		"fog": Color(0.6, 0.57, 0.6), "fog_amount": 0.5,
	},
}


static func apply(environment: Environment, sun: DirectionalLight3D, zone: String) -> void:
	if environment == null:
		return
	var look: Dictionary = ZONES.get(zone, ZONES[StoryProgress.PLAZA])
	if sun:
		sun.light_color = look["sun"]
		sun.light_energy = look["sun_energy"]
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
