extends "res://tests/test_case.gd"
## Fase D: regiones del mundo, nivel de mundo y viaje entre regiones (WorldRegions).


func _story() -> StoryProgress:
	return StoryProgress.new(CharacterProfile.create("Lia", CharacterProfile.Sex.FEMALE, "rogue"))


func _finish_forest(story: StoryProgress) -> void:
	story.profile.story["done"]["forest_call"] = true
	story.profile.story["done"]["r1_heart"] = true
	story.reach(&"chapter1_done")


func test_six_regions_with_their_crystals() -> void:
	assert_eq(WorldRegions.ORDER.size(), 6, "seis regiones (docs/STORY.md §2)")
	for id in WorldRegions.ORDER:
		assert_true(WorldRegions.DATA.has(id), "%s tiene datos" % id)
		assert_false(WorldRegions.crystal_name(id).is_empty(), "%s tiene cristal" % id)
		var point := WorldRegions.map_point(id)
		assert_true(absf(point.x) <= 1.0 and absf(point.y) <= 1.0, "%s cabe en el mapa del mundo" % id)
	assert_true(WorldRegions.is_built(WorldRegions.FOREST) and WorldRegions.is_built(WorldRegions.DUNES), "Bosque y Dunas se pueden visitar")
	assert_false(WorldRegions.is_built(WorldRegions.PEAKS), "los Picos aún no están construidos")


func test_a_new_hero_has_everything_closed() -> void:
	var story := _story()
	for id in WorldRegions.ORDER:
		assert_eq(WorldRegions.state(story, id), WorldRegions.State.LOCKED, "%s cerrada al empezar" % id)
	assert_eq(WorldRegions.world_level(story), 0, "nivel de mundo 0 al empezar")


func test_the_forest_opens_with_its_call() -> void:
	var story := _story()
	story.profile.story["active"]["forest_call"] = {"step": 0, "count": 0}
	assert_true(WorldRegions.can_travel(story, WorldRegions.FOREST), "la llamada del bosque abre su portal")
	assert_false(WorldRegions.is_open(story, WorldRegions.DUNES), "las Dunas esperan al Cristal de Vida")


## Orden semilibre (§6.2): el Cristal de Vida abre Dunas y Picos a la vez; los dos
## siguientes piden Dunas y Picos; el Ocaso, los cinco.
func test_semi_free_order() -> void:
	var story := _story()
	_finish_forest(story)
	assert_eq(WorldRegions.state(story, WorldRegions.FOREST), WorldRegions.State.RESTORED, "el bosque, restaurado")
	assert_true(WorldRegions.is_open(story, WorldRegions.DUNES) and WorldRegions.is_open(story, WorldRegions.PEAKS), "Dunas y Picos a la vez")
	assert_true(WorldRegions.can_travel(story, WorldRegions.DUNES), "a las Dunas ya se puede ir")
	assert_false(WorldRegions.can_travel(story, WorldRegions.PEAKS), "a los Picos aún no (sin construir)")
	assert_false(WorldRegions.is_open(story, WorldRegions.EMBERS), "Tierras Ardientes piden Dunas y Picos")
	assert_true(WorldRegions.lock_reason(story, WorldRegions.EMBERS).contains("Cristal del Sol"), "se dice qué cristal falta")
	story.reach(&"chapter2_done")
	assert_false(WorldRegions.is_open(story, WorldRegions.WINDS), "con un solo cristal de los dos no basta")
	story.reach(&"chapter3_done")
	assert_true(WorldRegions.is_open(story, WorldRegions.EMBERS) and WorldRegions.is_open(story, WorldRegions.WINDS), "con Sol y Hielo se abren las dos")
	assert_false(WorldRegions.is_open(story, WorldRegions.DUSK), "el Ocaso pide los cinco")
	story.reach(&"chapter4_done")
	story.reach(&"chapter5_done")
	assert_true(WorldRegions.is_open(story, WorldRegions.DUSK), "con los cinco, el Ocaso")
	assert_eq(WorldRegions.world_level(story), 5, "cinco cristales: nivel de mundo 5")


func test_legacy_saves_see_regions_open_but_without_crystals() -> void:
	var story := _story()
	story.unlock_all()
	assert_true(WorldRegions.can_travel(story, WorldRegions.DUNES), "las partidas antiguas lo tienen todo abierto")
	assert_eq(WorldRegions.world_level(story), 0, "pero no tienen cristales: no suben el nivel de mundo")
	# Las «legacy» no guardan hitos (ya los tienen abiertos): el cristal sale de la misión final.
	story.profile.story["done"]["r1_heart"] = true
	story.reach(&"chapter1_done")
	assert_eq(WorldRegions.state(story, WorldRegions.FOREST), WorldRegions.State.RESTORED, "devolver el Cristal de Vida cuenta también en una partida antigua")
	assert_eq(WorldRegions.world_level(story), 1, "y sube el nivel de mundo")


## El nivel de mundo sube el nivel mínimo de los enemigos (también en regiones antiguas).
func test_world_level_raises_enemy_floor() -> void:
	assert_eq(WorldRegions.with_floor(Vector2i(2, 9), 0), Vector2i(2, 9), "sin cristales no cambia")
	assert_eq(WorldRegions.with_floor(Vector2i(2, 9), 1), Vector2i(12, 12), "con uno, nada por debajo de 12")
	assert_eq(WorldRegions.with_floor(Vector2i(12, 22), 1), Vector2i(12, 22), "las Dunas ya empiezan en 12")
	assert_eq(WorldRegions.with_floor(Vector2i(12, 22), 2), Vector2i(24, 24), "con dos cristales, las Dunas suben")
	assert_eq(WorldRegions.with_floor(Vector2i.ZERO, 3), Vector2i.ZERO, "sin franja (Plaza) no se escala")
	var story := _story()
	_finish_forest(story)
	assert_eq(WorldRegions.levels(story, WorldRegions.DUNES), Vector2i(12, 22), "niveles que enseña el mapa")


