class_name HeroTab
extends HBoxContainer
## Pestaña «Héroe»: retrato, experiencia, reparto de puntos de atributo y
## estadísticas. El reparto se prepara con +/− y se confirma con «Aplicar»,
## mostrando antes cómo cambiarán las estadísticas (vista previa).

const ATTRIBUTE_TEXT := {
	&"strength": "Daño físico y algo de vida. Con espada o mandoble, también impacto y defensa.",
	&"agility": "Velocidad de ataque y evasión al rodar. Con dagas, también movimiento.",
	&"intellect": "Daño mágico, maná y enfriamientos. Con bastón, también efectos y utilidad.",
	&"vitality": "Vida, defensa y resistencia. Con espada o bastón, regeneración; con mandoble, aguante.",
}
const ATTRIBUTE_COLORS := {
	&"strength": UiIcons.STRENGTH_COLOR,
	&"agility": UiIcons.AGILITY_COLOR,
	&"intellect": UiIcons.INTELLECT_COLOR,
	&"vitality": UiIcons.VITALITY_COLOR,
}
const UP_COLOR := Color(0.5, 1.0, 0.45)

var _progression: CharacterProgression
var _pending: Dictionary = {}
var _rebuild_queued: bool = false
var _preview_model: HeroPreview
var _right: VBoxContainer


func setup(progression: CharacterProgression) -> void:
	_progression = progression
	add_theme_constant_override("separation", 16)
	_build_portrait()
	_right = VBoxContainer.new()
	_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right.add_theme_constant_override("separation", 12)
	add_child(_right)
	_progression.attributes_changed.connect(_queue_rebuild)
	_progression.talents_changed.connect(_queue_rebuild)
	_rebuild()


## Para tests y botones: suma un punto pendiente.
func add_pending(attribute: StringName, amount: int = 1) -> void:
	var next := int(_pending.get(attribute, 0)) + amount
	if next < 0 or (amount > 0 and _pending_total() + amount > _progression.attributes.points_available()):
		return
	_pending[attribute] = next
	_queue_rebuild()


func apply_pending() -> String:
	var changes := {}
	for attribute: StringName in _pending:
		if int(_pending[attribute]) > 0:
			changes[attribute] = _pending[attribute]
	_pending.clear()
	var problem := _progression.allocate_attributes(changes) if not changes.is_empty() else ""
	_queue_rebuild()
	return problem


func discard_pending() -> void:
	_pending.clear()
	_queue_rebuild()


## Puntos repartidos aún sin aplicar (lo leen las guías).
func pending_total() -> int:
	return _pending_total()


func _pending_total() -> int:
	var total := 0
	for value: int in _pending.values():
		total += value
	return total


func _queue_rebuild() -> void:
	if not _rebuild_queued:
		_rebuild_queued = true
		_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	for child in _right.get_children():
		_right.remove_child(child)
		child.queue_free()
	var current := _progression.stats
	var allocated := _progression.attributes.allocated_all()
	for attribute: StringName in _pending:
		allocated[attribute] = int(allocated.get(attribute, 0)) + int(_pending[attribute])
	var preview := current.preview_with_allocated(allocated)
	_right.add_child(_build_attributes(current, preview))
	_right.add_child(_build_stats(current, preview))


# --- Retrato -------------------------------------------------------------------------

