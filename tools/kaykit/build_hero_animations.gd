extends SceneTree
## Herramienta (no forma parte del juego): genera la biblioteca de animaciones
## del héroe a partir de los .glb de "KayKit Character Animations" (CC0).
##
##   godot --headless --path . --script res://tools/kaykit/build_hero_animations.gd -- <carpeta Rig_Medium>
##
## <carpeta Rig_Medium> es Animations/gltf/Rig_Medium del paquete descomprimido
## (no se guarda en el repositorio). Sólo copia los clips que usa el juego, quita
## el desplazamiento de la raíz (el movimiento lo hace la física), mide el
## fotograma de impacto de cada ataque (máxima velocidad de la punta del arma)
## y guarda la biblioteca comprimida en OUTPUT.

const OUTPUT := "res://assets/characters/kaykit/hero_animations.res"
const SKELETON := "Rig_Medium/Skeleton3D"

## Archivo → clips que se conservan.
const CLIPS := {
	"Rig_Medium_General.glb": ["Idle_A", "Idle_B", "Hit_A", "Hit_B", "Death_A", "Throw", "Spawn_Ground"],
	"Rig_Medium_MovementBasic.glb": ["Running_A", "Walking_A"],
	"Rig_Medium_MovementAdvanced.glb": ["Dodge_Forward", "Dodge_Backward", "Dodge_Left", "Dodge_Right",
		"Running_Strafe_Left", "Running_Strafe_Right", "Walking_Backwards"],
	"Rig_Medium_CombatMelee.glb": ["Melee_1H_Attack_Chop", "Melee_1H_Attack_Jump_Chop",
		"Melee_1H_Attack_Slice_Diagonal", "Melee_1H_Attack_Slice_Horizontal", "Melee_1H_Attack_Stab",
		"Melee_2H_Attack_Chop", "Melee_2H_Attack_Slice", "Melee_2H_Attack_Spin", "Melee_2H_Attack_Spinning",
		"Melee_2H_Attack_Stab", "Melee_2H_Idle", "Melee_Block_Attack", "Melee_Dualwield_Attack_Chop",
		"Melee_Dualwield_Attack_Slice", "Melee_Dualwield_Attack_Stab", "Melee_Unarmed_Attack_Kick"],
	"Rig_Medium_CombatRanged.glb": ["Ranged_Magic_Shoot", "Ranged_Magic_Spellcasting", "Ranged_Magic_Raise",
		"Ranged_Magic_Spellcasting_Long"],
}

## Clips sin bucle (el resto: locomoción y esperas, en bucle).
const LOOPING := ["Idle_A", "Idle_B", "Running_A", "Walking_A", "Running_Strafe_Left",
	"Running_Strafe_Right", "Walking_Backwards", "Melee_2H_Idle", "Melee_2H_Attack_Spinning",
	"Ranged_Magic_Spellcasting"]

## Longitud aproximada del arma desde el hueco de la mano (para medir la punta).
const TIP := 0.9


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Falta la carpeta Rig_Medium de KayKit Character Animations")
		quit(1)
		return
	var folder: String = args[0]
	var library := AnimationLibrary.new()
	var probe: Node3D = null
	for file: String in CLIPS:
		var scene := _load(folder.path_join(file))
		if scene == null:
			quit(1)
			return
		var player := scene.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		for clip: String in CLIPS[file]:
			if not player.has_animation(clip):
				push_error("%s no tiene %s" % [file, clip])
				quit(1)
				return
			library.add_animation(clip, _clean(player.get_animation(clip).duplicate(true) as Animation, clip))
		if probe == null:
			probe = scene
		else:
			scene.free()

	# Fotograma de impacto, medido sobre el esqueleto (cinemática directa con las pistas).
	var skeleton := probe.get_node(SKELETON) as Skeleton3D
	for clip: StringName in library.get_animation_list():
		var anim := library.get_animation(clip)
		if String(clip).begins_with("Melee_") or String(clip).begins_with("Ranged_") or clip == &"Throw":
			var contact := _measure_contact(anim, skeleton)
			anim.set_meta(&"contact", contact)
			print("%-34s %.2f s  impacto %.2f s (%.0f %%)" % [clip, anim.length, contact, 100.0 * contact / anim.length])

	for clip: StringName in library.get_animation_list():
		library.get_animation(clip).compress()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT.get_base_dir()))
	var error := ResourceSaver.save(library, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	print("Guardado %s (%d clips): %s" % [OUTPUT, library.get_animation_list().size(), error_string(error)])
	probe.queue_free()
	quit(0 if error == OK else 1)


func _load(path: String) -> Node3D:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var error := document.append_from_file(path, state)
	if error != OK:
		push_error("No se pudo leer %s: %s" % [path, error_string(error)])
		return null
	return document.generate_scene(state) as Node3D


## Quita la traslación de la raíz y fija el bucle.
func _clean(anim: Animation, clip: String) -> Animation:
	for i in range(anim.get_track_count() - 1, -1, -1):
		if anim.track_get_path(i) == NodePath(SKELETON + ":root") and anim.track_get_type(i) == Animation.TYPE_POSITION_3D:
			anim.remove_track(i)
	anim.loop_mode = Animation.LOOP_LINEAR if clip in LOOPING else Animation.LOOP_NONE
	return anim


## Instante de máxima velocidad de la punta del arma (mano derecha o izquierda).
func _measure_contact(anim: Animation, skeleton: Skeleton3D) -> float:
	var hands := [skeleton.find_bone("handslot.r"), skeleton.find_bone("handslot.l")]
	var step := 1.0 / 60.0
	var previous: Array = []
	var best_speed := -1.0
	var best_time := anim.length * 0.4
	var t := 0.0
	while t <= anim.length:
		var tips: Array = []
		for bone: int in hands:
			var pose := _global_pose(anim, skeleton, bone, t)
			tips.append(pose.origin + pose.basis.y.normalized() * TIP)
		if not previous.is_empty():
			for i in tips.size():
				var speed: float = ((tips[i] as Vector3) - (previous[i] as Vector3)).length() / step
				if speed > best_speed and t < anim.length * 0.85:
					best_speed = speed
					best_time = t
		previous = tips
		t += step
	return best_time


## Pose global de un hueso en el instante `t`, componiendo las pistas de la cadena.
func _global_pose(anim: Animation, skeleton: Skeleton3D, bone: int, t: float) -> Transform3D:
	var pose := Transform3D.IDENTITY
	while bone >= 0:
		var name := skeleton.get_bone_name(bone)
		var rest := skeleton.get_bone_rest(bone)
		var origin := rest.origin
		var rotation := rest.basis.get_rotation_quaternion()
		var scale := rest.basis.get_scale()
		var path := NodePath(SKELETON + ":" + name)
		var track := anim.find_track(path, Animation.TYPE_POSITION_3D)
		if track >= 0:
			origin = anim.position_track_interpolate(track, t)
		track = anim.find_track(path, Animation.TYPE_ROTATION_3D)
		if track >= 0:
			rotation = anim.rotation_track_interpolate(track, t)
		track = anim.find_track(path, Animation.TYPE_SCALE_3D)
		if track >= 0:
			scale = anim.scale_track_interpolate(track, t)
		pose = Transform3D(Basis(rotation).scaled(scale), origin) * pose
		bone = skeleton.get_bone_parent(bone)
	return pose
