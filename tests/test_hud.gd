extends "res://tests/test_case.gd"
## HUD: márgenes de zona segura, escala en tabletas, avisos de botín, objetivo y menú.
## (Lo que necesita la escena de juego se comprueba en smoke_main.gd.)


func test_safe_area_uses_minimum_margin_without_cutout() -> void:
	var margins := SafeAreaFrame.compute_margins(Vector4.ZERO, Vector2(3120, 1440), Vector2(1560, 720), Vector4(28, 18, 28, 16))
	assert_eq(margins, Vector4(28, 18, 28, 16))


func test_safe_area_converts_cutout_to_canvas_units() -> void:
	# Cámara frontal de 120 px a la izquierda en una ventana el doble de grande que el lienzo.
	var margins := SafeAreaFrame.compute_margins(Vector4(120, 0, 0, 40), Vector2(3120, 1440), Vector2(1560, 720), Vector4(28, 18, 28, 16))
	assert_eq(margins, Vector4(60, 18, 28, 20))


func test_system_insets_from_safe_rect() -> void:
	var insets := SafeAreaFrame.system_insets(Rect2i(100, 0, 2900, 1400), Vector2i(3120, 1440))
	assert_eq(insets, Vector4(100, 0, 120, 40))
	assert_eq(SafeAreaFrame.system_insets(Rect2i(), Vector2i(3120, 1440)), Vector4.ZERO, "sin datos del sistema no hay zona insegura")


func test_frame_scales_down_only_on_narrow_screens() -> void:
	assert_eq(SafeAreaFrame.compute_scale(1504.0), 1.0, "móvil 19,5:9")
	assert_eq(SafeAreaFrame.compute_scale(1224.0), 1.0, "16:9")
	assert_true(SafeAreaFrame.compute_scale(904.0) < 0.8, "tableta 4:3")


func test_loot_feed_merges_same_item_and_caps_rows() -> void:
	var feed := LootFeed.new()
	feed.notify("Oro", 5)
	feed.notify("Oro", 3)
	assert_eq(feed.rows.size(), 1, "el mismo objeto seguido se suma")
	assert_eq(int(feed.rows[0]["amount"]), 8)
	for i in 6:
		feed.notify("Material %d" % i, 1, &"rune", LootFeed.MATERIAL)
	assert_eq(feed.rows.size(), LootFeed.MAX_ROWS, "nunca más de MAX_ROWS filas")
	assert_eq(feed.rows[feed.rows.size() - 1]["name"], "Material 5", "la más reciente queda al final")
	feed.free()


func test_quest_tracker_hidden_without_objective_and_collapses() -> void:
	var tracker := QuestTracker.new()
	tracker.set_objective("Encuentra la entrada de las ruinas")
	assert_true(tracker.visible)
	tracker.set_collapsed(true)
	assert_true(tracker.custom_minimum_size.x < QuestTracker.WIDTH, "contraído ocupa menos")
	tracker.set_collapsed(false)
	assert_eq(tracker.custom_minimum_size.x, QuestTracker.WIDTH)
	tracker.clear()
	assert_false(tracker.visible, "sin objetivo no se ve")
	tracker.free()


func test_menu_hides_what_the_story_has_not_opened() -> void:
	var menu := GameMenu.new()
	menu.story = StoryProgress.new(CharacterProfile.create("Nueva", CharacterProfile.Sex.MALE))
	for section: StringName in [GameMenu.CHARACTER, GameMenu.QUESTS, GameMenu.SETTINGS]:
		assert_true(menu.is_available(section), "%s siempre disponible" % section)
	for section: StringName in [GameMenu.TALENTS, GameMenu.CODEX, GameMenu.INVENTORY, GameMenu.MAP, GameMenu.SHOP]:
		assert_false(menu.is_available(section), "%s aún cerrada" % section)
	assert_false(menu.choose(GameMenu.SHOP), "una sección cerrada no hace nada")
	menu.story.reach(&"first_gems")
	assert_true(menu.is_available(GameMenu.SHOP), "las primeras gemas abren la tienda")
	menu.story.unlock_all()
	assert_true(menu.is_available(GameMenu.CODEX))
	menu.free()


