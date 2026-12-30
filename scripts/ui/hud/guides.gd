class_name Guides
extends CanvasLayer
## Guías paso a paso (v0.51.0), como en la mayoría de juegos: la primera vez que se
## abre algo, se oscurece la pantalla salvo el botón que toca, con un globo que dice qué
## hacer. Lo demás no responde hasta completar el paso. Cada guía sale una sola vez
## (bandera `guide_<id>` en la historia) y se puede saltar.
##
## Disparadores:
##  - Hitos de la historia (StoryFeatures): cada hito deja una **lección** pendiente en la
##    partida (`guides_pending`, entrada «lesson:<función>,…»): Lumo cuenta lo nuevo, sale
##    el cartel «¡NUEVO!» y, justo después, su guía si la tiene. Las lecciones van de una
##    en una. Cada una sale cuando ocurre lo que enseña (v1.0.1):
##     · Lo que se usa peleando (URGENT: las dos habilidades del arma, rodar) sale en el
##       momento, en mitad de la pelea: el juego se para, se resalta el botón y al tocarlo
##       se usa contra lo que se tiene delante.
##     · Lo que se hace en un menú (equipo, atributos, talentos, mapa) espera a que acabe
##       la pelea en curso: CALM_WAIT segundos sin enemigos cerca, sin diálogos ni
##       pantallas, y TEACH_GAP desde lo último que se enseñó.
##    Hasta la v1.0 todo esperaba 4 s de calma: en el prólogo el truco del arma se abría al
##    sexto golpe y se explicaba con el jefe ya muerto, junto a todo lo demás
##    (tools/story/prologue_timeline.gd).
##  - Pantallas que se abren por primera vez (forja, fusión, viaje): `on_screen_opened`.
##
## Los pasos «Toca para seguir» sólo explican: el toque se lo queda la guía (no pulsa el
## botón resaltado). Las guías no obligan a aplicar, mejorar ni equipar (v0.65.1).
##
## Mientras hay una guía el juego está en pausa (`holding`); el HUD deja abrir sus
## pantallas igualmente (Hud._paused). Lo que se resalta recibe el toque aunque esté en
## pausa (se le pone PROCESS_MODE_ALWAYS mientras dura el paso).
##
## Cada paso: {"text", "target": Callable() -> Rect2 (Rect2() = aún no está),
## "done": Callable() -> bool (opcional), "tap": bool (se completa al tocar el hueco),
## "node": Callable() -> Node (lo que debe atender toques en pausa, opcional)}.

signal guide_finished(id: StringName, skipped: bool)

const EQUIP := &"equip"
const SKILL := &"skill"
const MAIN_SKILL := &"main_skill"
const ATTRIBUTES := &"attributes"
const TALENTS := &"talents"
const DODGE := &"dodge"
const FORGE := &"forge"
const FUSION := &"fusion"
const MAP := &"map"
const TRAVEL := &"travel"
## Función que abre cada guía disparada por la historia.
const BY_FEATURE := {
	StoryFeatures.EQUIPMENT: EQUIP,
	StoryFeatures.SECONDARY_SKILL: SKILL,
	StoryFeatures.MAIN_SKILL: MAIN_SKILL,
	StoryFeatures.ATTRIBUTES: ATTRIBUTES,
	StoryFeatures.TALENTS: TALENTS,
	StoryFeatures.MAP: MAP,
}
## Lo que se enseña en el momento, aunque haya pelea: se usa peleando.
const URGENT_FEATURES: Array[StringName] = [StoryFeatures.SECONDARY_SKILL, StoryFeatures.MAIN_SKILL]
const URGENT_GUIDES: Array[StringName] = [DODGE]
const PENDING_FLAG := "guides_pending"
const LESSON_PREFIX := "lesson:"
## Segundos jugando entre una lección de menú y la siguiente.
const TEACH_GAP := 4.0
## Segundos seguidos de calma (sin enemigos cerca) antes de una lección de menú.
const CALM_WAIT := 1.5
## Una lección de habilidad sale con un enemigo a menos de estos metros.
const SKILL_REACH := 4.0
## «Sin enemigos cerca»: ninguno vivo a menos de estos metros del héroe.
const CALM_RADIUS := 11.0
## Si el objetivo de un paso no aparece en este tiempo, el paso se salta.
const MISSING_SECONDS := 2.5
const DIM := Color(0.02, 0.01, 0.06, 0.72)
const RING := Color(1.0, 0.82, 0.3)

