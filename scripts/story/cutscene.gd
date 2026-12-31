class_name Cutscene
extends CanvasLayer
## Director de escenas (v1.3). Una escena corta dentro del juego: el héroe se queda quieto
## y no recibe daño, los enemigos esperan, el HUD se aparta, entran dos bandas negras y la
## cámara viaja a donde se le diga. Se puede saltar con el botón «Saltar».
##
##   var scene := Cutscene.open(director)     # null si ahora no se puede: sigue sin escena
##   await scene.look(punto, 0.15, 1.2)       # la cámara va allí (zoom > 0 acerca)
##   scene.card("TÍTULO", "Subtítulo", color)
##   await scene.hold(2.0)
##   await scene.close()                      # todo vuelve a su sitio
##
## Quien la escribe (RegionScenes) hace los cambios de juego entre espera y espera: si se
## salta, las esperas acaban al instante y los cambios ocurren igual.

const BAR := 78.0
const FADE := 0.3
const LAYER := 20

## Las pruebas las apagan (el juego sigue sin escenas).
static var enabled := true
## La que está en marcha (sólo una a la vez).
static var current: Cutscene

var skipped := false

var _director: RegionDirector
var _player: Player
var _camera: IsoCamera
var _hud: Hud
var _alphas := {}
var _held: Array[Enemy] = []
var _was_scripted := false
var _was_invulnerable := false
var _restored := false
var _say_top := 236.0
var _lamps: Array[OmniLight3D] = []
var _root: Control
var _top: ColorRect
var _bottom: ColorRect
var _title: Label
var _subtitle: Label
var _skip: Button


## Empieza una escena, o devuelve null si no es momento (otra en marcha, héroe caído, un
## menú abierto, el juego en pausa).
static func open(director: RegionDirector) -> Cutscene:
	if not enabled or current != null or director == null or not director.is_inside_tree():
		return null
	var hero := director.player
	var hud := director.hud
	if hero == null or hud == null or hero.health.is_dead or hero.scripted:
		return null
	if director.get_tree().paused or hud.has_open_screen():
		return null
	var camera := director.get_viewport().get_camera_3d() as IsoCamera
	if camera == null:
		return null
	var scene := Cutscene.new()
	scene.name = "Cutscene"
	scene._director = director
	scene._player = hero
	scene._camera = camera
	scene._hud = hud
	current = scene
	director.add_child(scene)
	return scene


func _ready() -> void:
	layer = LAYER
	_build()
	_was_scripted = _player.scripted
	_was_invulnerable = _player.health.invulnerable
	_player.scripted = true
	_player.health.invulnerable = true
	# El HUD se aparta, menos la caja de diálogo.
	var fade := create_tween().set_parallel()
	for child in _hud.frame.get_children():
		var item := child as CanvasItem
		if item == null or item == _hud.dialogue:
			continue
		_alphas[item] = item.modulate.a
		fade.tween_property(item, "modulate:a", 0.0, FADE)
	_hud.enemy_bars.visible = false
	if _hud.objective_arrow:
		_hud.objective_arrow.muted = true
	# Lo que diga Lumo sale arriba, bajo la banda: el centro es de la escena.
	_say_top = _hud.dialogue.say_top
	_hud.dialogue.say_top = BAR + 14.0
	fade.tween_property(_top, "position:y", 0.0, FADE).from(-BAR)
	fade.tween_property(_bottom, "offset_top", -BAR, FADE).from(0.0)
	fade.tween_property(_skip, "modulate:a", 1.0, FADE).from(0.0)
	tree_exiting.connect(_restore)


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	_top = ColorRect.new()
	_top.color = Color.BLACK
	_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top.custom_minimum_size.y = BAR
	_top.size.y = BAR
	_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_top)
	_bottom = ColorRect.new()
	_bottom.color = Color.BLACK
	_bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom.offset_top = -BAR
	_bottom.offset_bottom = 0.0
	_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bottom)
	var texts := VBoxContainer.new()
	texts.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	texts.offset_top = -BAR - 118.0
	texts.offset_bottom = -BAR - 18.0
	texts.alignment = BoxContainer.ALIGNMENT_END
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_theme_constant_override("separation", 0)
	_root.add_child(texts)
	_title = UiStyle.make_label("", 38, UiStyle.GOLD, 10)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.modulate.a = 0.0
	texts.add_child(_title)
	_subtitle = UiStyle.make_label("", 20, Color.WHITE, 6)
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.modulate.a = 0.0
	texts.add_child(_subtitle)
	# «Saltar», arriba a la derecha, dentro de la zona segura.
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	SafeAreaFrame.pad(margin, 20.0, 10.0)
	_root.add_child(margin)
	_skip = UiStyle.make_button("Saltar", Color(0.32, 0.3, 0.4), Vector2(150, 56), 20)
	_skip.size_flags_horizontal = Control.SIZE_SHRINK_END
	_skip.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_skip.pressed.connect(skip)
	margin.add_child(_skip)


