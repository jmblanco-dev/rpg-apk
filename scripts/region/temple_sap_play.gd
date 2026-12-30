class_name TempleSapPlay
extends RefCounted
## La savia del templo, jugada (v1.1): compuertas, raíz viva, la llama de las Columnas
## caídas, el cajón del examen y los bloques con espejo. Las reglas están en TempleSap y
## RegionState; lo que se ve, en TempleWorks. Aquí sólo se une lo que hace el jugador con
## las dos cosas, y Lumo explica cada pieza la primera vez.

const SAP_COLOR := Color(0.6, 1.0, 0.6)
const WARN := Color(0.9, 0.85, 0.75)
const PUSH_HOLD := 0.35

var director: RegionDirector
var works: TempleWorks
var mirrors := RegionPuzzles.MirrorPuzzle.new()
## La llama que lleva el héroe (segundos que le quedan; 0 = no lleva).
var flame_left := 0.0
var _flame: Node3D
var _push_time := 0.0
var _push_key := Vector3i(-1, 0, 0)
var _push_cooldown := 0.0


func _init(owner: RegionDirector) -> void:
	director = owner


func _floor() -> int:
	return director.temple_floor


func _state() -> RegionState:
	return director.state


func _say(text: String) -> void:
	director.hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, text))


## Lumo lo explica una sola vez por partida.
func _once(key: String, text: String) -> void:
	if director.story.flag("r1_told_%s" % key, false):
		return
	director.story.set_flag("r1_told_%s" % key, true)
	_say(text)


func setup() -> void:
	works = (director.arena as TempleBuilder).works
	if works == null:
		return
	if works.gate:
		works.gate.interacted.connect(func(_who: Player) -> void: turn_gate())
	if works.flame_source:
		works.flame_source.interacted.connect(func(_who: Player) -> void: take_flame())
		works.flame_target.interacted.connect(func(_who: Player) -> void: light_target())
	if works.crate:
		works.crate.interacted.connect(func(_who: Player) -> void: push_crate())
	if works.mirror_lever:
		works.mirror_lever.interacted.connect(func(_who: Player) -> void: undo_mirror())
		if _state().is_solved(&"mirrors"):
			for step: Array in mirrors.solution():
				mirrors.blocks[int(step[0])] += step[1]
	refresh(false)


## Pone todo lo del piso como diga la partida.
func refresh(animated: bool) -> void:
	var state := _state()
	var flooded := state.sap_floods(_floor())
	for id: StringName in works.tanks:
		works.show_tank(id, flooded, state.raft_up(id), animated)
	works.show_roots(state.live_root(), state.root_held(), animated)
	works.show_gate(state.is_gate_free(_floor()))
	_sync_chests()
	works.show_flame(state.is_gate_free(1) if _floor() == 1 else false)
	if _floor() == 3:
		works.show_exam(state.crate(), flooded, state.exam_open(), animated)
		works.show_mirrors(mirrors, animated)


## Los cofres del lecho: bajo la savia ni se ven ni se abren, y en seco hay que entrar.
## (Los pone RegionDirector después de este montaje: por eso se mira también al jugar.)
func _sync_chests() -> void:
	var flooded := _state().sap_floods(_floor())
	for id: StringName in [&"r_tank1", &"r_tank2"]:
		var chest := director._chests.get(id) as RegionChest
		if chest == null:
			continue
		chest.interactable.radius = 1.3
		if chest.visible == flooded:
			chest.visible = not flooded
			chest.interactable.enabled = not flooded and not _state().is_chest_open(id)


## v1.2 (DawnMirror.SAP_SHARDS): una esquirla sólo está en seco y otra sólo con savia.
func _sync_shards() -> void:
	var flooded := _state().sap_floods(_floor())
	for id: StringName in DawnMirror.SAP_SHARDS:
		var shard := director._shards.get(id) as RegionPickup
		if shard:
			shard.set_present(flooded == bool(DawnMirror.SAP_SHARDS[id]))


