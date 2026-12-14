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


## Golpes alternos del combo.
static func attacks(style: WeaponData.Style) -> Array[StringName]:
	match style:
		WeaponData.Style.GREATSWORD:
			return [&"Melee_2H_Attack_Slice", &"Melee_2H_Attack_Chop"]
		WeaponData.Style.DAGGERS:
			return [&"Melee_Dualwield_Attack_Slice", &"Melee_Dualwield_Attack_Chop"]
		WeaponData.Style.STAFF:
			return [&"Ranged_Magic_Shoot", &"Ranged_Magic_Spellcasting"]
		WeaponData.Style.BOW:
			# No hay clips de arco en la biblioteca (KayKit): se usa el de disparar.
			return [&"Ranged_Magic_Shoot", &"Ranged_Magic_Shoot"]
	return [&"Melee_1H_Attack_Slice_Diagonal", &"Melee_1H_Attack_Slice_Horizontal"]


static func finisher(style: WeaponData.Style) -> StringName:
	match style:
		WeaponData.Style.GREATSWORD:
			return &"Melee_2H_Attack_Spin"
		WeaponData.Style.DAGGERS:
			return &"Melee_Dualwield_Attack_Stab"
		WeaponData.Style.STAFF, WeaponData.Style.BOW:
			return &"Ranged_Magic_Shoot"
	return &"Melee_1H_Attack_Chop"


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