## Las pruebas lo apagan para que no se cruce con lo que comprueban.
static var enabled := true

var hud: Hud
var story: StoryProgress
var progression: CharacterProgression
## Hay una guía en marcha y retiene la pausa.
## Mientras sea true no se enseña nada nuevo (una secuencia en marcha: la primera luz).
var suspended := false
var holding := false
var current: StringName = &""

var _steps: Array[Dictionary] = []
var _step := -1
var _hole := Rect2()
var _missing := 0.0
var _tapped := false
var _time := 0.0
var _awake: Array = []  # [[nodo, process_mode anterior], …]
var _layer: Control
var _bubble: Label
var _skip: Button
var _paused_by_me := false
## Segundos seguidos de calma (se reinicia con cada diálogo, guía, pantalla o enemigo cerca).
var _quiet := 0.0
## Segundos de juego desde lo último que se enseñó.
var _since_taught := 99.0
## Guía que va pegada a la lección que se acaba de contar (arranca sin esperar la calma).
var _follow_up: StringName = &""


func setup(owner_hud: Hud, hero: CharacterProgression) -> void:
	hud = owner_hud
	progression = hero
	story = hero.story
	story.milestone_reached.connect(_on_milestone)


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer = Control.new()
	_layer.name = "GuideLayer"
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.draw.connect(_draw_layer)
	add_child(_layer)
	_bubble = UiStyle.make_label("", 21, Color.WHITE, 6)
	_bubble.name = "GuideText"
	_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bubble.custom_minimum_size = Vector2(460, 0)
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_bubble)
	_skip = UiStyle.make_button("Saltar guía", Color(0.42, 0.38, 0.58), Vector2(190, 52), 18)
	_skip.name = "SkipGuide"
	_skip.pressed.connect(skip)
	_layer.add_child(_skip)
	_layer.visible = false


# --- API ----------------------------------------------------------------------------

func has_seen(id: StringName) -> bool:
	return bool(story.flag("guide_%s" % id, false))


func is_pending(id: StringName) -> bool:
	return StringName(id) in _pending()


## Apunta una guía para cuando el juego esté libre (se guarda con la partida).
func queue(id: StringName) -> void:
	if has_seen(id) or is_pending(id) or current == id:
		return
	var pending := _pending()
	pending.append(String(id))
	story.set_flag(PENDING_FLAG, pending)


## Empieza ya una guía (si no se ha visto). Devuelve si arrancó.
func start(id: StringName) -> bool:
	if not enabled or has_seen(id) or current != &"" or hud == null:
		return false
	var steps := _build(id)
	if steps.is_empty():
		return false
	current = id
	_steps = steps
	_step = -1
	_unqueue(id)
	holding = true
	if not get_tree().paused:
		get_tree().paused = true
		_paused_by_me = true
	_layer.visible = true
	_next_step()
	return true


## Una pantalla se acaba de abrir: algunas guías empiezan con ella.
func on_screen_opened(screen: Node) -> void:
	if screen is ForgeScreen:
		if story.is_unlocked(StoryFeatures.FUSION) and has_seen(FORGE):
			start(FUSION)
		else:
			start(FORGE)
	elif screen is TravelPanel and (screen as TravelPanel).first_destination_rect().has_area():
		start(TRAVEL)


func skip() -> void:
	if current != &"":
		_finish(true)


func step_index() -> int:
	return _step


func step_text() -> String:
	return _bubble.text if current != &"" else ""


## Hueco resaltado del paso actual (Rect2() si no hay).
func hole() -> Rect2:
	return _hole


# --- Bucle --------------------------------------------------------------------------

## Si la escena cambia a media guía (un viaje), la guía vuelve a la cola.
func _exit_tree() -> void:
	if current != &"" and story and not has_seen(current):
		var pending := _pending()
		pending.insert(0, String(current))
		story.set_flag(PENDING_FLAG, pending)
	_sleep()


