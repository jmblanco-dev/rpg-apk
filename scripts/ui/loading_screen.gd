class_name LoadingScreen
extends Control
## Pantalla de carga de BRILLORIA. Carga la escena de juego en segundo plano y,
## mientras tanto, la ilustración del portal "despierta": se aclara con el
## progreso, el portal late con más fuerza y se encienden, uno a uno, los seis
## cristales primordiales junto a la barra.
##
## La abre `boot.gd` tras montar el parche de contenido. Al terminar no entra
## sola: aparece el botón «Comenzar» (también vale Intro o Espacio), que lleva a
## elegir una de las tres partidas (SlotScreen). Desde Ajustes, «Cambiar de partida»
## vuelve aquí con `open_slots_on_ready` y salta directamente a las partidas.

const NEXT_SCENE := "res://scenes/main/main.tscn"
const GLINT_SHADER := preload("res://assets/shaders/title_glint.gdshader")
## Cada cuánto pasa el destello por el título (s) y cuánto tarda en cruzarlo.
const GLINT_PERIOD := 4.2
const GLINT_TIME := 1.1
const ART := preload("res://assets/branding/source/loading_art.png")
## Centro del portal en la ilustración, en fracción de su tamaño.
const PORTAL_UV := Vector2(0.571, 0.43)
## Tiempo mínimo en pantalla: que se lea el logo aunque la carga sea instantánea.
const MIN_TIME := 1.8
const INK := Color(0.11, 0.08, 0.2)
const GOLD := Color(1.0, 0.78, 0.28)
const GOLD_LIGHT := Color(1.0, 0.95, 0.77)
const TEAL := Color(0.21, 0.84, 0.82)
## Vida, Sol, Hielo, Fuego, Viento y Equilibrio (docs/STORY.md).
const GEM_COLORS := [
	Color(0.37, 0.89, 0.54), Color(1.0, 0.82, 0.4), Color(0.61, 0.9, 1.0),
	Color(1.0, 0.48, 0.35), Color(0.88, 0.98, 1.0), Color(0.7, 0.55, 1.0),
]
const HINTS := [
	"Despertando el Corazón de Brilloria…",
	"Las luciérnagas iluminan el sendero…",
	"Los seis cristales vuelven a brillar…",
	"El Bosque Esmeralda abre sus caminos…",
	"Preparando tu aventura…",
]

@export var next_scene: String = NEXT_SCENE
## La próxima vez que termine de cargar, abre las partidas sin pasar por «Comenzar».
static var open_slots_on_ready: bool = false

var _time: float = 0.0
## Progreso real de la carga (0–1) y el que se muestra, que lo sigue suave.
var _loaded: float = 0.0
var _shown: float = 0.0
var _packed: PackedScene
var _leaving: bool = false
## Botón que aparece al terminar la carga.
var start_button: Button
## Elección de partida (tras «Comenzar»).
var slot_screen: SlotScreen
var _fade: float = 0.0
var _fireflies: Array = []
var _title_font: FontVariation
## Capa del destello: dibuja el título otra vez con el sombreador encima.
var _glint: Control
var _glint_material: ShaderMaterial
## Dónde se dibujó el título en el último fotograma (lo usa la capa del destello).
var _title_origin := Vector2.ZERO
var _title_width: float = 0.0
var _title_size: int = 0


func _ready() -> void:
	# Primera escena del juego tras el arranque: vigila los emisores desde ya (AUDIT §52).
	ParticleGuard.install(get_tree())
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_font = FontVariation.new()
	_title_font.base_font = UiStyle.font()
	_title_font.spacing_glyph = 6
	_glint_material = ShaderMaterial.new()
	_glint_material.shader = GLINT_SHADER
	_glint = Control.new()
	_glint.name = "TitleGlint"
	_glint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_glint.material = _glint_material
	_glint.draw.connect(_draw_glint)
	add_child(_glint)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 26:
		_fireflies.append([rng.randf(), rng.randf_range(0.35, 1.0), rng.randf_range(0.6, 1.6), rng.randf() * TAU, rng.randf_range(2.0, 4.0)])
	if not next_scene.is_empty():
		ResourceLoader.load_threaded_request(next_scene, "", true)
		Sfx.play_music(Sfx.MUSIC_TITLE)
		UpdateService.request(get_tree())


