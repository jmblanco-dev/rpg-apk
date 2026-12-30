class_name WeaponsTab
extends VBoxContainer
## Sección «Armas» del Códice: el arsenal (WeaponCatalog) en tarjetas, con su
## forma de ataque, pasiva, habilidades y maestría. Elegir la habilidad de cada ranura
## (ESTÁNDAR / ULTI, entre la inicial y las desbloqueadas en su rama de talentos) o
## la versión de la inicial sólo llama a CharacterProgression; el jugador y el guardado escuchan.

const STYLE_COLORS := {
	WeaponData.Style.SWORD_SHIELD: Color(0.4, 0.68, 1.0),
	WeaponData.Style.GREATSWORD: Color(1.0, 0.55, 0.3),
	WeaponData.Style.DAGGERS: Color(0.72, 0.48, 1.0),
	WeaponData.Style.STAFF: Color(0.4, 0.85, 0.95),
	WeaponData.Style.BOW: Color(0.95, 0.75, 0.3),
}

const STYLE_NAMES := {
	WeaponData.Style.SWORD_SHIELD: "Espada y escudo",
	WeaponData.Style.GREATSWORD: "Mandoble",
	WeaponData.Style.DAGGERS: "Dagas dobles",
	WeaponData.Style.STAFF: "Bastón arcano",
	WeaponData.Style.BOW: "Arco",
}

var _progression: CharacterProgression
var _catalog: WeaponCatalog
var _rebuild_queued: bool = false


func setup(progression: CharacterProgression, catalog: WeaponCatalog = null) -> void:
	_progression = progression
	_catalog = catalog if catalog else WeaponCatalog.get_default()
	add_theme_constant_override("separation", 10)
	_progression.weapon_changed.connect(_on_weapon_changed)
	_progression.skill_variant_changed.connect(_on_variant_changed)
	_progression.mastery_leveled_up.connect(_on_variant_changed)
	_progression.skills_changed.connect(func(_style: int) -> void: _on_weapon_changed(&""))
	_progression.talents_changed.connect(_on_weapon_changed.bind(&""))
	_rebuild()


static func style_name(style: WeaponData.Style) -> String:
	return STYLE_NAMES.get(style, "Arma")


## Elige variante desde la interfaz (también lo usan los tests). "" si se aplicó.
func select_variant(style: WeaponData.Style, slot: int, variant_id: StringName) -> String:
	return _progression.select_skill_variant(style, slot, variant_id)


## Elige la habilidad de una ranura (SkillLoadout.INITIAL = la del arma). "" si se aplicó.
func select_skill(style: int, slot: int, id: StringName) -> String:
	return _progression.select_skill(style, slot, id)


## Equipa el ejemplar de la mochila (lo usan los tests; en el juego se hace en «Equipo»).
func equip(weapon_id: StringName) -> bool:
	if _catalog.find(weapon_id) == null:
		return false
	return _progression.equip_weapon(weapon_id)


func _on_variant_changed(_style: WeaponData.Style, _value: int) -> void:
	_on_weapon_changed(&"")


func _on_weapon_changed(_weapon_id: StringName) -> void:
	if not _rebuild_queued:
		_rebuild_queued = true
		_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)
	add_child(row)
	# Una tarjeta por estilo (la maestría es del estilo): las avanzadas comparten la de su tipo.
	for weapon in _catalog.weapons:
		if not weapon.advanced:
			row.add_child(_weapon_card(weapon))
	var help := UiStyle.make_label("Elige qué habilidad estándar y qué ulti llevas con cada arma: las nuevas se desbloquean en su rama de talentos. La maestría refuerza todas sus habilidades (+5 % por nivel) y en el nivel 3 abre otra versión de la estándar inicial. El arma se cambia en Equipo, fuera de combate.", 13, Color(0.75, 0.77, 0.92), 5)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(help)