func test_emulated_events_are_not_taps() -> void:
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	assert_true(UiStyle.is_press(touch), "un dedo de verdad es un toque")
	var mouse := InputEventMouseButton.new()
	mouse.pressed = true
	mouse.button_index = MOUSE_BUTTON_LEFT
	assert_true(UiStyle.is_press(mouse), "un clic de verdad es un toque")
	# Android emula un clic por cada dedo: si contara, abriría y cerraría el menú a la vez.
	mouse.device = InputEvent.DEVICE_ID_EMULATION
	assert_false(UiStyle.is_press(mouse), "el clic emulado no cuenta")
	touch.device = InputEvent.DEVICE_ID_EMULATION
	assert_false(UiStyle.is_press(touch), "el dedo emulado desde el ratón no cuenta")
	touch.device = 0
	touch.pressed = false
	assert_false(UiStyle.is_press(touch), "soltar no es tocar")


## Un objetivo largo no se corta: pasa a dos líneas (sin perder palabras) y la placa crece.
func test_long_objective_wraps_instead_of_cutting() -> void:
	var tracker := QuestTracker.new()
	# Corto de verdad: en CI las fuentes miden algo más que en local.
	tracker.set_objective("Ve a la aldea")
	assert_eq((tracker.layout_lines()[0] as Array).size(), 1, "uno corto cabe en una línea")
	var short_height := tracker.custom_minimum_size.y
	var text := "Enciende las antorchas en el orden del mural del templo"
	tracker.set_objective(text)
	var layout := tracker.layout_lines()
	var lines: Array = layout[0]
	assert_eq(lines.size(), 2, "uno largo, dos líneas")
	assert_eq(" ".join(lines), text, "sin perder palabras")
	assert_true(tracker.custom_minimum_size.y > short_height, "la placa crece")
	for line: String in lines:
		assert_true(UiStyle.font().get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, layout[1]).x <= QuestTracker.WIDTH - 28.0, "cada línea cabe")
	tracker.free()


# --- Iconos de acción (v1.0.1) ---------------------------------------------------------

func test_every_skill_has_its_own_icon() -> void:
	var seen := {}
	for file in DirAccess.get_files_at("res://resources/weapons"):
		var weapon := load("res://resources/weapons/" + file.trim_suffix(".remap")) as WeaponData
		if weapon == null:
			continue
		for skill: WeaponSkill in [weapon.skill, weapon.ultimate]:
			if skill:
				seen[skill.display_name] = SkillIcons.key(skill)
	for skill: WeaponSkill in SkillCatalog.get_default().skills:
		seen[skill.display_name] = SkillIcons.key(skill)
	assert_true(seen.size() >= 25, "las habilidades de las armas y las del catálogo")
	var used := {}
	for title: String in seen:
		var key: StringName = seen[title]
		assert_true(key in SkillIcons.GLYPHS, "%s tiene dibujo" % title)
		assert_false(used.has(key), "%s no comparte dibujo con %s" % [title, used.get(key, "")])
		used[key] = title
	# Cada dibujo sale entero por CanvasBatch (una llamada de dibujo por botón).
	var item := Control.new()
	var batch := CanvasBatch.new(item)
	for key: StringName in SkillIcons.GLYPHS:
		batch.begin()
		SkillIcons.glyph(batch, key, Vector2(100, 100), 50.0, Color.ORANGE)
		assert_true(batch.pending_triangles() > 20, "%s dibuja algo" % key)
	item.free()


# --- CanvasBatch: las figuras del HUD en un solo lote ----------------------------------

func test_canvas_batch_collects_shapes_into_one_batch() -> void:
	var item := Control.new()
	var batch := CanvasBatch.new(item)
	batch.begin()
	batch.draw_circle(Vector2(50, 50), 20, Color.RED)
	assert_eq(batch.pending_triangles(), CanvasBatch.CIRCLE_SEGMENTS - 2, "un círculo es un abanico")
	UiStyle.round_button(batch, Vector2(100, 100), 40, Color.ORANGE)
	HudArt.gold_ring(batch, Vector2(200, 100), 50)
	HudArt.plate(batch, Rect2(10, 200, 200, 50), 14, 1.0, true)
	UiStyle.bar(batch, Rect2(10, 300, 200, 16), Color.GREEN, 0.5, 0.7)
	UiStyle.icon_line(batch, PackedVector2Array([Vector2(0, 0), Vector2(10, 10), Vector2(20, 0)]), Color.WHITE, 4)
	assert_true(batch.pending_triangles() > 500, "todo queda en el lote, sin dibujar aún")
	# Una caja con sombra no la sabe hacer: la deja a Godot (y vacía el lote antes).
	var shadowed := StyleBoxFlat.new()
	shadowed.shadow_size = 4
	assert_false(CanvasBatch._simple(shadowed))
	assert_true(CanvasBatch._simple(UiStyle.box(Color.WHITE, 8, UiStyle.INK, 2)))
	item.free()