func get_progress() -> float:
	return _shown


func is_ready_to_start() -> bool:
	return start_button != null and not _leaving and slot_screen == null


## Como tocar «Comenzar»: abre la elección de partida. No hace nada si aún está cargando.
func start() -> bool:
	if not is_ready_to_start():
		return false
	Sfx.play(Sfx.UI_OPEN)
	start_button.visible = false
	_open_slots()
	return true


func _open_slots() -> void:
	slot_screen = SlotScreen.new()
	slot_screen.name = "Slots"
	add_child(slot_screen)
	slot_screen.chosen.connect(_on_slot_chosen)


## Partida elegida: entra en el juego (main.gd carga el héroe o manda a crearlo).
func _on_slot_chosen(_slot: int) -> void:
	_leaving = true
	create_tween().tween_property(slot_screen, "modulate:a", 0.0, 0.25)


func _unhandled_input(event: InputEvent) -> void:
	if is_ready_to_start() and (event.is_action_pressed(&"ui_accept") or event.is_action_pressed(InputSetup.ATTACK)):
		get_viewport().set_input_as_handled()
		start()


func _show_start_button() -> void:
	start_button = UiStyle.make_button("Comenzar", UiStyle.GOLD, Vector2(300, 80), 32)
	start_button.name = "Start"
	start_button.pressed.connect(start)
	add_child(start_button)
	_place_start_button()
	start_button.pivot_offset = start_button.size * 0.5
	start_button.scale = Vector2.ONE * 0.6
	start_button.modulate.a = 0.0
	var tween := create_tween().set_parallel()
	tween.tween_property(start_button, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(start_button, "modulate:a", 1.0, 0.2)
	resized.connect(_place_start_button)


func _place_start_button() -> void:
	if start_button:
		start_button.reset_size()
		start_button.position = Vector2((size.x - start_button.size.x) * 0.5, size.y * 0.9 - start_button.size.y * 0.5)
		start_button.pivot_offset = start_button.size * 0.5


func _process(delta: float) -> void:
	_time += delta
	# Si hay actualización se avisa aquí, antes de entrar (haya héroe o no).
	if UpdateService.pending != null and not _leaving and not get_tree().paused:
		var dialog := UpdateDialog.new()
		add_child(dialog)
		dialog.open(UpdateService.take_pending())
	# Tras load_threaded_get la petición se consume: no volver a consultarla.
	if not _leaving and _packed == null and not next_scene.is_empty():
		var progress := []
		var status := ResourceLoader.load_threaded_get_status(next_scene, progress)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			_loaded = 1.0
			if _packed == null:
				_packed = ResourceLoader.load_threaded_get(next_scene)
				# El parche ha cargado la escena del juego entera (scripts incluidos): el
				# arranque vale. Antes sólo se confirmaba al entrar al mundo y, si el
				# jugador salía dos veces desde aquí, Boot descartaba un parche bueno.
				if _packed:
					UpdateStore.confirm_boot()
		elif status == ResourceLoader.THREAD_LOAD_IN_PROGRESS and not progress.is_empty():
			_loaded = maxf(_loaded, float(progress[0]))
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			push_error("No se pudo cargar %s (estado %d); se abre directamente." % [next_scene, status])
			_leaving = true
			get_tree().change_scene_to_file.call_deferred(next_scene)
	# El progreso mostrado no va más rápido que el tiempo mínimo.
	var cap := clampf(_time / MIN_TIME, 0.0, 1.0)
	_shown = move_toward(_shown, minf(_loaded, cap), delta * 1.2)
	if _packed and _shown >= 0.999 and not _leaving and start_button == null:
		_show_start_button()
		if open_slots_on_ready:
			open_slots_on_ready = false
			start()
	if _leaving and _packed:
		_fade += delta * 2.5
		if _fade >= 1.0:
			set_process(false)
			_enter_world()
	queue_redraw()
	_glint_material.set_shader_parameter("sweep", _glint_sweep())
	_glint.queue_redraw()


## Posición x del destello: cruza el título (de antes de la primera letra a después de
## la última) y descansa hasta la siguiente pasada.
func _glint_sweep() -> float:
	var phase := fmod(_time, GLINT_PERIOD) / GLINT_TIME
	if phase > 1.0 or _title_width <= 0.0:
		return -100000.0
	var eased := phase * phase * (3.0 - 2.0 * phase)
	var slant_shift := _title_origin.y * 0.45
	return lerpf(_title_origin.x - 140.0, _title_origin.x + _title_width + 140.0, eased) + slant_shift


func _draw_glint() -> void:
	if _title_size <= 0:
		return
	_glint.draw_string(_title_font, _title_origin, "BRILLORIA", HORIZONTAL_ALIGNMENT_LEFT, -1, _title_size, Color.WHITE)
	# Chispa de cuatro puntas donde el destello toca la parte alta de las letras.
	# Va con el destello (misma recta inclinada) y sólo mientras cruza las letras.
	var y := _title_origin.y - _title_size * 0.62
	var x := _glint_sweep() - y * 0.45
	var t := (x - _title_origin.x) / _title_width
	if t > 0.0 and t < 1.0:
		var pop := sin(t * PI)
		_star(Vector2(x, y), 20.0 * pop, Color(1, 1, 1, pop))


func _draw() -> void:
	var w := size.x
	var h := size.y
	var art := _art_rect()
	draw_texture_rect(ART, art, false)
	_draw_portal_glow(art.position + art.size * PORTAL_UV, h)
	# Al empezar la escena está en penumbra y se ilumina con la carga.
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.06, 0.2, 0.42 * (1.0 - _shown)))
	_draw_shades(w, h)
	_draw_fireflies(w, h)
	_draw_title(Vector2(w * 0.5, h * 0.19), h)
	_draw_progress(w, h)
	if _fade > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1.0, 0.97, 0.88, clampf(_fade, 0.0, 1.0)))


