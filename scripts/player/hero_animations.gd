class_name HeroAnimations
extends RefCounted
## Genera por código la biblioteca de animaciones del héroe (AnimationLibrary)
## sobre la jerarquía articulada de KnightModel. Cada arma tiene su propia
## biblioteca porque su pose de reposo, sus golpes y sus habilidades cambian.
##
## Convención de rotaciones (radianes, el modelo mira a +Z):
##   x negativo en hombro/cadera → la extremidad va hacia delante.
##   x negativo en codo → dobla el antebrazo hacia delante; x positivo en rodilla → dobla hacia atrás.
##   y en Chest → giro del torso sobre las piernas (positivo = hacia la izquierda del héroe).
##
## Clips que genera (nombres fijos: los usa PlayerAnimator y el AnimationTree):
##   idle, run_fwd, run_back, run_left, run_right   (bucles de locomoción)
##   attack_a, attack_b, finisher                    (normalizados a 1 s; el impacto cae en `contact`)
##   skill_secondary, skill_main, roll, hurt         (en segundos reales)
##   death                                           (se queda en la última pose)
##   RESET                                           (pose de reposo del arma)

const BODY_Y := KnightModel.CENTER_Y

## Nombre corto → ruta de la pista (relativa al KnightModel) y propiedad.
const TRACKS := {
	"body_pos": "Rig/Body:position",
	"body": "Rig/Body:rotation",
	"chest": "Rig/Body/Chest:rotation",
	"head": "Rig/Body/Chest/Head:rotation",
	"cape": "Rig/Body/Chest/Cape:rotation",
	"arm_r": "Rig/Body/Chest/ArmR:rotation",
	"elbow_r": "Rig/Body/Chest/ArmR/ElbowR:rotation",
	"arm_l": "Rig/Body/Chest/ArmL:rotation",
	"elbow_l": "Rig/Body/Chest/ArmL/ElbowL:rotation",
	"leg_l": "Rig/Body/LegL:rotation",
	"knee_l": "Rig/Body/LegL/KneeL:rotation",
	"leg_r": "Rig/Body/LegR:rotation",
	"knee_r": "Rig/Body/LegR/KneeR:rotation",
}
## Pistas del tren superior: las que sustituye un ataque mientras las piernas siguen corriendo.
const UPPER_BODY := ["chest", "head", "cape", "arm_r", "elbow_r", "arm_l", "elbow_l"]

## Curvas de salida de cada fotograma clave (exponente de ease() de Godot).
const LINEAR := 1.0
const OUT := 0.45
const SNAP := 0.2
const IN := 2.4
const IN_OUT := -1.8

## Pose de reposo de los brazos por estilo: [hombro D, codo D, hombro I, codo I].
const REST_ARMS := {
	WeaponData.Style.SWORD_SHIELD: [Vector3(-0.5, 0.0, 0.12), Vector3(-0.3, 0, 0), Vector3(-0.25, 0.0, -0.12), Vector3(-0.55, 0, 0)],
	WeaponData.Style.GREATSWORD: [Vector3(-0.75, 0.1, 0.12), Vector3(-0.45, 0, 0), Vector3(-0.85, -0.35, -0.3), Vector3(-0.5, 0, 0)],
	WeaponData.Style.DAGGERS: [Vector3(-0.75, 0.0, 0.18), Vector3(-0.5, 0, 0), Vector3(-0.75, 0.0, -0.18), Vector3(-0.5, 0, 0)],
	WeaponData.Style.STAFF: [Vector3(-0.3, 0.0, 0.12), Vector3(-0.55, 0, 0), Vector3(-0.25, 0.0, -0.12), Vector3(-0.3, 0, 0)],
}


static func rest_pose(style: WeaponData.Style) -> Dictionary:
	var arms: Array = REST_ARMS.get(style, REST_ARMS[WeaponData.Style.SWORD_SHIELD])
	var pose := {}
	for key: String in TRACKS:
		pose[key] = Vector3.ZERO
	pose["body_pos"] = Vector3(0, BODY_Y, 0)
	pose["cape"] = Vector3(0.1, 0, 0)
	pose["arm_r"] = arms[0]
	pose["elbow_r"] = arms[1]
	pose["arm_l"] = arms[2]
	pose["elbow_l"] = arms[3]
	return pose


## Rutas (NodePath con propiedad) del tren superior, para el filtro del AnimationTree.
static func upper_body_paths() -> Array[NodePath]:
	var paths: Array[NodePath] = []
	for key: String in UPPER_BODY:
		paths.append(NodePath(TRACKS[key]))
	return paths


## Biblioteca completa para un arma. `contact`: fracción del clip de ataque en
## la que el combate aplica el daño (impact_point / swing_portion).
static func build_library(data: WeaponData, roll_time: float, contact: float) -> AnimationLibrary:
	var style := data.style if data else WeaponData.Style.SWORD_SHIELD
	var rest := rest_pose(style)
	var library := AnimationLibrary.new()
	library.add_animation(&"RESET", Clip.new(rest, 0.001).key(0.0).anim)
	library.add_animation(&"idle", _idle(rest))
	library.add_animation(&"run_fwd", _run(rest, 1.0))
	library.add_animation(&"run_back", _run(rest, -1.0))
	library.add_animation(&"run_left", _strafe(rest, 1.0))
	library.add_animation(&"run_right", _strafe(rest, -1.0))
	_add_attacks(library, rest, style, data.finisher.motion if data and data.finisher else AttackPattern.Motion.SWING, contact)
	library.add_animation(&"skill_secondary", _skill(rest, data.skill if data else null))
	library.add_animation(&"skill_main", _skill(rest, data.ultimate if data else null))
	library.add_animation(&"roll", _roll(rest, roll_time))
	library.add_animation(&"hurt", _hurt(rest))
	library.add_animation(&"death", _death(rest))
	return library


