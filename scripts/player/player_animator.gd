class_name PlayerAnimator
extends Node
## Animación del héroe. Sólo LEE el estado del jugador y sus señales; no toma
## decisiones de juego.
##
## Dos capas:
##   1. Esqueleto: AnimationPlayer con los clips de KayKit (HeroClips) y un
##      AnimationTree que los mezcla:
##        locomoción (BlendSpace2D en 8 direcciones, relativa a donde mira)
##          → "upper"  OneShot filtrado al tren superior (golpes en carrera, daño)
##          → "full"   OneShot de cuerpo entero (golpes parado, esquiva, habilidades)
##          → "death"  Blend2 que se queda en la pose de muerte
##   2. Procedural encima: aplastamiento/estiramiento de `Rig`, estelas del arma,
##      imágenes residuales, polvo al esquivar y al correr, e inercia del cuerpo
##      (`Rig` se inclina al acelerar, se ladea al girar y se balancea al frenar).
##      El modelo KayKit no trae huesos de capa ni de pelo: la inercia va en el cuerpo.
##
## Sincronía con el daño: cada clip de ataque sabe en qué segundo golpea
## (HeroClips.contact). Se reproduce con la velocidad y el desfase que hacen
## coincidir ese instante con el impacto del combate.

## Un pie se apoya mientras se vadea (v1.0.1): `at`, sobre el agua.
signal foot_down(at: Vector3)

const UPPER_FADE_IN := 0.05
const UPPER_FADE_OUT := 0.16
const FULL_FADE_IN := 0.06
const FULL_FADE_OUT := 0.16
const GHOST_INTERVAL := 0.09
## Límites de velocidad al encajar un clip en el tiempo del juego: por encima se
## salta parte de la preparación en lugar de acelerar más.
const MIN_SPEED := 0.6
const MAX_SPEED := 2.4
## Recuperación que se deja ver tras el golpe antes de volver a la locomoción.
const RECOVER_TIME := 0.22
## Golpes con anticipación (v0.66.0): la carga recorre WINDUP_SHARE del camino hasta el
## impacto en WINDUP_TIME del tiempo (más lenta) y el resto sale de golpe. El impacto cae
## en el mismo instante que antes; antes todo el clip iba a la misma velocidad.
const WINDUP_SHARE := 0.6
const WINDUP_TIME := 0.78
## Por debajo de esta fracción de la velocidad máxima los golpes son de cuerpo entero.
const STILL_BLEND := 0.35

var _player: Player
var _model: HeroModel
var _anim_player: AnimationPlayer
var _tree: AnimationTree
var _loco: AnimationNodeBlendSpace2D
var _upper_anim: AnimationNodeAnimation
var _full_anim: AnimationNodeAnimation
var _dead: bool = false
var _ghost_timer: float = 0.0
var _squash_tween: Tween
var _dodge_tween: Tween
var _death_tween: Tween
var _roll_tween: Tween
var _leap_tween: Tween
var _trails: Array[WeaponTrail] = []
var _blend := Vector2.ZERO
## Segundos que le quedan a cada capa antes de fundirse (0: la decide el clip).
var _remaining := {&"upper": 0.0, &"full": 0.0}
## Cambios de velocidad pendientes de cada capa: [[segundos, velocidad], …] (v0.66.0).
var _speed_plan := {&"upper": [], &"full": []}
## Giro y cabeceo del cuerpo en cada golpe (v0.66.0).
var _twist_tween: Tween
var _full_is_attack: bool = false
## Inercia del cuerpo: muelle amortiguado sobre la inclinación de `Rig` (x: adelante, z: lado).
const LEAN_STIFFNESS := 140.0
const LEAN_DAMPING := 11.0
## Radianes por m/s² de aceleración y máximo; inclinación fija al correr a tope.
const LEAN_PER_ACCEL := 0.011
const LEAN_MAX := 0.16
const RUN_LEAN := 0.07
var _lean := Vector2.ZERO
var _lean_speed := Vector2.ZERO
var _last_local := Vector3.ZERO
var _accel := Vector3.ZERO
var _run_dust: CPUParticles3D
## v1.0.1: pisa agua (lo pone quien tenga el agua). Sin polvo de tierra, y avisa de cada pie
## que se apoya (`foot_down`) para que ondas y salpicaduras salgan de él.
var wading := false
var _feet := PackedInt32Array()
## Pie más bajo ahora mismo (0 izquierdo, 1 derecho; -1 sin saber).
var _low_foot := -1
## Lo que un pie tiene que quedar por debajo del otro para contar como apoyado (m).
const FOOT_MARGIN := 0.03
## Gesto de reposo (v0.70.0): tras FIDGET_AFTER s quieto y sin hacer nada, Idle_B (mira
## alrededor). Se corta al moverse o con cualquier acción.
const FIDGET_CLIP := &"Idle_B"
const FIDGET_AFTER := 6.0
var _still := 0.0
var _fidget := false