func _process(delta: float) -> void:
	_time += delta
	_update_quiet(delta)
	if not get_tree().paused:
		_since_taught += delta
	if current == &"":
		_try_pending()
		return
	# Si habla alguien, la guía espera detrás (no bloquea los toques del diálogo).
	var talking := hud.dialogue != null and hud.dialogue.is_talking()
	_layer.visible = not talking
	if talking:
		return
	if not get_tree().paused:
		get_tree().paused = true
		_paused_by_me = true
	var step := _steps[_step]
	# Primero si ya está hecho: lo resaltado puede haber desaparecido al hacerlo (el menú se
	# cierra al elegir una sección).
	if step.has("done") and (step["done"] as Callable).call():
		_next_step()
		return
	_hole = (step["target"] as Callable).call()
	if not _hole.has_area():
		_missing += delta
		if _missing > MISSING_SECONDS:
			_next_step()
		_layer.queue_redraw()
		return
	_missing = 0.0
	_wake(step)
	if step.get("tap", false) and _tapped:
		_next_step()
		return
	_place_bubble(step["text"])
	_layer.queue_redraw()


func _input(event: InputEvent) -> void:
	if current == &"" or not _layer.visible:
		return
	var at := _event_position(event)
	if not at.is_finite():
		return
	if _skip.get_global_rect().has_point(at):
		return
	# «Toca para seguir»: cualquier toque vale y se lo queda la guía (no pulsa lo resaltado).
	if _step >= 0 and _step < _steps.size() and _steps[_step].get("tap", false):
		if UiStyle.is_press(event) and _hole.has_area():
			_tapped = true
		get_viewport().set_input_as_handled()
		return
	if _hole.has_area() and _hole.grow(6.0).has_point(at):
		if UiStyle.is_press(event):
			_tapped = true
		return
	# Fuera del hueco no responde nada.
	get_viewport().set_input_as_handled()


static func _event_position(event: InputEvent) -> Vector2:
	if event is InputEventMouseButton:
		return (event as InputEventMouseButton).position
	if event is InputEventMouseMotion:
		return (event as InputEventMouseMotion).position
	if event is InputEventScreenTouch:
		return (event as InputEventScreenTouch).position
	if event is InputEventScreenDrag:
		return (event as InputEventScreenDrag).position
	return Vector2.INF


func _next_step() -> void:
	_sleep()
	_tapped = false
	_missing = 0.0
	_hole = Rect2()
	_step += 1
	if _step >= _steps.size():
		_finish(false)


func _finish(skipped: bool) -> void:
	_sleep()
	var id := current
	story.set_flag("guide_%s" % id, true)
	current = &""
	_steps.clear()
	_step = -1
	_hole = Rect2()
	holding = false
	_layer.visible = false
	# Devuelve el juego si nadie más lo tiene en pausa (una pantalla abierta, un diálogo).
	if _paused_by_me and not hud.has_open_screen() and not (hud.dialogue and hud.dialogue.is_busy()):
		get_tree().paused = false
	_paused_by_me = false
	_quiet = 0.0
	_since_taught = 0.0
	GameSession.mark_dirty()
	guide_finished.emit(id, skipped)


func _try_pending() -> void:
	if not enabled or suspended or hud == null or int(_time * 4.0) % 2 != 0:
		return
	var pending := _pending()
	if pending.is_empty() or get_tree().paused or hud.has_open_screen():
		return
	if hud.dialogue and hud.dialogue.is_busy():
		return
	if hud._player == null or hud._player.health.is_dead:
		return
	var entry := String(pending[0])
	# La guía de la lección recién contada va enseguida; lo que se usa peleando, también,
	# esté donde esté en la cola; lo demás espera a que acabe la pelea.
	if StringName(entry) != _follow_up:
		var urgent := pending.filter(func(candidate: String) -> bool: return is_urgent(candidate) and _urgent_ready(candidate))
		if not urgent.is_empty():
			entry = String(urgent[0])
		else:
			var calm := pending.filter(func(candidate: String) -> bool: return not is_urgent(candidate))
			if calm.is_empty() or _quiet < CALM_WAIT or _since_taught < TEACH_GAP:
				return
			entry = String(calm[0])
	_follow_up = &""
	if entry.begins_with(LESSON_PREFIX):
		_unqueue(StringName(entry))
		_teach(entry.trim_prefix(LESSON_PREFIX).split(",", false))
		return
	var id := StringName(entry)
	if not start(id):
		_unqueue(id)


