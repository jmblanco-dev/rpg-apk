class_name CodexScreen
extends Control
## Códice: para consultar cómo funciona el juego. Armas (con su maestría y la versión
## de cada habilidad, que se elige aquí), armas avanzadas, conjuntos, pasivas del equipo
## y enemigos. Sólo lee datos y llama a CharacterProgression. Pausa el juego.

signal closed
## v0.77.0: se recogió una meta del Diario (el HUD enseña el botín).
signal loot_claimed(drop: LootRoll.Drop, kept: Array[GearItem])

enum Section { WEAPONS, ADVANCED, SETS, PASSIVES, ENEMIES, ACHIEVEMENTS, DIARY }
const SECTION_TITLES := {
	Section.DIARY: "Diario", Section.WEAPONS: "Armas", Section.ADVANCED: "Avanzadas",
	Section.SETS: "Conjuntos", Section.PASSIVES: "Pasivas", Section.ENEMIES: "Enemigos",
	Section.ACHIEVEMENTS: "Logros",
}
## Color del Diario del bosque (v0.76.0).
const DIARY_COLOR := Color(0.55, 0.95, 0.55)
const ENEMIES := [
	"res://resources/enemies/slime.tres",
	"res://resources/enemies/spore_caster.tres",
	"res://resources/enemies/ash_wolf.tres",
	"res://resources/enemies/armored_beetle.tres",
	"res://resources/enemies/hop_shroom.tres",
	"res://resources/enemies/root_wraith.tres",
	"res://resources/enemies/slime_king.tres",
	"res://resources/enemies/ash_stag.tres",
	"res://resources/enemies/sylvaryn.tres",
]
const ACCENT := Color(0.55, 0.85, 1.0)
const MUTED := Color(0.78, 0.78, 0.9)
const RANK_NAMES := {0: "Normal", 1: "Subjefe", 2: "Jefe"}

var section: Section = Section.WEAPONS
## La sección Armas (la misma tarjeta que antes estaba en la ficha del héroe).
var weapons_tab: WeaponsTab

var _progression: CharacterProgression
var _segments: HBoxContainer
var _body: MarginContainer


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP


func open(progression: CharacterProgression, start: Section = Section.WEAPONS) -> void:
	Sfx.play(Sfx.UI_OPEN)
	_progression = progression
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().paused = true
	_build()
	show_section(start)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.15)


func close() -> void:
	Sfx.play(Sfx.UI_CLOSE)
	get_tree().paused = false
	closed.emit()
	queue_free()


func show_section(new_section: Section) -> void:
	section = new_section
	weapons_tab = null
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	match section:
		Section.WEAPONS:
			weapons_tab = WeaponsTab.new()
			weapons_tab.name = "Weapons"
			# BUG «Códice de armas» (v0.48.1): las tarjetas no cabían en pantalla y no se
			# podía desplazar; la ulti, la maestría y el estado quedaban cortados. Ahora
			# la sección se desplaza en vertical como las demás.
			_body.add_child(_scroll(weapons_tab))
			weapons_tab.setup(_progression)
		Section.ADVANCED:
			_body.add_child(_scroll(_advanced()))
		Section.SETS:
			_body.add_child(_scroll(_sets()))
		Section.PASSIVES:
			_body.add_child(_scroll(_passives()))
		Section.ENEMIES:
			_body.add_child(_scroll(_enemies()))
		Section.ACHIEVEMENTS:
			_body.add_child(_scroll(_achievements()))
		Section.DIARY:
			_body.add_child(_scroll(_diary()))
	for child in _segments.get_children():
		var button := child as Button
		var active := button.name == "Section_%d" % section
		button.modulate = Color.WHITE if active else Color(1, 1, 1, 0.55)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


# --- Marco ---------------------------------------------------------------------------