func _weapon_card(weapon: WeaponData) -> Control:
	var color: Color = STYLE_COLORS.get(weapon.style, UiStyle.GOLD)
	var equipped := String(weapon.variant_id) == _progression.profile.equipped_weapon
	var card := UiCard.new()
	card.name = "Weapon_%s" % weapon.variant_id
	card.color = color.darkened(0.74).lerp(Color(0.17, 0.14, 0.29), 0.35)
	card.accent = UiStyle.GOLD if equipped else Color.TRANSPARENT
	card.radius = 24
	card.padding = 14
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = 1.0
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(column)

	var emblem := Control.new()
	emblem.custom_minimum_size = Vector2(0, 78)
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mastery := _progression.mastery
	emblem.draw.connect(_draw_emblem.bind(emblem, weapon.style, color, mastery.get_progress(weapon.style)))
	column.add_child(emblem)
	var title := UiStyle.make_label(weapon.display_name, 22, color.lightened(0.3), 8)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var scaling := UiStyle.make_label(WeaponScaling.describe(weapon.style) + ("  ·  Mágico" if weapon.is_magic() else ""), 13, UiStyle.GOLD, 4)
	scaling.name = "Scaling"
	scaling.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	scaling.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(scaling)
	var numbers := UiStyle.make_label(_attack_summary(weapon), 13, Color(0.85, 0.86, 0.96), 4)
	numbers.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	numbers.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(numbers)
	if weapon.passive:
		column.add_child(_feature("PASIVA · " + weapon.passive.display_name, weapon.passive.description, UiStyle.GOLD))
	for entry: Array in [["ESTÁNDAR", 0], ["ULTI", 1]]:
		var slot: int = entry[1]
		var base := weapon.get_skill(slot)
		if base == null:
			continue
		var chosen := _progression.loadout.resolve(weapon, slot)
		var skill := _progression.mastery.resolve_skill(weapon.style, slot, base) if chosen == base else chosen
		var cooldown := "  (%s s)" % Stat.decimal_text(skill.cooldown)
		column.add_child(_feature(entry[0] + " · " + skill.display_name + cooldown, skill.description, skill.color.lightened(0.2)))
		column.add_child(_skill_picker(weapon, slot, base))
		var variants := _progression.mastery.variants_for(weapon.style, slot)
		if not variants.is_empty() and chosen == base:
			column.add_child(_variant_picker(weapon, slot, base, variants))
	column.add_child(_mastery_block(weapon, color))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)
	# Se equipa desde la pestaña Equipo; aquí sólo se dice dónde está.
	var owned := _progression.inventory.find_in_bag(weapon.variant_id) != null
	var status := UiStyle.make_label("Equipada" if equipped else ("En tu mochila" if owned else "No la tienes"), 16, UiStyle.GOLD if equipped else Color(0.72, 0.72, 0.86), 5)
	status.name = "Status"
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(status)
	return card


## BUG «Códice de armas» (v0.48.1). Causa: la maestría sólo se veía como «MAESTRÍA n»
## mezclado con el escalado de atributos, y de lo que da cada nivel sólo salía la
## variante (y sólo si llevabas la habilidad inicial, como un botón «Maestría 3» sin
## nombre). Solución: un bloque propio, con nivel y experiencia, que lista TODOS los
## niveles de maestría del arma y lo que da cada uno, alcanzados o no (es informativo;
## la variante se sigue eligiendo en su selector).
func _mastery_block(weapon: WeaponData, color: Color) -> Control:
	var mastery := _progression.mastery
	var current := mastery.level(weapon.style)
	var box := VBoxContainer.new()
	box.name = "Mastery"
	box.add_theme_constant_override("separation", 1)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	box.add_child(gap)
	var heading := "MAESTRÍA %d / %d" % [current, mastery.config.max_level]
	if mastery.get_xp_multiplier(weapon.style) > 1.0:
		heading += " · AFÍN"
	var title := UiStyle.make_label(heading, 14, UiStyle.GOLD, 5)
	title.name = "MasteryLevel"
	box.add_child(title)
	var bar := ProgressBar.new()
	bar.name = "MasteryProgress"
	bar.custom_minimum_size = Vector2(0, 8)
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.value = mastery.get_progress(weapon.style)
	var fill := StyleBoxFlat.new()
	fill.bg_color = UiStyle.GOLD
	fill.set_corner_radius_all(4)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0, 0, 0, 0.35)
	back.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", fill)
	bar.add_theme_stylebox_override("background", back)
	box.add_child(bar)
	var progress := "Nivel máximo" if mastery.is_max_level(weapon.style) else "%d / %d de experiencia para el nivel %d" % [mastery.xp(weapon.style), mastery.xp_to_next(weapon.style), current + 1]
	var progress_label := UiStyle.make_label(progress, 13, Color(0.78, 0.78, 0.9), 4)
	progress_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(progress_label)
	for row_level in range(1, mastery.config.max_level + 1):
		box.add_child(_mastery_row(row_level, current, color))
	return box


