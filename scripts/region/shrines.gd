class_name Shrines
extends RefCounted
## Santuarios de reto (v1.2): tres pruebas opcionales al aire libre, en claros del Bosque
## que estaban vacíos. Se pueden repetir para mejorar la marca.
##
##   &"time"  · del tiempo: vencer tres oleadas antes de que se acabe la arena.
##   &"poise" · del temple: vencer dos oleadas recibiendo como mucho tres golpes.
##   &"path"  · de la senda: tocar las siete luces en orden, a la carrera; entre ellas hay
##              espinas (rodeadas se pierde tiempo; rodando se cruzan).
##
## La primera vez cada uno da su logro (gemas) y un cofre raro junto al altar; los tres, un
## título. Datos y juego en un solo sitio: lo llama RegionDirector (setup y process), y el
## ForestBuilder planta las espinas de la senda (THORNS).

const SHRINES := {
	&"time": {"name": "Santuario del tiempo", "at": Vector3(22.0, 0.0, -24.0), "color": Color(1.0, 0.82, 0.4),
		"limit": 80.0, "levels": Vector2i(6, 8),
		"waves": [
			[[&"wolf", ""], [&"wolf", ""], [&"shroom", ""]],
			[[&"beetle", ""], [&"wraith", ""], [&"wolf", ""], [&"shroom", ""]],
			[[&"wolf", RegionOne.LEADER_WOLF], [&"wolf", ""], [&"wraith", ""], [&"beetle", ""]],
		]},
	&"poise": {"name": "Santuario del temple", "at": Vector3(-26.0, 0.0, 18.0), "color": Color(0.55, 0.85, 1.0),
		"hits": 3, "levels": Vector2i(7, 9),
		"waves": [
			[[&"wraith", ""], [&"wraith", ""], [&"shroom", ""]],
			[[&"beetle", RegionOne.LEADER_BEETLE], [&"wolf", ""], [&"wolf", ""], [&"wraith", ""]],
		]},
	&"path": {"name": "Santuario de la senda", "at": Vector3(84.0, 0.0, -72.0), "color": Color(0.6, 1.0, 0.65),
		"limit": 24.0,
		"marks": [Vector3(96.0, 0.0, -70.0), Vector3(104.0, 0.0, -80.0), Vector3(94.0, 0.0, -86.0), Vector3(90.0, 0.0, -78.0),
			Vector3(100.0, 0.0, -75.0), Vector3(82.0, 0.0, -84.0), Vector3(84.0, 0.0, -75.0)]},
}
## Espinas de la senda, en la línea recta entre dos luces: [centro, radio].
const THORNS: Array = [
	[Vector3(99.2, 0.0, -83.0), 2.2],
	[Vector3(92.0, 0.0, -82.0), 2.0],
	[Vector3(95.0, 0.0, -76.5), 2.0],
	[Vector3(83.0, 0.0, -79.5), 2.0],
]
const ARENA_RADIUS := 9.0
## Salirse del círculo (o alejarse de la senda) deshace el reto.
const LEAVE_RADIUS := 15.0
const PATH_LEAVE := 34.0
const MARK_RADIUS := 1.5
const WAVE_PAUSE := 1.0
const ALL := &"r1_shrines"
const STONE := Color(0.62, 0.62, 0.66)
const STONE_DARK := Color(0.42, 0.42, 0.48)

var director: RegionDirector
var running: StringName = &""
var elapsed := 0.0
var wave := -1
var hits := 0
var next_mark := 0
var alive: Array[Enemy] = []
var altars := {}
var _wait := 0.0
var _marks: Array[MeshInstance3D] = []
var _shown := -1
var _listening := false


static func achievement(id: StringName) -> StringName:
	return StringName("r1_shrine_%s" % id)


static func chest(id: StringName) -> StringName:
	return StringName("r_shrine_%s" % id)


func _init(owner: RegionDirector) -> void:
	director = owner


func setup() -> void:
	if director.place != RegionOne.FOREST:
		return
	for id: StringName in SHRINES:
		var data: Dictionary = SHRINES[id]
		var spot := _altar(data["at"], data["color"], data["name"], data.has("waves"))
		spot.interacted.connect(func(_who: Player) -> void: _on_altar(id))
		altars[id] = spot
	var marks: Array = SHRINES[&"path"]["marks"]
	for k in marks.size():
		_marks.append(_mark(marks[k]))
	_light_marks(-1)


