class_name SapJug
extends RefCounted
## El Cántaro de savia en juego (v0.56.0, fase 4 del brief): lo guarda el Rey Limo en el
## piso 2 del templo. Con su botón (SapJugButton) el héroe vierte savia delante:
## - un semillero a menos de WATER_REACH (delante, o muy cerca) se riega y su raíz abre su
##   paso (TempleDoor.grow: puente, raíz para trepar, roca apartada, reja levantada);
## - los enemigos del cono quedan atados por raíces BIND_TIME s (si su IA lo admite) y a los
##   acorazados se les rompe la coraza ARMOR_BREAK s.
## También se riega tocando el semillero. Sin cántaro, Lumo da una pista.

const COOLDOWN := 1.6
const WATER_REACH := 3.6
const CONE_REACH := 4.6
const CONE_ANGLE := 0.95
const BIND_TIME := 2.4
const ARMOR_BREAK := 8.0
## Coraza de los escarabajos del piso 3 (parte del daño que paran mientras no se rompe).
const BEETLE_ARMOR := 0.5

var director: RegionDirector
var button: SapJugButton
var _cooldown := 0.0
var _hinted := {}


func _init(owner: RegionDirector) -> void:
	director = owner


func setup() -> void:
	var frame := director.hud.get_node_or_null(^"Frame")
	button = SapJugButton.new()
	button.name = "SapJugButton"
	button.anchor = director.hud.attack_button
	button.pressed.connect(use)
	(frame if frame else director.hud).add_child(button)
	refresh()
	var temple := director.arena as TempleBuilder
	if temple == null:
		return
	for id: StringName in temple.seedbeds:
		var bed: Seedbed = temple.seedbeds[id]
		if director.state.is_seed_grown(id):
			bed.grow(false)
		bed.watered.connect(func(which: Seedbed) -> void: water(which))
	if temple.jug_pickup:
		temple.jug_pickup.interacted.connect(func(_who: Player) -> void: take())
	# Los escarabajos del piso 3 llevan coraza de corteza.
	if temple.temple_floor == 3:
		director.get_tree().node_added.connect(_armor_up)
		for node in director.get_tree().get_nodes_in_group(&"enemies"):
			_armor_up(node)


func _armor_up(node: Node) -> void:
	var enemy := node as Enemy
	if enemy and enemy.data and enemy.data.id == &"armored_beetle":
		enemy.armor = BEETLE_ARMOR


func refresh() -> void:
	if button:
		button.visible = director.state.has_jug()
	var temple := director.arena as TempleBuilder
	if temple and temple.temple_floor == 2:
		temple.show_jug(director.state.has_key() and not director.state.has_jug())


func process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	if button:
		button.cooldown_ratio = _cooldown / COOLDOWN
		if director.player.health.is_dead:
			button.visible = false
	var temple := director.arena as TempleBuilder
	if temple == null or director.state.has_jug():
		return
	# Sin cántaro, Lumo comenta el primer paso de savia al que se acerque.
	for id: StringName in temple.seedbeds:
		var bed: Seedbed = temple.seedbeds[id]
		if not _hinted.has(id) and bed.global_position.distance_to(director.player.global_position) < 3.0:
			_hinted[id] = true
			director.hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, "Un semillero seco… Si tuviéramos algo con que regarlo, la raíz que duerme ahí abriría el paso."))
			return


## Coger el cántaro del pedestal del Rey.
func take() -> void:
	if not director.state.take_jug():
		return
	refresh()
	Sfx.play(Sfx.FANFARE_EPIC)
	GameSettings.vibrate(GameSettings.Haptic.BIG_KILL)
	director.hud.banner.show_ribbon("CÁNTARO DE SAVIA", "Riega los semilleros y ata a los enemigos con raíces", SapJugModel.SAP, 3.0)
	var lines: Array[DialogueLine] = [
		DialogueLine.make(StorySpeakers.LUMO, "¡El Cántaro de savia! Huele a bosque despierto… El Rey lo tenía guardado."),
		DialogueLine.make(StorySpeakers.LUMO, "Rama decía que con la savia las raíces del templo crecen en un suspiro. Busca semilleros: puentes, raíces para trepar, rocas que apartar…"),
		DialogueLine.make(StorySpeakers.LUMO, "Y si lo viertes sobre un bicho, se queda atado un momento. A los escarabajos les ablanda la coraza."),
	]
	director.hud.dialogue.play(lines)
	GameSession.save_now()