## ¿Esta entrada de la cola se enseña en el momento, sin esperar a la calma?
static func is_urgent(entry: String) -> bool:
	if not entry.begins_with(LESSON_PREFIX):
		return StringName(entry) in URGENT_GUIDES
	for raw in entry.trim_prefix(LESSON_PREFIX).split(",", false):
		if not StringName(raw) in URGENT_FEATURES:
			return false
	return true


## ¿Hay una guía en marcha o una lección de menú esperando su rato de calma?
func wants_calm() -> bool:
	if not enabled:
		return false
	return current != &"" or not _pending().filter(func(entry: String) -> bool: return not is_urgent(entry)).is_empty()


## ¿Se puede enseñar ya esta entrada urgente? Una habilidad necesita a quién pegarle: si
## no, el toque de la guía se gastaría en «Sin objetivo».
func _urgent_ready(entry: String) -> bool:
	if not entry.begins_with(LESSON_PREFIX) or hud._player == null or hud._player.practice:
		return true
	return TargetFinder.find_nearest(hud._player.global_position, get_tree().get_nodes_in_group(&"enemies"), SKILL_REACH) != null


## Enseña ya un botón de pelea que hace falta ahora (rodar, la primera vez que te pegan).
func teach_now(id: StringName) -> void:
	if has_seen(id) or is_pending(id) or current == id:
		return
	var pending := _pending()
	pending.insert(0, String(id))
	story.set_flag(PENDING_FLAG, pending)


## Lumo cuenta lo que se ha abierto, sale el cartel y su guía queda la primera de la cola.
func _teach(features: PackedStringArray) -> void:
	# Atributos y talentos están en la misma ficha: si los dos esperan, se cuentan juntos y
	# la guía de atributos enseña también la pestaña de talentos.
	if String(StoryFeatures.ATTRIBUTES) in features and not String(StoryFeatures.TALENTS) in features:
		var talents := LESSON_PREFIX + String(StoryFeatures.TALENTS)
		if talents in _pending():
			_unqueue(StringName(talents))
			features.append(String(StoryFeatures.TALENTS))
	if String(StoryFeatures.ATTRIBUTES) in features and String(StoryFeatures.TALENTS) in features:
		story.set_flag("guide_%s" % TALENTS, true)
	var names: PackedStringArray = []
	var lines: PackedStringArray = []
	var guides: Array[StringName] = []
	for raw in features:
		var feature := StringName(raw)
		names.append(StoryFeatures.display_name(feature))
		if StoryFeatures.lumo_line(feature) != "":
			lines.append(StoryFeatures.lumo_line(feature))
		if BY_FEATURE.has(feature) and not has_seen(BY_FEATURE[feature]):
			guides.append(BY_FEATURE[feature])
	_quiet = 0.0
	_since_taught = 0.0
	hud.announce_features(names, lines)
	var pending := _pending()
	for i in range(guides.size() - 1, -1, -1):
		pending.erase(String(guides[i]))
		pending.insert(0, String(guides[i]))
	story.set_flag(PENDING_FLAG, pending)
	if not guides.is_empty():
		_follow_up = guides[0]


## Calma: jugando (sin pausa, diálogo ni pantalla), vivo y sin enemigos cerca.
func is_calm() -> bool:
	if hud == null or hud._player == null or hud._player.health.is_dead:
		return false
	if get_tree().paused or hud.has_open_screen() or (hud.dialogue and hud.dialogue.is_busy()):
		return false
	var hero := hud._player
	# Muñecos de la Plaza: no son peligro.
	if hero.practice:
		return true
	return TargetFinder.find_nearest(hero.global_position, get_tree().get_nodes_in_group(&"enemies"), CALM_RADIUS) == null


func _update_quiet(delta: float) -> void:
	if current != &"" or not is_calm():
		_quiet = 0.0
	else:
		_quiet += delta