## Clips de ataque que mueven también las piernas o el cuerpo (no se filtran).
static func is_full_body_finisher(data: WeaponData) -> bool:
	return data != null and data.finisher != null and data.finisher.motion == AttackPattern.Motion.SPIN


# --- Constructor de clips -------------------------------------------------------------

## Cada fotograma clave parte de la pose anterior y cambia sólo lo indicado;
## así todas las pistas tienen clave en todos los instantes (mezclas limpias).
class Clip:
	var anim := Animation.new()
	var pose: Dictionary
	var rest: Dictionary
	var _index := {}

	func _init(rest_: Dictionary, length: float, loop: bool = false, smooth: bool = false) -> void:
		rest = rest_
		pose = rest_.duplicate()
		anim.length = length
		anim.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
		for key: String in TRACKS:
			var track := anim.add_track(Animation.TYPE_VALUE)
			anim.track_set_path(track, NodePath(TRACKS[key]))
			anim.track_set_interpolation_type(track, Animation.INTERPOLATION_CUBIC if smooth else Animation.INTERPOLATION_LINEAR)
			anim.value_track_set_update_mode(track, Animation.UPDATE_CONTINUOUS)
			_index[key] = track

	## Fotograma en `t` con los cambios absolutos de `changes`; `ease_out` es la
	## curva del tramo que empieza aquí.
	func key(t: float, changes: Dictionary = {}, ease_out: float = LINEAR) -> Clip:
		for k: String in changes:
			pose[k] = changes[k]
		for k: String in TRACKS:
			anim.track_insert_key(_index[k], t, pose[k], ease_out)
		return self

	## Vuelve a la pose de reposo en `t`.
	func settle(t: float, ease_out: float = LINEAR) -> Clip:
		pose = rest.duplicate()
		return key(t, {}, ease_out)

	## Reposo + desplazamiento (para brazos que se balancean sobre su pose base).
	func r(k: String, offset: Vector3) -> Vector3:
		return (rest[k] as Vector3) + offset


static func _y(offset: float) -> Vector3:
	return Vector3(0, BODY_Y + offset, 0)


# --- Locomoción -------------------------------------------------------------------------

static func _idle(rest: Dictionary) -> Animation:
	var c := Clip.new(rest, 2.4, true, true)
	c.key(0.0)
	c.key(1.2, {
		"body_pos": _y(-0.018), "chest": Vector3(0.05, 0.03, 0), "head": Vector3(0.04, -0.05, 0),
		"cape": Vector3(0.16, 0, 0.02), "knee_l": Vector3(0.12, 0, 0), "knee_r": Vector3(0.12, 0, 0),
		"leg_l": Vector3(-0.06, 0, 0), "leg_r": Vector3(-0.06, 0, 0),
		"arm_r": c.r("arm_r", Vector3(-0.04, 0, 0.04)), "arm_l": c.r("arm_l", Vector3(-0.04, 0, -0.04)),
	})
	c.settle(2.4)
	return c.anim


## Carrera hacia delante (`dir` 1) o hacia atrás (-1). Ciclo de 0,62 s:
## contacto → paso (cuerpo arriba) → contacto contrario → paso.
static func _run(rest: Dictionary, dir: float) -> Animation:
	var length := 0.62
	var c := Clip.new(rest, length, true, true)
	var lean := 0.17 if dir > 0.0 else -0.1
	var stride := 0.85 if dir > 0.0 else 0.6
	for i in 5:
		var side := 1.0 if i % 2 == 0 else -1.0
		var t := length * i / 4.0
		if i % 2 == 0:
			var s := 1.0 if i % 4 == 0 else -1.0
			# Contacto: una pierna delante casi recta, la otra atrás con la rodilla doblada.
			c.key(t, {
				"body_pos": _y(-0.02), "body": Vector3(lean, 0, 0),
				"leg_l": Vector3(-stride * s * dir, 0, 0), "knee_l": Vector3(0.15 if s * dir > 0 else 0.95, 0, 0),
				"leg_r": Vector3(stride * s * dir, 0, 0), "knee_r": Vector3(0.95 if s * dir > 0 else 0.15, 0, 0),
				"chest": Vector3(0.04, -0.2 * s * dir, 0), "head": Vector3(-0.06, 0.15 * s * dir, 0),
				"arm_r": c.r("arm_r", Vector3(-0.55 * s, 0, 0)), "arm_l": c.r("arm_l", Vector3(0.5 * s, 0, 0)),
				"elbow_r": c.r("elbow_r", Vector3(-0.35, 0, 0)), "elbow_l": c.r("elbow_l", Vector3(-0.35, 0, 0)),
				"cape": Vector3(0.55 if dir > 0 else 0.2, 0, 0.06 * s),
			})
		else:
			# Paso: el cuerpo en lo alto y la pierna que avanza pasa recogida por debajo.
			var lifted := "knee_r" if (i == 1) == (dir > 0) else "knee_l"
			var planted := "knee_l" if lifted == "knee_r" else "knee_r"
			c.key(t, {
				"body_pos": _y(0.07), "leg_l": Vector3(0, 0, 0), "leg_r": Vector3(0, 0, 0),
				lifted: Vector3(1.2, 0, 0), planted: Vector3(0.1, 0, 0),
				"chest": Vector3(0.06, 0, 0), "head": Vector3(-0.04, 0, 0),
				"arm_r": c.r("arm_r", Vector3.ZERO), "arm_l": c.r("arm_l", Vector3.ZERO),
				"cape": Vector3(0.7 if dir > 0 else 0.25, 0, 0),
			})
	return c.anim