func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.03, 0.03, 0.08, 0.82)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	add_child(UiStyle.vignette())
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 30)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	add_child(margin)
	var frame := UiCard.new()
	frame.color = Color(0.11, 0.12, 0.22)
	frame.radius = 28
	frame.ornate = true
	frame.padding = 16
	margin.add_child(frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	frame.add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	column.add_child(header)
	header.add_child(UiStyle.window_title("Códice", 28, ACCENT))
	_segments = HBoxContainer.new()
	_segments.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_segments.alignment = BoxContainer.ALIGNMENT_CENTER
	_segments.add_theme_constant_override("separation", 8)
	header.add_child(_segments)
	for key: Section in SECTION_TITLES:
		var button := UiStyle.make_button(SECTION_TITLES[key], DIARY_COLOR.darkened(0.45) if key == Section.DIARY else Color(0.36, 0.5, 0.85), Vector2(122, 50), 17)
		UiStyle.tighten_button(button)
		button.name = "Section_%d" % key
		button.pressed.connect(show_section.bind(key))
		_segments.add_child(button)
	var close_button := UiStyle.make_button("✕", Color(0.86, 0.33, 0.38), Vector2(58, 54), 24)
	UiStyle.tighten_button(close_button)
	close_button.pressed.connect(close)
	header.add_child(close_button)
	_body = MarginContainer.new()
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_body)


func _scroll(content: Control) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	return scroll


func _grid(columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	return grid


## v1.0.1: retrato de un enemigo, sacado de su modelo (tools/preview/render_portraits.gd).
static func portrait_of(id: StringName) -> Texture2D:
	var path := "res://assets/icons/portraits/enemy_%s.png" % id
	return load(path) if ResourceLoader.exists(path) else null


## Tarjeta con icono opcional, título, subtítulo y líneas (BBCode).
func _entry(title: String, subtitle: String, lines: PackedStringArray, color: Color, item: GearItem = null, faded: bool = false, portrait: Texture2D = null) -> Control:
	var card := UiCard.new()
	card.color = color.darkened(0.78).lerp(Color(0.15, 0.15, 0.27), 0.45)
	card.radius = 20
	card.padding = 12
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if faded:
		card.modulate = Color(1, 1, 1, 0.6)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)
	if item:
		var tile := ItemTile.new()
		tile.item = item
		tile.custom_minimum_size = Vector2(72, 72)
		tile.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(tile)
	if portrait:
		var face := TextureRect.new()
		face.name = "Portrait"
		face.texture = portrait
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.custom_minimum_size = Vector2(88, 88)
		face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(face)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 2)
	row.add_child(column)
	column.add_child(UiStyle.make_label(title, 20, color.lightened(0.3), 6))
	if subtitle != "":
		column.add_child(UiStyle.make_label(subtitle, 13, MUTED, 4))
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.scroll_active = false
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_theme_font_override("normal_font", UiStyle.font())
	text.add_theme_font_size_override("normal_font_size", 15)
	text.add_theme_color_override("font_outline_color", UiStyle.INK)
	text.add_theme_constant_override("outline_size", 4)
	text.text = "\n".join(lines)
	column.add_child(text)
	return card


func _story() -> StoryProgress:
	return _progression.story if _progression.story else StoryProgress.new(_progression.profile)


func _hex(color: Color) -> String:
	return color.to_html(false)


# --- Secciones -------------------------------------------------------------------------

## Ficha del draco guardián de una región (v0.82.0): estado de la semana, escamas
## reunidas y victorias.
func _dragon_card(region: StringName) -> Control:
	var info := WeeklyBoss.dragon(region)
	var story := _story()
	var unlocked := WeeklyBoss.is_unlocked(_progression, region)
	var ready := WeeklyBoss.reward_ready(_progression, story, region)
	var essence: StringName = info["essence"]
	var scales := _progression.wallet.material(essence)
	var wins := WeeklyBoss.wins(story, region)
	var status_color := Color(0.55, 1.0, 0.6) if ready else (ACCENT if unlocked else MUTED)
	var lines: PackedStringArray = [
		"Duerme bajo el templo, en la Hondonada del Draco. Una vez por semana (cada lunes) su premio vuelve: %s, oro y una pieza Épica o mejor de vida. Las demás veces es sólo práctica." % WeeklyBoss.essence_count(region, WeeklyBoss.ESSENCE_PER_WEEK),
		"[color=#%s]%s[/color]" % [_hex(status_color), WeeklyBoss.status_text(_progression, story, region) if unlocked else "Despierta cuando venzas al %s." % BossRewards.boss_name_for(region)],
		"Tienes %s · Calmado %d %s." % [WeeklyBoss.essence_count(region, scales), wins, "vez" if wins == 1 else "veces"],
	]
	var card := _entry("%s, %s" % [info["name"], info["title"]], "Draco guardián · jefe semanal", lines, Color(0.55, 1.0, 0.5), null, not unlocked)
	return card