## «+10 % daño · −6 % recarga» (o «base» en el nivel 1): lo que la maestría da a las
## habilidades de su arma (CharacterProgression.skill_power / skill_cooldown).
static func mastery_bonus_text(level: int) -> String:
	var power := roundi(CharacterProgression.SKILL_POWER_PER_MASTERY * (level - 1) * 100.0)
	var cooldown := roundi(CharacterProgression.SKILL_COOLDOWN_PER_MASTERY * (level - 1) * 100.0)
	return "+%d %% daño · −%d %% recarga" % [power, cooldown] if level > 1 else "base"


## Una fila por nivel: cuánto mejoran las habilidades (prompt 5: la maestría no abre nada).
func _mastery_row(row_level: int, current: int, color: Color) -> Control:
	var reached := row_level <= current
	var text := "Nv %d · habilidades %s" % [row_level, mastery_bonus_text(row_level)]
	var row := VBoxContainer.new()
	row.name = "MasteryLevel_%d" % row_level
	row.add_theme_constant_override("separation", 0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tint := color.lightened(0.45) if reached else Color(0.62, 0.62, 0.74)
	var line := UiStyle.make_label(("✓ " if reached else "· ") + text + ("  ◀ ahora" if row_level == current else ""), 13, tint, 4)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(line)
	return row


## Selector de la habilidad de una ranura: la inicial y las de la rama. v1.0.1: pasan a la
## línea siguiente si no caben (en una sola se cortaban los nombres). Las que
## faltan por desbloquear salen apagadas con un candado.
func _skill_picker(weapon: WeaponData, slot: int, base: WeaponSkill) -> Control:
	var loadout := _progression.loadout
	var selected := loadout.selected_id(weapon.style, slot)
	var row := HFlowContainer.new()
	row.name = "Skills_%d" % slot
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 6)
	var options: Array = [[SkillLoadout.INITIAL, base.display_name]]
	for skill in loadout.catalog.for_slot(weapon.style, slot):
		options.append([skill.id, skill.display_name])
	for option: Array in options:
		var id: StringName = option[0]
		var unlocked := loadout.is_unlocked(weapon.style, slot, id)
		var active := selected == id
		var button := UiStyle.make_button(String(option[1]), Color(0.3, 0.28, 0.42), Vector2(0, 40), 13)
		button.name = "Skill_" + (String(id) if id != &"" else "initial")
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.tooltip_text = String(option[1]) if unlocked else "Desbloquéala en la rama de talentos de %s" % TalentData.path_name(weapon.style).to_lower()
		_compact(button, UiStyle.GOLD.darkened(0.05) if active else Color.TRANSPARENT)
		button.disabled = active or not unlocked
		button.pressed.connect(select_skill.bind(weapon.style, slot, id))
		row.add_child(button)
	return row


