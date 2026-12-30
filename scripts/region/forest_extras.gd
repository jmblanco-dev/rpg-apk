class_name ForestExtras
extends RefCounted
## Lo que la v0.54.0 añade al exterior de la región 1, aparte de RegionDirector (que ya
## es grande): atajos que se abren desde un lado, destellos escondidos, setas de luz de
## «Luz para la Hondonada» y las misiones secundarias nuevas (empezarlas, señalar sus
## objetivos y avisar de lo ya hecho).
##
##   r1_shortcuts (Lumo): abrir los tres atajos. Empieza al ver el primero.
##   r1_leaders (Sefi, tras su mapa): derrotar jefes de grupo (los de corona dorada).
##   r1_glowcaps (Rama, tras despertar la segunda higuera): setas de luz de la Hondonada.

const HINT_RADIUS := 3.2
const NOTICE_RADIUS := 8.0
const LEADERS_NEEDED := 4

var director: RegionDirector
var _glowcaps: Dictionary = {}
var _hinted: Dictionary = {}


func _init(owner: RegionDirector) -> void:
	director = owner


func setup() -> void:
	var forest := director.arena as ForestBuilder
	for id: StringName in forest.shortcuts:
		var gate: ShortcutGate = forest.shortcuts[id]
		if director.state.is_shortcut_open(id):
			gate.open(false)
		gate.interactable.interacted.connect(func(_who: Player) -> void: _open_shortcut(id))
	# v1.0.2: las escalas de cuerda de las cornisas se sueltan desde arriba y se quedan.
	for node in forest.get_tree().get_nodes_in_group(Ladder.GROUP):
		var ladder := node as Ladder
		if not ladder.rope or not forest.is_ancestor_of(ladder):
			continue
		var key := StringName("ladder_%s" % ladder.get_meta(&"ladder_id", &""))
		if director.state.is_shortcut_open(key):
			ladder.dropped = true
		ladder.was_dropped.connect(func() -> void:
			if director.state.open_shortcut(key):
				director.hud.show_toast("Escala de cuerda puesta", Color(0.75, 0.95, 0.6), 2.6)
				GameSession.save_now())
	var ring_material := forest.tint_material(ToonMaterials.Sway.NONE, true)
	for id: StringName in RegionOne.FOREST_SECRETS:
		_add_fairy_ring(forest, RegionOne.FOREST_SECRETS[id], ring_material)
		if GemRewards.has_claimed(director.player.progression, id):
			continue
		var spot := SecretSpot.new()
		spot.setup(id)
		director.arena.add_child(spot)
		spot.global_position = RegionOne.FOREST_SECRETS[id]
		spot.found.connect(func(secret: StringName, gems: int) -> void:
			director.hud.show_secret(GemRewards.display_name(secret), gems)
			GameSession.save_now())


## Corro de setas alrededor de un destello: lo delata de cerca, no desde el camino.
const RING_CAP := Color(0.95, 0.62, 0.5)


func _add_fairy_ring(forest: ForestBuilder, at: Vector3, material: Material) -> void:
	var ring := MeshInstance3D.new()
	ring.name = "FairyRing"
	var parts := []
	for k in 7:
		var angle := TAU * k / 7.0 + 0.3
		var size := 0.34 + 0.1 * (k % 3)
		var spot := Vector3(cos(angle), 0, sin(angle)) * 1.5
		parts.append([PropFactory.toadstool(RING_CAP), Transform3D(Basis(Vector3.UP, angle).scaled(Vector3.ONE * size), spot), Color.WHITE])
	ring.mesh = PropFactory.painted(parts)
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	forest.add_child(ring)
	ring.position = at


