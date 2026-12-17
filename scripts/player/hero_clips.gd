class_name HeroClips
extends RefCounted
## Animaciones del héroe: clips de "KayKit Character Animations" (CC0) para el
## esqueleto Rig_Medium que comparten todos los personajes KayKit.
##
## La biblioteca la genera tools/kaykit/build_hero_animations.gd: sólo los clips
## que se usan, sin desplazamiento de raíz y con el instante de impacto de cada
## ataque guardado como metadato "contact" (segundos dentro del clip).
## Aquí se decide qué clip usa cada arma y cada habilidad.

const LIBRARY_PATH := "res://assets/characters/kaykit/hero_animations.res"
const SKELETON := "Rig_Medium/Skeleton3D"

## Huesos del tren superior: los ataques en carrera sólo mueven éstos.
const UPPER_BONES := ["spine", "chest", "head", "upperarm.l", "lowerarm.l", "wrist.l", "hand.l",
	"handslot.l", "upperarm.r", "lowerarm.r", "wrist.r", "hand.r", "handslot.r"]

const RUN := &"Running_A"
const RUN_BACK := &"Walking_Backwards"
## Strafe "Left" = hacia la izquierda del personaje (+X del modelo, que mira a +Z).
const RUN_LEFT := &"Running_Strafe_Left"
const RUN_RIGHT := &"Running_Strafe_Right"
const DODGE := &"Dodge_Forward"
const HURT := &"Hit_A"
const DEATH := &"Death_A"

## Impacto corregido a mano donde la medida automática (máxima velocidad de la
## punta) no coincide con el golpe que se ve.
const CONTACT_OVERRIDE := {
	&"Ranged_Magic_Shoot": 0.42,
	&"Ranged_Magic_Spellcasting": 0.3,
	&"Melee_2H_Attack_Stab": 0.62,
	&"Melee_1H_Attack_Slice_Horizontal": 0.5,
	&"Ranged_Magic_Raise": 1.05,
}

static var _library: AnimationLibrary


static func library() -> AnimationLibrary:
	if _library == null:
		_library = load(LIBRARY_PATH) as AnimationLibrary
		# Golpes de un brazo de las dagas (calculados, v0.64.0).
		ensure_variants()
	return _library


static func has(clip: StringName) -> bool:
	return library().has_animation(clip)


static func length(clip: StringName) -> float:
	return library().get_animation(clip).length if has(clip) else 0.0


## Segundos dentro del clip en los que el arma golpea.
static func contact(clip: StringName) -> float:
	if CONTACT_OVERRIDE.has(clip):
		return CONTACT_OVERRIDE[clip]
	if not has(clip):
		return 0.0
	var anim := library().get_animation(clip)
	return float(anim.get_meta(&"contact", anim.length * 0.4))


static func upper_body_paths() -> Array[NodePath]:
	var paths: Array[NodePath] = []
	for bone: String in UPPER_BONES:
		paths.append(NodePath("%s:%s" % [SKELETON, bone]))
	return paths


## Espera según el arma (el espadón se sostiene a dos manos).
static func idle(style: WeaponData.Style) -> StringName:
	return &"Melee_2H_Idle" if style == WeaponData.Style.GREATSWORD else &"Idle_A"


## Golpes del combo, en orden (el remate aparte). Desde la v0.64.0 las dagas pegan con la
## izquierda, luego con la derecha y rematan con las dos (DAGGER_LEFT / DAGGER_RIGHT
## salen del tajo doble con un solo brazo: ensure_variants).
static func attacks(style: WeaponData.Style) -> Array[StringName]:
	match style:
		WeaponData.Style.GREATSWORD:
			return [&"Melee_2H_Attack_Slice", &"Melee_2H_Attack_Chop"]
		WeaponData.Style.DAGGERS:
			return [DAGGER_LEFT, DAGGER_RIGHT]
		WeaponData.Style.STAFF:
			return [&"Ranged_Magic_Shoot", &"Ranged_Magic_Spellcasting"]
		WeaponData.Style.BOW:
			# No hay clips de arco en la biblioteca (KayKit): se usa el de disparar.
			return [&"Ranged_Magic_Shoot", &"Ranged_Magic_Shoot"]
	return [&"Melee_1H_Attack_Slice_Diagonal", &"Melee_1H_Attack_Slice_Horizontal"]