func test_zone_levels_of_each_place() -> void:
	var story := _story()
	var main_script: GDScript = load("res://scripts/main/main.gd")
	assert_eq(main_script.call("zone_levels_for", story, RegionOne.FOREST, 0, false), RegionOne.LEVELS["forest"], "el bosque sin cristales, como antes")
	assert_eq(main_script.call("zone_levels_for", story, "clearing", 0, true), Vector2i(1, 3), "el prólogo no se toca")
	_finish_forest(story)
	assert_eq(main_script.call("zone_levels_for", story, RegionOne.FOREST, 0, false), Vector2i(12, 12), "el bosque restaurado sube a 12")
	assert_eq(main_script.call("zone_levels_for", story, WorldRegions.DUNES_LOCATION, 0, false), Vector2i(12, 22), "las Dunas, con su franja")


func test_world_level_improves_loot_quality() -> void:
	var table := LootTable.new()
	table.quality_weights = PackedFloat32Array([70, 24, 5, 1, 0, 0])
	var base := LootRoll.quality_weights(table, 0)
	assert_eq(base, PackedFloat32Array([70, 24, 5, 1, 0, 0]), "sin nivel de mundo, los pesos de la tabla")
	var boosted := LootRoll.quality_weights(table, 2)
	assert_true(boosted[WeaponQuality.Grade.EPIC] > base[WeaponQuality.Grade.EPIC], "más Épicas")
	assert_true(boosted[WeaponQuality.Grade.LEGENDARY] > 0.0, "ya pueden salir Legendarias")
	assert_eq(boosted[WeaponQuality.Grade.MYTHIC], 0.0, "la Mítica nunca sale de botín")
	assert_eq(boosted[WeaponQuality.Grade.COMMON], 70.0, "lo común no cambia")


func test_places_of_the_new_regions() -> void:
	var story := _story()
	story.profile.story["done"][String(StoryProgress.PROLOGUE_END)] = true
	story.set_location(WorldRegions.DUNES_LOCATION)
	assert_eq(story.location(), WorldRegions.DUNES_LOCATION, "las Dunas son un lugar válido")
	assert_eq(WorldRegions.region_of(WorldRegions.DUNES_LOCATION), WorldRegions.DUNES)
	assert_eq(WorldRegions.region_of(RegionOne.TEMPLE), WorldRegions.FOREST, "el templo es del Bosque")
	assert_eq(WorldRegions.region_of(StoryProgress.PLAZA), &"", "la Plaza no es de ninguna región")


func test_dunes_arrival_quest() -> void:
	var quest := QuestCatalog.get_default().find(&"r2_arrival")
	assert_true(quest != null, "la llegada a las Dunas existe")
	if quest == null:
		return
	assert_eq(quest.prerequisites, [&"r1_heart"] as Array[StringName], "empieza con el Cristal de Vida")
	assert_eq(quest.objective(0).target, &"dunes", "primero, cruzar a las Dunas")
	assert_eq(quest.objective(1).target, DunesBuilder.CARAVAN_NPC, "después, hablar con Tamsa")
	var story := _story()
	_finish_forest(story)
	story.start_available()
	assert_true(story.is_active(&"r2_arrival"), "se abre sola al acabar el capítulo 1")


## El altar de la Plaza pone un pilar por región y sus cristales según la historia.
func test_portal_altar_follows_the_story() -> void:
	var altar := PortalAltar.new()
	altar._ready()
	assert_eq(altar.crystals.size(), 6, "un cristal por región")
	var story := _story()
	altar.refresh(story)
	assert_false(altar.arch.lit, "sin regiones abiertas el arco está apagado")
	_finish_forest(story)
	altar.refresh(story)
	assert_true(altar.arch.lit, "con el bosque abierto se enciende")
	assert_eq(altar.state_of(WorldRegions.FOREST), WorldRegions.State.RESTORED, "el cristal del bosque brilla")
	assert_eq(altar.state_of(WorldRegions.DUNES), WorldRegions.State.OPEN, "el de las Dunas se despierta")
	assert_eq(altar.state_of(WorldRegions.EMBERS), WorldRegions.State.LOCKED, "los demás siguen grises")
	var points := PortalAltar.pylon_points()
	for i in points.size():
		for j in range(i + 1, points.size()):
			assert_true(points[i].distance_to(points[j]) > 0.5, "los pilares no se pisan")
	altar.free()


func test_world_travel_texts() -> void:
	var story := _story()
	assert_eq(WorldTravelPanel.state_text(story, WorldRegions.DUNES), "Cerrada")
	_finish_forest(story)
	assert_true(WorldTravelPanel.state_text(story, WorldRegions.FOREST).contains("Cristal de Vida"), "restaurada: su cristal")
	assert_true(WorldTravelPanel.state_text(story, WorldRegions.PEAKS).contains("niebla"), "abierta pero sin construir")
	assert_eq(WorldTravelPanel.state_text(story, WorldRegions.DUNES, WorldRegions.DUNES), "Estás aquí")
	assert_true(WorldTravelPanel.detail_text(story, WorldRegions.DUNES).contains("12–22"), "se dicen los niveles")
	assert_true(WorldTravelPanel.detail_text(story, WorldRegions.EMBERS).contains("Necesita"), "y lo que falta")