func process(delta: float) -> void:
	if running == &"":
		return
	var data: Dictionary = SHRINES[running]
	var player := director.player
	if player.health.is_dead:
		_fail("")
		return
	elapsed += delta
	var center: Vector3 = data["at"]
	var flat := Vector2(player.global_position.x - center.x, player.global_position.z - center.z).length()
	if flat > (PATH_LEAVE if running == &"path" else LEAVE_RADIUS):
		_fail("Te alejas del santuario: el reto se deshace")
		return
	if data.has("limit") and elapsed >= float(data["limit"]):
		_fail("Se acabó la arena del reloj")
		return
	_show_clock(data)
	if running == &"path":
		var marks: Array = data["marks"]
		var goal: Vector3 = marks[next_mark]
		if Vector2(player.global_position.x - goal.x, player.global_position.z - goal.z).length() < MARK_RADIUS:
			next_mark += 1
			Sfx.play(Sfx.UI_TAP)
			if next_mark >= marks.size():
				_win()
				return
			_light_marks(next_mark)
		return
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
	var waves: Array = data["waves"]
	if wave >= waves.size():
		_win()
		return
	_spawn_wave(wave)
	_wait = WAVE_PAUSE
	director.hud.show_toast("Oleada %d de %d" % [wave + 1, waves.size()], data["color"], 1.4)


## Mejor marca guardada (s; 0 = sin marca).
func best(id: StringName) -> float:
	return float(director.story.flag("r1_shrine_best_%s" % id, 0.0))


func _on_altar(id: StringName) -> void:
	if running != &"":
		return
	var data: Dictionary = SHRINES[id]
	running = id
	elapsed = 0.0
	wave = -1
	hits = 0
	next_mark = 0
	_wait = WAVE_PAUSE
	_shown = -1
	alive.clear()
	(altars[id] as Interactable).enabled = false
	if not _listening:
		_listening = true
		director.player.health.damaged.connect(_on_hurt)
	Sfx.play(Sfx.BOSS_DIE)
	var rule := ""
	match id:
		&"time":
			rule = "Tres oleadas en %d s" % int(data["limit"])
		&"poise":
			rule = "Dos oleadas: no recibas más de %d golpes" % int(data["hits"])
		&"path":
			rule = "Toca las siete luces en orden en %d s" % int(data["limit"])
			_light_marks(0)
	var record := best(id)
	if record > 0.0:
		rule += " · tu marca: %.1f s" % record
	director.hud.banner.show_ribbon(String(data["name"]).to_upper(), rule, data["color"], 2.6)


func _on_hurt(_amount: int, _from: Vector3) -> void:
	if running != &"poise":
		return
	hits += 1
	var allowed := int(SHRINES[&"poise"]["hits"])
	if hits > allowed:
		_fail("Demasiados golpes: el temple se quiebra")
	else:
		director.hud.show_toast("Golpe %d de %d" % [hits, allowed], Color(1.0, 0.5, 0.45), 1.2)
		_shown = -1


func _show_clock(data: Dictionary) -> void:
	var left := int(ceil(float(data["limit"]) - elapsed)) if data.has("limit") else int(elapsed)
	if left == _shown:
		return
	_shown = left
	var text := "%d s" % left
	if running == &"poise":
		text = "%d s · golpes %d / %d" % [left, hits, int(data["hits"])]
	elif running == &"path":
		text = "%d s · luz %d / %d" % [left, next_mark + 1, (data["marks"] as Array).size()]
	director.hud.notice.hold(data["name"], text, data["color"])


func _spawn_wave(index: int) -> void:
	var data: Dictionary = SHRINES[running]
	var members: Array = data["waves"][index]
	var center: Vector3 = data["at"]
	var levels := EnemyScaling.zone_levels
	EnemyScaling.zone_levels = data["levels"]
	for k in members.size():
		var scene: PackedScene = director.spawner.camp_scenes.get(members[k][0])
		if scene == null:
			continue
		var angle := TAU * k / members.size() + index * 0.9
		alive.append(director.spawner.spawn_special(scene, 0.0, center + Vector3(cos(angle), 0, sin(angle)) * 5.5, true, members[k][1]))
	EnemyScaling.zone_levels = levels


func _end() -> StringName:
	var id := running
	running = &""
	wave = -1
	for enemy in alive:
		if is_instance_valid(enemy):
			enemy.queue_free()
	alive.clear()
	_light_marks(-1)
	director.hud.notice.release()
	if altars.has(id):
		(altars[id] as Interactable).enabled = true
	return id


func _fail(text: String) -> void:
	_end()
	if text != "":
		Sfx.play(Sfx.UI_TAP)
		director.hud.show_toast(text + "\nToca el altar para volver a intentarlo", Color(1.0, 0.6, 0.5), 2.8)


func _win() -> void:
	var time := elapsed
	var id := _end()
	var data: Dictionary = SHRINES[id]
	var state := director.state
	var record := best(id)
	var first := state.win_shrine(id)
	if record <= 0.0 or time < record:
		director.story.set_flag("r1_shrine_best_%s" % id, snappedf(time, 0.1))
	Sfx.play(Sfx.LEVEL_UP)
	var at: Vector3 = data["at"]
	CombatFX.burst(at + Vector3(0, 2.0, 0), data["color"], 26, 4.6, 0.11, 0.8, -2.0, 180.0)
	if first:
		director.hud.show_toast("¡%s superado! %.1f s\nUn cofre aparece junto al altar" % [data["name"], time], data["color"], 3.2)
		director._claim(achievement(id))
		director._refresh_chests(true)
		if state.shrines_done() == SHRINES.size():
			director._claim(ALL)
	elif record > 0.0 and time < record:
		director.hud.show_toast("¡Nueva marca! %.1f s (antes %.1f s)" % [time, record], data["color"], 3.0)
	else:
		director.hud.show_toast("Superado en %.1f s · tu marca: %.1f s" % [time, record], data["color"], 2.8)
	GameSession.save_now()