## Remate de cada arma (v0.64.0: la espada da la estocada que dice su remate, las dagas
## cruzan las dos hojas, y el bastón y el arco cargan el disparo con todo el cuerpo).
static func finisher(style: WeaponData.Style) -> StringName:
	match style:
		WeaponData.Style.GREATSWORD:
			return &"Melee_2H_Attack_Spin"
		WeaponData.Style.DAGGERS:
			return &"Melee_Dualwield_Attack_Slice"
		WeaponData.Style.STAFF, WeaponData.Style.BOW:
			# Bastón: lanza la descarga con todo el cuerpo. Arco: tensa hasta atrás y suelta.
			return &"Throw"
	return &"Melee_1H_Attack_Stab"


## Cómo se reproduce una habilidad:
##   clip       — clip de la biblioteca
##   contact_at — segundos de juego en los que la habilidad hace efecto (0: sin sincronía)
##   total      — segundos que dura la animación
##   period     — > 0: repite en bucle el tramo del impacto cada `period` segundos
static func skill(skill_data: WeaponSkill) -> Dictionary:
	# Habilidades de datos (las desbloqueables): su clip va en el recurso.
	if skill_data.clip != &"":
		return _spec(skill_data.clip, skill_data.clip_contact, skill_data.clip_total, skill_data.clip_period)
	if skill_data is ShieldBashSkill:
		var bash := skill_data as ShieldBashSkill
		return _spec(&"Melee_Block_Attack", bash.duration * 0.6, bash.duration + 0.3)
	if skill_data is JudgmentLeapSkill:
		var leap := skill_data as JudgmentLeapSkill
		return _spec(&"Melee_1H_Attack_Jump_Chop", leap.jump_time, leap.jump_time + leap.recover + 0.1)
	if skill_data is SeismicSlamSkill:
		var slam := skill_data as SeismicSlamSkill
		return _spec(&"Melee_2H_Attack_Chop", slam.windup, slam.windup + slam.recover + 0.15)
	if skill_data is SteelStormSkill:
		var storm := skill_data as SteelStormSkill
		return _spec(&"Melee_2H_Attack_Spinning", 0.0, storm.duration + 0.1, 0.42)
	if skill_data is ShadowDanceSkill:
		var dance := skill_data as ShadowDanceSkill
		var step := dance.dash_time + dance.pause_time
		return _spec(&"Melee_Dualwield_Attack_Slice", 0.0, dance.dashes * step + 0.15, step)
	if skill_data is ExecutionSkill:
		var execution := skill_data as ExecutionSkill
		return _spec(&"Melee_Dualwield_Attack_Stab", 0.0, execution.stabs * execution.stab_interval + 0.2, execution.stab_interval * 2.0)
	if skill_data is ArcaneStormSkill:
		var cast := (skill_data as ArcaneStormSkill).cast_time
		return _spec(&"Ranged_Magic_Raise", cast * 0.5, cast + 0.35)
	var orb_cast := (skill_data as EtherOrbSkill).cast_time if skill_data is EtherOrbSkill else 0.25
	return _spec(&"Ranged_Magic_Shoot", orb_cast * 0.6, orb_cast + 0.3)


static func _spec(clip: StringName, contact_at: float, total: float, period: float = 0.0) -> Dictionary:
	return {"clip": clip, "contact_at": contact_at, "total": total, "period": period}


## Todos los clips que puede pedir un arma (para comprobarlos en los tests).
static func clips_for(data: WeaponData) -> Array[StringName]:
	var clips: Array[StringName] = [idle(data.style), RUN, RUN_BACK, RUN_LEFT, RUN_RIGHT, DODGE, HURT, DEATH, finisher(data.style)]
	clips.append_array(attacks(data.style))
	for skill_data: WeaponSkill in [data.skill, data.ultimate]:
		if skill_data:
			clips.append(skill(skill_data)["clip"])
	return clips