func _process(_delta: float) -> void:
	# Los enemigos esperan, también los que nacen durante la escena.
	# (Los hijos del generador, no el grupo: los que esperan bajo tierra no están en él.)
	for node in _director.spawner.get_children() + get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Enemy
		if enemy and not enemy.held:
			enemy.held = true
			_held.append(enemy)


func skip() -> void:
	skipped = true
	_skip.disabled = true


## La cámara viaja a `point`. `zoom` 0.15 = un 15 % más cerca; negativo, se aleja.
func look(point: Vector3, zoom: float = 0.0, seconds: float = 1.1) -> void:
	_camera.scene_point = Vector3(point.x, point.y, point.z)
	_camera.scene_zoom = zoom
	await hold(seconds)


## Espera `seconds` (nada, si la escena se saltó).
func hold(seconds: float) -> void:
	var left := seconds
	while left > 0.0 and not skipped and is_inside_tree():
		await get_tree().process_frame
		left -= get_process_delta_time() / maxf(Engine.time_scale, 0.01)


## Una luz sólo para la escena (sin sombra); se va al cerrar.
func light(at: Vector3, color: Color, reach: float = 7.0, energy: float = 2.0) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = color
	lamp.omni_range = reach
	lamp.light_energy = 0.0
	lamp.shadow_enabled = false
	_director.arena.add_child(lamp)
	lamp.global_position = at
	lamp.create_tween().tween_property(lamp, "light_energy", energy, 0.6)
	_lamps.append(lamp)


## Rótulo sobre la banda de abajo.
func card(title: String, subtitle: String = "", color: Color = UiStyle.GOLD) -> void:
	_title.text = title
	_title.add_theme_color_override("font_color", color)
	_title.visible = title != ""
	_subtitle.text = subtitle
	if skipped:
		return
	var show := create_tween().set_parallel()
	show.tween_property(_title, "modulate:a", 1.0, 0.25)
	show.tween_property(_subtitle, "modulate:a", 1.0, 0.25).set_delay(0.15)


## Fin: la cámara vuelve con el héroe, las bandas se van y el HUD regresa.
func close() -> void:
	if _restored or not is_inside_tree():
		return
	_camera.scene_point = Vector3.INF
	_camera.scene_zoom = 0.0
	var out := create_tween().set_parallel()
	out.tween_property(_top, "position:y", -BAR, FADE)
	out.tween_property(_bottom, "offset_top", 0.0, FADE)
	for label: Label in [_title, _subtitle]:
		out.tween_property(label, "modulate:a", 0.0, FADE * 0.6)
	out.tween_property(_skip, "modulate:a", 0.0, FADE * 0.6)
	for item: CanvasItem in _alphas:
		if is_instance_valid(item):
			out.tween_property(item, "modulate:a", _alphas[item], FADE)
	await out.finished
	_restore()
	queue_free()


## Devuelve el control (también si la escena se va de golpe, al cambiar de lugar).
func _restore() -> void:
	if _restored:
		return
	_restored = true
	if current == self:
		current = null
	if is_instance_valid(_camera):
		_camera.scene_point = Vector3.INF
		_camera.scene_zoom = 0.0
	if is_instance_valid(_player):
		_player.scripted = _was_scripted
		_player.health.invulnerable = _was_invulnerable
	for enemy in _held:
		if is_instance_valid(enemy):
			enemy.held = false
	for lamp in _lamps:
		if is_instance_valid(lamp):
			lamp.queue_free()
	if is_instance_valid(_hud):
		for item: CanvasItem in _alphas:
			if is_instance_valid(item):
				item.modulate.a = _alphas[item]
		_hud.enemy_bars.visible = true
		if _hud.objective_arrow:
			_hud.objective_arrow.muted = false
		if _hud.dialogue:
			_hud.dialogue.say_top = _say_top
			_hud._on_talk_changed(_hud.dialogue.is_talking())
