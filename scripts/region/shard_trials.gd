class_name ShardTrials
extends RefCounted
## Pruebas de las esquirlas (v1.2, DawnMirror.TRIALS): la llama de la Cresta, la carrera de
## las espinas y el corro de los tocones. Cada una tiene presa a su esquirla en una jaula de
## espinas; al superarla, la jaula se deshace para siempre (RegionState.win_trial). Pone sus
## piezas (pebeteros, piedras) en el lugar al entrar y las anima; el RegionDirector la llama
## en setup() y process().

const STONE := Color(0.5, 0.48, 0.56)
const STONE_DARK := Color(0.36, 0.34, 0.42)
const BRONZE := Color(0.72, 0.55, 0.3)
const RUNE := Color(1.0, 0.55, 0.85)
const FLAME := Color(1.6, 1.05, 0.45)
const WAVE_PAUSE := 1.0

var director: RegionDirector
## Prueba en marcha (&"" = ninguna) y lo que le queda.
var running: StringName = &""
var time_left := 0.0
var wave := -1
var alive: Array[Enemy] = []
var _wait := 0.0
var _carried: Node3D
## esquirla → Interactable de salida (pebetero con llama o piedra) y de llegada (pebetero).
var starts := {}
var targets := {}
var _fires := {}


func _init(owner: RegionDirector) -> void:
	director = owner


## Esquirlas con prueba que están en este lugar.
func here() -> Array[StringName]:
	var list: Array[StringName] = []
	for id: StringName in DawnMirror.TRIALS:
		var entry: Array = RegionOne.SHARDS[id]
		if entry[0] == director.place and int(entry[1]) == director.floor_here:
			list.append(id)
	return list


func setup() -> void:
	for id in here():
		var trial: Dictionary = DawnMirror.TRIALS[id]
		var done := director.state.trial_done(id) or director.state.has_shard(id)
		var pickup := director._shards.get(id) as RegionPickup
		if pickup:
			pickup.set_caged(not done)
		match trial["kind"]:
			&"flame":
				starts[id] = _brazier(trial["source"], true, "Tomar la llama")
				targets[id] = _brazier(trial["target"], done, "Encender el pebetero", id)
				(targets[id] as Interactable).enabled = not done
				(starts[id] as Interactable).interacted.connect(func(_who: Player) -> void: _take_flame(id))
				(targets[id] as Interactable).interacted.connect(func(_who: Player) -> void: _light(id))
			&"race", &"fight":
				var prompt := "Hacer cantar la piedra" if trial["kind"] == &"race" else "Llamar a la piedra del corro"
				starts[id] = _stone(trial["start"], prompt)
				(starts[id] as Interactable).enabled = not done
				(starts[id] as Interactable).interacted.connect(func(_who: Player) -> void: _start(id))


func process(delta: float) -> void:
	if running == &"":
		return
	var trial: Dictionary = DawnMirror.TRIALS[running]
	if director.player.health.is_dead:
		_fail("")
		return
	match trial["kind"]:
		&"flame":
			time_left -= delta
			if director.player.dodge.is_active or director.player.is_phasing():
				_fail("Al rodar, la llama se apaga")
			elif time_left <= 0.0:
				_fail("La llama se consume antes de llegar")
			elif _carried:
				_carried.scale = Vector3.ONE * (0.45 + 0.55 * time_left / float(trial["time"]))
		&"race":
			time_left -= delta
			if director.state.has_shard(running):
				running = &""
			elif time_left <= 0.0:
				_fail("La piedra calla y las espinas se cierran")
		&"fight":
			var still: Array[Enemy] = []
			for enemy in alive:
				if is_instance_valid(enemy) and enemy.is_alive():
					still.append(enemy)
			alive = still
			if not alive.is_empty():
				return
			_wait -= delta
			if _wait > 0.0:
				return
			wave += 1
			var waves: Array = trial["waves"]
			if wave >= waves.size():
				_win(running)
				return
			_spawn_wave(running, wave)
			_wait = WAVE_PAUSE
			director.hud.show_toast("Oleada %d de %d" % [wave + 1, waves.size()], RUNE, 1.6)


# --- La llama --------------------------------------------------------------------------

func _take_flame(id: StringName) -> void:
	if running != &"" or director.state.trial_done(id):
		return
	running = id
	time_left = float(DawnMirror.TRIALS[id]["time"])
	Sfx.play(Sfx.UI_TAP)
	if _carried == null or not is_instance_valid(_carried):
		_carried = Node3D.new()
		var mesh := MeshInstance3D.new()
		mesh.mesh = PropFactory.blob(1, 0.3)
		mesh.material_override = ToonMaterials.unshaded(FLAME, true, true)
		mesh.scale = Vector3(0.2, 0.34, 0.2)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_carried.add_child(mesh)
		director.player.add_child(_carried)
		_carried.position = Vector3(0.45, 1.5, 0)
	_carried.visible = true
	director.hud.show_toast("Llevas la llama: se consume en %d s.\nRodar la apaga." % int(time_left), Color(1.0, 0.8, 0.45), 2.4)


func _light(id: StringName) -> void:
	if running != id:
		director.hud.show_toast("El pebetero está frío: hace falta una llama", Color(1.0, 0.8, 0.45), 2.0)
		return
	if _carried:
		_carried.visible = false
	(_fires[id] as Node3D).visible = true
	(targets[id] as Interactable).enabled = false
	_win(id)


# --- Carrera y combate -----------------------------------------------------------------