# --- Beber una poción (v0.62.1) ------------------------------------------------------

## El paquete de animaciones no trae un gesto de beber: se calcula aquí, con el esqueleto
## del héroe, a partir de la espera (Idle_A). El brazo izquierdo lleva la mano a la boca
## (cinemática inversa de dos huesos) y la cabeza se echa un poco atrás al beber.
const DRINK := &"Drink"
const DRINK_LENGTH := 1.1
## Instantes del gesto: sube, bebe (cabeza atrás), baja.
const DRINK_RAISED := 0.28
const DRINK_SIP_END := 0.82


static func ensure_drink(skeleton: Skeleton3D) -> void:
	if library().has_animation(DRINK) or skeleton == null:
		return
	var idle := library().get_animation(&"Idle_A")
	var pose := _Pose.new(skeleton, idle)
	var up := skeleton.find_bone("upperarm.l")
	var low := skeleton.find_bone("lowerarm.l")
	var head := skeleton.find_bone("head")
	if up < 0 or low < 0 or head < 0:
		return
	var hand := skeleton.find_bone("hand.l")
	var s := pose.global(up).origin
	var e := pose.global(low).origin
	var h := pose.global(hand).origin
	var head_xf := pose.global(head)
	# La boca, un poco delante de la cabeza; la mano, algo a su lado.
	var side := signf(s.x)
	var target := head_xf.origin + Vector3(0.04 * side, 0.2, 0.22)
	var a := s.distance_to(e)
	var b := e.distance_to(h)
	var d := minf(s.distance_to(target), a + b - 0.01)
	var dir := (target - s).normalized()
	var pole := Vector3(side, -0.6, -0.3).normalized()
	var pole_perp := (pole - dir * pole.dot(dir)).normalized()
	var bend := acos(clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0))
	var elbow := s + (dir * cos(bend) + pole_perp * sin(bend)) * a
	var turn_up := Basis(Quaternion((e - s).normalized(), (elbow - s).normalized()))
	var up_new := turn_up * pose.global(up).basis
	var hand_after := elbow + turn_up * (h - e)
	var turn_low := Basis(Quaternion((hand_after - elbow).normalized(), (s + dir * d - elbow).normalized()))
	var low_new := turn_low * turn_up * pose.global(low).basis
	var up_local := (pose.global(skeleton.get_bone_parent(up)).basis.inverse() * up_new).get_rotation_quaternion()
	var low_local := (up_new.inverse() * low_new).get_rotation_quaternion()
	var head_new := Basis(Vector3.RIGHT, -0.38) * head_xf.basis
	var head_local := (pose.global(skeleton.get_bone_parent(head)).basis.inverse() * head_new).get_rotation_quaternion()
	var anim := Animation.new()
	anim.length = DRINK_LENGTH
	for bone_name: String in UPPER_BONES:
		var bone := skeleton.find_bone(bone_name)
		if bone < 0:
			continue
		var track := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(track, NodePath("%s:%s" % [SKELETON, bone_name]))
		var base := pose.local(bone).basis.get_rotation_quaternion()
		var raised := base
		var sip := base
		if bone == up:
			raised = up_local
			sip = up_local
		elif bone == low:
			raised = low_local
			sip = low_local
		elif bone == head:
			sip = head_local
		anim.rotation_track_insert_key(track, 0.0, base)
		anim.rotation_track_insert_key(track, DRINK_RAISED, raised)
		anim.rotation_track_insert_key(track, DRINK_RAISED + 0.12, sip)
		anim.rotation_track_insert_key(track, DRINK_SIP_END, sip)
		anim.rotation_track_insert_key(track, DRINK_LENGTH, base)
	library().add_animation(DRINK, anim)


