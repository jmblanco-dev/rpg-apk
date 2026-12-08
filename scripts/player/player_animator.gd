class_name PlayerAnimator
extends Node
## Animación del héroe. Sólo LEE el estado del jugador y sus señales; no toma
## decisiones de juego.
##
## Dos capas:
##   1. Articulaciones: AnimationPlayer con la biblioteca de HeroAnimations (una
##      por arma) y un AnimationTree que la mezcla:
##        locomoción (BlendSpace2D en 8 direcciones, relativa a donde mira)
##          → "upper"  OneShot filtrado al tren superior (ataques, daño): las piernas siguen corriendo
##          → "full"   OneShot de cuerpo entero (rodar, habilidades, torbellino)
##          → "death"  Blend2 que se queda en la pose de muerte
##   2. Procedural encima: aplastamiento/estiramiento de `Rig`, estelas del arma,
##      imágenes residuales y polvo al rodar.
##
## El golpe se sincroniza con el daño: los clips de ataque llevan el impacto en
## `impact_point / swing_portion` y se reproducen a la duración real del golpe.

const UPPER_FADE_IN := 0.04
const UPPER_FADE_OUT := 0.12
const FULL_FADE_IN := 0.05
## Ha de ser menor que el margen que deja HeroAnimations tras cada vuelta completa.
const FULL_FADE_OUT := 0.08
const GHOST_INTERVAL := 0.09

var _player: Player
var _model: KnightModel
var _anim_player: AnimationPlayer
var _tree: AnimationTree
var _upper_anim: AnimationNodeAnimation
var _full_anim: AnimationNodeAnimation
var _dead: bool = false
var _ghost_timer: float = 0.0
var _squash_tween: Tween
var _dodge_tween: Tween
var _death_tween: Tween
var _trails: Array[WeaponTrail] = []
var _blend := Vector2.ZERO


func setup(player: Player) -> void:
	_player = player
	_model = player.model
	_build_tree()
	player.combat.attack_started.connect(_on_attack_started)
	player.dodge.dodge_started.connect(_on_dodge_started)
	player.skills.skill_started.connect(_on_skill_started)
	on_weapon_changed()


## Pose de reposo de un estilo para la vista previa del héroe:
## [hombro derecho, hombro izquierdo, codo derecho, codo izquierdo].
static func rest_pose(style: WeaponData.Style) -> Array:
	var pose := HeroAnimations.rest_pose(style)
	return [pose["arm_r"], pose["arm_l"], pose["elbow_r"], pose["elbow_l"]]