## Paso lateral hacia +X del modelo (`dir` 1, izquierda del héroe) o -X (-1).
static func _strafe(rest: Dictionary, dir: float) -> Animation:
	var length := 0.62
	var c := Clip.new(rest, length, true, true)
	for i in 5:
		var t := length * i / 4.0
		if i % 2 == 0:
			var open := i % 4 == 0
			# Piernas abiertas (paso largo) o juntas cruzando.
			var spread := 0.42 if open else -0.12
			c.key(t, {
				"body_pos": _y(-0.03), "body": Vector3(0.05, 0, -0.08 * dir),
				"leg_l": Vector3(-0.1, 0, spread), "leg_r": Vector3(-0.1, 0, -spread),
				"knee_l": Vector3(0.25, 0, 0), "knee_r": Vector3(0.25, 0, 0),
				"chest": Vector3(0.03, 0.12 * dir, 0.05 * dir), "cape": Vector3(0.3, 0, 0.25 * dir),
				"arm_r": c.r("arm_r", Vector3(0, 0, -0.15)), "arm_l": c.r("arm_l", Vector3(0, 0, 0.15)),
			})
		else:
			var lead := "knee_l" if dir > 0 else "knee_r"
			c.key(t, {
				"body_pos": _y(0.06), "leg_l": Vector3(-0.15, 0, 0.12 * dir), "leg_r": Vector3(-0.15, 0, 0.12 * dir),
				lead: Vector3(0.9, 0, 0), ("knee_r" if lead == "knee_l" else "knee_l"): Vector3(0.15, 0, 0),
				"arm_r": c.r("arm_r", Vector3.ZERO), "arm_l": c.r("arm_l", Vector3.ZERO),
			})
	return c.anim


# --- Ataques básicos ----------------------------------------------------------------------

## Golpe con anticipación → impacto exacto en `contact` → inercia → reposo.
## Normalizado a 1 s (PlayerAnimator lo acelera a la duración real del golpe).
static func _strike(rest: Dictionary, contact: float, windup: Dictionary, impact: Dictionary, follow: Dictionary) -> Animation:
	var c := Clip.new(rest, 1.0)
	c.key(0.0, {}, OUT)
	c.key(contact * 0.62, windup, LINEAR)
	# Mantiene la carga un instante y suelta acelerando: se lee el peso del arma.
	var coil := {}
	for k: String in windup:
		coil[k] = (windup[k] as Vector3) * 1.06
	c.key(contact * 0.86, coil, IN)
	c.key(contact, impact, SNAP)
	c.key(minf(contact + 0.16, 0.9), follow, IN_OUT)
	c.settle(1.0)
	return c.anim


