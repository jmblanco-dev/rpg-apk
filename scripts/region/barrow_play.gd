class_name BarrowPlay
extends RefCounted
## Reglas del Túmulo de ceniza (v1.2, BarrowBuilder): la llama en la mano.
##
##   · La cripta está a oscuras. Sin llama, sólo el resplandor de Lumo (un par de metros).
##   · La llama se toma en un pebetero encendido y enciende los apagados (quedan encendidos
##     para siempre: alumbran su sala y sirven para volver a tomarla).
##   · Rodar la apaga. Las espinas sólo se cruzan rodando: tras ellas se va a oscuras.
##   · Dos pebeteros despiertan una emboscada al encenderse.
##   · Con los cuatro encendidos se alza la reja de la cripta: dentro espera el Centinela de
##     ceniza con su escolta. Vencerlo da el cofre épico y un título.
##
## En el Bosque pone la entrada (un dolmen al fondo de la Cresta). Lo llama RegionDirector.

const FLAG_LIT := "r1_barrow_lit"
const FLAG_DONE := "r1_barrow_done"
const FLAG_SEEN := "r1_barrow_seen"
const ACHIEVEMENT := &"r1_barrow"
const SENTINEL := "Centinela de ceniza"
## Emboscadas al encender un pebetero {índice: [[tipo, jefe], …]}.
const AMBUSHES := {
	2: [[&"wraith", ""], [&"wraith", ""], [&"wraith", ""]],
	4: [[&"wolf", ""], [&"wolf", ""], [&"wolf", ""], [&"shroom", ""]],
}
const AMBUSH_LEVELS := Vector2i(7, 9)
## El guardián y su escolta.
const GUARD: Array = [[[&"sentinel", SENTINEL], [&"wraith", ""], [&"beetle", ""]]]
## Modelo propio (BeastModel.Shape.SENTINEL); pelea como un espectro jefe de grupo.
const SENTINEL_SCENE := preload("res://scenes/enemies/ash_sentinel.tscn")
const GUARD_LEVELS := Vector2i(10, 10)
const CRYPT_TRIGGER := 6.5
const COLOR := Color(1.0, 0.72, 0.4)
const GLOW := Color(0.6, 0.8, 1.0)
const TORCH_RANGE := 10.0
const GLOW_RANGE := 5.0

var director: RegionDirector
var barrow: BarrowBuilder
var door: PortalArch
var carrying := false
var fighting := false
var alive: Array[Enemy] = []
var hand_light: OmniLight3D
var _flame: MeshInstance3D


func _init(owner: RegionDirector) -> void:
	director = owner


## Pebeteros encendidos (máscara de bits; el de la entrada, el 0, siempre).
func lit_mask() -> int:
	return int(director.story.flag(FLAG_LIT, 0)) | 1


func is_lit(index: int) -> bool:
	return lit_mask() & (1 << index) != 0


func all_lit() -> bool:
	return lit_mask() == (1 << RegionOne.BARROW_BRAZIERS.size()) - 1


func done() -> bool:
	return bool(director.story.flag(FLAG_DONE, false))


func setup() -> void:
	if director.place == RegionOne.FOREST:
		_setup_door()
		return
	if director.place != RegionOne.BARROW:
		return
	barrow = director.arena as BarrowBuilder
	barrow.exit_door.interactable.interacted.connect(func(_who: Player) -> void: director._go(RegionOne.FOREST, "door:barrow"))
	for k in barrow.braziers.size():
		barrow.braziers[k].interacted.connect(func(_who: Player) -> void: _on_brazier(k))
		barrow.show_brazier(k, is_lit(k))
	barrow.crypt_brazier.interacted.connect(func(_who: Player) -> void: _take_flame())
	barrow.show_gate(all_lit())
	hand_light = OmniLight3D.new()
	hand_light.name = "HandLight"
	hand_light.position = Vector3(0, 1.8, 0)
	director.player.add_child(hand_light)
	_flame = MeshInstance3D.new()
	_flame.mesh = PropFactory.blob(1, 0.3)
	_flame.material_override = ToonMaterials.unshaded(BarrowBuilder.B_FLAME, true, true)
	_flame.scale = Vector3(0.2, 0.34, 0.2)
	_flame.position = Vector3(0.45, 1.5, 0)
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	director.player.add_child(_flame)
	_show_light(false)