## Nueva arma: biblioteca de su estilo y habilidades, y estelas para sus hojas.
func on_weapon_changed() -> void:
	var data := _player.equipment.get_weapon_data()
	if _anim_player.has_animation_library(&""):
		_anim_player.remove_animation_library(&"")
	_anim_player.add_animation_library(&"", HeroAnimations.build_library(data, _player.dodge.duration, _contact()))
	_tree.set(&"parameters/upper/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	_tree.set(&"parameters/full/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	_rebuild_trails()


## Hay un golpe, habilidad, voltereta o respingo en curso.
func is_playing_action() -> bool:
	return bool(_tree.get(&"parameters/upper/active")) or bool(_tree.get(&"parameters/full/active"))


## Animación que está sonando en la capa indicada ("upper" o "full"), o "" si ninguna.
func current_action(layer: StringName) -> StringName:
	if not bool(_tree.get("parameters/%s/active" % layer)):
		return &""
	return (_full_anim if layer == &"full" else _upper_anim).animation


## Fracción del clip de ataque en la que cae el daño.
func _contact() -> float:
	return clampf(_player.combat.impact_point / _player.combat.swing_portion, 0.2, 0.9)


# --- Árbol de animación -------------------------------------------------------------

func _build_tree() -> void:
	_anim_player = AnimationPlayer.new()
	_anim_player.name = "AnimationPlayer"
	add_child(_anim_player)
	_anim_player.root_node = _anim_player.get_path_to(_model)

	var root := AnimationNodeBlendTree.new()
	var loco := AnimationNodeBlendSpace2D.new()
	loco.sync = true
	loco.add_blend_point(_clip(&"idle"), Vector2.ZERO, -1, &"idle")
	# +Y = hacia donde mira; +X = hacia +X del modelo (izquierda del héroe).
	loco.add_blend_point(_clip(&"run_fwd"), Vector2(0, 1), -1, &"run_fwd")
	loco.add_blend_point(_clip(&"run_back"), Vector2(0, -1), -1, &"run_back")
	loco.add_blend_point(_clip(&"run_left"), Vector2(1, 0), -1, &"run_left")
	loco.add_blend_point(_clip(&"run_right"), Vector2(-1, 0), -1, &"run_right")
	root.add_node(&"loco", loco)
	root.add_node(&"loco_speed", AnimationNodeTimeScale.new())
	root.connect_node(&"loco_speed", 0, &"loco")

	var upper := AnimationNodeOneShot.new()
	upper.fadein_time = UPPER_FADE_IN
	upper.fadeout_time = UPPER_FADE_OUT
	upper.filter_enabled = true
	for path in HeroAnimations.upper_body_paths():
		upper.set_filter_path(path, true)
	_upper_anim = _clip(&"attack_a")
	root.add_node(&"upper", upper)
	root.add_node(&"upper_anim", _upper_anim)
	root.add_node(&"upper_speed", AnimationNodeTimeScale.new())
	root.connect_node(&"upper_speed", 0, &"upper_anim")
	root.connect_node(&"upper", 0, &"loco_speed")
	root.connect_node(&"upper", 1, &"upper_speed")

	var full := AnimationNodeOneShot.new()
	full.fadein_time = FULL_FADE_IN
	full.fadeout_time = FULL_FADE_OUT
	_full_anim = _clip(&"roll")
	root.add_node(&"full", full)
	root.add_node(&"full_anim", _full_anim)
	root.add_node(&"full_speed", AnimationNodeTimeScale.new())
	root.connect_node(&"full_speed", 0, &"full_anim")
	root.connect_node(&"full", 0, &"upper")
	root.connect_node(&"full", 1, &"full_speed")

	root.add_node(&"death", AnimationNodeBlend2.new())
	root.add_node(&"death_anim", _clip(&"death"))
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
	_tree.root_node = _tree.get_path_to(_model)
	_tree.active = true
	_tree.set(&"parameters/death/blend_amount", 0.0)


static func _clip(animation: StringName) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = animation
	return node


## Reproduce `animation` en la capa superior (filtrada) o de cuerpo entero.
## `duration` > 0 la estira o comprime para que dure exactamente eso.
func _play(animation: StringName, full_body: bool, duration: float = 0.0) -> void:
	if not _anim_player.has_animation(animation):
		return
	var length := _anim_player.get_animation(animation).length
	var layer := "full" if full_body else "upper"
	(_full_anim if full_body else _upper_anim).animation = animation
	_tree.set("parameters/%s_speed/scale" % layer, length / duration if duration > 0.0 else 1.0)
	if full_body:
		_tree.set(&"parameters/upper/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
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
	_tree.set(&"parameters/loco_speed/scale", lerpf(1.0, 1.15, _blend.length()))

	var trail_on := (_player.combat.is_attacking or _player.skills.is_active()) and not _player.dodge.is_active
	for trail in _trails:
		trail.emitting = trail_on

	if _player.dodge.is_active:
		_ghost_timer -= delta
		if _ghost_timer <= 0.0:
			_ghost_timer = GHOST_INTERVAL
			CombatFX.afterimage(_model)
	else:
		_ghost_timer = 0.0


# --- Ataques y habilidades ----------------------------------------------------------------

func _on_attack_started(_target: Enemy, duration: float, finisher: bool, combo_index: int) -> void:
	var data := _player.equipment.get_weapon_data()
	if finisher:
		_play(&"finisher", HeroAnimations.is_full_body_finisher(data), duration)
	else:
		_play(&"attack_a" if combo_index % 2 == 0 else &"attack_b", false, duration)
	_squash_strike(duration, finisher, data)


## Squash al cargar y stretch al soltar el golpe, más marcado cuanto más pesa el arma.
func _squash_strike(duration: float, finisher: bool, data: WeaponData) -> void:
	if _squash_tween:
		_squash_tween.kill()
	var weight := data.hit_weight if data else 1.0
	var k := (1.6 if finisher else 1.0) * clampf(weight, 0.5, 1.8)
	var contact := _contact()
	_squash_tween = create_tween()
	_squash_tween.tween_property(_model.rig, "scale", Vector3(1.0 + 0.04 * k, 1.0 - 0.06 * k, 1.0 + 0.04 * k), duration * contact * 0.86).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_squash_tween.tween_property(_model.rig, "scale", Vector3(1.0 - 0.04 * k, 1.0 + 0.08 * k, 1.0 - 0.04 * k), duration * contact * 0.14).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	_squash_tween.tween_property(_model.rig, "scale", Vector3.ONE, duration * (1.0 - contact)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_skill_started(_skill: WeaponSkill, slot: PlayerSkill.Slot) -> void:
	_play(&"skill_main" if slot == PlayerSkill.Slot.MAIN else &"skill_secondary", true)


# --- Rodar ------------------------------------------------------------------------------------

func _on_dodge_started(_direction: Vector3) -> void:
	if _squash_tween:
		_squash_tween.kill()
	if _dodge_tween:
		_dodge_tween.kill()
	for trail in _trails:
		trail.clear()
	_play(&"roll", true, _player.dodge.duration)
	_model.rig.scale = Vector3(1.15, 0.82, 1.15)
	_dodge_tween = create_tween()
	_dodge_tween.tween_property(_model.rig, "scale", Vector3.ONE, _player.dodge.duration * 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_dodge_tween.tween_interval(_player.dodge.duration * 0.26)
	_dodge_tween.tween_callback(_land_roll)
	CombatFX.burst(_player.global_position + Vector3(0, 0.15, 0), Color(0.85, 0.75, 0.6), 10, 2.5, 0.16, 0.4, -4.0, 80.0)


## Fin de la voltereta: aterriza con un pequeño aplastamiento y polvo.
func _land_roll() -> void:
	if _dead:
		return
	CombatFX.burst(_player.global_position + Vector3(0, 0.1, 0), Color(0.85, 0.75, 0.6), 7, 1.8, 0.13, 0.35, -3.0, 70.0)
	_dodge_tween = create_tween()
	_dodge_tween.tween_property(_model.rig, "scale", Vector3(1.12, 0.86, 1.12), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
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


# --- Daño y muerte ---------------------------------------------------------------------------

func play_hurt() -> void:
	_model.flash(Color(1.0, 0.25, 0.25, 0.75), 0.12)
	# El respingo sólo si no interrumpe un golpe o una habilidad.
	if not is_playing_action():
		_play(&"hurt", false)
	if _squash_tween:
		_squash_tween.kill()
	_squash_tween = create_tween()
	_squash_tween.tween_property(_model.rig, "scale", Vector3(1.15, 0.85, 1.15), 0.05)
	_squash_tween.tween_property(_model.rig, "scale", Vector3.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func play_death() -> void:
	_dead = true
	for trail in _trails:
		trail.emitting = false
	if _dodge_tween:
		_dodge_tween.kill()
	if _squash_tween:
		_squash_tween.kill()
	_model.rig.scale = Vector3.ONE
	_tree.set(&"parameters/upper/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	_tree.set(&"parameters/full/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	_tree.set(&"parameters/loco/blend_position", Vector2.ZERO)
	_tree.set(&"parameters/death_seek/seek_request", 0.0)
	_death_tween = create_tween()
	_death_tween.tween_method(_set_death_blend, 0.0, 1.0, 0.1)


func _set_death_blend(amount: float) -> void:
	_tree.set(&"parameters/death/blend_amount", amount)