static func _add_attacks(library: AnimationLibrary, rest: Dictionary, style: WeaponData.Style, finisher: AttackPattern.Motion, contact: float) -> void:
	var a: Animation
	var b: Animation
	var f: Animation
	match style:
		WeaponData.Style.GREATSWORD:
			# Tajo por encima del hombro y barrido de vuelta, con las dos manos.
			a = _strike(rest, contact,
				{"arm_r": Vector3(-2.6, -0.9, 0), "elbow_r": Vector3(-0.7, 0, 0), "arm_l": Vector3(-2.4, -0.4, -0.2), "elbow_l": Vector3(-0.7, 0, 0), "chest": Vector3(-0.18, -0.55, 0), "head": Vector3(0.1, 0.35, 0)},
				{"arm_r": Vector3(-0.9, 1.3, 0), "elbow_r": Vector3(-0.1, 0, 0), "arm_l": Vector3(-1.1, 0.6, 0), "elbow_l": Vector3(-0.2, 0, 0), "chest": Vector3(0.3, 0.55, 0), "head": Vector3(-0.05, -0.2, 0)},
				{"arm_r": Vector3(-0.7, 1.45, 0.1), "chest": Vector3(0.32, 0.7, 0)})
			b = _strike(rest, contact,
				{"arm_r": Vector3(-1.5, 1.3, 0.2), "elbow_r": Vector3(-0.9, 0, 0), "arm_l": Vector3(-1.6, 1.0, 0), "elbow_l": Vector3(-0.9, 0, 0), "chest": Vector3(-0.05, 0.6, 0), "head": Vector3(0, -0.3, 0)},
				{"arm_r": Vector3(-1.4, -1.25, 0), "elbow_r": Vector3(-0.1, 0, 0), "arm_l": Vector3(-1.3, -0.9, -0.2), "elbow_l": Vector3(-0.2, 0, 0), "chest": Vector3(0.2, -0.6, 0), "head": Vector3(0, 0.2, 0)},
				{"arm_r": Vector3(-1.2, -1.45, 0), "chest": Vector3(0.22, -0.72, 0)})
		WeaponData.Style.DAGGERS:
			# Puñaladas alternas: se recoge el brazo y se dispara recto con giro de torso.
			a = _strike(rest, contact,
				{"arm_r": Vector3(-0.6, -0.5, 0), "elbow_r": Vector3(-1.7, 0, 0), "chest": Vector3(0.0, -0.35, 0), "arm_l": Vector3(-1.1, 0.2, -0.2), "elbow_l": Vector3(-1.0, 0, 0)},
				{"arm_r": Vector3(-1.6, 0.25, 0), "elbow_r": Vector3(-0.05, 0, 0), "chest": Vector3(0.15, 0.3, 0), "arm_l": Vector3(-0.5, 0, -0.2), "elbow_l": Vector3(-1.3, 0, 0)},
				{"chest": Vector3(0.18, 0.36, 0)})
			b = _strike(rest, contact,
				{"arm_l": Vector3(-0.6, 0.5, 0), "elbow_l": Vector3(-1.7, 0, 0), "chest": Vector3(0.0, 0.35, 0), "arm_r": Vector3(-1.1, -0.2, 0.2), "elbow_r": Vector3(-1.0, 0, 0)},
				{"arm_l": Vector3(-1.6, -0.25, 0), "elbow_l": Vector3(-0.05, 0, 0), "chest": Vector3(0.15, -0.3, 0), "arm_r": Vector3(-0.5, 0, 0.2), "elbow_r": Vector3(-1.3, 0, 0)},
				{"chest": Vector3(0.18, -0.36, 0)})
		WeaponData.Style.STAFF:
			# Conjuro: alza el bastón, lo adelanta de golpe y la mano libre acompaña.
			a = _strike(rest, contact,
				{"arm_r": Vector3(-0.3, 0, 0.4), "elbow_r": Vector3(-1.3, 0, 0), "arm_l": Vector3(-1.0, 0, -0.4), "elbow_l": Vector3(-0.9, 0, 0), "chest": Vector3(-0.14, -0.2, 0)},
				{"arm_r": Vector3(-1.4, 0, 0.1), "elbow_r": Vector3(-0.1, 0, 0), "arm_l": Vector3(-0.4, 0, -0.5), "elbow_l": Vector3(-0.3, 0, 0), "chest": Vector3(0.16, 0.1, 0)},
				{"arm_r": Vector3(-1.3, 0, 0.12)})
			b = _strike(rest, contact,
				{"arm_r": Vector3(-0.2, 0.4, 0.6), "elbow_r": Vector3(-1.1, 0, 0), "arm_l": Vector3(-1.5, -0.3, -0.2), "elbow_l": Vector3(-0.4, 0, 0), "chest": Vector3(-0.1, 0.3, 0)},
				{"arm_r": Vector3(-1.5, -0.25, 0.1), "elbow_r": Vector3(-0.1, 0, 0), "arm_l": Vector3(-0.3, 0, -0.4), "elbow_l": Vector3(-0.6, 0, 0), "chest": Vector3(0.14, -0.2, 0)},
				{"arm_r": Vector3(-1.35, -0.3, 0.1)})
		_:
			# Espada: tajo de derecha a izquierda y revés; el escudo se adelanta.
			a = _strike(rest, contact,
				{"arm_r": Vector3(-1.45, -1.35, 0), "elbow_r": Vector3(-1.0, 0, 0), "chest": Vector3(-0.05, -0.45, 0), "head": Vector3(0, 0.25, 0), "arm_l": Vector3(-0.7, 0.2, -0.1), "elbow_l": Vector3(-0.8, 0, 0)},
				{"arm_r": Vector3(-1.4, 1.15, 0), "elbow_r": Vector3(-0.1, 0, 0), "chest": Vector3(0.12, 0.5, 0), "head": Vector3(0, -0.15, 0)},
				{"arm_r": Vector3(-1.2, 1.4, 0.05), "chest": Vector3(0.14, 0.6, 0)})
			b = _strike(rest, contact,
				{"arm_r": Vector3(-1.6, 1.0, 0), "elbow_r": Vector3(-1.3, 0, 0), "chest": Vector3(-0.05, 0.4, 0), "head": Vector3(0, -0.2, 0), "arm_l": Vector3(-0.7, 0.2, -0.1), "elbow_l": Vector3(-0.8, 0, 0)},
				{"arm_r": Vector3(-1.35, -1.3, 0), "elbow_r": Vector3(-0.1, 0, 0), "chest": Vector3(0.12, -0.45, 0), "head": Vector3(0, 0.15, 0)},
				{"arm_r": Vector3(-1.15, -1.5, 0), "chest": Vector3(0.14, -0.55, 0)})
	match finisher:
		AttackPattern.Motion.THRUST:
			f = _strike(rest, contact,
				{"arm_r": Vector3(-0.4, -0.2, 0.5), "elbow_r": Vector3(-1.6, 0, 0), "arm_l": Vector3(-1.2, 0.4, -0.1), "elbow_l": Vector3(-0.6, 0, 0), "chest": Vector3(-0.15, -0.4, 0), "head": Vector3(0.05, 0.3, 0)},
				{"arm_r": Vector3(-1.6, 0.15, 0), "elbow_r": Vector3(0, 0, 0), "arm_l": Vector3(-0.4, 0, -0.3), "elbow_l": Vector3(-1.0, 0, 0), "chest": Vector3(0.3, 0.3, 0), "head": Vector3(-0.1, -0.2, 0)},
				{"arm_r": Vector3(-1.55, 0.2, 0), "chest": Vector3(0.34, 0.32, 0)})
		AttackPattern.Motion.SPIN:
			f = _spin_finisher(rest, contact)
		AttackPattern.Motion.CROSS:
			f = _strike(rest, contact,
				{"arm_r": Vector3(-1.3, -1.0, 0), "elbow_r": Vector3(-0.9, 0, 0), "arm_l": Vector3(-1.3, 1.0, 0), "elbow_l": Vector3(-0.9, 0, 0), "chest": Vector3(-0.15, 0, 0), "head": Vector3(0.1, 0, 0)},
				{"arm_r": Vector3(-1.4, 0.9, 0), "elbow_r": Vector3(-0.05, 0, 0), "arm_l": Vector3(-1.4, -0.9, 0), "elbow_l": Vector3(-0.05, 0, 0), "chest": Vector3(0.3, 0, 0), "head": Vector3(-0.1, 0, 0)},
				{"arm_r": Vector3(-1.2, 1.1, 0.1), "arm_l": Vector3(-1.2, -1.1, -0.1)})
		_:
			f = b
	library.add_animation(&"attack_a", a)
	library.add_animation(&"attack_b", b)
	library.add_animation(&"finisher", f)