## Lecciones que quedan por contar (tests).
func pending_lessons() -> Array:
	return _pending().filter(func(entry: String) -> bool: return entry.begins_with(LESSON_PREFIX))


func _on_milestone(_milestone: StringName, features: Array[StringName]) -> void:
	var told: PackedStringArray = []
	for feature in features:
		if StoryFeatures.lumo_line(feature) != "" or BY_FEATURE.has(feature):
			told.append(String(feature))
	if told.is_empty():
		return
	var pending := _pending()
	pending.append(LESSON_PREFIX + ",".join(told))
	story.set_flag(PENDING_FLAG, pending)


func _pending() -> Array:
	var raw: Variant = story.flag(PENDING_FLAG, [])
	return (raw as Array).duplicate() if raw is Array else []


func _unqueue(id: StringName) -> void:
	var pending := _pending()
	pending.erase(String(id))
	story.set_flag(PENDING_FLAG, pending)


# --- Lo resaltado atiende en pausa ------------------------------------------------

func _wake(step: Dictionary) -> void:
	if not step.has("node") or not _awake.is_empty():
		return
	var node: Node = (step["node"] as Callable).call()
	if node and node.process_mode != Node.PROCESS_MODE_ALWAYS:
		_awake.append([node, node.process_mode])
		node.process_mode = Node.PROCESS_MODE_ALWAYS


func _sleep() -> void:
	for entry: Array in _awake:
		if is_instance_valid(entry[0]):
			(entry[0] as Node).process_mode = entry[1]
	_awake.clear()


# --- Dibujo -------------------------------------------------------------------------

func _place_bubble(text: String) -> void:
	_bubble.text = text
	var area := _layer.size
	var width := minf(520.0, area.x - 40.0)
	_bubble.size = Vector2(width, 0)
	_bubble.reset_size()
	_bubble.size.x = width
	var height := _bubble.get_minimum_size().y
	var below := _hole.end.y + 28.0
	var y := below if below + height < area.y - 90.0 else _hole.position.y - height - 28.0
	var x := clampf(_hole.get_center().x - width * 0.5, 20.0, area.x - width - 20.0)
	_bubble.position = Vector2(x, clampf(y, 20.0, area.y - height - 90.0))
	_skip.position = Vector2((area.x - _skip.size.x) * 0.5, area.y - _skip.size.y - 18.0)
	if _hole.intersects(_skip.get_rect().grow(8.0)):
		_skip.position.y = 18.0


func _draw_layer() -> void:
	var area := Rect2(Vector2.ZERO, _layer.size)
	if not _hole.has_area():
		_layer.draw_rect(area, DIM)
		return
	var hole := _hole.grow(6.0)
	# Cuatro bandas alrededor del hueco.
	_layer.draw_rect(Rect2(0, 0, area.size.x, hole.position.y), DIM)
	_layer.draw_rect(Rect2(0, hole.end.y, area.size.x, area.size.y - hole.end.y), DIM)
	_layer.draw_rect(Rect2(0, hole.position.y, hole.position.x, hole.size.y), DIM)
	_layer.draw_rect(Rect2(hole.end.x, hole.position.y, area.size.x - hole.end.x, hole.size.y), DIM)
	var pulse := 0.5 + 0.5 * sin(_time * 5.0)
	var ring := hole.grow(2.0 + 4.0 * pulse)
	_layer.draw_style_box(UiStyle.box(Color.TRANSPARENT, 14, UiStyle.INK, 7), ring)
	_layer.draw_style_box(UiStyle.box(Color.TRANSPARENT, 14, Color(RING, 0.7 + 0.3 * pulse), 4), ring)
	# Globo del texto.
	var bubble := Rect2(_bubble.position, Vector2(_bubble.size.x, _bubble.get_minimum_size().y)).grow(14.0)
	HudArt.plate(_layer, bubble, 16, 0.97, true)


# --- Catálogo -----------------------------------------------------------------------