func _build_portrait() -> void:
	var card := UiCard.new()
	card.custom_minimum_size.x = 268  # v1.0.1: con 300, los atributos pisaban el marco
	card.color = Color(0.17, 0.14, 0.29)
	card.padding = 12
	add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	card.add_child(column)
	_preview_model = HeroPreview.new()
	_preview_model.camera_distance = 4.9
	_preview_model.fit_narrow(0.57)
	_preview_model.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_preview_model)
	var weapon_item := _progression.inventory.get_weapon()
	_preview_model.weapon_data = weapon_item.weapon if weapon_item else null
	_preview_model.weapon_quality = weapon_item.quality if weapon_item else 0
	_preview_model.outfit = Wardrobe.outfit(_progression.inventory)
	_preview_model.set_appearance(HeroAppearance.for_profile(_progression.profile))
	var subtitle := UiStyle.make_label(HeroAppearance.for_profile(_progression.profile).display_name, 15, Color(0.78, 0.78, 0.92), 5)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(subtitle)
	var experience := _progression.experience
	var xp_bar := Control.new()
	xp_bar.custom_minimum_size = Vector2(0, 52)
	xp_bar.draw.connect(func() -> void:
		var rect := Rect2(Vector2(6, 22), Vector2(xp_bar.size.x - 12, 20))
		UiStyle.text(xp_bar, Vector2(rect.position.x, 15), "EXPERIENCIA", 13, UiStyle.XP.lightened(0.3), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
		UiStyle.bar(xp_bar, rect, UiStyle.XP, experience.get_progress())
		var text := "NIVEL MÁXIMO" if experience.is_max_level() else "%d / %d" % [experience.xp, experience.xp_to_next()]
		UiStyle.text(xp_bar, Vector2(rect.position.x, rect.position.y + 16), text, 14, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 5))
	column.add_child(xp_bar)
	_progression.changed.connect(xp_bar.queue_redraw)


# --- Atributos --------------------------------------------------------------------------

func _build_attributes(current: CharacterStats, preview: CharacterStats) -> Control:
	var card := UiCard.new()
	card.color = Color(0.17, 0.14, 0.29)
	card.padding = 14
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)
	var open := _progression.is_feature_unlocked(StoryFeatures.ATTRIBUTES)
	var available := _progression.attributes.points_available() - _pending_total() if open else 0
	var title_row := HBoxContainer.new()
	column.add_child(title_row)
	var title := UiStyle.section_title("ATRIBUTOS")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	var per_level := _progression.config.attribute_points_per_level
	var hint := "%d por repartir" % available if available > 0 else "+%d puntos cada nivel" % per_level
	if not open:
		hint = "Se abrirán más adelante"
	# El daño del arma puesta sale de dos atributos (WeaponScaling).
	title_row.add_child(UiStyle.make_label("Tu arma: " + WeaponScaling.describe(current.weapon_style) + "     ", 14, Color(0.8, 0.8, 0.93), 4))
	title_row.add_child(UiStyle.make_label(hint, 15, UiStyle.GOLD if available > 0 else Color(0.7, 0.7, 0.85), 5))

	for attribute in Stat.ATTRIBUTES:
		column.add_child(_attribute_row(attribute, current, preview, available))

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	column.add_child(footer)
	var reset := UiStyle.make_button("Reiniciar", Color(0.4, 0.38, 0.55), Vector2(140, 48), 18)
	reset.disabled = _progression.attributes.points_spent() == 0 or _pending_total() > 0
	reset.pressed.connect(func() -> void: _progression.reset_attributes())
	footer.add_child(reset)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)
	if _pending_total() > 0:
		var undo := UiStyle.make_button("Deshacer", Color(0.4, 0.38, 0.55), Vector2(140, 48), 18)
		undo.pressed.connect(discard_pending)
		footer.add_child(undo)
	var apply := UiStyle.make_button("Aplicar" + (" (%d)" % _pending_total() if _pending_total() > 0 else ""), UiStyle.HP.darkened(0.1), Vector2(170, 48), 19)
	apply.name = "Apply"
	apply.disabled = _pending_total() == 0
	apply.pressed.connect(func() -> void: apply_pending())
	footer.add_child(apply)
	return card