## Torbellino del mandoble (cuerpo entero): se agacha cargando y gira una vuelta.
static func _spin_finisher(rest: Dictionary, contact: float) -> Animation:
	var c := Clip.new(rest, 1.0)
	c.key(0.0, {}, OUT)
	var crouch := {
		"body_pos": _y(-0.12), "body": Vector3(0.1, -0.7, 0), "leg_l": Vector3(-0.45, 0, 0.2), "knee_l": Vector3(0.8, 0, 0),
		"leg_r": Vector3(0.2, 0, -0.25), "knee_r": Vector3(0.6, 0, 0), "chest": Vector3(0.1, -0.4, 0),
		"arm_r": Vector3(-1.5, -1.2, 0), "elbow_r": Vector3(-0.6, 0, 0), "arm_l": Vector3(-1.3, -0.9, -0.3), "elbow_l": Vector3(-0.6, 0, 0),
	}
	c.key(contact * 0.7, crouch, IN)
	c.key(contact * 0.85, {"body": Vector3(0.1, -0.8, 0)}, IN)
	c.key(contact, {"body_pos": _y(0.02), "body": Vector3(0.05, PI * 0.9, 0), "chest": Vector3(0.05, 0.2, 0), "arm_r": Vector3(-1.55, 0.6, 0), "elbow_r": Vector3(0, 0, 0), "arm_l": Vector3(-1.5, 0.3, -0.1), "elbow_l": Vector3(-0.1, 0, 0), "leg_l": Vector3(-0.1, 0, 0.2), "leg_r": Vector3(0, 0, -0.2), "knee_l": Vector3(0.3, 0, 0), "knee_r": Vector3(0.3, 0, 0)}, LINEAR)
	c.key(contact + 0.2, {"body": Vector3(0.05, TAU * 0.92, 0), "body_pos": _y(-0.06)}, OUT)
	c.key(0.76, {"body": Vector3(0, TAU, 0), "body_pos": _y(-0.04)}, IN_OUT)
	_snap_turn(c, "body", 0.76)
	c.settle(1.0)
	return c.anim


## Al acabar una vuelta completa (TAU) la pista salta a su equivalente cercano a 0
## sin interpolar. Debe ocurrir ANTES del fundido de salida del OneShot: si no, la
## mezcla con la locomoción (rotación 0) "desenrollaría" la vuelta hacia atrás.
static func _snap_turn(c: Clip, key: String, at: float) -> void:
	var track: int = c._index[key]
	var index := c.anim.track_find_key(track, at, Animation.FIND_MODE_APPROX)
	var value: Vector3 = c.anim.track_get_key_value(track, index)
	# Transición 0 → mantiene el valor hasta la clave siguiente.
	c.anim.track_set_key_transition(track, index, 0.0)
	var wrapped := Vector3(wrapf(value.x, -PI, PI), wrapf(value.y, -PI, PI), wrapf(value.z, -PI, PI))
	c.anim.track_insert_key(track, at + 0.001, wrapped, LINEAR)
	c.pose[key] = wrapped


# --- Habilidades ---------------------------------------------------------------------------

static func _skill(rest: Dictionary, skill: WeaponSkill) -> Animation:
	if skill is ShieldBashSkill:
		return _shield_bash(rest, skill as ShieldBashSkill)
	if skill is JudgmentLeapSkill:
		return _leap(rest, skill as JudgmentLeapSkill)
	if skill is SeismicSlamSkill:
		return _slam(rest, skill as SeismicSlamSkill)
	if skill is SteelStormSkill:
		return _steel_storm(rest, skill as SteelStormSkill)
	if skill is ShadowDanceSkill:
		return _shadow_dance(rest, skill as ShadowDanceSkill)
	if skill is ExecutionSkill:
		return _execution(rest, skill as ExecutionSkill)
	if skill is ArcaneStormSkill:
		return _arcane_storm(rest, (skill as ArcaneStormSkill).cast_time)
	var cast := 0.25
	if skill is EtherOrbSkill:
		cast = (skill as EtherOrbSkill).cast_time
	return _cast(rest, cast)