## Selector «Original / variante» de una ranura. Las bloqueadas dicen qué maestría piden.
func _variant_picker(weapon: WeaponData, slot: int, base: WeaponSkill, variants: Array[SkillVariant]) -> Control:
	var mastery := _progression.mastery
	var selected := mastery.selected_variant(weapon.style, slot)
	var row := HFlowContainer.new()
	row.name = "Variants_%d" % slot
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 6)
	var options: Array = [[&"", base.display_name, true]]
	for variant in variants:
		options.append([variant.id, variant.display_name, mastery.is_unlocked(variant)])
	for option: Array in options:
		var id: StringName = option[0]
		var active := (selected.id if selected else &"") == id
		var unlocked: bool = option[2]
		# Las cerradas salen apagadas, como las habilidades que faltan por desbloquear.
		var text: String = "Original" if id == &"" else option[1]
		var button := UiStyle.make_button(text, Color(0.3, 0.28, 0.42), Vector2(0, 40), 13)
		button.name = "Variant_" + (String(id) if id != &"" else "original")
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.tooltip_text = "" if id == &"" else (String(option[1]) if unlocked else "Ábrela en la rama de talentos de %s" % TalentData.path_name(weapon.style).to_lower())
		_compact(button, UiStyle.GOLD.darkened(0.05) if active else Color.TRANSPARENT)
		button.disabled = active or not unlocked
		button.pressed.connect(select_variant.bind(weapon.style, slot, id))
		row.add_child(button)
	return row


## Botón pequeño: menos margen; el elegido se ve dorado aunque esté desactivado.
func _compact(button: Button, active_color: Color) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := button.get_theme_stylebox(state).duplicate() as StyleBoxFlat
		style.content_margin_left = 4
		style.content_margin_right = 4
		style.content_margin_top = 4
		style.content_margin_bottom = 6
		if state == "disabled" and active_color.a > 0.0:
			style.bg_color = active_color
		button.add_theme_stylebox_override(state, style)
	if active_color.a > 0.0:
		button.add_theme_color_override("font_disabled_color", Color.WHITE)


func _attack_summary(weapon: WeaponData) -> String:
	var parts: PackedStringArray = []
	parts.append("Daño %d" % weapon.base_damage)
	parts.append("%s ataques/s" % Stat.decimal_text(weapon.attacks_per_second))
	if weapon.is_ranged():
		parts.append("proyectil %s m" % Stat.decimal_text(weapon.attack_range))
	else:
		parts.append("%s m · %d°" % [Stat.decimal_text(weapon.attack_range), roundi(weapon.arc_degrees)])
	var mobility := "sin penalización al moverte" if weapon.attack_move_multiplier >= 0.99 else "movilidad al atacar %d %%" % roundi(weapon.attack_move_multiplier * 100.0)
	var text := " · ".join(parts) + "\n" + mobility
	if weapon.finisher:
		text += "\nRemate: " + weapon.finisher.display_name
	return text


func _feature(heading: String, body: String, color: Color) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	box.add_child(gap)
	var title := UiStyle.make_label(heading, 14, color, 5)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(title)
	var text := UiStyle.make_label(body, 13, Color(0.82, 0.82, 0.94), 4)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(text)
	return box


## Medallón con el dibujo del arma; el anillo exterior es el progreso de maestría.
func _draw_emblem(emblem: Control, style: WeaponData.Style, color: Color, mastery_progress: float) -> void:
	var c := Vector2(emblem.size.x * 0.5, 40)
	for i in 3:
		emblem.draw_circle(c, 40.0 - i * 4.0, Color(color, 0.06 + i * 0.04))
	emblem.draw_arc(c, 37.0, 0.0, TAU, 48, UiStyle.INK, 6.0, true)
	if mastery_progress > 0.0:
		emblem.draw_arc(c, 37.0, -PI * 0.5, -PI * 0.5 + TAU * mastery_progress, 48, UiStyle.GOLD, 3.5, true)
	emblem.draw_circle(c, 33.0, UiStyle.INK)
	emblem.draw_circle(c, 29.0, color.darkened(0.15))
	emblem.draw_circle(c + Vector2(0, -6), 20.0, Color(1, 1, 1, 0.08))
	UiIcons.weapon_glyph(emblem, style, c, 1.0)