## Rectángulo que cubre la pantalla sin deformar la ilustración, con un zoom lento.
func _art_rect() -> Rect2:
	var art_size := Vector2(ART.get_size())
	var cover := maxf(size.x / art_size.x, size.y / art_size.y) * (1.0 + 0.035 * _shown)
	var drawn := art_size * cover
	return Rect2((size - drawn) * 0.5, drawn)


func _draw_portal_glow(at: Vector2, h: float) -> void:
	var pulse := 0.5 + 0.5 * sin(_time * 2.2)
	var strength := 0.25 + 0.75 * _shown
	for i in 5:
		var r := h * (0.05 + i * 0.035) * (1.0 + 0.06 * pulse)
		draw_circle(at, r, Color(0.55, 1.0, 0.95, 0.07 * strength * (1.0 - i * 0.15)))


## Degradados arriba (título) y abajo (barra) para que el texto se lea sobre el arte.
func _draw_shades(w: float, h: float) -> void:
	var top := Color(0.06, 0.05, 0.18, 0.4)
	var bottom := Color(0.04, 0.08, 0.06, 0.6)
	_vertical_gradient(Rect2(0, 0, w, h * 0.36), top, Color(top, 0.0))
	_vertical_gradient(Rect2(0, h * 0.7, w, h * 0.3), Color(bottom, 0.0), bottom)


## Degradado vertical continuo (un polígono con color por vértice, sin bandas).
func _vertical_gradient(rect: Rect2, from: Color, to: Color) -> void:
	draw_polygon(
		PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]),
		PackedColorArray([from, from, to, to]))