func process(_delta: float) -> void:
	if barrow == null:
		return
	if not director.story.flag(FLAG_SEEN, false) and director.hud and director.hud.dialogue:
		director.story.set_flag(FLAG_SEEN, true)
		director.hud.dialogue.say(DialogueLine.make(StorySpeakers.LUMO, "Aquí abajo mi luz no llega lejos… Toma la llama de ese pebetero. Y no ruedes con ella en la mano: se apaga."))
	var player := director.player
	if carrying and (player.dodge.is_active or player.health.is_dead):
		carrying = false
		_show_light(true)
		if not player.health.is_dead:
			director.hud.show_toast("La llama se apaga: vuelve a un pebetero encendido", GLOW, 2.2)
	if done():
		return
	var still: Array[Enemy] = []
	for enemy in alive:
		if is_instance_valid(enemy) and enemy.is_alive():
			still.append(enemy)
	alive = still
	if fighting:
		if player.health.is_dead:
			_stop()
		elif alive.is_empty():
			_win()
		return
	var crypt: Vector3 = RegionOne.BARROW_CRYPT
	if all_lit() and not player.health.is_dead and Vector2(player.global_position.x - crypt.x, player.global_position.z - crypt.z).length() < CRYPT_TRIGGER:
		fighting = true
		Sfx.play(Sfx.BOSS_DIE)
		director.hud.banner.show_ribbon(SENTINEL.to_upper(), "Guarda el sueño de la ceniza", COLOR, 2.6)
		_spawn(GUARD[0], crypt + Vector3(-3.0, 0, -2.0), GUARD_LEVELS, 3.0)
		if not alive.is_empty():
			RegionScenes.boss_intro(director, alive[0], RegionScenes.SENTINEL, SENTINEL.to_upper(), "Guarda el sueño de la ceniza", COLOR)


## La entrada, en el Bosque: un dolmen al fondo de la meseta de la Cresta.
func _setup_door() -> void:
	door = PortalArch.new()
	door.name = "BarrowDoor"
	director.arena.add_child(door)
	var at: Vector3 = RegionOne.BARROW_DOOR
	door.global_position = Vector3(at.x, Ground.height_at(at), at.z)
	door.setup("Bajar al Túmulo de ceniza", COLOR, &"cave")
	door.light(false)
	# El dolmen: dos piedras hincadas, la losa y el montículo de ceniza detrás.
	var stone := Color(0.56, 0.54, 0.56)
	var ash := Color(0.42, 0.4, 0.42)
	var parts: Array = []
	for side: float in [-1.0, 1.0]:
		parts.append([PropFactory.box(), Transform3D(Basis(Vector3.BACK, side * 0.06) * Basis.from_scale(Vector3(0.8, 2.6, 1.0)), Vector3(side * 1.7, 1.3, 0.1)), stone])
	parts.append([PropFactory.box(), Transform3D(Basis(Vector3.BACK, 0.04) * Basis.from_scale(Vector3(4.6, 0.5, 1.5)), Vector3(0, 2.8, 0.1)), stone.darkened(0.12)])
	for k in 4:
		var x := -2.4 + k * 1.6
		parts.append([PropFactory.blob_lite(k % 4, 0.2), Transform3D(Basis.from_scale(Vector3(1.5, 1.2 + (k % 2) * 0.3, 1.2)), Vector3(x, 0.9, -1.5 - (k % 2) * 0.4)), ash if k % 2 == 0 else ash.lightened(0.08)])
	var dolmen := MeshInstance3D.new()
	dolmen.mesh = PropFactory.painted(parts)
	dolmen.material_override = ToonMaterials.vertex_colored(0.3, true)
	door.add_child(dolmen)
	door.interactable.interacted.connect(func(_who: Player) -> void: director._go(RegionOne.BARROW, ""))
	var marker := MinimapMarker.new()
	marker.kind = MinimapMarker.Kind.POINT_OF_INTEREST
	marker.pin_to_edge = false
	door.add_child(marker)