## Cada ZONE_POLL: el aviso del lado cerrado y empezar la misión de los atajos.
func poll(at: Vector3) -> void:
	var forest := director.arena as ForestBuilder
	var flat := Vector2(at.x, at.z)
	for id: StringName in forest.shortcuts:
		var gate: ShortcutGate = forest.shortcuts[id]
		if gate.is_open:
			continue
		var data: Dictionary = ForestLayout.SHORTCUTS[id]
		var near_lever := flat.distance_to(data["lever"]) < NOTICE_RADIUS
		var near_back := flat.distance_to(data["back"]) < NOTICE_RADIUS
		if (near_lever or near_back) and director.story.start(&"r1_shortcuts"):
			return
		if flat.distance_to(data["back"]) < HINT_RADIUS and not _hinted.has(id):
			_hinted[id] = true
			var line := "Este tronco del otro lado… si alguien lo empujara desde allí, caería justo encima del río." if gate.kind == &"log" else "Una raíz seca, quebradiza… Desde este lado no le llega mi farol. Por el otro lado seguro que sí."
			director.hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, line))


func _open_shortcut(id: StringName) -> void:
	var forest := director.arena as ForestBuilder
	var gate: ShortcutGate = forest.shortcuts[id]
	if not director.state.open_shortcut(id):
		return
	gate.open(true)
	var name: String = ForestLayout.SHORTCUTS[id]["name"]
	director.hud.show_toast("Atajo abierto: %s" % name, Color(0.75, 0.95, 0.6), 2.6)
	director.story.notify(QuestObjective.Type.REACH, &"shortcut")
	GameSession.save_now()


## Al empezar una misión, lo que ya estaba hecho.
func on_quest_started(quest: QuestData) -> void:
	if quest.id == &"r1_shortcuts":
		var count := director.state.shortcuts_open()
		if count > 0:
			director.story.notify(QuestObjective.Type.REACH, &"shortcut", count)


## Rama y Sefi ofrecen las secundarias nuevas. true si han empezado una.
func on_rama_talk() -> bool:
	return director.story.start(&"r1_glowcaps")


func on_sefi_talk() -> bool:
	return director.story.start(&"r1_leaders")


## Setas de luz: sólo mientras se buscan (como las semillas).
func refresh() -> void:
	var collecting := director._objective_is(QuestObjective.Type.COLLECT, &"glowcap")
	for id: StringName in RegionOne.GLOWCAPS:
		if _glowcaps.has(id) or director.story.flag("r1_glow_%s" % id, false) or not collecting:
			continue
		var cap := RegionPickup.new()
		cap.setup(id, RegionPickup.Kind.GLOWCAP, true)
		director.arena.add_child(cap)
		cap.global_position = RegionOne.GLOWCAPS[id]
		cap.collected.connect(_on_glowcap)
		_glowcaps[id] = cap


func _on_glowcap(pickup: RegionPickup) -> void:
	_glowcaps.erase(pickup.id)
	director.story.set_flag("r1_glow_%s" % pickup.id, true)
	Sfx.play(Sfx.UI_TAP)
	director.story.notify(QuestObjective.Type.COLLECT, &"glowcap")
	GameSession.save_now()


## Dónde señalar los objetivos nuevos ([lugar, piso, posición]…). null si no es de aquí.
func target_spots(target: StringName) -> Variant:
	match target:
		&"shortcut":
			var spots: Array = []
			for id: StringName in ForestLayout.SHORTCUTS:
				if not director.state.is_shortcut_open(id):
					var lever: Vector2 = ForestLayout.SHORTCUTS[id]["lever"]
					spots.append([RegionOne.FOREST, 0, Vector3(lever.x, 0, lever.y)])
			return spots
		&"glowcap":
			var spots: Array = []
			for id: StringName in RegionOne.GLOWCAPS:
				if not director.story.flag("r1_glow_%s" % id, false):
					spots.append([RegionOne.FOREST, 0, RegionOne.GLOWCAPS[id]])
			return spots
		&"leader":
			var spots: Array = []
			for camp: Dictionary in RegionOne.camps_for(RegionOne.FOREST, 0):
				if camp.has("leader"):
					spots.append([RegionOne.FOREST, 0, camp["at"]])
			return spots
	return null