## Color del parpadeo del mago.
const BLINK_COLOR := Color(0.66, 0.5, 1.0)


func setup(player: Player) -> void:
	_player = player
	_model = player.model
	_build_tree()
	_build_run_dust()
	player.combat.attack_started.connect(_on_attack_started)
	player.dodge.dodge_started.connect(_on_dodge_started)
	player.skills.skill_started.connect(_on_skill_started)
	on_weapon_changed()


## Nueva arma: su espera y estelas para sus hojas.
func on_weapon_changed() -> void:
	var data := _player.equipment.get_weapon_data()
	var style := data.style if data else WeaponData.Style.SWORD_SHIELD
	(_loco.get_blend_point_node(0) as AnimationNodeAnimation).animation = HeroClips.idle(style)
	_tree.set(&"parameters/upper/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	_tree.set(&"parameters/full/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	_rebuild_trails()


## Hay un golpe, habilidad, esquiva o respingo en curso.
func is_playing_action() -> bool:
	return bool(_tree.get(&"parameters/upper/active")) or bool(_tree.get(&"parameters/full/active"))


## Clip que está sonando en la capa indicada ("upper" o "full"), o "" si ninguno.
func current_action(layer: StringName) -> StringName:
	if not bool(_tree.get("parameters/%s/active" % layer)):
		return &""
	return (_full_anim if layer == &"full" else _upper_anim).animation


## Fracción de la duración del golpe en la que cae el daño.
func _contact() -> float:
	return clampf(_player.combat.impact_point / _player.combat.swing_portion, 0.2, 0.9)


# --- Árbol de animación -------------------------------------------------------------

func _build_tree() -> void:
	_anim_player = AnimationPlayer.new()
	_anim_player.name = "AnimationPlayer"
	add_child(_anim_player)
	_anim_player.root_node = _anim_player.get_path_to(_model.character)
	_anim_player.add_animation_library(&"", HeroClips.library())

	var root := AnimationNodeBlendTree.new()
	_loco = AnimationNodeBlendSpace2D.new()
	_loco.sync = true
	_loco.add_blend_point(_clip(HeroClips.idle(WeaponData.Style.SWORD_SHIELD)), Vector2.ZERO, -1, &"idle")
	# +Y = hacia donde mira; +X = hacia +X del modelo (izquierda del héroe).
	_loco.add_blend_point(_clip(HeroClips.RUN), Vector2(0, 1), -1, &"run_fwd")
	_loco.add_blend_point(_clip(HeroClips.RUN_BACK), Vector2(0, -1), -1, &"run_back")
	_loco.add_blend_point(_clip(HeroClips.RUN_LEFT), Vector2(1, 0), -1, &"run_left")
	_loco.add_blend_point(_clip(HeroClips.RUN_RIGHT), Vector2(-1, 0), -1, &"run_right")
	root.add_node(&"loco", _loco)
	root.add_node(&"loco_speed", AnimationNodeTimeScale.new())
	root.connect_node(&"loco_speed", 0, &"loco")

	var upper := AnimationNodeOneShot.new()
	upper.fadein_time = UPPER_FADE_IN
	upper.fadeout_time = UPPER_FADE_OUT
	upper.filter_enabled = true
	for path in HeroClips.upper_body_paths():
		upper.set_filter_path(path, true)
	_upper_anim = _clip(HeroClips.HURT)
	_upper_anim.use_custom_timeline = true
	root.add_node(&"upper", upper)
	root.add_node(&"upper_anim", _upper_anim)
	root.add_node(&"upper_speed", AnimationNodeTimeScale.new())
	root.connect_node(&"upper_speed", 0, &"upper_anim")
	root.connect_node(&"upper", 0, &"loco_speed")
	root.connect_node(&"upper", 1, &"upper_speed")

	var full := AnimationNodeOneShot.new()
	full.fadein_time = FULL_FADE_IN
	full.fadeout_time = FULL_FADE_OUT
	_full_anim = _clip(HeroClips.DODGE)
	_full_anim.use_custom_timeline = true
	root.add_node(&"full", full)
	root.add_node(&"full_anim", _full_anim)
	root.add_node(&"full_speed", AnimationNodeTimeScale.new())
	root.connect_node(&"full_speed", 0, &"full_anim")
	root.connect_node(&"full", 0, &"upper")
	root.connect_node(&"full", 1, &"full_speed")

	root.add_node(&"death", AnimationNodeBlend2.new())
	root.add_node(&"death_anim", _clip(HeroClips.DEATH))
	root.add_node(&"death_seek", AnimationNodeTimeSeek.new())
	root.connect_node(&"death_seek", 0, &"death_anim")
	root.connect_node(&"death", 0, &"full")
	root.connect_node(&"death", 1, &"death_seek")
	root.connect_node(&"output", 0, &"death")

	_tree = AnimationTree.new()
	_tree.name = "AnimationTree"
	_tree.tree_root = root
	add_child(_tree)
	_tree.anim_player = _tree.get_path_to(_anim_player)
	_tree.root_node = _tree.get_path_to(_model.character)
	_tree.active = true
	_tree.set(&"parameters/death/blend_amount", 0.0)


static func _clip(animation: StringName) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = animation
	return node


## Calcula cómo reproducir `clip` para que su impacto caiga a los `contact_at`
## segundos y dure `total`: devuelve [velocidad, desfase, tramo del clip].
static func fit(clip: StringName, contact_at: float, total: float) -> Array:
	var length := HeroClips.length(clip)
	if contact_at <= 0.0:
		var plain_speed := clampf(length / total, MIN_SPEED, MAX_SPEED) if total > 0.0 else 1.0
		return [plain_speed, 0.0, length]
	var contact := HeroClips.contact(clip)
	var speed := clampf(contact / contact_at, MIN_SPEED, MAX_SPEED)
	var offset := maxf(0.0, contact - speed * contact_at)
	# Tras el golpe se deja ver la recuperación justa, no el clip entero.
	var span := minf(length - offset, (contact - offset) + speed * maxf(total - contact_at, 0.0) + speed * RECOVER_TIME)
	return [speed, offset, span]


## Reproduce `clip` en la capa superior (filtrada) o de cuerpo entero.
##   contact_at > 0: su impacto cae a esos segundos.
##   total > 0: la capa se funde al cabo de `total` segundos.
##   period > 0: repite en bucle el tramo del impacto, un golpe cada `period` segundos.
func _play(clip: StringName, full_body: bool, contact_at: float = 0.0, total: float = 0.0, period: float = 0.0) -> void:
	if not HeroClips.has(clip):
		return
	# Cualquier acción corta el gesto de reposo (si va al cuerpo entero, lo sustituye).
	if _fidget and clip != FIDGET_CLIP:
		_fidget = false
		_still = 0.0
		if not full_body:
			_tree.set(&"parameters/full/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
			_remaining[&"full"] = 0.0
	var layer := &"full" if full_body else &"upper"
	var node := _full_anim if full_body else _upper_anim
	var speed := 1.0
	var offset := 0.0
	var span := HeroClips.length(clip)
	node.loop_mode = Animation.LOOP_NONE
	if period > 0.0:
		var contact := HeroClips.contact(clip)
		var before := minf(contact, 0.28)
		var after := minf(span - contact, 0.14)
		offset = contact - before
		span = before + after
		speed = span / period
		node.loop_mode = Animation.LOOP_LINEAR
	else:
		var fitted := fit(clip, contact_at, total)
		speed = fitted[0]
		offset = fitted[1]
		span = fitted[2]
	_speed_plan[layer] = []
	if contact_at > 0.0 and period <= 0.0 and total > 0.0:
		# Mismo recorrido hasta el impacto, repartido: carga lenta y golpe rápido.
		var slow := speed * WINDUP_SHARE / WINDUP_TIME
		var fast := speed * (1.0 - WINDUP_SHARE) / (1.0 - WINDUP_TIME)
		_speed_plan[layer] = [[contact_at * WINDUP_TIME, fast], [contact_at, speed]]
		speed = slow
	node.animation = clip
	node.start_offset = offset
	node.timeline_length = span
	node.stretch_time_scale = false
	_tree.set("parameters/%s_speed/scale" % layer, speed)
	# Los golpes dejan ver un poco de recuperación antes de fundirse.
	_remaining[layer] = total + (RECOVER_TIME * 0.5 if contact_at > 0.0 and total > 0.0 else 0.0)
	if full_body:
		_tree.set(&"parameters/upper/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	elif _full_is_attack:
		_tree.set(&"parameters/full/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	_tree.set("parameters/%s/request" % layer, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


# --- Cada frame ------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _player == null or _dead:
		return
	# Locomoción relativa a donde mira el modelo (correr de lado o de espaldas al atacar).
	var speed := maxf(_player.get_move_speed(), 0.01)
	var local := _model.global_basis.inverse() * Vector3(_player.velocity.x, 0, _player.velocity.z)
	var target := Vector2(local.x, local.z) / speed
	if target.length() > 1.0:
		target = target.normalized()
	_blend = _blend.lerp(target, 1.0 - exp(-12.0 * delta))
	_tree.set(&"parameters/loco/blend_position", _blend)
	# Hacia atrás camina: se acelera para que los pies sigan al suelo.
	var backwards := clampf(-_blend.y, 0.0, 1.0)
	_tree.set(&"parameters/loco_speed/scale", lerpf(1.0, 1.1, _blend.length()) + backwards * 0.5)
	_update_inertia(local, speed, delta)
	_update_feet()
	_update_fidget(delta)

	for layer: StringName in _speed_plan:
		var plan: Array = _speed_plan[layer]
		if plan.is_empty():
			continue
		for step: Array in plan:
			step[0] -= delta
		while not plan.is_empty() and float(plan[0][0]) <= 0.0:
			_tree.set("parameters/%s_speed/scale" % layer, float(plan[0][1]))
			plan.pop_front()
	for layer: StringName in _remaining:
		if _remaining[layer] > 0.0:
			_remaining[layer] -= delta
			if _remaining[layer] <= 0.0 and bool(_tree.get("parameters/%s/active" % layer)):
				_tree.set("parameters/%s/request" % layer, AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)

	var trail_on := (_player.combat.is_attacking or _player.skills.is_active()) and not _player.dodge.is_active
	var boost: float = _player.skills.action.trail_boost if _player.skills.is_active() else 1.0
	for trail in _trails:
		trail.emitting = trail_on
		trail.boost = boost

	if _player.dodge.is_active:
		_ghost_timer -= delta
		if _ghost_timer <= 0.0:
			_ghost_timer = GHOST_INTERVAL
			CombatFX.afterimage(_model)
	else:
		_ghost_timer = 0.0


# --- Gesto de reposo ----------------------------------------------------------------------

func _update_fidget(delta: float) -> void:
	var busy := _player.dodge.is_active or _player.skills.is_active() or _player.combat.is_attacking
	var moving := _blend.length() > 0.08
	if _fidget:
		if moving or busy:
			_fidget = false
			_still = 0.0
			_tree.set(&"parameters/full/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
			_remaining[&"full"] = 0.0
		elif _remaining[&"full"] <= 0.0:
			_fidget = false
		return
	if moving or busy or is_playing_action():
		_still = 0.0
		return
	_still += delta
	if _still >= FIDGET_AFTER and HeroClips.has(FIDGET_CLIP):
		_play(FIDGET_CLIP, true, 0.0, HeroClips.length(FIDGET_CLIP))
		_fidget = true
		# El siguiente, más tarde y no siempre a la misma cadencia.
		_still = -randf_range(4.0, 9.0)


# --- Pies en el agua (v1.0.1) ---------------------------------------------------------------

## Al cambiar cuál de los dos pies está más bajo, ese acaba de apoyarse. Sólo se mira
## vadeando: fuera del agua no cuesta nada.
func _update_feet() -> void:
	if not wading or _blend.length() < 0.15 or _player.dodge.is_active:
		_low_foot = -1
		return
	var skeleton := _model.skeleton
	if _feet.is_empty():
		_feet = [skeleton.find_bone("foot.l"), skeleton.find_bone("foot.r")]
	if _feet[0] < 0 or _feet[1] < 0:
		return
	var left := skeleton.global_transform * skeleton.get_bone_global_pose(_feet[0]).origin
	var right := skeleton.global_transform * skeleton.get_bone_global_pose(_feet[1]).origin
	if absf(left.y - right.y) < FOOT_MARGIN:
		return
	var low := 0 if left.y < right.y else 1
	if low != _low_foot:
		_low_foot = low
		var at := left if low == 0 else right
		foot_down.emit(Vector3(at.x, _player.global_position.y, at.z))


# --- Inercia y polvo al correr ------------------------------------------------------------

## Inclina `Rig` hacia donde acelera (hacia delante al arrancar, hacia atrás al frenar,
## hacia dentro en los giros) con un muelle que se pasa un poco y vuelve: da peso.
func _update_inertia(local: Vector3, speed: float, delta: float) -> void:
	if delta <= 0.0:
		return
	var raw := (local - _last_local) / delta
	_last_local = local
	_accel = _accel.lerp(raw, 1.0 - exp(-14.0 * delta))
	var moving := clampf(Vector2(local.x, local.z).length() / speed, 0.0, 1.0)
	var target := Vector2(_accel.z, _accel.x) * LEAN_PER_ACCEL
	target.x += RUN_LEAN * moving
	if _player.dodge.is_active or _player.skills.is_active():
		target = Vector2.ZERO
	target = target.limit_length(LEAN_MAX)
	_lean_speed += (target - _lean) * LEAN_STIFFNESS * delta
	_lean_speed *= exp(-LEAN_DAMPING * delta)
	_lean += _lean_speed * delta
	# x > 0 lleva la cabeza hacia delante (+Z del modelo); el lado va con el signo cambiado.
	_model.rig.rotation = Vector3(_lean.x, 0.0, -_lean.y)
	if _run_dust:
		_run_dust.emitting = moving > 0.75 and not wading and not _player.dodge.is_active and _model.rig.position.y < 0.05
		_run_dust.global_position = _player.global_position + Vector3(0, 0.05, 0)


## Polvo suave en los pies al correr: un solo emisor que acompaña al héroe; las motas
## se quedan donde caen (local_coords = false).
func _build_run_dust() -> void:
	CombatFX.burst_assets()
	var dust := CPUParticles3D.new()
	dust.name = "RunDust"
	dust.amount = 10
	dust.lifetime = 0.55
	dust.local_coords = false
	dust.emitting = false
	dust.mesh = CombatFX.particle_mesh()
	dust.material_override = CombatFX.particle_material()
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	dust.emission_sphere_radius = 0.18
	dust.direction = Vector3.UP
	dust.spread = 60.0
	dust.initial_velocity_min = 0.4
	dust.initial_velocity_max = 0.9
	dust.gravity = Vector3(0, -0.6, 0)
	dust.damping_min = 1.5
	dust.damping_max = 2.5
	dust.angular_velocity_min = -180.0
	dust.angular_velocity_max = 180.0
	dust.scale_amount_min = 0.06
	dust.scale_amount_max = 0.12
	dust.scale_amount_curve = CombatFX.shrink_curve()
	dust.color = Color(0.9, 0.84, 0.72, 1.0)
	_player.add_child(dust)
	_run_dust = dust


# --- Ataques y habilidades ----------------------------------------------------------------

func _on_attack_started(_target: Enemy, duration: float, finisher: bool, combo_index: int) -> void:
	var data := _player.equipment.get_weapon_data()
	var style := data.style if data else WeaponData.Style.SWORD_SHIELD
	var clip: StringName
	if finisher:
		clip = HeroClips.finisher(style)
	else:
		var options := HeroClips.attacks(style)
		clip = options[combo_index % options.size()]
	# Parado, el golpe usa todo el cuerpo (paso y giro de cadera); en carrera, sólo el torso.
	var full_body := finisher or _blend.length() < STILL_BLEND
	_play(clip, full_body, duration * _contact(), duration)
	_full_is_attack = full_body
	_squash_strike(duration, finisher, data)


## Squash al cargar y stretch al soltar el golpe, más marcado cuanto más pesa el arma.
func _squash_strike(duration: float, finisher: bool, data: WeaponData) -> void:
	if _squash_tween:
		_squash_tween.kill()
	var weight := data.hit_weight if data else 1.0
	var k := (1.6 if finisher else 1.0) * clampf(weight, 0.5, 1.8)
	var contact := _contact()
	_squash_tween = create_tween()
	_squash_tween.tween_property(_model.rig, "scale", Vector3(1.0 + 0.03 * k, 1.0 - 0.05 * k, 1.0 + 0.03 * k), duration * contact * 0.86).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_squash_tween.tween_property(_model.rig, "scale", Vector3(1.0 - 0.03 * k, 1.0 + 0.06 * k, 1.0 - 0.03 * k), duration * contact * 0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_squash_tween.tween_property(_model.rig, "scale", Vector3.ONE, duration * (1.0 - contact)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_twist_strike(duration, finisher, k)


## Giro del cuerpo con el golpe (v0.66.0): se recoge hacia atrás al cargar, se lanza
## hacia delante girando al soltar y vuelve. Los golpes de la serie alternan el lado.
func _twist_strike(duration: float, finisher: bool, k: float) -> void:
	if _twist_tween:
		_twist_tween.kill()
	var spin := _model.spin
	if _player.dodge.is_active or _leap_tween and _leap_tween.is_running():
		return
	var contact := _contact()
	var side := 1.0 if _player.combat.combo_step() % 2 == 0 else -1.0
	var twist := (0.16 if finisher else 0.11) * side
	var lean := 0.05 * k
	_twist_tween = create_tween()
	_twist_tween.tween_property(spin, "rotation", Vector3(-lean, -twist, 0), duration * contact * WINDUP_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_twist_tween.tween_property(spin, "rotation", Vector3(lean * 2.2, twist, 0), duration * contact * (1.0 - WINDUP_TIME)).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_twist_tween.tween_property(spin, "rotation", Vector3.ZERO, duration * (1.0 - contact) + RECOVER_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _stop_twist() -> void:
	if _twist_tween and _twist_tween.is_valid():
		_twist_tween.kill()
		_model.spin.rotation = Vector3.ZERO


func _on_skill_started(skill: WeaponSkill, slot: PlayerSkill.Slot) -> void:
	# La habilidad principal (la «ulti») acerca la cámara un momento (v0.70.0).
	if slot == PlayerSkill.Slot.MAIN:
		CombatFX.camera_punch(0.1, 0.5)
	_stop_twist()
	var spec := HeroClips.skill(skill)
	_full_is_attack = false
	_play(spec["clip"], true, spec["contact_at"], spec["total"], spec["period"])
	if skill is JudgmentLeapSkill:
		var leap := skill as JudgmentLeapSkill
		_leap_arc(leap.jump_time, leap.height)


## Salto del Juicio: el cuerpo sube en parábola y cae en picado (la física sólo
## avanza en el suelo). Se echa atrás al despegar, se inclina hacia delante al
## caer y se aplasta al aterrizar.
func _leap_arc(time: float, height: float) -> void:
	if _leap_tween:
		_leap_tween.kill()
	var rig := _model.rig
	var spin := _model.spin
	var up := time * 0.5
	var down := time - up
	_leap_tween = create_tween()
	_leap_tween.tween_property(rig, "position:y", height, up).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_leap_tween.parallel().tween_property(spin, "rotation:x", -0.25, up).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_leap_tween.tween_property(rig, "position:y", 0.0, down).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_leap_tween.parallel().tween_property(spin, "rotation:x", 0.4, down).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_leap_tween.tween_callback(func() -> void:
		rig.scale = Vector3(1.3, 0.68, 1.3)
		_spawn_landing_dust())
	_leap_tween.tween_property(spin, "rotation:x", 0.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_leap_tween.parallel().tween_property(rig, "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _spawn_landing_dust() -> void:
	CombatFX.burst(_player.global_position + Vector3(0, 0.1, 0), Color(0.92, 0.85, 0.7), 12, 3.0, 0.2, 0.5, -3.0, 85.0)


# --- Esquivar ------------------------------------------------------------------------------

func _on_dodge_started(_direction: Vector3) -> void:
	if _leap_tween:
		_leap_tween.kill()
		_model.rig.position.y = 0.0
	if _squash_tween:
		_squash_tween.kill()
	_stop_twist()
	if _dodge_tween:
		_dodge_tween.kill()
	for trail in _trails:
		trail.clear()
	_full_is_attack = false
	if _player.dodge.blinking:
		_blink()
		return
	_play(HeroClips.DODGE, true, 0.0, _player.dodge.duration)
	_roll(_player.dodge.duration)
	_model.rig.scale = Vector3(1.12, 0.86, 1.12)
	_dodge_tween = create_tween()
	_dodge_tween.tween_property(_model.rig, "scale", Vector3.ONE, _player.dodge.duration * 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_dodge_tween.tween_interval(_player.dodge.duration * 0.3)
	_dodge_tween.tween_callback(_land_dodge)
	CombatFX.burst(_player.global_position + Vector3(0, 0.15, 0), Color(0.85, 0.75, 0.6), 10, 2.5, 0.16, 0.4, -4.0, 80.0)


## Parpadeo del mago (v0.64.0): el cuerpo se encoge en un destello violeta, desaparece
## mientras recorre el salto y reaparece estirándose al otro lado, con un anillo.
func _blink() -> void:
	if _roll_tween:
		_roll_tween.kill()
	_model.spin.rotation = Vector3.ZERO
	_model.spin.scale = Vector3.ONE
	var gone := _player.dodge.blink_duration
	var from := _player.global_position
	CombatFX.burst(from + Vector3(0, 0.9, 0), BLINK_COLOR * 1.25, 12, 3.0, 0.09, 0.3, 0.0, 180.0)
	CombatFX.shockwave(from, Color(BLINK_COLOR, 0.8), 1.1, 0.22)
	_model.rig.scale = Vector3(0.55, 1.35, 0.55)
	_dodge_tween = create_tween()
	_dodge_tween.tween_property(_model.rig, "scale", Vector3(0.1, 1.6, 0.1), gone * 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_dodge_tween.tween_callback(func() -> void: _model.visible = false)
	_dodge_tween.tween_interval(gone * 0.65)
	_dodge_tween.tween_callback(_land_blink)


func _land_blink() -> void:
	_model.visible = true
	if _dead:
		_model.rig.scale = Vector3.ONE
		return
	var at := _player.global_position
	CombatFX.burst(at + Vector3(0, 0.9, 0), BLINK_COLOR * 1.25, 14, 3.2, 0.09, 0.32, 0.0, 180.0)
	CombatFX.shockwave(at, Color(BLINK_COLOR, 0.9), 1.4, 0.28)
	_model.rig.scale = Vector3(1.35, 0.7, 1.35)
	_dodge_tween = create_tween()
	_dodge_tween.tween_property(_model.rig, "scale", Vector3.ONE, 0.28).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## Voltereta hacia delante: el cuerpo gira una vuelta entera sobre su centro y se
## encoge como una bola mientras está boca abajo.
func _roll(duration: float) -> void:
	if _roll_tween:
		_roll_tween.kill()
	var spin := _model.spin
	spin.rotation = Vector3.ZERO
	spin.scale = Vector3.ONE
	var turn := duration * 0.82
	_roll_tween = create_tween().set_parallel(true)
	_roll_tween.tween_property(spin, "rotation:x", TAU, turn).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_roll_tween.tween_property(spin, "scale", Vector3(0.82, 0.68, 0.82), turn * 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_roll_tween.tween_property(spin, "scale", Vector3.ONE, turn * 0.4).set_delay(turn * 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_roll_tween.chain().tween_callback(func() -> void: spin.rotation = Vector3.ZERO)


## Fin de la esquiva: aterriza con un pequeño aplastamiento y polvo.
func _land_dodge() -> void:
	if _dead:
		return
	CombatFX.burst(_player.global_position + Vector3(0, 0.1, 0), Color(0.85, 0.75, 0.6), 7, 1.8, 0.13, 0.35, -3.0, 70.0)
	_dodge_tween = create_tween()
	_dodge_tween.tween_property(_model.rig, "scale", Vector3(1.1, 0.88, 1.1), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_dodge_tween.tween_property(_model.rig, "scale", Vector3.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Estelas ------------------------------------------------------------------------------

## Una estela por hoja del arma, del color de sus tajos.
func _rebuild_trails() -> void:
	for trail in _trails:
		trail.queue_free()
	_trails.clear()
	var data := _player.equipment.get_weapon_data()
	for segment: Array in _model.get_trail_segments():
		var trail := WeaponTrail.new()
		trail.name = "WeaponTrail"
		trail.color = data.slash_color if data else Color(0.75, 0.92, 1.0)
		if data and data.style == WeaponData.Style.STAFF:
			trail.lifetime = 0.22
		add_child(trail)
		trail.setup(segment[0], segment[1], segment[2])
		_trails.append(trail)


## Hacia qué lado barre la hoja ahora mismo, mirando hacia `aim`: +1 de izquierda a
## derecha del héroe, -1 de derecha a izquierda, 0 si no se sabe (v0.66.0: el tajo sigue
## al arma; cada golpe de la serie barre hacia un lado).
func blade_sweep(aim: Vector3) -> float:
	var right := aim.cross(Vector3.UP)
	right.y = 0.0
	if right.length_squared() < 0.0001:
		return 0.0
	var motion := Vector3.ZERO
	for trail in _trails:
		motion += trail.tip_motion()
	var side := motion.dot(right.normalized())
	return 0.0 if absf(side) < 0.05 else signf(side)


# --- Daño y muerte ---------------------------------------------------------------------------

## Gesto de beber una poción (v0.62.1): capa superior (se puede andar mientras), con
## un frasco del color de la poción en la mano izquierda; lo que lleve en esa mano se
## esconde mientras tanto.
func play_drink(color: Color) -> void:
	HeroClips.ensure_drink(_model.skeleton)
	if not HeroClips.has(HeroClips.DRINK):
		return
	_play(HeroClips.DRINK, false, 0.0, HeroClips.DRINK_LENGTH)
	_model.show_flask(color, HeroClips.DRINK_LENGTH)


func play_hurt() -> void:
	_model.flash(Color(1.0, 0.25, 0.25, 0.75), 0.12)
	# El respingo sólo si no interrumpe un golpe o una habilidad.
	if not is_playing_action():
		_play(HeroClips.HURT, false, 0.0, 0.38)
	if _squash_tween:
		_squash_tween.kill()
	_squash_tween = create_tween()
	_squash_tween.tween_property(_model.rig, "scale", Vector3(1.12, 0.88, 1.12), 0.05)
	_squash_tween.tween_property(_model.rig, "scale", Vector3.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func play_death() -> void:
	_dead = true
	_model.rig.rotation = Vector3.ZERO
	if _run_dust:
		_run_dust.emitting = false
	for trail in _trails:
		trail.emitting = false
	if _dodge_tween:
		_dodge_tween.kill()
	_model.visible = true
	if _squash_tween:
		_squash_tween.kill()
	if _roll_tween:
		_roll_tween.kill()
	if _leap_tween:
		_leap_tween.kill()
	_model.rig.position.y = 0.0
	_model.rig.scale = Vector3.ONE
	_model.spin.rotation = Vector3.ZERO
	_model.spin.scale = Vector3.ONE
	_tree.set(&"parameters/upper/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	_tree.set(&"parameters/full/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	_tree.set(&"parameters/loco/blend_position", Vector2.ZERO)
	_tree.set(&"parameters/death_seek/seek_request", 0.0)
	_death_tween = create_tween()
	_death_tween.tween_method(_set_death_blend, 0.0, 1.0, 0.12)


func _set_death_blend(amount: float) -> void:
	_tree.set(&"parameters/death/blend_amount", amount)