func _attribute_row(attribute: StringName, current: CharacterStats, preview: CharacterStats, available: int) -> Control:
	var color: Color = ATTRIBUTE_COLORS[attribute]
	var pending := int(_pending.get(attribute, 0))
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 56
	row.add_theme_constant_override("separation", 10)

	var icon := Control.new()
	icon.custom_minimum_size = Vector2(62, 0)
	icon.draw.connect(func() -> void: UiIcons.medallion(icon, attribute, Vector2(31, icon.size.y * 0.5), 25.0, color))
	row.add_child(icon)

	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", -2)
	row.add_child(texts)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 10)
	texts.add_child(name_row)
	name_row.add_child(UiStyle.make_label(Stat.display_name(attribute), 20, color.lightened(0.25), 7))
	var share := _weapon_share(attribute, current.weapon_style)
	if not share.is_empty():
		name_row.add_child(UiStyle.make_label(share, 13, UiStyle.GOLD, 4))
	var description := UiStyle.make_label(ATTRIBUTE_TEXT[attribute], 13, Color(0.8, 0.8, 0.93), 4)
	texts.add_child(description)
	texts.add_child(UiStyle.make_label(_attribute_effect(attribute, preview), 13, UP_COLOR if pending > 0 else color.lightened(0.45), 4))

	var value := Control.new()
	value.custom_minimum_size = Vector2(86, 0)
	var total := current.get_int(attribute)
	var bonus := total - current.get_base_attribute(attribute)
	value.draw.connect(func() -> void:
		var y := value.size.y * 0.5
		UiStyle.text(value, Vector2(0, y + 10), str(total + pending), 32, UP_COLOR if pending > 0 else Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, value.size.x - 4, 10)
		var note := "+%d" % pending if pending > 0 else ("(+%d)" % bonus if bonus != 0 else "")
		if not note.is_empty():
			UiStyle.text(value, Vector2(0, y + 30), note, 13, UP_COLOR if pending > 0 else Color(0.7, 0.85, 1.0), HORIZONTAL_ALIGNMENT_RIGHT, value.size.x - 4, 4))
	row.add_child(value)

	var minus := UiStyle.make_button("−", Color(0.4, 0.38, 0.55), Vector2(48, 48), 26)
	UiStyle.tighten_button(minus, 2)
	minus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	minus.disabled = pending <= 0
	minus.pressed.connect(add_pending.bind(attribute, -1))
	row.add_child(minus)
	var plus := UiStyle.make_button("+", color.darkened(0.05), Vector2(48, 48), 26)
	plus.name = "Plus_%s" % attribute
	UiStyle.tighten_button(plus, 2)
	plus.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plus.disabled = available <= 0
	plus.pressed.connect(add_pending.bind(attribute, 1))
	row.add_child(plus)
	return row


func _attribute_effect(attribute: StringName, stats: CharacterStats) -> String:
	var rules := stats.rules
	var t := rules.tiered(stats.get_value(attribute))
	match attribute:
		Stat.STRENGTH:
			return "Vida +%d  ·  Impacto %s" % [roundi(t * rules.str_health), Stat.format_value(Stat.IMPACT, stats.get_value(Stat.IMPACT))]
		Stat.AGILITY:
			return "Vel. ataque %s  ·  Esquiva −%s coste" % [
				Stat.format_value(Stat.ATTACK_SPEED, stats.get_value(Stat.ATTACK_SPEED)),
				Stat.percent_text(1.0 - stats.get_value(Stat.DODGE_COST)),
			]
		Stat.INTELLECT:
			return "Maná %d (+%s/s)  ·  Enfriamiento −%s" % [stats.get_int(Stat.MAX_ENERGY), Stat.decimal_text(snappedf(stats.get_value(Stat.MANA_REGEN), 0.1)), Stat.percent_text(1.0 - stats.get_value(Stat.COOLDOWN))]
	return "Vida +%d (+%s/s)  ·  Defensa +%d" % [roundi(t * rules.vit_health), Stat.decimal_text(snappedf(stats.get_value(Stat.HEALTH_REGEN), 0.1)), roundi(t * rules.vit_defense)]


## «80 % de tu arma» / «20 % · crítico»: qué pesa este atributo en el arma puesta.
func _weapon_share(attribute: StringName, style: int) -> String:
	var parts: Array[String] = []
	if WeaponScaling.primary(style) == attribute:
		parts.append("%d %% del daño" % roundi(WeaponScaling.PRIMARY_SHARE * 100.0))
	elif WeaponScaling.secondary(style) == attribute:
		parts.append("%d %% del daño" % roundi(WeaponScaling.SECONDARY_SHARE * 100.0))
	if WeaponScaling.crit_attribute(style) == attribute:
		parts.append("crítico")
	return "  ·  ".join(parts)


# --- Estadísticas ------------------------------------------------------------------------