func test_canvas_batch_rounded_boxes_fit_their_rect() -> void:
	var box := UiStyle.box(Color.WHITE, 40)
	var rect := Rect2(0, 0, 60, 30)
	var radii := CanvasBatch._radii(box, rect)
	assert_true(radii.x + radii.y <= rect.size.x + 0.01 and radii.x + radii.w <= rect.size.y + 0.01, "los radios caben en la caja")
	for point in CanvasBatch._rounded(rect, radii, 8):
		assert_true(rect.grow(0.01).has_point(point), "el contorno no se sale")


# --- Niebla del mapa y tenderos (v0.80.0) ------------------------------------------------

func test_map_fog_reveals_a_circle_and_saves_it() -> void:
	var story := StoryProgress.new(CharacterProfile.create("Lia", CharacterProfile.Sex.FEMALE, "rogue"))
	var fog := MapFog.new()
	fog.setup_grid(Vector2(-40, -40), Vector2(80, 80), MapFog.CELL)
	fog.key = "map_fog_test"
	assert_false(fog.is_revealed(Vector3.ZERO), "empieza cubierto")
	assert_true(fog.reveal(Vector3.ZERO, 10.0, story))
	assert_true(fog.is_revealed(Vector3(6, 0, 0)))
	assert_false(fog.is_revealed(Vector3(30, 0, 30)), "lo lejano sigue cubierto")
	assert_true(fog.is_revealed(Vector3(200, 0, 0)), "fuera del mapa no hay niebla")
	assert_false(fog.reveal(Vector3.ZERO, 10.0, story), "repetir no cambia nada")
	var ratio := fog.revealed_ratio()
	assert_true(ratio > 0.03 and ratio < 0.15, "un círculo de 10 m en 80×80 m (%.3f)" % ratio)
	var again := MapFog.new()
	again.setup_grid(Vector2(-40, -40), Vector2(80, 80), MapFog.CELL)
	again._load(story.flag("map_fog_test", ""))
	assert_true(again.is_revealed(Vector3(6, 0, 0)), "se recupera de la historia")
	assert_eq(again.revealed_ratio(), ratio)
	var texture := fog.get_texture()
	assert_eq(texture.get_width(), fog.width)
	assert_eq(fog.uv(Vector3(-40, 0, -40)), Vector2.ZERO)


func test_shopkeepers_hint_when_something_is_affordable() -> void:
	var hero := CharacterProgression.create(CharacterProfile.create("Lia", CharacterProfile.Sex.FEMALE, "rogue"))
	assert_false(NpcBark.apothecary_ready(hero), "sin oro y con el cinturón lleno, nada")
	hero.potions.consume(PotionBelt.HEALTH)
	hero.wallet.add_gold(PotionBelt.PRICE)
	assert_true(NpcBark.apothecary_ready(hero), "puede rellenar")
	assert_eq(NpcBark.malva_line(hero, null), "Te quedan frascos vacíos, cariño. ¿Te los lleno?")
	hero.wallet.add_gold(100000)
	for slot: int in GearSlot.all():
		hero.wallet.add_material(&"iron_ore", 50)
	assert_false(NpcBark.bram_line(hero, null).is_empty())


## v0.80.1: el «Mapa» del Diario cuenta sólo lo pisable y llega al 100 % antes de verlo todo.
func test_map_fog_counts_walkable_cells_for_the_diary() -> void:
	var story := StoryProgress.new(CharacterProfile.create("Lia", CharacterProfile.Sex.FEMALE, "rogue"))
	var fog := MapFog.new()
	fog.setup_grid(Vector2(-20, -20), Vector2(40, 40), MapFog.CELL)
	fog.key = "map_fog_forest"
	var mask := PackedByteArray()
	mask.resize(fog.width * fog.height)
	mask.fill(0)
	for j in fog.height:
		for i in fog.width / 2:
			mask[j * fog.width + i] = 1
	fog.set_walkable(mask)
	assert_eq(fog.seen_percent(), 0)
	fog.reveal(Vector3(-10, 0, 0), 60.0, story)
	assert_eq(fog.seen_percent(), 100, "toda la mitad pisable vista")
	assert_eq(int(story.flag("map_fog_forest_seen", 0)), 100)
	assert_eq(MapFog.explored_percent(story), 33, "el bosque lleno; faltan la cueva y su piso hondo")
	story.profile.story["flags"]["map_fog_cave_seen"] = MapFog.FULL_AT
	story.profile.story["flags"]["map_fog_cave_1_seen"] = MapFog.FULL_AT + 5
	assert_eq(MapFog.explored_percent(story), 100, "con el %d %% basta" % MapFog.FULL_AT)