func _draw_fireflies(w: float, h: float) -> void:
	for fly: Array in _fireflies:
		var t: float = _time * 0.04 * fly[2] + fly[0]
		var y: float = h * (1.0 - fmod(t + fly[1], 1.0) * 0.8)
		var x: float = w * fly[0] + sin(_time * fly[2] + fly[3]) * 24.0
		var glow := 0.5 + 0.5 * sin(_time * 3.0 + fly[3])
		var color := GOLD_LIGHT if int(fly[3] * 10.0) % 2 == 0 else Color(0.7, 1.0, 0.95)
		draw_circle(Vector2(x, y), fly[4] * 2.6, Color(color, 0.12 * glow))
		draw_circle(Vector2(x, y), fly[4], Color(color, 0.5 + 0.5 * glow))


func _diamond(at: Vector2, s: float, color: Color) -> void:
	var outer := PackedVector2Array([at + Vector2(0, -s * 1.3 - 4), at + Vector2(s + 4, 0), at + Vector2(0, s * 1.3 + 4), at + Vector2(-s - 4, 0)])
	var inner := PackedVector2Array([at + Vector2(0, -s * 1.3), at + Vector2(s, 0), at + Vector2(0, s * 1.3), at + Vector2(-s, 0)])
	draw_colored_polygon(outer, INK)
	draw_colored_polygon(inner, color)
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -s * 1.1), at + Vector2(s * 0.35, -s * 0.25), at + Vector2(0, 0), at + Vector2(-s * 0.35, -s * 0.25)]), Color(1, 1, 1, 0.6))


# --- Título y barra ---------------------------------------------------------------