func _show_light(animated: bool) -> void:
	_flame.visible = carrying
	var range_ := TORCH_RANGE if carrying else GLOW_RANGE
	var energy := 2.6 if carrying else 1.5
	hand_light.light_color = BarrowBuilder.B_FLAME if carrying else GLOW
	if animated and hand_light.is_inside_tree():
		var tween := hand_light.create_tween().set_parallel(true)
		tween.tween_property(hand_light, ^"omni_range", range_, 0.3)
		tween.tween_property(hand_light, ^"light_energy", energy, 0.3)
	else:
		hand_light.omni_range = range_
		hand_light.light_energy = energy


func _take_flame() -> void:
	if carrying:
		return
	carrying = true
	Sfx.play(Sfx.UI_TAP)
	_show_light(true)
	director.hud.show_toast("Llevas la llama. Rodar la apaga.", COLOR, 2.0)


## El Soplo de ceniza del Centinela alcanzó al héroe.
func _on_snuffed(_who: Player) -> void:
	if not carrying:
		return
	carrying = false
	_show_light(true)
	director.hud.show_toast("El soplo de ceniza apaga tu llama: hay un pebetero en la cripta", GLOW, 2.6)


func _on_brazier(index: int) -> void:
	if is_lit(index):
		_take_flame()
		return
	if not carrying:
		director.hud.show_toast("El pebetero está frío: hace falta una llama", GLOW, 2.0)
		return
	director.story.set_flag(FLAG_LIT, lit_mask() | (1 << index))
	barrow.show_brazier(index, true)
	Sfx.play(Sfx.LEVEL_UP)
	var at: Vector3 = RegionOne.BARROW_BRAZIERS[index]
	CombatFX.burst(at + Vector3(0, 1.8, 0), COLOR, 18, 3.6, 0.1, 0.7, -1.5, 160.0)
	var count := 0
	for k in RegionOne.BARROW_BRAZIERS.size():
		count += int(k > 0 and is_lit(k))
	if all_lit():
		if RegionScenes.seen(director, RegionScenes.GATE) or not Cutscene.enabled:
			director.hud.show_toast("Los cuatro fuegos arden: la reja de la cripta se alza", COLOR, 3.0)
		RegionScenes.barrow_gate(director, func() -> void: barrow.show_gate(true, true))
	else:
		director.hud.show_toast("Pebetero encendido (%d de %d)" % [count, RegionOne.BARROW_BRAZIERS.size() - 1], COLOR, 2.2)
	if AMBUSHES.has(index):
		director.hud.show_toast("¡Emboscada!", Color(1.0, 0.5, 0.45), 1.6)
		_spawn(AMBUSHES[index], at, AMBUSH_LEVELS, 4.2)
	GameSession.save_now()


func _spawn(members: Array, center: Vector3, levels: Vector2i, spread: float) -> void:
	var before := EnemyScaling.zone_levels
	EnemyScaling.zone_levels = levels
	for k in members.size():
		var scene: PackedScene = SENTINEL_SCENE if members[k][0] == &"sentinel" else director.spawner.camp_scenes.get(members[k][0])
		if scene == null:
			continue
		var spot := center
		for attempt in 8:
			var angle := TAU * (k + attempt * 0.37) / members.size() + 0.6
			spot = center + Vector3(cos(angle), 0, sin(angle)) * spread
			if not BarrowBuilder.blocked(Vector2(spot.x, spot.z), 0.8, true, true):
				break
		var enemy: Enemy = director.spawner.spawn_special(scene, 0.0, spot, true, members[k][1])
		alive.append(enemy)
		if enemy and enemy.brain is BeastAI:
			(enemy.brain as BeastAI).snuffed.connect(_on_snuffed)
	EnemyScaling.zone_levels = before


func _stop() -> void:
	fighting = false
	for enemy in alive:
		if is_instance_valid(enemy):
			enemy.queue_free()
	alive.clear()


func _win() -> void:
	fighting = false
	director.story.set_flag(FLAG_DONE, true)
	Sfx.play(Sfx.LEVEL_UP)
	CombatFX.burst(RegionOne.BARROW_CRYPT + Vector3(0, 2.0, 0), COLOR, 26, 4.6, 0.11, 0.8, -2.0, 180.0)
	director.hud.show_toast("El Centinela descansa. Un cofre aparece en la cripta", COLOR, 3.2)
	director._claim(ACHIEVEMENT)
	director._refresh_chests(true)
	GameSession.save_now()