func _build(id: StringName) -> Array[Dictionary]:
	match id:
		EQUIP:
			return _equip_steps()
		SKILL:
			return [_press_step("Este es el truco de tu arma. ¡Tócalo para usarlo!", hud.skill_button)]
		MAIN_SKILL:
			return [_press_step("¡Tu golpe fuerte ya está listo! Tócalo cuando quieras un ataque potente.", hud.main_skill_button)]
		ATTRIBUTES:
			return _attribute_steps()
		TALENTS:
			return _menu_steps(GameMenu.CHARACTER, "Entra en tu Personaje.", func() -> bool: return _sheet() != null) + _talent_steps()
		DODGE:
			return [_press_step("¡Te han dado! Con este botón ruedas: mientras ruedas no te alcanzan. ¡Tócalo!", hud.dodge_button)]
		FORGE:
			return _forge_steps()
		FUSION:
			return _fusion_steps()
		MAP:
			return _map_steps()
		TRAVEL:
			return _travel_steps()
	return []


func _press_step(text: String, button: Control) -> Dictionary:
	var pressed := [false]
	if button.has_signal(&"pressed"):
		button.connect(&"pressed", func() -> void: pressed[0] = true, CONNECT_ONE_SHOT)
	return {
		"text": text,
		"target": func() -> Rect2: return button.get_global_rect() if button.is_visible_in_tree() else Rect2(),
		"done": func() -> bool: return pressed[0],
		"node": func() -> Node: return button,
	}


func _menu_steps(section: StringName, text: String, opened: Callable) -> Array[Dictionary]:
	return [
		_press_step("Abre el menú.", hud.menu_button),
		{
			"text": text,
			"target": func() -> Rect2: return _rect_of("Section_%s" % section),
			"done": opened,
		},
	]


func _equip_steps() -> Array[Dictionary]:
	var item: GearItem = progression.inventory.bag.back() if not progression.inventory.bag.is_empty() else null
	if item == null:
		return []
	var steps := _menu_steps(GameMenu.INVENTORY, "Entra en el Inventario.", func() -> bool: return _sheet() != null)
	steps.append({
		"text": "Esta es la pieza que te ha caído. Tócala para ver qué tiene.",
		"target": func() -> Rect2: return _rect_of("Bag_%s" % item.uid),
		"done": func() -> bool: return _sheet() != null and _sheet().equipment_tab.selected_item() == item,
	})
	steps.append({
		"text": "Si te gusta, «Equipar» te la pone: lo que llevas se ve en tu héroe. Tú decides. Toca para seguir.",
		"target": func() -> Rect2: return _rect_of("Action"),
		"tap": true,
	})
	return steps


func _attribute_steps() -> Array[Dictionary]:
	var steps := _menu_steps(GameMenu.CHARACTER, "Entra en tu Personaje.", func() -> bool: return _sheet() != null)
	steps.append({
		"text": "Al subir de nivel ganas puntos. Con «+» los repartes y con «Aplicar» te los quedas, cuando quieras. Toca para seguir.",
		"target": func() -> Rect2: return _first_enabled_plus(),
		"tap": true,
	})
	# Los talentos, sólo si ya están abiertos (los abre el jefe del prólogo); si no, tienen
	# su propia guía cuando lleguen.
	if progression.is_feature_unlocked(StoryFeatures.TALENTS):
		steps.append_array(_talent_steps())
	return steps


func _talent_steps() -> Array[Dictionary]:
	return [
		{
			"text": "Y aquí están los talentos: cambian cómo luchas.",
			"target": func() -> Rect2: return _sheet().tab_rect(CharacterSheet.Tab.TALENTS) if _sheet() else Rect2(),
			"done": func() -> bool: return _sheet() != null and _sheet().current_tab() == CharacterSheet.Tab.TALENTS,
		},
		{
			"text": "Gasta los puntos de talento cuando quieras, sin prisa. Toca para seguir.",
			"target": func() -> Rect2: return _sheet().talents_tab.get_global_rect() if _sheet() else Rect2(),
			"tap": true,
		},
	]