static func _shield_bash(rest: Dictionary, bash: ShieldBashSkill) -> Animation:
	var c := Clip.new(rest, bash.duration + 0.24)
	c.key(0.0, {}, SNAP)
	var charge := {
		"body": Vector3(0.38, 0, 0), "body_pos": _y(-0.05), "chest": Vector3(0.05, -0.35, 0),
		"arm_l": Vector3(-1.45, 0.55, 0), "elbow_l": Vector3(-0.4, 0, 0), "arm_r": Vector3(-0.2, 0, 0.6), "elbow_r": Vector3(-0.6, 0, 0),
		"leg_l": Vector3(-0.8, 0, 0), "knee_l": Vector3(0.3, 0, 0), "leg_r": Vector3(0.7, 0, 0), "knee_r": Vector3(0.9, 0, 0),
		"head": Vector3(-0.2, 0.2, 0), "cape": Vector3(0.9, 0, 0),
	}
	c.key(0.06, charge, LINEAR)
	c.key(bash.duration, {"body": Vector3(0.42, 0, 0), "leg_l": Vector3(-0.6, 0, 0), "leg_r": Vector3(0.6, 0, 0)}, OUT)
	c.settle(bash.duration + 0.24)
	return c.anim


static func _leap(rest: Dictionary, leap: JudgmentLeapSkill) -> Animation:
	var jump := leap.jump_time
	var c := Clip.new(rest, jump + leap.recover)
	c.key(0.0, {}, OUT)
	# Se agacha para impulsarse.
	c.key(jump * 0.14, {"body_pos": _y(-0.18), "body": Vector3(0.25, 0, 0), "leg_l": Vector3(-0.6, 0, 0), "leg_r": Vector3(-0.6, 0, 0), "knee_l": Vector3(1.1, 0, 0), "knee_r": Vector3(1.1, 0, 0), "arm_r": Vector3(0.6, 0, 0.3), "arm_l": Vector3(0.6, 0, -0.3), "elbow_r": Vector3(-0.2, 0, 0), "elbow_l": Vector3(-0.2, 0, 0)}, OUT)
	# En lo alto, la espada por encima de la cabeza y las piernas recogidas.
	c.key(jump * 0.55, {"body_pos": _y(1.6), "body": Vector3(-0.25, 0, 0), "arm_r": Vector3(-2.9, 0, 0.2), "elbow_r": Vector3(-0.5, 0, 0), "arm_l": Vector3(-1.2, 0.4, -0.4), "elbow_l": Vector3(-0.6, 0, 0), "leg_l": Vector3(-0.9, 0, 0), "leg_r": Vector3(-0.3, 0, 0), "knee_l": Vector3(1.4, 0, 0), "knee_r": Vector3(1.0, 0, 0), "cape": Vector3(-0.3, 0, 0)}, IN)
	# Caída con el golpe: impacto exacto al terminar el salto (cuando hace daño).
	c.key(jump, {"body_pos": _y(-0.16), "body": Vector3(0.45, 0, 0), "arm_r": Vector3(-0.9, 0, 0), "elbow_r": Vector3(0, 0, 0), "arm_l": Vector3(0.2, 0, -0.5), "leg_l": Vector3(-0.7, 0, 0), "leg_r": Vector3(0.3, 0, 0), "knee_l": Vector3(0.9, 0, 0), "knee_r": Vector3(1.0, 0, 0), "cape": Vector3(0.8, 0, 0)}, LINEAR)
	c.key(jump + leap.recover * 0.5, {}, IN_OUT)
	c.settle(jump + leap.recover)
	return c.anim


static func _slam(rest: Dictionary, slam: SeismicSlamSkill) -> Animation:
	var w := slam.windup
	var c := Clip.new(rest, w + slam.recover + 0.15)
	c.key(0.0, {}, OUT)
	c.key(w * 0.85, {"arm_r": Vector3(-2.95, 0, 0.1), "arm_l": Vector3(-2.95, 0, -0.1), "elbow_r": Vector3(-0.5, 0, 0), "elbow_l": Vector3(-0.5, 0, 0), "chest": Vector3(-0.3, 0, 0), "body": Vector3(-0.08, 0, 0), "body_pos": _y(0.05), "leg_l": Vector3(-0.1, 0, 0.25), "leg_r": Vector3(-0.1, 0, -0.25), "head": Vector3(0.2, 0, 0)}, IN)
	c.key(w, {"arm_r": Vector3(-0.7, 0, 0), "arm_l": Vector3(-0.7, 0, 0), "elbow_r": Vector3(0, 0, 0), "elbow_l": Vector3(0, 0, 0), "chest": Vector3(0.45, 0, 0), "body": Vector3(0.2, 0, 0), "body_pos": _y(-0.18), "knee_l": Vector3(0.8, 0, 0), "knee_r": Vector3(0.8, 0, 0), "leg_l": Vector3(-0.5, 0, 0.3), "leg_r": Vector3(-0.5, 0, -0.3), "head": Vector3(-0.15, 0, 0)}, LINEAR)
	c.key(w + slam.recover * 0.6, {}, IN_OUT)
	c.settle(w + slam.recover + 0.15)
	return c.anim