## v0.93.0: en combate el objetivo se compacta (salvo uno recién puesto) y al calmarse se abre.
func test_quest_tracker_compacts_in_combat() -> void:
	var tracker := QuestTracker.new()
	tracker.set_objective("Derrota a los apagados", "0 / 3")
	var full := tracker.custom_minimum_size.y
	tracker.update_quiet(true, 1.0)
	assert_false(tracker.is_compact(), "un objetivo nuevo se ve entero aunque haya pelea")
	tracker.update_quiet(true, QuestTracker.FRESH_TIME)
	assert_true(tracker.is_compact(), "en combate, compacto")
	assert_true(tracker.custom_minimum_size.y < full, "compacto ocupa menos")
	tracker.update_quiet(false, 0.5)
	assert_true(tracker.is_compact(), "no se abre entre golpe y golpe")
	tracker.update_quiet(false, QuestTracker.CALM_DELAY)
	assert_false(tracker.is_compact(), "al calmarse, se abre")
	tracker.free()


## v0.93.0: avisos del mismo tipo en cola se juntan en uno.
func test_notices_of_the_same_kind_merge() -> void:
	var notice := HudNotice.new()
	notice.show_notice("Nueva misión", "Primera")
	notice.show_notice("Nueva misión", "Segunda")
	notice.show_notice("Nueva misión", "Tercera")
	notice.show_notice("Fogata", "Del río")
	var queue: Array = notice.get("_queue")
	assert_eq(queue.size(), 2, "una entrada por tipo")
	assert_eq(queue[0][1], "Segunda y 1 más", "se juntan con su cuenta")
	notice.free()


## v1.0.1: el nombre de un aviso cabe en su placa, que mide lo que el objetivo.
func test_notice_text_fits_its_plate() -> void:
	assert_eq(HudNotice.SIZE.x, QuestTracker.WIDTH, "en columna con el objetivo")
	assert_eq(HudNotice._fit("Corto"), HudNotice.TEXT_SIZE)
	var long_name := "El latido bajo el templo del bosque"
	var used := HudNotice._fit(long_name)
	assert_true(used >= HudNotice.MIN_TEXT_SIZE and used < HudNotice.TEXT_SIZE, "encoge (%d)" % used)


## v1.0.1: todos los vecinos que hablan tienen cara.
func test_speakers_have_a_portrait() -> void:
	for id: StringName in [StorySpeakers.BRAM, StorySpeakers.RAMA, StorySpeakers.SEFI, StorySpeakers.PIP, StorySpeakers.TAMSA, StorySpeakers.BREZO, StorySpeakers.TILO, StorySpeakers.CANO]:
		assert_true(DialogueBox._portrait(id) != null, "falta el retrato de %s" % id)
	for path: String in CodexScreen.ENEMIES:
		assert_true(CodexScreen.portrait_of((load(path) as EnemyData).id) != null, "falta el retrato de %s" % path)


## v1.0.1: en el mapa grande las marcas amontonadas se separan sin irse de su sitio.
func test_map_marks_spread() -> void:
	var points := PackedVector2Array([Vector2(100, 100), Vector2(100, 100), Vector2(106, 100), Vector2(300, 300)])
	var apart := WorldMap.spread(points)
	assert_eq(apart[3], points[3], "la que está sola no se mueve")
	for i in 3:
		assert_true(apart[i].distance_to(points[i]) <= WorldMap.MARK_SHIFT + 0.01, "cerca de su sitio")
		for j in range(i + 1, 3):
			assert_true(apart[i].distance_to(apart[j]) > WorldMap.MARK_GAP * 0.8, "%d y %d se ven aparte" % [i, j])


# --- v1.0.1: la interfaz en otras pantallas ---------------------------------------------

class _Canvas:
	var drawn: Array = []
	func draw_string_outline(_font: Font, _at: Vector2, value: String, _align: int, _width: float, size: int, _thickness: int, _color: Color) -> void:
		drawn.append([value, size])
	func draw_string(_font: Font, _at: Vector2, _value: String, _align: int, _width: float, _size: int, _color: Color) -> void:
		pass