## Pose de un clip en un instante, calculada sin procesar la escena (huesos sin pista: reposo).
class _Pose:
	extends RefCounted
	var skeleton: Skeleton3D
	var anim: Animation

	func _init(skeleton_: Skeleton3D, anim_: Animation) -> void:
		skeleton = skeleton_
		anim = anim_

	func local(bone: int) -> Transform3D:
		if bone < 0:
			return Transform3D.IDENTITY
		var rest := skeleton.get_bone_rest(bone)
		var path := NodePath("%s:%s" % [HeroClips.SKELETON, skeleton.get_bone_name(bone)])
		var rotation := rest.basis.get_rotation_quaternion()
		var origin := rest.origin
		var r := anim.find_track(path, Animation.TYPE_ROTATION_3D)
		if r >= 0:
			rotation = anim.rotation_track_interpolate(r, 0.0)
		var p := anim.find_track(path, Animation.TYPE_POSITION_3D)
		if p >= 0:
			origin = anim.position_track_interpolate(p, 0.0)
		return Transform3D(Basis(rotation), origin)

	func global(bone: int) -> Transform3D:
		var xf := local(bone)
		var parent := skeleton.get_bone_parent(bone) if bone >= 0 else -1
		while parent >= 0:
			xf = local(parent) * xf
			parent = skeleton.get_bone_parent(parent)
		return xf


# --- Golpes de un solo brazo (v0.64.0) -------------------------------------------------

const DAGGER_LEFT := &"Dagger_Left"
const DAGGER_RIGHT := &"Dagger_Right"
const VARIANT_FPS := 30.0
const _ARM_BONES := {
	"l": ["upperarm.l", "lowerarm.l", "wrist.l", "hand.l", "handslot.l"],
	"r": ["upperarm.r", "lowerarm.r", "wrist.r", "hand.r", "handslot.r"],
}


## Del tajo doble de las dagas salen dos golpes de un brazo: en DAGGER_LEFT sólo se mueve
## el izquierdo (el derecho se queda en guardia, como al empezar el tajo) y en
## DAGGER_RIGHT al revés. El torso gira igual que en el original.
static func ensure_variants() -> void:
	if library().has_animation(DAGGER_LEFT):
		return
	var source := library().get_animation(&"Melee_Dualwield_Attack_Slice")
	if source == null:
		return
	for entry: Array in [[DAGGER_LEFT, "r"], [DAGGER_RIGHT, "l"]]:
		var frozen: Array[NodePath] = []
		for bone: String in _ARM_BONES[entry[1]]:
			frozen.append(NodePath("%s:%s" % [SKELETON, bone]))
		var anim := _resample(source, frozen)
		library().add_animation(entry[0], anim)


## Copia `source` muestreada a VARIANT_FPS (las pistas importadas vienen comprimidas y no
## se pueden editar); las rotaciones de `frozen` se quedan en su pose del primer instante.
static func _resample(source: Animation, frozen: Array[NodePath]) -> Animation:
	var anim := Animation.new()
	anim.length = source.length
	var frames := maxi(1, ceili(source.length * VARIANT_FPS))
	for track in source.get_track_count():
		var kind := source.track_get_type(track)
		if kind not in [Animation.TYPE_ROTATION_3D, Animation.TYPE_POSITION_3D, Animation.TYPE_SCALE_3D]:
			continue
		var path := source.track_get_path(track)
		var copy := anim.add_track(kind)
		anim.track_set_path(copy, path)
		var still := kind == Animation.TYPE_ROTATION_3D and path in frozen
		for f in frames + 1:
			var t := minf(source.length, f / VARIANT_FPS)
			var at := 0.0 if still else t
			match kind:
				Animation.TYPE_ROTATION_3D:
					anim.rotation_track_insert_key(copy, t, source.rotation_track_interpolate(track, at))
				Animation.TYPE_POSITION_3D:
					anim.position_track_insert_key(copy, t, source.position_track_interpolate(track, at))
				Animation.TYPE_SCALE_3D:
					anim.scale_track_insert_key(copy, t, source.scale_track_interpolate(track, at))
	return anim