static func _steel_storm(rest: Dictionary, storm: SteelStormSkill) -> Animation:
	var turns := roundf(storm.duration * 2.6)
	var c := Clip.new(rest, storm.duration + 0.2)
	c.key(0.0, {}, OUT)
	var spin := {"arm_r": Vector3(-1.55, 1.2, 0), "elbow_r": Vector3(0, 0, 0), "arm_l": Vector3(-1.3, 0.8, -0.2), "elbow_l": Vector3(-0.2, 0, 0), "body_pos": _y(-0.06), "knee_l": Vector3(0.35, 0, 0), "knee_r": Vector3(0.35, 0, 0), "leg_l": Vector3(-0.1, 0, 0.2), "leg_r": Vector3(-0.1, 0, -0.2), "chest": Vector3(0.1, 0, 0), "cape": Vector3(0.6, 0, 0.5)}
	c.key(0.1, spin, LINEAR)
	c.key(storm.duration, {"body": Vector3(0, TAU * turns, 0)}, OUT)
	_snap_turn(c, "body", storm.duration)
	c.settle(storm.duration + 0.2)
	return c.anim


static func _shadow_dance(rest: Dictionary, dance: ShadowDanceSkill) -> Animation:
	var total := dance.dashes * (dance.dash_time + dance.pause_time)
	var c := Clip.new(rest, total + 0.18)
	c.key(0.0, {}, SNAP)
	var dash := {"body": Vector3(0.35, 0, 0), "body_pos": _y(-0.08), "arm_r": Vector3(-1.5, -0.6, 0.6), "arm_l": Vector3(-1.5, 0.6, -0.6), "elbow_r": Vector3(-0.2, 0, 0), "elbow_l": Vector3(-0.2, 0, 0), "leg_l": Vector3(-0.6, 0, 0), "leg_r": Vector3(0.6, 0, 0), "knee_r": Vector3(0.9, 0, 0), "cape": Vector3(1.0, 0, 0)}
	c.key(0.05, dash, LINEAR)
	for i in dance.dashes:
		var t := (i + 1) * (dance.dash_time + dance.pause_time)
		c.key(t, {"body": Vector3(0.35, TAU * (i + 1), 0)}, LINEAR)
	_snap_turn(c, "body", total)
	c.settle(total + 0.18)
	return c.anim


static func _execution(rest: Dictionary, execution: ExecutionSkill) -> Animation:
	var interval := execution.stab_interval
	var c := Clip.new(rest, execution.stabs * interval + 0.2)
	c.key(0.0, {"body": Vector3(0.2, 0, 0), "body_pos": _y(-0.08), "knee_l": Vector3(0.5, 0, 0), "knee_r": Vector3(0.5, 0, 0), "leg_l": Vector3(-0.4, 0, 0)}, OUT)
	for i in execution.stabs:
		var right := i % 2 == 0
		var arm := "arm_r" if right else "arm_l"
		var elbow := "elbow_r" if right else "elbow_l"
		var side := -1.0 if right else 1.0
		var t := i * interval
		c.key(t + interval * 0.4, {arm: Vector3(-0.7, 0.4 * side, 0), elbow: Vector3(-1.6, 0, 0), "chest": Vector3(0.1, -0.3 * side, 0)}, IN)
		c.key(t + interval, {arm: Vector3(-1.65, -0.2 * side, 0), elbow: Vector3(0, 0, 0), "chest": Vector3(0.3, 0.25 * side, 0)}, SNAP)
	c.settle(execution.stabs * interval + 0.2)
	return c.anim


## Conjuro a dos manos (Esfera de Éter y habilidades futuras): sale en cast * 0,6.
static func _cast(rest: Dictionary, cast: float) -> Animation:
	var release := maxf(0.12, cast * 0.6)
	var c := Clip.new(rest, release + 0.3)
	c.key(0.0, {}, OUT)
	c.key(release * 0.7, {"arm_r": Vector3(-2.6, 0, 0.3), "arm_l": Vector3(-2.6, 0, -0.3), "elbow_r": Vector3(-0.6, 0, 0), "elbow_l": Vector3(-0.6, 0, 0), "chest": Vector3(-0.2, 0, 0), "body_pos": _y(0.03)}, IN)
	c.key(release, {"arm_r": Vector3(-1.5, 0, 0.1), "arm_l": Vector3(-1.5, 0, -0.1), "elbow_r": Vector3(0, 0, 0), "elbow_l": Vector3(0, 0, 0), "chest": Vector3(0.22, 0, 0), "body_pos": _y(-0.05), "knee_l": Vector3(0.3, 0, 0), "knee_r": Vector3(0.3, 0, 0)}, SNAP)
	c.key(release + 0.12, {}, IN_OUT)
	c.settle(release + 0.3)
	return c.anim