func _advanced() -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	column.add_child(_dragon_card(WorldRegions.FOREST))
	var grid := _grid(2)
	column.add_child(grid)
	for weapon in WeaponCatalog.get_default().weapons:
		if not weapon.advanced:
			continue
		var boss_name := BossRewards.boss_name_for(weapon.region)
		var unlocked := BossRewards.region_unlocked(_progression, weapon.region)
		var owned := _progression.inventory.find_in_bag(weapon.variant_id) != null or _progression.profile.equipped_weapon == String(weapon.variant_id)
		var lines: PackedStringArray = [
			weapon.description,
			"Sale la primera vez que vences al %s (Épica). Bram la asciende y fabrica otras con %s, del Draco semanal de la región." % [boss_name, WeeklyBoss.essence_plural(weapon.region)],
			"[color=#%s]%s[/color]" % [_hex(Color(0.55, 1.0, 0.6) if owned else (ACCENT if unlocked else MUTED)), "La tienes" if owned else ("Bram ya puede fabricarla" if unlocked else "Aún no has vencido a su jefe")],
		]
		var item := GearItem.create(weapon.variant_id, WeaponQuality.Grade.EPIC)
		grid.add_child(_entry(weapon.display_name, "%s avanzada · Daño %d" % [WeaponsTab.style_name(weapon.style), item.weapon_damage()], lines, WeaponsTab.STYLE_COLORS.get(weapon.style, UiStyle.GOLD), item, not unlocked and not owned))
	return column


func _sets() -> Control:
	var grid := _grid(1)
	var counts := _progression.inventory.set_counts()
	for gear_set in GearSetCatalog.get_default().sets:
		var count := int(counts.get(gear_set.id, 0))
		var names: PackedStringArray = []
		for piece_id in gear_set.pieces:
			var armor := ArmorCatalog.get_default().find(piece_id)
			if armor:
				names.append(armor.display_name)
		var lines: PackedStringArray = ["Piezas: " + ", ".join(names) + ". Sin %s: queda libre para combinar." % GearSlot.display_name(gear_set.free_slot()).to_lower()]
		for threshold in GearSet.THRESHOLDS:
			var lit := count >= threshold
			lines.append("[color=#%s]%s%d piezas: %s[/color]" % [_hex(Color(0.55, 1.0, 0.6) if lit else Color(0.62, 0.62, 0.74)), "✓ " if lit else "", threshold, gear_set.describe_bonus(threshold)])
		if gear_set.effect:
			lines.append("[color=#%s]✦ Con las 6: %s[/color]" % [_hex(gear_set.color.lightened(0.2)), gear_set.describe_effect()])
		if gear_set.advanced:
			# Avanzado: de dónde sale cada pieza (marcada si ya la tienes) y cómo se mejora.
			var sources: PackedStringArray = []
			for piece_id in gear_set.pieces:
				var armor := ArmorCatalog.get_default().find(piece_id)
				if armor:
					sources.append("%s%s: %s" % ["✓ " if _progression.inventory.owns_id(piece_id) else "", GearSlot.display_name(armor.slot), SetRewards.source_text(piece_id)])
			lines.append("[font_size=13][color=#%s]%s.[/color][/font_size]" % [_hex(Color(0.8, 0.8, 0.9)), " · ".join(sources)])
			lines.append("[font_size=13][color=#%s]Conjunto avanzado del %s: te toca el del arma que lleves al conseguir la primera pieza. Siempre Épicas; Bram las asciende y fabrica las de otras clases con %s. Llevas %d/6.[/color][/font_size]" % [_hex(MUTED), WorldRegions.DATA[gear_set.region]["name"], WeeklyBoss.essence_plural(gear_set.region), count])
		else:
			lines.append("[font_size=13][color=#%s]Sólo cuentan las piezas Épicas o mejores. Llevas %d/6.[/color][/font_size]" % [_hex(MUTED), count])
		var sample := GearItem.create(gear_set.pieces[1] if gear_set.pieces.size() > 1 else gear_set.pieces[0], WeaponQuality.Grade.EPIC)
		grid.add_child(_entry("%s%s" % [gear_set.display_name, " · avanzado" if gear_set.advanced else ""], gear_set.description, lines, gear_set.color, sample))
	return grid