func process(delta: float) -> void:
	if works == null:
		return
	_sync_chests()
	_sync_shards()
	if flame_left > 0.0:
		_carry(delta)
	if _floor() == 3 and not mirrors.is_solved():
		_check_mirrors(delta)
	_first_looks()


## Lo que Lumo comenta al acercarse por primera vez a cada cosa.
func _first_looks() -> void:
	var at := director.player.global_position
	if works.gate and Vector2(at.x - works.gate.global_position.x, at.z - works.gate.global_position.z).length() < 3.2 and absf(at.y - works.gate.global_position.y) < 0.7:
		_once("gate", "Una compuerta de savia. Decide si la savia llega a este piso: si la bajas, se secan también los de arriba; si la subes, se anegan los de abajo.")
	for id: StringName in works.tanks:
		var rect: Rect2 = TempleSap.TANKS[id]["rect"]
		if rect.grow(2.2).has_point(Vector2(at.x, at.z)):
			if _state().sap_floods(_floor()):
				_once("tank_wet", "Un estanque lleno de savia espesa: por ahí no se anda. Pero esa balsa flota a la altura de las galerías…")
			else:
				_once("tank_dry", "Sin savia, la balsa descansa en el fondo y las trampillas del estanque se han abierto: se puede caminar por el lecho.")


# --- Compuerta ---------------------------------------------------------------------------

func turn_gate() -> void:
	var state := _state()
	var floor_ := _floor()
	if not state.is_gate_free(floor_):
		Sfx.play(Sfx.SKILL_FAIL)
		director.hud.show_toast("La rueda no gira: la traba savia vieja, dura como ámbar" if floor_ == 1 else "La rueda no gira", WARN, 2.4)
		if floor_ == 1:
			_once("gate_stuck", "Savia vieja, dura como ámbar. Con fuego se ablandaría… y ahí hay un pebetero apagado.")
		return
	var level := state.turn_sap_gate(floor_)
	works.show_gate(true, true)
	refresh(true)
	Sfx.play(Sfx.UI_OPEN)
	Sfx.play(Sfx.LEAVES)
	GameSettings.vibrate(GameSettings.Haptic.BIG_KILL)
	CombatFX.shake(0.2)
	if TempleSap.flooded(level, floor_):
		director.hud.show_toast("La savia sube hasta este piso" if floor_ > 1 else "La savia vuelve al templo", SAP_COLOR, 2.6)
	else:
		director.hud.show_toast("La savia baja de este piso…\ny de los de arriba" if floor_ < TempleSap.FULL else "La savia baja de este piso", SAP_COLOR, 2.6)
	PlaytestLog.note("savia", "compuerta %d → nivel %d" % [floor_, level])
	director.temple_rooms.refresh_map()
	director.temple_rooms.stuck_time = 0.0
	GameSession.save_now()


# --- Raíz viva ---------------------------------------------------------------------------

## Regar un brote (lo llama SapJug). true si era uno de los suyos.
func water(bed: Seedbed) -> bool:
	if not TempleSap.SPROUTS.has(bed.id):
		return false
	var state := _state()
	if not state.has_jug():
		_say("Un brote dormido. Sin algo con que regarlo no despertará.")
		return true
	var before := state.live_root()
	if not state.water_sprout(bed.id):
		return true
	works.show_roots(state.live_root(), state.root_held(), true)
	for id: StringName in works.tanks:
		works.show_tank(id, state.sap_floods(_floor()), state.raft_up(id), true)
	Sfx.play(Sfx.BLOOM_FIG)
	match TempleSap.SPROUTS[bed.id]["kind"]:
		&"bridge":
			director.hud.show_toast("La raíz cruza la sima", SAP_COLOR, 2.2)
		&"moor":
			if state.root_held() == bed.id:
				director.hud.show_toast("La raíz se agarra a la balsa", SAP_COLOR, 2.2)
			else:
				director.hud.show_toast("La raíz tantea el aire: la balsa está abajo", WARN, 2.4)
	if before != &"" and before != bed.id:
		_once("one_root", "¿Has visto? Al regar este brote, la raíz de antes se ha secado. El cántaro sólo sostiene una raíz viva a la vez: habrá que pensar dónde hace falta.")
	else:
		_once("live_root", "Estos brotes no son como los semilleros: su raíz vive mientras el cántaro la sostenga… y creo que sólo puede con una.")
	PlaytestLog.note("savia", "raíz viva %s" % bed.id)
	GameSession.save_now()
	return true


