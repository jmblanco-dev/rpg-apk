class_name RegionScenes
extends RefCounted
## Las escenas de la región 1 (v1.3), escritas sobre Cutscene. Cada una se ve una vez por
## partida (marca «scene:<id>» de la historia). Si la escena no puede empezar o se salta,
## lo que tenía que pasar en el juego pasa igual.

const STAG := "r1_stag"
const SENTINEL := "r1_sentinel"
const FIG := "r1_fig"
const GATE := "r1_barrow_gate"


static func seen(director: RegionDirector, id: String) -> bool:
	return director.story.has_seen("scene:%s" % id)


static func _begin(director: RegionDirector, id: String) -> Cutscene:
	if seen(director, id):
		return null
	var scene := Cutscene.open(director)
	if scene:
		director.story.mark_seen("scene:%s" % id)
		GameSession.mark_dirty()
	return scene


## Presentación de un jefe: la cámara va hasta él, ruge y sale su nombre.
static func boss_intro(director: RegionDirector, enemy: Enemy, id: String, title: String, subtitle: String, color: Color) -> void:
	if enemy == null or not is_instance_valid(enemy):
		return
	var scene := _begin(director, id)
	if scene == null:
		return
	await scene.look(enemy.global_position, 0.16, 1.2)
	if is_instance_valid(enemy) and enemy.is_inside_tree():
		# El que espera bajo tierra (Centinela) sale ahora.
		var beast := enemy.brain as BeastAI
		if beast:
			beast.surface()
		if not scene.skipped:
			CombatFX.shockwave(enemy.global_position, Color(color, 0.8), 3.4, 0.5)
			CombatFX.shake(0.3)
			Sfx.play(Sfx.BOSS_DIE)
	scene.card(title, subtitle, color)
	await scene.hold(2.3)
	await scene.close()


## La primera higuera despierta: la cámara se aleja para ver la onda de color entera.
## `bloom` es lo que la hace despertar.
static func fig_bloom(director: RegionDirector, center: Vector3, bloom: Callable) -> void:
	var scene := _begin(director, FIG)
	if scene == null:
		bloom.call()
		return
	await scene.look(center, -0.4, 1.0)
	bloom.call()
	await scene.hold(ForestBuilder.FIG_TIME + 0.6)
	await scene.close()


## El último pebetero del Túmulo: la cámara va a la reja mientras se alza. `open_gate` es
## lo que la abre.
static func barrow_gate(director: RegionDirector, open_gate: Callable) -> void:
	var scene := _begin(director, GATE)
	if scene == null:
		open_gate.call()
		return
	scene.light(RegionOne.BARROW_GATE + Vector3(1.2, 2.6, 1.2), BarrowPlay.COLOR)
	await scene.look(RegionOne.BARROW_GATE, 0.12, 1.5)
	open_gate.call()
	if not scene.skipped:
		CombatFX.shake(0.2)
	scene.card("LA REJA SE ALZA", "Los cuatro fuegos arden: la cripta espera", BarrowPlay.COLOR)
	await scene.hold(2.2)
	await scene.close()