## Tormenta arcana: se eleva con los brazos al cielo y los baja al invocar (cast * 0,5).
static func _arcane_storm(rest: Dictionary, cast: float) -> Animation:
	var release := maxf(0.15, cast * 0.5)
	var c := Clip.new(rest, cast + 0.3)
	c.key(0.0, {}, OUT)
	c.key(release * 0.8, {"arm_r": Vector3(-3.0, 0, 0.5), "arm_l": Vector3(-3.0, 0, -0.5), "elbow_r": Vector3(-0.2, 0, 0), "elbow_l": Vector3(-0.2, 0, 0), "chest": Vector3(-0.3, 0, 0), "head": Vector3(-0.3, 0, 0), "body_pos": _y(0.12), "cape": Vector3(-0.2, 0, 0)}, IN)
	c.key(release, {"arm_r": Vector3(-0.6, 0, 0.9), "arm_l": Vector3(-0.6, 0, -0.9), "elbow_r": Vector3(0, 0, 0), "elbow_l": Vector3(0, 0, 0), "chest": Vector3(0.3, 0, 0), "head": Vector3(0.1, 0, 0), "body_pos": _y(-0.12), "knee_l": Vector3(0.6, 0, 0), "knee_r": Vector3(0.6, 0, 0), "cape": Vector3(0.6, 0, 0)}, SNAP)
	c.key(cast, {}, IN_OUT)
	c.settle(cast + 0.3)
	return c.anim


# --- Rodar, daño y muerte --------------------------------------------------------------------

## Voltereta hacia delante hecha una bola; termina exactamente en una vuelta (TAU).
static func _roll(rest: Dictionary, duration: float) -> Animation:
	var c := Clip.new(rest, duration)
	var tuck := {"leg_l": Vector3(-1.3, 0, 0), "leg_r": Vector3(-1.2, 0, 0), "knee_l": Vector3(1.6, 0, 0), "knee_r": Vector3(1.6, 0, 0), "arm_r": Vector3(-1.1, 0, 0.3), "arm_l": Vector3(-1.1, 0, -0.3), "elbow_r": Vector3(-1.5, 0, 0), "elbow_l": Vector3(-1.5, 0, 0), "chest": Vector3(0.45, 0, 0), "head": Vector3(0.35, 0, 0), "cape": Vector3(0.2, 0, 0)}
	c.key(0.0, {"body_pos": _y(-0.05), "body": Vector3(0.2, 0, 0)}, OUT)
	tuck["body"] = Vector3(PI * 0.5, 0, 0)
	tuck["body_pos"] = _y(-0.3)
	c.key(duration * 0.2, tuck, LINEAR)
	c.key(duration * 0.47, {"body": Vector3(PI * 1.3, 0, 0), "body_pos": _y(-0.32)}, LINEAR)
	c.key(duration * 0.76, {"body": Vector3(TAU, 0, 0), "body_pos": _y(-0.12), "leg_l": Vector3(-0.5, 0, 0), "leg_r": Vector3(-0.2, 0, 0), "knee_l": Vector3(0.7, 0, 0), "knee_r": Vector3(0.9, 0, 0), "arm_r": c.r("arm_r", Vector3(-0.3, 0, 0.4)), "arm_l": c.r("arm_l", Vector3(-0.3, 0, -0.4)), "elbow_r": Vector3(-0.6, 0, 0), "elbow_l": Vector3(-0.6, 0, 0), "chest": Vector3(0.2, 0, 0), "head": Vector3(0.1, 0, 0)}, OUT)
	_snap_turn(c, "body", duration * 0.76)
	c.settle(duration)
	return c.anim


static func _hurt(rest: Dictionary) -> Animation:
	var c := Clip.new(rest, 0.32)
	c.key(0.0, {}, SNAP)
	c.key(0.06, {"chest": Vector3(-0.3, 0.12, 0), "head": Vector3(-0.3, -0.1, 0), "arm_r": c.r("arm_r", Vector3(0.3, 0, 0.35)), "arm_l": c.r("arm_l", Vector3(0.3, 0, -0.35)), "cape": Vector3(0.45, 0, 0)}, OUT)
	c.settle(0.32)
	return c.anim


## Cae de espaldas con un pequeño rebote y se queda tendido.
static func _death(rest: Dictionary) -> Animation:
	var c := Clip.new(rest, 0.95)
	c.key(0.0, {}, OUT)
	c.key(0.14, {"body_pos": _y(-0.15), "chest": Vector3(0.35, 0, 0), "head": Vector3(0.3, 0, 0), "knee_l": Vector3(0.9, 0, 0), "knee_r": Vector3(0.7, 0, 0), "leg_l": Vector3(-0.4, 0, 0), "arm_r": Vector3(-0.4, 0, 0.5), "arm_l": Vector3(-0.4, 0, -0.5)}, IN)
	c.key(0.48, {"body": Vector3(-1.5, 0, 0), "body_pos": _y(-0.42), "chest": Vector3(-0.1, 0, 0), "head": Vector3(-0.2, 0.3, 0), "knee_l": Vector3(0.4, 0, 0), "knee_r": Vector3(0.2, 0, 0), "leg_l": Vector3(-0.5, 0, 0.1), "leg_r": Vector3(-0.3, 0, -0.1), "arm_r": Vector3(-2.6, 0.4, 0.6), "arm_l": Vector3(-2.4, -0.3, -0.6), "elbow_r": Vector3(-0.3, 0, 0), "elbow_l": Vector3(-0.3, 0, 0), "cape": Vector3(-0.5, 0, 0)}, OUT)
	c.key(0.62, {"body": Vector3(-1.38, 0, 0), "body_pos": _y(-0.36)}, IN_OUT)
	c.key(0.95, {"body": Vector3(-1.52, 0, 0), "body_pos": _y(-0.44), "head": Vector3(-0.1, 0.5, 0)}, LINEAR)
	return c.anim