func _forge_steps() -> Array[Dictionary]:
	return [
		{
			"text": "La forja de Bram. Aquí eliges la pieza que quieres trabajar.",
			"target": func() -> Rect2: return _rect_of("Worn"),
			"tap": true,
		},
		{
			"text": "Arriba eliges qué hacer: subir su nivel, fusionar, afinar o fabricar.",
			"target": func() -> Rect2: return _forge().mode_rect(ForgeScreen.Mode.LEVEL).merge(_forge().mode_rect(ForgeScreen.Mode.CRAFT)) if _forge() else Rect2(),
			"tap": true,
		},
		{
			"text": "El precio sale aquí. Cuando tengas lo que pide, este botón la mejora. Toca para seguir.",
			"target": func() -> Rect2: return _rect_of("Action"),
			"tap": true,
		},
	]


func _fusion_steps() -> Array[Dictionary]:
	return [
		{
			"text": "¡Puedes fusionar! Toca «Fusionar».",
			"target": func() -> Rect2: return _forge().mode_rect(ForgeScreen.Mode.FUSION) if _forge() else Rect2(),
			"done": func() -> bool: return _forge() != null and _forge().mode == ForgeScreen.Mode.FUSION,
		},
		{
			"text": "Elige la pieza base. Con otras dos de la misma ranura y calidad sube a la calidad siguiente.",
			"target": func() -> Rect2: return _rect_of("Items"),
			"tap": true,
		},
		{
			"text": "Las que sirven se marcan en naranja. Con tres, este botón las fusiona. Toca para seguir.",
			"target": func() -> Rect2: return _rect_of("Action"),
			"tap": true,
		},
		# v1.0: la fusión rápida, que sale bajo la lista en cuanto se abre «Fusionar».
		{
			"text": "¿Muchas repetidas? «Fusión rápida» funde de un toque lo que te sobra, sin tocar lo que guardas. Toca para seguir.",
			"target": func() -> Rect2: return _rect_of("QuickFusion"),
			"tap": true,
		},
	]


func _map_steps() -> Array[Dictionary]:
	var steps: Array[Dictionary] = [_press_step("Toca el minimapa para ver el mapa grande.", hud.minimap)]
	# El minimapa avisa con `tapped`, no con `pressed`.
	var opened := [false]
	hud.minimap.tapped.connect(func() -> void: opened[0] = true, CONNECT_ONE_SHOT)
	steps[0]["done"] = func() -> bool: return opened[0] or _screen(WorldMap) != null
	steps.append({
		"text": "Aquí ves la zona entera: fogatas, misiones y lo que has descubierto. Toca para seguir.",
		"target": func() -> Rect2: return _rect_of("Map"),
		"tap": true,
	})
	steps.append({
		"text": "Ciérralo para volver a jugar.",
		"target": func() -> Rect2: return _rect_of("Close") if _screen(WorldMap) else Rect2(),
		"done": func() -> bool: return _screen(WorldMap) == null,
	})
	return steps


func _travel_steps() -> Array[Dictionary]:
	return [
		{
			"text": "Las fogatas que has encendido salen en el mapa. Toca una.",
			"target": func() -> Rect2: return (_screen(TravelPanel) as TravelPanel).first_destination_rect() if _screen(TravelPanel) else Rect2(),
			"done": func() -> bool: return _screen(TravelPanel) != null and (_screen(TravelPanel) as TravelPanel).has_selection(),
		},
		{
			"text": "Con «Viajar» llegas allí al momento. Toca para seguir.",
			"target": func() -> Rect2: return _rect_of("Travel"),
			"tap": true,
		},
	]


# --- Búsquedas ----------------------------------------------------------------------

func _find(node_name: String) -> Control:
	var node := hud.find_child(node_name, true, false) as Control
	return node if node and node.is_visible_in_tree() else null


func _rect_of(node_name: String) -> Rect2:
	var node := _find(node_name)
	return node.get_global_rect() if node else Rect2()


func _screen(type: Variant) -> Node:
	for child in hud.get_children():
		if is_instance_of(child, type) and not child.is_queued_for_deletion():
			return child
	return null


func _sheet() -> CharacterSheet:
	return _screen(CharacterSheet) as CharacterSheet


func _forge() -> ForgeScreen:
	return _screen(ForgeScreen) as ForgeScreen


func _first_enabled_plus() -> Rect2:
	for attribute in Stat.ATTRIBUTES:
		var plus := _find("Plus_%s" % attribute) as Button
		if plus and not plus.disabled:
			return plus.get_global_rect()
	return Rect2()
