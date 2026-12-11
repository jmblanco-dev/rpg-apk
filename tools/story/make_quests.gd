extends SceneTree
## Genera las misiones (resources/story/quests/ y el catálogo).
##   Godot --headless --path . -s res://tools/story/make_quests.gd
## Por ahora, la cadena de prueba de la arena (fase A, docs/STORY.md §11):
## guía las primeras aperturas hasta que exista el prólogo.

const O := QuestObjective.Type
const L := StorySpeakers.LUMO
const B := StorySpeakers.BRAM


func _initialize() -> void:
	var quests: Array[QuestData] = []

	var awakening := _quest(&"arena_awakening", "Despierta, Viajero", "Lumo te enseña a defenderte en la arena.", [
		_step(O.KILL, &"", 3, "Derrota enemigos"),
		_step(O.USE_SKILL, &"secondary", 1, "Usa la habilidad de tu arma", [[L, "¡Eso es! Ahora prueba el truco de tu arma: el botón pequeño junto al de atacar."]]),
	])
	awakening.intro = _lines([
		[L, "¡Por fin despiertas! Soy Lumo, una chispa del Corazón de Brilloria."],
		[L, "Esta arena está llena de criaturas grises. Derrota unas cuantas y verás lo que puedes hacer."],
	])
	awakening.outro = _lines([[L, "¡Qué brillo! Ya estás listo para algo más grande."]])
	awakening.reward_xp = 40
	awakening.reward_gold = 30
	awakening.milestones = [&"prologue_subboss"] as Array[StringName]
	quests.append(awakening)

	var king := _quest(&"arena_slime_king", "La corona de gel", "El Rey Limo gobierna la arena. Derrótalo.", [
		_step(O.DEFEAT_BOSS, &"slime_king", 1, "Derrota al Rey Limo"),
	])
	king.prerequisites = [&"arena_awakening"] as Array[StringName]
	king.intro = _lines([
		[L, "¿Oyes eso? El Rey Limo viene a por nosotros."],
		[L, "Usa tu golpe fuerte, el botón grande. ¡Y rueda cuando se prepare para saltar!"],
	])
	king.outro = _lines([
		[L, "¡Lo has conseguido! Al subir de nivel ganarás puntos: ya puedes repartirlos en tu ficha."],
		[L, "Y mira: Bram ha encendido su forja junto a la arena."],
	])
	king.reward_xp = 120
	king.reward_gold = 100
	king.milestones = [&"prologue_boss", &"reach_plaza", &"map_charted"] as Array[StringName]
	quests.append(king)

	var forge := _quest(&"arena_bram", "La forja de Bram", "Bram puede mejorar tu equipo.", [
		_step(O.TALK, &"forge", 1, "Habla con Bram en la forja"),
	])
	forge.giver = B
	forge.prerequisites = [&"arena_slime_king"] as Array[StringName]
	forge.outro = _lines([
		[B, "¡Un Viajero! Trae lo que encuentres y lo dejo como nuevo."],
		[B, "Con oro subo el nivel de tus piezas. Lo demás, ya lo irás viendo."],
	])
	forge.reward_gold = 150
	quests.append(forge)

	var catalog := QuestCatalog.new()
	for quest in quests:
		var path := "res://resources/story/quests/%s.tres" % quest.id
		quest.take_over_path(path)
		_check(ResourceSaver.save(quest, path), path)
		catalog.quests.append(load(path) as QuestData)
	_check(ResourceSaver.save(catalog, QuestCatalog.DEFAULT_PATH), QuestCatalog.DEFAULT_PATH)
	print("Misiones: %d" % quests.size())
	quit()


func _quest(id: StringName, title: String, summary: String, steps: Array[QuestObjective]) -> QuestData:
	var quest := QuestData.new()
	quest.id = id
	quest.chapter = -1
	quest.title = title
	quest.summary = summary
	quest.objectives = steps
	return quest


func _step(type: QuestObjective.Type, target: StringName, count: int, text: String, intro: Array = []) -> QuestObjective:
	var objective := QuestObjective.make(type, target, count, text)
	objective.intro = _lines(intro)
	return objective


func _lines(specs: Array) -> Array[DialogueLine]:
	var result: Array[DialogueLine] = []
	for spec: Array in specs:
		result.append(DialogueLine.make(spec[0], spec[1]))
	return result


func _check(error: Error, path: String) -> void:
	if error != OK:
		push_error("No se pudo guardar %s (%d)" % [path, error])
