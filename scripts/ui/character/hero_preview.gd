class_name HeroPreview
extends SubViewportContainer
## Vista previa 3D del héroe sobre un pedestal, en su propio mundo.
## Gira sola despacio; se puede arrastrar para girarla. Se usa en la creación
## del personaje y en la ficha. Sólo visual.

@export var auto_rotate_speed: float = 0.35
@export var camera_distance: float = 4.2:
	set(value):
		camera_distance = value
		if _camera:
			var eye := Vector3(0, 1.35, value)
			_camera.transform = Transform3D(Basis.looking_at(Vector3(0, 0.85, 0) - eye), eye)

var _viewport: SubViewport
var _turntable: Node3D
var _model: HeroModel
var _anim_player: AnimationPlayer
var _time: float = 0.0
var _yaw: float = 0.35
var _dragging: bool = false
var _idle_after_drag: float = 0.0
var _pending: HeroAppearance
var _camera: Camera3D
## Segundos que quedan mostrando la cara (de frente y sin nada en la cabeza).
var _peek: float = 0.0


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_2X
	add_child(_viewport)
	_build_world()


## Arma que se muestra (null: la predeterminada del catálogo). Fijar antes de set_appearance.
var weapon_data: WeaponData
## Calidad del arma mostrada.
var weapon_quality: int = WeaponQuality.Grade.COMMON
## Prendas puestas (Wardrobe.outfit). Fijar antes de set_appearance o con set_gear.
var outfit: Dictionary = {}


## Actualiza arma y prendas sin cambiar de personaje.
func set_gear(weapon: WeaponData, quality: int, worn: Dictionary) -> void:
	weapon_data = weapon
	weapon_quality = quality
	outfit = worn
	if is_node_ready() and _model and _model.rig:
		_model.apply_outfit(outfit)
		_model.set_weapon_visual(WeaponInstance.create(weapon_data if weapon_data else WeaponCatalog.get_default().get_fallback(), weapon_quality))
		_play_idle()


## v1.0.1: en un hueco estrecho y alto (pantallas 4:3) la cámara se aleja para que el héroe
## quepa a lo ancho. `room`: alto entre ancho a partir del cual empieza (1 / room).
func fit_narrow(room: float) -> void:
	var base := camera_distance
	resized.connect(func() -> void:
		camera_distance = base * clampf(size.y / maxf(size.x, 1.0) * room, 1.0, 1.9))


func _ready() -> void:
	if _pending:
		set_appearance(_pending)


func set_appearance(appearance: HeroAppearance) -> void:
	if not is_node_ready():
		_pending = appearance
		return
	_pending = null
	_model.apply_outfit(outfit if not outfit.is_empty() else Wardrobe.outfit(null))
	_model.apply_appearance(appearance)
	var shown := weapon_data if weapon_data else WeaponCatalog.get_default().get_fallback()
	_model.set_weapon_visual(WeaponInstance.create(shown, weapon_quality))
	_play_idle()
	# Pequeño salto al cambiar, para que se note.
	_model.scale = Vector3(1.12, 0.88, 1.12)
	var tween := create_tween()
	tween.tween_property(_model, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Enseña la cara un momento: gira al héroe de frente y le quita lo de la cabeza
## (al elegir sexo o cara, que con capucha y máscara apenas se verían).
func peek_face(seconds: float = 2.4) -> void:
	if not is_node_ready() or _model == null or _model.rig == null:
		return
	_peek = seconds
	var bare := outfit.duplicate() if not outfit.is_empty() else Wardrobe.outfit(null)
	bare.erase(GearSlot.Slot.HEAD)
	_model.apply_outfit(bare)
	# Al frente por el camino corto.
	_yaw = wrapf(_yaw, -PI, PI)


func _process(delta: float) -> void:
	_time += delta
	if _peek > 0.0:
		_peek -= delta
		if not _dragging:
			_yaw = lerpf(_yaw, 0.0, minf(1.0, delta * 6.0))
		if _peek <= 0.0:
			_model.apply_outfit(outfit if not outfit.is_empty() else Wardrobe.outfit(null))
		_turntable.rotation.y = _yaw
		return
	if not _dragging:
		_idle_after_drag = maxf(0.0, _idle_after_drag - delta)
		if _idle_after_drag <= 0.0:
			_yaw += auto_rotate_speed * delta
	_turntable.rotation.y = _yaw


func _gui_input(event: InputEvent) -> void:
	if UiStyle.is_emulated(event):
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		_idle_after_drag = 2.0
	elif event is InputEventScreenTouch:
		_dragging = event.pressed
		_idle_after_drag = 2.0
	elif event is InputEventMouseMotion and _dragging:
		_yaw += event.relative.x * 0.012
	elif event is InputEventScreenDrag:
		_yaw += event.relative.x * 0.012


## Espera del arma mostrada, sobre el personaje actual (se recrea al cambiarlo).
func _play_idle() -> void:
	if _anim_player == null:
		_anim_player = AnimationPlayer.new()
		_anim_player.name = "AnimationPlayer"
		_turntable.add_child(_anim_player)
		_anim_player.add_animation_library(&"", HeroClips.library())
	_anim_player.root_node = _anim_player.get_path_to(_model.character)
	_anim_player.play(HeroClips.idle(_model.style), 0.0)
	_anim_player.seek(0.0, true)


func _build_world() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.72, 0.7, 0.9)
	environment.ambient_light_energy = 0.6
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world_env := WorldEnvironment.new()
	world_env.environment = environment
	_viewport.add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	sun.light_energy = 0.8
	sun.light_color = Color(1.0, 0.95, 0.86)
	_viewport.add_child(sun)

	var camera := Camera3D.new()
	_camera = camera
	camera.fov = 32.0
	var eye := Vector3(0, 1.35, camera_distance)
	camera.transform = Transform3D(Basis.looking_at(Vector3(0, 0.85, 0) - eye), eye)
	_viewport.add_child(camera)

	# Pedestal: disco de piedra con borde dorado.
	var pedestal := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.95
	disc.bottom_radius = 1.05
	disc.height = 0.22
	disc.radial_segments = 40
	pedestal.mesh = disc
	pedestal.material_override = ToonMaterials.toon(Color(0.42, 0.4, 0.55), 0.3, true)
	pedestal.position.y = -0.11
	_viewport.add_child(pedestal)
	var rim := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.93
	ring.outer_radius = 1.0
	ring.rings = 40
	rim.mesh = ring
	rim.material_override = ToonMaterials.toon(UiStyle.GOLD, 0.4, false, UiStyle.GOLD, 0.4)
	rim.position.y = 0.0
	_viewport.add_child(rim)

	_turntable = Node3D.new()
	_viewport.add_child(_turntable)
	_model = HeroModel.new()
	_turntable.add_child(_model)
