class_name HeroPortrait
extends SubViewport
## Retrato del héroe: renderiza la cabeza del personaje KayKit en su propio
## mundo durante unos pocos frames y luego deja de dibujar. Coste casi nulo
## durante la partida: el HUD sólo pinta la textura resultante.

signal rendered

const SIZE := 160
## Frames que se dejan renderizar (el modelo y la pose tardan uno o dos en asentarse).
const RENDER_FRAMES := 4

var _model: HeroModel
var _pivot: Node3D
var _anim_player: AnimationPlayer
var _frames_left: int = 0


func _init() -> void:
	size = Vector2i(SIZE, SIZE)
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_2X
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	_build_world()


## Muestra a este héroe. Se puede llamar antes de entrar en el árbol.
func show_hero(appearance: HeroAppearance, weapon: WeaponData, outfit: Dictionary = {}) -> void:
	_model.apply_outfit(outfit if not outfit.is_empty() else Wardrobe.outfit(null))
	_model.apply_appearance(appearance)
	_model.set_weapon_visual(WeaponInstance.create(weapon if weapon else WeaponCatalog.get_default().get_fallback()))
	if _anim_player == null:
		_anim_player = AnimationPlayer.new()
		_pivot.add_child(_anim_player)
		_anim_player.add_animation_library(&"", HeroClips.library())
	_anim_player.root_node = _anim_player.get_path_to(_model.character)
	_anim_player.play(HeroClips.idle(_model.style), 0.0)
	_anim_player.seek(0.3, true)
	_anim_player.pause()
	_frames_left = RENDER_FRAMES
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	set_process(true)


func _process(_delta: float) -> void:
	if _frames_left <= 0:
		return
	_frames_left -= 1
	if _frames_left == 0:
		render_target_update_mode = SubViewport.UPDATE_DISABLED
		set_process(false)
		rendered.emit()


func _build_world() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.78, 0.76, 0.92)
	environment.ambient_light_energy = 0.75
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world_env := WorldEnvironment.new()
	world_env.environment = environment
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, 25, 0)
	sun.light_energy = 0.9
	sun.light_color = Color(1.0, 0.95, 0.86)
	add_child(sun)

	# Plano medio corto: cabeza y hombros, girado un poco hacia la cámara.
	var camera := Camera3D.new()
	camera.fov = 24.0
	var eye := Vector3(0.35, 1.45, 3.2)
	camera.transform = Transform3D(Basis.looking_at(Vector3(0, 1.12, 0) - eye), eye)
	add_child(camera)

	_pivot = Node3D.new()
	_pivot.rotation.y = 0.25
	add_child(_pivot)
	_model = HeroModel.new()
	_pivot.add_child(_model)