func _passives() -> Control:
	var grid := _grid(2)
	var note := UiStyle.make_label("Las pasivas se activan en Épica y mejoran en Legendaria y Mítica. Sólo las tienen armas, guantes, collares y anillos.", 14, MUTED, 4)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	column.add_child(note)
	column.add_child(grid)
	for passive in GearPassiveCatalog.get_default().passives:
		var item := GearItem.create(passive.item_id, WeaponQuality.Grade.EPIC)
		if item == null:
			continue
		var lines: PackedStringArray = []
		for grade in [WeaponQuality.Grade.EPIC, WeaponQuality.Grade.LEGENDARY, WeaponQuality.Grade.MYTHIC]:
			lines.append("[color=#%s]%s:[/color] %s" % [_hex(WeaponQuality.color(grade).lightened(0.2)), WeaponQuality.display_name(grade), passive.describe(grade)])
		grid.add_child(_entry(passive.display_name, item.display_name(), lines, passive.color, item))
	return column


## Logros (prompt 4): los cobrados y los que faltan, con sus gemas, y el título que se
## lleva bajo el nombre (sólo los ganados; «Sin título» lo quita).
func _achievements() -> Control:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	column.add_child(UiStyle.section_title("Título"))
	var titles := HFlowContainer.new()
	titles.name = "Titles"
	titles.add_theme_constant_override("h_separation", 8)
	titles.add_theme_constant_override("v_separation", 8)
	column.add_child(titles)
	var current := _progression.profile.title
	var options: Array[String] = [""]
	options.append_array(GemRewards.earned_titles(_progression))
	for value in options:
		var chosen := value == current
		var button := UiStyle.make_button(("✓ " if chosen else "") + (value if value != "" else "Sin título"), UiStyle.GOLD.darkened(0.25) if chosen else Color(0.36, 0.5, 0.85), Vector2(200, 50), 18)
		UiStyle.tighten_button(button)
		button.name = "Title_%s" % (value if value != "" else "none")
		button.pressed.connect(func() -> void:
			if _progression.set_title(value):
				Sfx.play(Sfx.UI_TAP)
				GameSession.save_now()
				show_section(Section.ACHIEVEMENTS))
		titles.add_child(button)
	if options.size() == 1:
		column.add_child(UiStyle.make_label("Algunos logros dan un título. Aún no tienes ninguno.", 15, MUTED, 4))
	var ids := GemRewards.achievement_ids()
	var claimed := ids.filter(func(id: StringName) -> bool: return GemRewards.has_claimed(_progression, id)).size()
	column.add_child(UiStyle.section_title("Logros (%d / %d)" % [claimed, ids.size()]))
	var grid := _grid(2)
	column.add_child(grid)
	for id: StringName in ids:
		var done := GemRewards.has_claimed(_progression, id)
		var lines: PackedStringArray = []
		# Alguno sólo da título (v0.60.0, la Prueba de la Penumbra).
		if GemRewards.gems_of(id) > 0:
			lines.append("[color=#%s]%d gemas[/color]" % [_hex(UiStyle.GOLD), GemRewards.gems_of(id)])
		if GemRewards.TITLES.has(id):
			lines.append("Título: «%s»" % GemRewards.title_text(id, _progression))
		lines.append("✓ Conseguido" if done else "Pendiente")
		grid.add_child(_entry(GemRewards.display_name(id), "", lines, Color(1.0, 0.8, 0.35) if done else Color(0.6, 0.62, 0.75), null, not done))
	return column