func test_menus_leave_room_for_the_camera() -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var margin := MarginContainer.new()
	SafeAreaFrame.apply_pad(margin, root, 30, 14)
	assert_eq(margin.get_theme_constant("margin_left"), 30, "sin cámara, el margen de siempre")
	assert_eq(margin.get_theme_constant("margin_bottom"), 14)
	assert_eq(SafeAreaFrame.centered_room(root), root.get_visible_rect().size, "sin cámara, un panel centrado tiene toda la pantalla")
	SafeAreaFrame.debug_insets = Vector4(200, 0, 0, 0)
	var wanted := SafeAreaFrame.screen_margins(root, Vector4(30, 14, 30, 14))
	SafeAreaFrame.apply_pad(margin, root, 30, 14)
	var room := SafeAreaFrame.centered_room(root)
	SafeAreaFrame.debug_insets = Vector4.ZERO
	assert_true(wanted.x > 30.0, "la cámara cuenta: %s" % wanted)
	assert_eq(margin.get_theme_constant("margin_left"), ceili(wanted.x), "con cámara, lo que ella pide")
	assert_eq(margin.get_theme_constant("margin_right"), 30, "y el otro lado no se mueve")
	assert_eq(room.x, root.get_visible_rect().size.x - 2.0 * (wanted.x - 20.0), "un panel centrado pierde sitio por los dos lados")
	margin.free()


func test_long_toast_wraps_instead_of_running_off() -> void:
	var banner := HudBanner.new()
	banner.set_room(600.0)
	banner.show_text("Las doce esquirlas: +10 % de vida máxima. Un cofre épico espera en la aldea.", Color.WHITE, 3.0)
	assert_eq(banner._lines.size(), 2, "un aviso largo va en dos líneas")
	for line in banner._lines:
		assert_true(UiStyle.text_width(line, banner._line_size) <= 600.0, "y cada una cabe: %s" % line)
	assert_eq(" ".join(banner._lines), banner.get_title(), "sin perder palabras")
	banner.show_text("Sin energía", Color.WHITE, 1.0)
	assert_eq(banner._line_size, 34, "uno corto conserva su tamaño")
	banner.show_ribbon("¡Maestría 5 · Espada y escudo!", "Tus habilidades de espada y escudo hacen más daño y se recargan antes")
	assert_eq(banner._lines.size(), 1, "el título de una cinta no se parte")
	assert_true(UiStyle.text_width(banner._subtitle, banner._subtitle_size) <= 600.0, "y su segunda línea encoge hasta caber")
	banner.free()


func test_one_line_text_shrinks_then_ends_in_dots() -> void:
	var canvas := _Canvas.new()
	UiStyle.text_fit(canvas, Vector2.ZERO, "Madera", 17, 13, 200.0)
	assert_eq(canvas.drawn[0], ["Madera", 17], "si cabe, no se toca")
	UiStyle.text_fit(canvas, Vector2.ZERO, "Escama de dragón ancestral del bosque viejo", 17, 13, 200.0)
	var shown: String = canvas.drawn[1][0]
	assert_eq(canvas.drawn[1][1], 13, "primero encoge")
	assert_true(shown.ends_with("…") and UiStyle.text_width(shown, 13) <= 200.0, "y si ni así, acaba en puntos: %s" % shown)


func test_very_long_objective_takes_three_lines() -> void:
	var tracker := QuestTracker.new()
	var text := "Ve al círculo de la Penumbra (suroeste del Claro) y enciende las tres llamas en el orden del mural"
	tracker.set_objective(text, "2/3")
	var lines: Array = tracker.layout_lines()[0]
	assert_eq(lines.size(), QuestTracker.MAX_LINES, "tres líneas antes que cortar")
	assert_eq(" ".join(lines), text, "con todas las palabras")
	assert_eq(tracker.size.y, QuestTracker.HEADER_HEIGHT + QuestTracker.BODY_HEIGHT + 2.0 * QuestTracker.LINE_HEIGHT, "y la placa crece con ellas")
	tracker.free()


## v0.99.16: la fuente va dentro del juego (Nunito, OFL), no depende del aparato.
func test_font_is_bundled_and_covers_spanish() -> void:
	assert_true(ResourceLoader.exists(UiStyle.FONT_FILE), "la fuente está en el proyecto")
	assert_true(FileAccess.file_exists("res://assets/fonts/nunito/OFL.txt"), "con su licencia al lado")
	var font := UiStyle.font() as FontVariation
	assert_true(font != null and font.base_font is FontFile, "UiStyle usa el archivo, no una fuente del sistema")
	var base := font.base_font as FontFile
	for letter in "áéíóúüñÁÉÍÓÚÑ¿¡«»…·%+":
		assert_true(base.has_char(letter.unicode_at(0)), "trae «%s»" % letter)