# --- La llama (piso 1) -------------------------------------------------------------------

func take_flame() -> void:
	if _state().is_gate_free(1):
		return
	flame_left = TempleSap.FLAME_TIME
	Sfx.play(Sfx.UI_TAP)
	if _flame == null:
		_flame = Node3D.new()
		var mesh := MeshInstance3D.new()
		mesh.mesh = PropFactory.blob(1, 0.3)
		mesh.material_override = ToonMaterials.unshaded(TempleWorks.FLAME, true, true)
		mesh.scale = Vector3(0.2, 0.34, 0.2)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_flame.add_child(mesh)
		director.player.add_child(_flame)
		_flame.position = Vector3(0.45, 1.5, 0)
	_flame.visible = true
	_flame.scale = Vector3.ONE
	director.hud.show_toast("Llevas la llama: se consume en %d s.\nRodar la apaga." % int(TempleSap.FLAME_TIME), Color(1.0, 0.8, 0.45), 2.4)
	_once("flame", "¡La llama prende en tu farol! Pero es de savia vieja: arde deprisa. Llévala al otro pebetero antes de que se consuma… y no ruedes, o se apaga.")


func _carry(delta: float) -> void:
	flame_left -= delta
	var player := director.player
	if player.dodge.is_active or player.is_phasing():
		_drop_flame("Al rodar, la llama se apaga")
		return
	if flame_left <= 0.0:
		_drop_flame("La llama se consume antes de llegar")
		if not _state().live_root() == &"sp_columns":
			_once("flame_far", "Rodeando la sima no da tiempo. Si hubiera un paso más corto… ¿y ese brote junto al borde?")
		return
	if _flame:
		_flame.scale = Vector3.ONE * (0.45 + 0.55 * flame_left / TempleSap.FLAME_TIME)


func _drop_flame(text: String) -> void:
	flame_left = 0.0
	if _flame:
		_flame.visible = false
	Sfx.play(Sfx.SKILL_FAIL)
	director.hud.show_toast(text, WARN, 2.0)


func light_target() -> void:
	if flame_left <= 0.0:
		Sfx.play(Sfx.SKILL_FAIL)
		director.hud.show_toast("Hace falta fuego: el otro pebetero arde", WARN, 2.2)
		return
	flame_left = 0.0
	if _flame:
		_flame.visible = false
	if not _state().carry_flame():
		return
	works.show_flame(true, true)
	works.show_gate(true)
	Sfx.play(Sfx.LEVEL_UP)
	GameSettings.vibrate(GameSettings.Haptic.BIG_KILL)
	director.hud.show_toast("El pebetero prende: la savia que trababa\nla compuerta se ablanda", Color(1.0, 0.8, 0.45), 2.8)
	PlaytestLog.note("savia", "llama llevada")
	GameSession.save_now()


# --- El cajón del examen (piso 3) --------------------------------------------------------