## Diario del bosque (v0.76.0): cuánto llevas de la región 1 y qué falta (RegionCompletion).
func _diary() -> Control:
	var story := _progression.story if _progression.story else StoryProgress.new(_progression.profile)
	var list := RegionCompletion.entries(story, RegionState.new(story), _progression)
	var percent := RegionCompletion.percent(list)
	var column := VBoxContainer.new()
	column.name = "Diary"
	column.add_theme_constant_override("separation", 12)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	column.add_child(head)
	var title := UiStyle.make_label("Bosque Esmeralda", 26, DIARY_COLOR, 7)
	head.add_child(title)
	var bar := Control.new()
	bar.name = "Percent"
	bar.custom_minimum_size = Vector2(0, 40)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.draw.connect(func() -> void:
		var rect := Rect2(0, 8, bar.size.x - 90, 24)
		bar.draw_rect(rect.grow(3), UiStyle.INK)
		bar.draw_rect(rect, Color(0.08, 0.1, 0.12))
		bar.draw_rect(Rect2(rect.position, Vector2(rect.size.x * percent / 100.0, rect.size.y)), DIARY_COLOR.darkened(0.15))
		bar.draw_rect(Rect2(rect.position, Vector2(rect.size.x * percent / 100.0, 6)), Color(1, 1, 1, 0.25))
		UiStyle.text(bar, Vector2(rect.end.x + 10, 31), "%d %%" % percent, 26, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 80, 6))
	head.add_child(bar)
	column.add_child(_diary_milestones(story, percent))
	var grid := _grid(2)
	column.add_child(grid)
	for entry: Array in list:
		grid.add_child(_diary_row(entry))
	var hints := RegionCompletion.missing_hints(list)
	if percent >= 100:
		column.add_child(UiStyle.make_label("¡Lo has encontrado todo! El bosque te lo agradece.", 18, UiStyle.GOLD, 5))
	elif not hints.is_empty():
		column.add_child(UiStyle.section_title("Lo que falta", DIARY_COLOR))
		for hint in hints:
			column.add_child(UiStyle.make_label("·  " + hint, 16, MUTED, 4))
	return column


## v0.77.0: las tres metas (50, 75 y 100 %), cada una con su premio y su botón.
func _diary_milestones(story: StoryProgress, percent: int) -> Control:
	var row := HBoxContainer.new()
	row.name = "Milestones"
	row.add_theme_constant_override("separation", 12)
	for milestone: Array in RegionCompletion.MILESTONES:
		var id: StringName = milestone[1]
		var reached := percent >= int(milestone[0])
		var claimed := GemRewards.has_claimed(_progression, id)
		var tint := UiStyle.GOLD if claimed else (DIARY_COLOR if reached else Color(0.5, 0.5, 0.6))
		var card := PanelContainer.new()
		card.name = "Milestone_%d" % milestone[0]
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var card_box := UiStyle.box(Color(0.13, 0.15, 0.24), 14, tint.darkened(0.2), 2)
		card_box.set_content_margin_all(10)
		card_box.content_margin_left = 14
		card.add_theme_stylebox_override("panel", card_box)
		var inner := VBoxContainer.new()
		inner.add_theme_constant_override("separation", 4)
		card.add_child(inner)
		inner.add_child(UiStyle.make_label("%d %% · %s" % [milestone[0], milestone[2]], 18, tint, 5))
		var reward := UiStyle.make_label(milestone[3], 14, MUTED, 3)
		reward.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		reward.custom_minimum_size = Vector2(150, 0)
		inner.add_child(reward)
		if claimed:
			inner.add_child(UiStyle.make_label("✓ Recogido", 16, UiStyle.GOLD, 4))
		elif reached:
			var button := UiStyle.make_button("Recoger", DIARY_COLOR.darkened(0.25), Vector2(150, 44), 20)
			button.name = "Claim"
			button.pressed.connect(_claim_milestone.bind(story, id))
			inner.add_child(button)
		else:
			inner.add_child(UiStyle.make_label("Faltan %d %%" % (int(milestone[0]) - percent), 16, Color(0.6, 0.6, 0.7), 4))
		row.add_child(card)
	return row