# --- Piezas ----------------------------------------------------------------------------

func _place(node: Node3D, at: Vector3) -> void:
	director.arena.add_child(node)
	node.global_position = Vector3(at.x, Ground.height_at(at), at.z)


## El altar: una losa redonda, tres piedras en arco con su gema y, si es de combate, el
## corro de mojones que marca el círculo.
func _altar(at: Vector3, color: Color, title: String, ring: bool) -> Interactable:
	var node := Node3D.new()
	node.name = "Shrine"
	_place(node, at)
	var slab := CylinderMesh.new()
	slab.top_radius = 1.7
	slab.bottom_radius = 1.9
	slab.height = 0.22
	slab.radial_segments = 12
	var parts: Array = [[slab, Transform3D(Basis.IDENTITY, Vector3(0, 0.11, 0)), STONE_DARK]]
	var gems: Array = []
	for k in 3:
		var angle := PI * 1.25 + (k - 1) * 0.75
		var spot := Vector3(cos(angle), 0, sin(angle)) * 1.25
		var height := 2.3 if k == 1 else 1.7
		parts.append([PropFactory.prism_column(k % 2), Transform3D(Basis(Vector3.UP, -angle) * Basis.from_scale(Vector3(0.5, height, 0.42)), spot + Vector3(0, height * 0.5 + 0.2, 0)), STONE])
		gems.append([PropFactory.crystal(), Transform3D(Basis.from_scale(Vector3(0.18, 0.34, 0.18)), spot + Vector3(0, height + 0.45, 0))])
	if ring:
		for k in 10:
			var angle := TAU * k / 10.0
			var spot := Vector3(cos(angle), 0, sin(angle)) * ARENA_RADIUS
			parts.append([PropFactory.prism_column(k % 2), Transform3D(Basis.from_scale(Vector3(0.42, 0.9, 0.42)), spot + Vector3(0, 0.45, 0)), STONE_DARK if k % 2 == 0 else STONE])
	var mesh := MeshInstance3D.new()
	mesh.mesh = PropFactory.painted(parts)
	mesh.material_override = ToonMaterials.vertex_colored(0.3, true)
	node.add_child(mesh)
	var glow := MeshInstance3D.new()
	glow.mesh = PropFactory.merge(gems)
	glow.material_override = ToonMaterials.toon(color, 0.5, false, color, 0.9, 0.7)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(glow)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 1.3
	cylinder.height = 2.0
	shape.shape = cylinder
	shape.position = Vector3(-0.6, 1.0, -0.6)
	body.add_child(shape)
	node.add_child(body)
	var spot := Interactable.new()
	spot.name = "Altar"
	spot.prompt = title
	spot.radius = 2.4
	spot.glint = true
	spot.position = Vector3(0.9, 0, 0.9)
	node.add_child(spot)
	var marker := MinimapMarker.new()
	marker.kind = MinimapMarker.Kind.POINT_OF_INTEREST
	marker.pin_to_edge = false
	spot.add_child(marker)
	return spot


## Una luz de la senda: un mojón con su llama (apagada hasta que toca).
func _mark(at: Vector3) -> MeshInstance3D:
	var node := Node3D.new()
	node.name = "PathMark"
	_place(node, at)
	var parts: Array = [
		[PropFactory.prism_column(0), Transform3D(Basis.from_scale(Vector3(0.4, 1.3, 0.4)), Vector3(0, 0.65, 0)), STONE],
		[PropFactory.box(), Transform3D(Basis.from_scale(Vector3(1.0, 0.14, 1.0)), Vector3(0, 0.06, 0)), STONE_DARK],
	]
	var mesh := MeshInstance3D.new()
	mesh.mesh = PropFactory.painted(parts)
	mesh.material_override = ToonMaterials.vertex_colored(0.3, true)
	node.add_child(mesh)
	var flame := MeshInstance3D.new()
	flame.mesh = PropFactory.crystal()
	flame.scale = Vector3(0.26, 0.5, 0.26)
	flame.position = Vector3(0, 1.85, 0)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(flame)
	return flame


## Enciende la luz que toca (`index`), deja en gris las demás y apaga las ya tocadas.
func _light_marks(index: int) -> void:
	var color: Color = SHRINES[&"path"]["color"]
	for k in _marks.size():
		var flame := _marks[k]
		if k == index:
			flame.visible = true
			flame.material_override = ToonMaterials.toon(color, 0.5, false, color, 1.0, 0.7)
			flame.scale = Vector3(0.34, 0.66, 0.34)
		else:
			flame.visible = index < 0 or k > index
			flame.material_override = ToonMaterials.toon(STONE_DARK, 0.3, false)
			flame.scale = Vector3(0.22, 0.42, 0.22)