func push_crate() -> void:
	var state := _state()
	if state.crate() == TempleSap.Crate.IN_BED and state.sap_floods(3):
		Sfx.play(Sfx.SKILL_FAIL)
		director.hud.show_toast("El cajón flota: así no hay quien lo asiente en la placa", WARN, 2.4)
		return
	var was_open := state.exam_open()
	if not state.push_crate():
		return
	Sfx.play(Sfx.BLOCK)
	CombatFX.shake(0.15)
	works.show_exam(state.crate(), state.sap_floods(3), state.exam_open(), true)
	if state.crate() == TempleSap.Crate.IN_BED:
		director.hud.show_toast("El cajón cae al estanque", WARN, 2.0)
	elif state.exam_open() and not was_open:
		Sfx.play(Sfx.LOCK_OPEN)
		director.hud.show_toast("La placa se hunde: la reja de la llave se abre", SAP_COLOR, 2.6)
	GameSession.save_now()


# --- Bloques con espejo (piso 3) ---------------------------------------------------------

func undo_mirror() -> void:
	if not mirrors.undo():
		return
	works.show_mirrors(mirrors)
	Sfx.play(Sfx.BLOCK, -6.0)


## Andar un momento contra un bloque lo empuja una celda (como los ligeros del piso 2).
func _check_mirrors(delta: float) -> void:
	_push_cooldown -= delta
	if _push_cooldown > 0.0:
		return
	var player := director.player
	var velocity := Vector2(player.velocity.x, player.velocity.z)
	if velocity.length() < 0.6:
		_push_time = 0.0
		return
	var direction := Vector2i(signi(roundi(velocity.x)), 0) if absf(velocity.x) > absf(velocity.y) else Vector2i(0, signi(roundi(velocity.y)))
	if direction == Vector2i.ZERO:
		return
	var at := Vector2(player.global_position.x, player.global_position.z)
	for i in mirrors.blocks.size():
		var center := TempleWorks.mirror_cell_center(mirrors.blocks[i])
		var offset := Vector2(center.x, center.z) - at
		var along := offset.dot(Vector2(direction))
		var across := absf(offset.dot(Vector2(direction.y, direction.x)))
		if along <= 0.0 or along > 1.8 or across > 0.9:
			continue
		var key := Vector3i(i, direction.x, direction.y)
		if key != _push_key:
			_push_key = key
			_push_time = 0.0
		_push_time += delta
		if _push_time < PUSH_HOLD:
			return
		_push_time = 0.0
		_push_cooldown = 0.35
		push_mirror(i, direction)
		return
	_push_time = 0.0


func push_mirror(index: int, direction: Vector2i) -> bool:
	if not mirrors.push(index, direction):
		return false
	works.show_mirrors(mirrors)
	Sfx.play(Sfx.BLOCK)
	CombatFX.shake(0.12)
	if mirrors.is_solved():
		if _state().solve(&"mirrors"):
			works.show_gate(true)
			Sfx.play(Sfx.LEVEL_UP)
			GameSettings.vibrate(GameSettings.Haptic.BIG_KILL)
			director.hud.show_toast("El rayo entra por la boca de bronce:\nla reja de la alcoba baja", SAP_COLOR, 2.8)
			GameSession.save_now()
	else:
		_mirror_miss()
	return true


func _mirror_miss() -> void:
	if director.hints == null:
		director.hints = RegionPuzzles.Hints.new(director.story)
	var level := director.hints.fail(&"mirrors")
	if level < 0:
		return
	var text: String = RegionPuzzles.Hints.TEXT[&"mirrors"][level]
	if level == 2:
		var steps := mirrors.solution()
		if steps.is_empty():
			text = "Así ya no sale: tira de la palanca para deshacer empujones."
		else:
			var ways := {Vector2i.UP: "hacia el cristal", Vector2i.DOWN: "lejos del cristal", Vector2i.LEFT: "hacia la alcoba", Vector2i.RIGHT: "hacia la puerta"}
			works.flash_mirror(int(steps[0][0]))
			text = "Mira el bloque que tiembla: empújalo %s. %s" % [ways[steps[0][1]], "Es el último." if steps.size() == 1 else "Después faltarán %d." % (steps.size() - 1)]
	_say(text)
	PlaytestLog.note("pista", "mirrors · %d" % (level + 1))