func _build_stats(current: CharacterStats, preview: CharacterStats) -> Control:
	var card := UiCard.new()
	card.color = Color(0.17, 0.14, 0.29)
	card.padding = 14
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)
	column.add_child(UiStyle.section_title("ESTADÍSTICAS"))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	column.add_child(grid)
	var entries := [
		[&"heart", Stat.MAX_HEALTH, UiStyle.HP],
		[&"shield", Stat.DEFENSE, Color(0.55, 0.75, 1.0)],
		[&"crosshair", Stat.CRIT_CHANCE, Color(1.0, 0.6, 0.35)],
		[&"sword", Stat.PHYSICAL_DAMAGE, UiIcons.STRENGTH_COLOR],
		[&"orb", Stat.MAGIC_DAMAGE, UiIcons.INTELLECT_COLOR],
		[&"agility", Stat.ATTACK_SPEED, UiIcons.AGILITY_COLOR],
	]
	for entry: Array in entries:
		grid.add_child(_stat_tile(entry[0], entry[1], entry[2], current, preview))
	return card


func _stat_text(stat: StringName, stats: CharacterStats) -> String:
	var value := stats.get_value(stat)
	match stat:
		Stat.PHYSICAL_DAMAGE, Stat.MAGIC_DAMAGE:
			return "×" + Stat.decimal_text(snappedf(value, 0.01))
		Stat.ATTACK_SPEED:
			return "×" + Stat.decimal_text(snappedf(value, 0.01))
		Stat.CRIT_CHANCE:
			return Stat.percent_text(value)
	return str(roundi(value))


func _stat_detail(stat: StringName, stats: CharacterStats) -> String:
	match stat:
		Stat.DEFENSE:
			return "−%s daño" % Stat.percent_text(stats.get_mitigation())
		Stat.PHYSICAL_DAMAGE:
			# v1.0: lo que la pasiva del arma saca de las estadísticas (la Guardia, de la
			# defensa). Va aquí, con el daño, y sigue a la vista previa al repartir puntos.
			var weapon := _progression.inventory.get_weapon()
			var passive: WeaponPassive = weapon.weapon.passive if weapon and weapon.weapon else null
			var bonus := passive.stat_damage_multiplier(stats) - 1.0 if passive else 0.0
			return "%s +%d %%" % [passive.display_name, roundi(bonus * 100.0)] if bonus >= 0.005 else ""
		Stat.CRIT_CHANCE:
			return "daño ×%s" % Stat.decimal_text(stats.get_value(Stat.CRIT_DAMAGE))
		Stat.MAGIC_DAMAGE:
			return "maná %d · +%s/s" % [stats.get_int(Stat.MAX_ENERGY), Stat.decimal_text(snappedf(stats.get_value(Stat.MANA_REGEN), 0.1))]
		Stat.MAX_HEALTH:
			return "+%s/s" % Stat.decimal_text(snappedf(stats.get_value(Stat.HEALTH_REGEN), 0.1))
	return ""


func _stat_tile(icon: StringName, stat: StringName, color: Color, current: CharacterStats, preview: CharacterStats) -> Control:
	var tile := Control.new()
	tile.custom_minimum_size = Vector2(0, 50)
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var before := _stat_text(stat, current)
	var after := _stat_text(stat, preview)
	var detail := _stat_detail(stat, preview)
	var title := Stat.display_name(stat)
	tile.draw.connect(func() -> void:
		var rect := Rect2(Vector2.ZERO, tile.size)
		tile.draw_style_box(UiStyle.box(Color(0.08, 0.06, 0.15, 0.85), 14), rect)
		var center_y := rect.size.y * 0.5
		UiIcons.draw(tile, icon, Vector2(28, center_y), 13.0, color)
		UiStyle.text(tile, Vector2(52, center_y - 4), title, 13, Color(0.75, 0.75, 0.9), HORIZONTAL_ALIGNMENT_LEFT, -1, 4)
		var changed := before != after
		UiStyle.text(tile, Vector2(52, center_y + 18), after, 20, UP_COLOR if changed else Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
		if changed:
			UiStyle.text(tile, Vector2(52, center_y + 18), "antes " + before, 13, Color(0.65, 0.65, 0.8), HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - 64, 4)
		elif not detail.is_empty():
			UiStyle.text(tile, Vector2(52, center_y + 18), detail, 13, color.lightened(0.35), HORIZONTAL_ALIGNMENT_RIGHT, rect.size.x - 64, 4))
	return tile