func _claim_milestone(story: StoryProgress, id: StringName) -> void:
	var drop := RegionCompletion.claim(_progression, story, id)
	if drop == null:
		return
	var kept := _progression.collect_loot(drop)
	Sfx.play(Sfx.FANFARE_EPIC)
	GameSession.mark_dirty()
	loot_claimed.emit(drop, kept)
	show_section(Section.DIARY)


## Una fila del Diario: medallón con icono, nombre, «tienes / total» y su barra.
func _diary_row(entry: Array) -> Control:
	var done := int(entry[2]) >= int(entry[3])
	var row := Control.new()
	row.name = "Diary_%s" % entry[0]
	row.custom_minimum_size = Vector2(0, 62)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.draw.connect(func() -> void:
		var tint := UiStyle.GOLD if done else DIARY_COLOR
		row.draw_rect(Rect2(Vector2.ZERO, row.size), Color(0.13, 0.15, 0.24), true)
		UiIcons.medallion(row, entry[1], Vector2(32, 31), 24, tint, int(entry[2]) > 0)
		UiStyle.text(row, Vector2(66, 27), entry[0], 19, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, row.size.x - 170, 5)
		var amount := "%d %%" % entry[2] if entry[0] == RegionCompletion.MAP else "%d / %d" % [entry[2], entry[3]]
		UiStyle.text(row, Vector2(row.size.x - 104, 27), ("✓ " if done else "") + amount, 19, tint, HORIZONTAL_ALIGNMENT_RIGHT, 92, 5)
		var track := Rect2(66, 40, row.size.x - 78, 9)
		row.draw_rect(track, Color(0.06, 0.07, 0.1))
		row.draw_rect(Rect2(track.position, Vector2(track.size.x * clampf(float(entry[2]) / maxf(1.0, float(entry[3])), 0.0, 1.0), track.size.y)), tint.darkened(0.1)))
	return row


func _enemies() -> Control:
	var grid := _grid(1)
	for path: String in ENEMIES:
		var enemy := load(path) as EnemyData
		if enemy == null:
			continue
		# La vida, al nivel para el que está hecho: los comunes la multiplican por su nivel.
		var lines: PackedStringArray = ["Vida %d · Golpe %d · %s" % [EnemyScaling.health_at(enemy, enemy.base_level), enemy.attack_damage, "A distancia" if enemy.preferred_distance > 0.0 else "Cuerpo a cuerpo"]]
		if WeeklyBoss.is_dragon(enemy.id):
			var region := WeeklyBoss.region_of(enemy.id)
			lines.append("Draco guardián. Tres fases: muerde, barre con la cola y escupe esporas; al 60 %% alza el vuelo y siembra semillas que estallan; al 25 %% lo cubre la Penumbra (rómpele la coraza del pecho).")
			var dragon_wins := WeeklyBoss.wins(_story(), region)
			lines.append("[color=#%s]%s · calmado %d %s.[/color]" % [_hex(UiStyle.GOLD), WeeklyBoss.status_text(_progression, _story(), region), dragon_wins, "vez" if dragon_wins == 1 else "veces"])
		elif enemy.loot:
			var drops: PackedStringArray = ["%d-%d de oro" % [enemy.loot.gold_min, enemy.loot.gold_max]]
			for entry: Dictionary in enemy.loot.materials:
				drops.append("%s (%d %%)" % [MaterialCatalog.get_default().display_name(entry["id"]), roundi(float(entry["chance"]) * 100.0)])
			lines.append("Botín: " + ", ".join(drops) + ", a veces una pieza.")
		if BossRewards.is_boss(enemy.id):
			var wins := BossRewards.wins(_progression, enemy.id)
			lines.append("Jefe del templo. Primera victoria: el arma avanzada del Bosque y un logro.")
			lines.append("[color=#%s]Vencido %d %s.[/color]" % [_hex(UiStyle.GOLD), wins, "vez" if wins == 1 else "veces"])
		var color := Color(1.0, 0.55, 0.35) if enemy.rank == EnemyData.Rank.BOSS else Color(0.55, 0.85, 0.5)
		grid.add_child(_entry(enemy.display_name, RANK_NAMES.get(int(enemy.rank), ""), lines, color, null, false, portrait_of(enemy.id)))
	return grid