func _start(id: StringName) -> void:
	if running != &"" or director.state.trial_done(id):
		return
	var trial: Dictionary = DawnMirror.TRIALS[id]
	running = id
	Sfx.play(Sfx.UI_TAP)
	if trial["kind"] == &"race":
		time_left = float(trial["time"])
		var pickup := director._shards.get(id) as RegionPickup
		if pickup:
			pickup.set_caged(false, true)
		director.hud.show_toast("La piedra canta %d s: las espinas sueltan la esquirla.\n¡Corre!" % int(time_left), RUNE, 2.6)
	else:
		wave = -1
		_wait = WAVE_PAUSE
		alive.clear()
		(starts[id] as Interactable).enabled = false
		director.hud.banner.show_ribbon("¡EL CORRO DESPIERTA!", "Vence a lo que guarda la esquirla", RUNE, 2.2)


func _spawn_wave(id: StringName, index: int) -> void:
	var trial: Dictionary = DawnMirror.TRIALS[id]
	var members: Array = trial["waves"][index]
	var center: Vector3 = RegionOne.SHARDS[id][2]
	var levels := EnemyScaling.zone_levels
	EnemyScaling.zone_levels = trial["levels"]
	for k in members.size():
		var scene: PackedScene = director.spawner.camp_scenes.get(members[k][0])
		if scene == null:
			continue
		var angle := TAU * k / members.size() + index * 0.9
		alive.append(director.spawner.spawn_special(scene, 0.0, center + Vector3(cos(angle), 0, sin(angle)) * 4.2, true, members[k][1]))
	EnemyScaling.zone_levels = levels


func _fail(text: String) -> void:
	var id := running
	running = &""
	wave = -1
	if _carried and is_instance_valid(_carried):
		_carried.visible = false
	for enemy in alive:
		if is_instance_valid(enemy):
			enemy.queue_free()
	alive.clear()
	var pickup := director._shards.get(id) as RegionPickup
	if pickup and not director.state.trial_done(id):
		pickup.set_caged(true)
	if starts.has(id):
		(starts[id] as Interactable).enabled = true
	if text != "":
		director.hud.show_toast(text, Color(1.0, 0.8, 0.45), 2.2)


func _win(id: StringName) -> void:
	running = &""
	wave = -1
	if not director.state.win_trial(id):
		return
	Sfx.play(Sfx.LEVEL_UP)
	var pickup := director._shards.get(id) as RegionPickup
	if pickup:
		pickup.set_caged(false, true)
	if starts.has(id) and DawnMirror.TRIALS[id]["kind"] != &"flame":
		(starts[id] as Interactable).enabled = false
	director.hud.show_toast("Las espinas se deshacen: la esquirla está libre", RUNE, 2.6)
	GameSession.save_now()


# --- Piezas ----------------------------------------------------------------------------

func _place(node: Node3D, at: Vector3) -> void:
	director.arena.add_child(node)
	node.global_position = Vector3(at.x, Ground.height_at(at), at.z)


func _brazier(at: Vector3, lit: bool, prompt: String, fire_of: StringName = &"") -> Interactable:
	var node := Node3D.new()
	node.name = "ShardBrazier"
	_place(node, at)
	var bowl := CylinderMesh.new()
	bowl.top_radius = 0.55
	bowl.bottom_radius = 0.3
	bowl.height = 0.3
	bowl.radial_segments = 10
	var parts: Array = [
		[PropFactory.prism_column(0), Transform3D(Basis.from_scale(Vector3(0.5, 0.8, 0.5)), Vector3(0, 0.4, 0)), STONE_DARK],
		[bowl, Transform3D(Basis.IDENTITY, Vector3(0, 0.95, 0)), BRONZE],
	]
	var mesh := MeshInstance3D.new()
	mesh.mesh = PropFactory.painted(parts)
	mesh.material_override = ToonMaterials.vertex_colored(0.3, true)
	node.add_child(mesh)
	var fire := MeshInstance3D.new()
	fire.mesh = PropFactory.blob(1, 0.3)
	fire.material_override = ToonMaterials.unshaded(FLAME, true, true)
	fire.scale = Vector3(0.36, 0.6, 0.36)
	fire.position = Vector3(0, 1.3, 0)
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.visible = lit
	node.add_child(fire)
	if fire_of != &"":
		_fires[fire_of] = fire
	_solid(node, 0.45)
	return _spot(node, prompt)


func _stone(at: Vector3, prompt: String) -> Interactable:
	var node := Node3D.new()
	node.name = "ShardStone"
	_place(node, at)
	var parts: Array = [
		[PropFactory.prism_column(1), Transform3D(Basis.from_scale(Vector3(0.42, 1.5, 0.36)), Vector3(0, 0.75, 0)), STONE],
		[PropFactory.box(), Transform3D(Basis.from_scale(Vector3(1.1, 0.18, 1.0)), Vector3(0, 0.09, 0)), STONE_DARK],
		[PropFactory.box(), Transform3D(Basis(Vector3.BACK, PI * 0.25) * Basis.from_scale(Vector3(0.22, 0.22, 0.05)), Vector3(0, 1.05, 0.37)), RUNE],
	]
	var mesh := MeshInstance3D.new()
	mesh.mesh = PropFactory.painted(parts)
	mesh.material_override = ToonMaterials.vertex_colored(0.3, true)
	node.add_child(mesh)
	_solid(node, 0.45)
	return _spot(node, prompt)


func _solid(node: Node3D, radius: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = radius
	cylinder.height = 1.6
	shape.shape = cylinder
	shape.position.y = 0.8
	body.add_child(shape)
	node.add_child(body)


func _spot(node: Node3D, prompt: String) -> Interactable:
	var spot := Interactable.new()
	spot.prompt = prompt
	spot.radius = 2.0
	spot.glint = true
	node.add_child(spot)
	return spot