## Botón del cántaro: riega lo que tenga delante y ata a los enemigos del cono.
func use() -> void:
	var player := director.player
	if player == null or player.health.is_dead or not director.state.has_jug():
		return
	if _cooldown > 0.0:
		Sfx.play(Sfx.SKILL_FAIL)
		return
	_cooldown = COOLDOWN
	var facing := player.facing if player.facing.length_squared() > 0.01 else Vector3(0, 0, 1)
	facing = Vector3(facing.x, 0, facing.z).normalized()
	_pour_fx(player.global_position, facing)
	var bed := _bed_in_front(player.global_position, facing)
	if bed:
		water(bed)
	for node in director.get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Enemy
		if enemy == null or not enemy.is_alive():
			continue
		var offset := enemy.global_position - player.global_position
		offset.y = 0.0
		var reach := CONE_REACH + enemy.get_radius()
		if offset.length() > reach or (offset.length() > 1.2 and offset.normalized().dot(facing) < cos(CONE_ANGLE)):
			continue
		bind(enemy)


func _bed_in_front(from: Vector3, facing: Vector3) -> Seedbed:
	var temple := director.arena as TempleBuilder
	if temple == null:
		return null
	var best: Seedbed = null
	var best_distance := INF
	for id: StringName in temple.seedbeds:
		var bed: Seedbed = temple.seedbeds[id]
		if bed.grown:
			continue
		var offset := bed.global_position - from
		offset.y = 0.0
		var distance := offset.length()
		var in_front := distance < 1.6 or offset.normalized().dot(facing) > 0.3
		if distance <= WATER_REACH and in_front and distance < best_distance:
			best = bed
			best_distance = distance
	return best


## Regar un semillero: con cántaro crece su raíz; sin él, Lumo lo dice.
func water(bed: Seedbed) -> void:
	if bed.grown:
		return
	if not director.state.has_jug():
		director.hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, "La tierra está seca y dura. Hace falta algo para regarla… algo con savia."))
		return
	if not director.state.grow_seed(bed.id):
		return
	bed.grow(true)
	var temple := director.arena as TempleBuilder
	var here := false
	for id: StringName in temple.doors:
		var door: TempleDoor = temple.doors[id]
		if TempleLayout.DOORS[id][4] == bed.id:
			here = true
			door.open(true)
			if door.climb:
				door.climb.interacted.connect(func(_who: Player) -> void: director.climb_root(door))
	Sfx.play(Sfx.BLOOM_FIG)
	if here:
		director.hud.show_toast("¡La raíz crece y abre el paso!", Color(0.6, 1.0, 0.6), 2.2)
	else:
		# Semillero de otro piso (TempleLayout.cross_floor): la raíz se hunde en el suelo.
		director.hud.show_toast("La raíz se hunde en el suelo…\nalgo cruje en el piso de abajo", Color(0.6, 1.0, 0.6), 2.6)
	director.temple_rooms.refresh_map()
	GameSession.save_now()


## Ata al enemigo con raíces un momento y le rompe la coraza.
func bind(enemy: Enemy) -> void:
	# A los jefes no los ata (sería encadenarlos): sólo les apaga la coraza.
	if enemy.data.rank == EnemyData.Rank.BOSS:
		if enemy.armor_active():
			enemy.break_armor(ARMOR_BREAK)
		return
	enemy.stun(BIND_TIME, "¡Atado!")
	if enemy.armor > 0.0:
		enemy.break_armor(ARMOR_BREAK)
	var roots := RootBind.new()
	roots.setup(enemy.get_radius(), BIND_TIME)
	enemy.add_child(roots)


## El cántaro aparece ante el héroe, se inclina y vierte un chorro verde.
func _pour_fx(from: Vector3, facing: Vector3) -> void:
	Sfx.play(Sfx.SKILL)
	Sfx.play(Sfx.LEAVES, -4.0)
	var jug := SapJugModel.new()
	director.arena.add_child(jug)
	jug.global_position = from + facing * 0.7 + Vector3(0, 1.0, 0)
	jug.rotation.y = atan2(facing.x, facing.z) + PI
	jug.scale = Vector3.ONE * 0.2
	var tween := jug.create_tween()
	tween.tween_property(jug, ^"scale", Vector3.ONE * 1.1, 0.12)
	tween.tween_property(jug, ^"rotation:x", -1.1, 0.16)
	tween.tween_interval(0.25)
	tween.tween_property(jug, ^"scale", Vector3.ONE * 0.05, 0.12)
	tween.tween_callback(jug.queue_free)
	for i in 3:
		var at := from + facing * (1.4 + i * 1.3) + Vector3(0, 0.3, 0)
		CombatFX.burst(at, Color(0.6, 1.5, 0.65), 10 - i * 2, 2.2, 0.1, 0.5, -6.0, 50.0)