func _draw_title(at: Vector2, h: float) -> void:
	var size_px := int(h * 0.13)
	var text := "BRILLORIA"
	var width := _title_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	var origin := Vector2(at.x - width * 0.5, at.y)
	draw_string_outline(_title_font, origin + Vector2(0, 6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 22, Color(INK, 0.6))
	draw_string_outline(_title_font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 22, INK)
	draw_string_outline(_title_font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 12, GOLD)
	draw_string(_title_font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(0.88, 1.0, 0.98))
	draw_string(_title_font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, Color(TEAL, 0.35 + 0.25 * sin(_time * 2.0)))
	# El destello que recorre las letras lo dibuja la capa _glint (sombreador).
	_title_origin = origin
	_title_width = width
	_title_size = size_px
	# Al elegir partida, su título ocupa el sitio del lema.
	if slot_screen != null:
		return
	var tagline := "EL DESPERTAR DE LA LUZ"
	var tag_size := int(h * 0.028)
	var tag_width := UiStyle.font().get_string_size(tagline, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_size).x
	var tag_at := Vector2(at.x - tag_width * 0.5, at.y + h * 0.055)
	draw_string_outline(UiStyle.font(), tag_at, tagline, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_size, 7, INK)
	draw_string(UiStyle.font(), tag_at, tagline, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_size, GOLD_LIGHT)
	var line_y := tag_at.y - tag_size * 0.35
	for side in [-1.0, 1.0]:
		var from := Vector2(at.x + side * (tag_width * 0.5 + 16.0), line_y)
		draw_line(from, from + Vector2(side * 70.0, 0), Color(GOLD, 0.8), 3.0, true)
		_diamond(from + Vector2(side * 80.0, 0), 5.0, GOLD)


## Los seis cristales primordiales: se encienden uno a uno con la carga.
func _draw_gems(center: Vector2) -> void:
	var pulse := 0.5 + 0.5 * sin(_time * 2.4)
	var spacing := 46.0
	for i in 6:
		var at := center + Vector2((i - 2.5) * spacing, sin(_time * 1.8 + i) * 2.0)
		var lit := _shown >= float(i + 1) / 6.0 - 0.001
		var partial := clampf(_shown * 6.0 - i, 0.0, 1.0)
		var color: Color = GEM_COLORS[i] if lit else Color(0.36, 0.33, 0.48).lerp(GEM_COLORS[i], partial * 0.6)
		var s := 10.0 * (1.0 + (0.12 * pulse if lit else 0.0))
		if lit:
			draw_circle(at, s * 2.2, Color(color, 0.25))
		_diamond(at, s, color)


func _draw_progress(w: float, h: float) -> void:
	var bar_width := minf(w * 0.5, 620.0)
	var rect := Rect2(Vector2((w - bar_width) * 0.5, h * 0.9), Vector2(bar_width, 22))
	var hint: String = HINTS[mini(HINTS.size() - 1, int(_shown * HINTS.size()))] if _shown < 0.999 else "¡Brilloria te espera!"
	if start_button:
		# Cargado: el botón ocupa el sitio de la barra y los cristales quedan encima.
		if slot_screen == null:
			_draw_gems(Vector2(w * 0.5, start_button.position.y - 34))
		_draw_version(w, h)
		return
	_draw_gems(Vector2(w * 0.5, rect.position.y - 56))
	var font := UiStyle.font()
	draw_string_outline(font, rect.position + Vector2(4, -12), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, INK)
	draw_string(font, rect.position + Vector2(4, -12), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.92, 1.0, 0.98))
	var pct := "%d %%" % roundi(_shown * 100.0)
	draw_string_outline(font, rect.position + Vector2(0, -12), pct, HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - 4, 18, 6, INK)
	draw_string(font, rect.position + Vector2(0, -12), pct, HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - 4, 18, GOLD)
	draw_style_box(UiStyle.box(INK, 14), rect.grow(5))
	draw_style_box(UiStyle.box(GOLD, 12), rect.grow(2))
	draw_style_box(UiStyle.box(Color(0.06, 0.13, 0.2), 10), rect)
	if _shown > 0.01:
		var fill := Rect2(rect.position + Vector2(3, 3), Vector2((rect.size.x - 6) * _shown, rect.size.y - 6))
		draw_style_box(UiStyle.box(TEAL.lerp(GOLD_LIGHT, _shown * 0.6), 8), fill)
		draw_style_box(UiStyle.box(Color(1, 1, 1, 0.35), 6), Rect2(fill.position + Vector2(4, 2), Vector2(maxf(0.0, fill.size.x - 8), 4)))
		var shimmer := fill.position.x + fmod(_time * 260.0, fill.size.x + 80.0) - 40.0
		if shimmer > fill.position.x and shimmer < fill.end.x:
			draw_line(Vector2(shimmer, fill.position.y), Vector2(shimmer, fill.end.y), Color(1, 1, 1, 0.5), 10.0)
	_diamond(Vector2(rect.position.x - 14, rect.get_center().y), 7.0, GOLD)
	_diamond(Vector2(rect.end.x + 14, rect.get_center().y), 7.0, GOLD)
	_draw_version(w, h)


func _draw_version(w: float, h: float) -> void:
	var font := UiStyle.font()
	var version := "v" + str(ProjectSettings.get_setting("application/config/version", ""))
	var version_width := font.get_string_size(version, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	draw_string(font, Vector2(w - 16 - version_width, h - 12), version, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.55))


## Chispa de cuatro puntas (en la capa del destello: el sombreador la deja blanca).
func _star(at: Vector2, s: float, color: Color) -> void:
	if s < 1.0:
		return
	var thin := s * 0.18
	_glint.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -s), at + Vector2(thin, 0), at + Vector2(0, s), at + Vector2(-thin, 0)]), color)
	_glint.draw_colored_polygon(PackedVector2Array([at + Vector2(-s, 0), at + Vector2(0, -thin), at + Vector2(s, 0), at + Vector2(0, thin)]), color)
	_glint.draw_circle(at, thin * 1.4, color)


## Cortina «Entrando al mundo» mientras se monta la partida (v0.64.0; antes la pantalla
## se quedaba quieta o en negro hasta que aparecía el mundo).
func _enter_world() -> void:
	await SceneTransition.cover(get_tree(), "Entrando al mundo")
	get_tree().change_scene_to_packed(_packed)
