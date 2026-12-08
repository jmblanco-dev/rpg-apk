class_name WeaponsTab
extends VBoxContainer
## Pestaña «Armas»: el arsenal inicial (WeaponCatalog) en tarjetas, con su
## forma de ataque, pasiva y habilidad. Equipar sólo llama a
## CharacterProgression.equip_weapon(); el jugador y el guardado escuchan.

const STYLE_COLORS := {
	WeaponData.Style.SWORD_SHIELD: Color(0.4, 0.68, 1.0),
	WeaponData.Style.GREATSWORD: Color(1.0, 0.55, 0.3),
	WeaponData.Style.DAGGERS: Color(0.72, 0.48, 1.0),
	WeaponData.Style.STAFF: Color(0.4, 0.85, 0.95),
}

var _progression: CharacterProgression
var _catalog: WeaponCatalog
var _rebuild_queued: bool = false


func setup(progression: CharacterProgression, catalog: WeaponCatalog = null) -> void:
	_progression = progression
	_catalog = catalog if catalog else WeaponCatalog.get_default()
	add_theme_constant_override("separation", 10)
	_progression.weapon_changed.connect(_on_weapon_changed)
	_rebuild()


## Equipa desde la interfaz (también lo usan los tests).
func equip(weapon_id: StringName) -> bool:
	if _catalog.find(weapon_id) == null:
		return false
	return _progression.equip_weapon(weapon_id)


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
	for weapon in _catalog.weapons:
		row.add_child(_weapon_card(weapon))
	var help := UiStyle.make_label("Cada arma cambia tu forma de luchar: ataque automático, pasiva, habilidad secundaria y principal (botones junto a RODAR).", 15, Color(0.75, 0.77, 0.92), 5)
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
	emblem.draw.connect(_draw_emblem.bind(emblem, weapon.style, color))
	column.add_child(emblem)
	var title := UiStyle.make_label(weapon.display_name, 22, color.lightened(0.3), 8)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var scaling := UiStyle.make_label(weapon.scaling_text + ("  ·  Mágico" if weapon.is_magic() else ""), 13, UiStyle.GOLD, 4)
	scaling.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(scaling)
	var numbers := UiStyle.make_label(_attack_summary(weapon), 13, Color(0.85, 0.86, 0.96), 4)
	numbers.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	numbers.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(numbers)
	if weapon.passive:
		column.add_child(_feature("PASIVA · " + weapon.passive.display_name, weapon.passive.description, UiStyle.GOLD))
	for entry: Array in [["SECUNDARIA", weapon.skill], ["PRINCIPAL", weapon.ultimate]]:
		var skill: WeaponSkill = entry[1]
		if skill:
			var cooldown := "  (%s s)" % Stat.decimal_text(skill.cooldown)
			column.add_child(_feature(entry[0] + " · " + skill.display_name + cooldown, skill.description, skill.color.lightened(0.2)))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)
	var button := UiStyle.make_button("Equipada" if equipped else "Equipar", UiStyle.GOLD.darkened(0.05) if not equipped else Color(0.36, 0.34, 0.44), Vector2(0, 50), 19)
	button.name = "EquipButton"
	button.disabled = equipped
	button.pressed.connect(equip.bind(weapon.variant_id))
	column.add_child(button)
	return card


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


## Medallón con el dibujo del arma.
func _draw_emblem(emblem: Control, style: WeaponData.Style, color: Color) -> void:
	var c := Vector2(emblem.size.x * 0.5, 40)
	for i in 3:
		emblem.draw_circle(c, 40.0 - i * 4.0, Color(color, 0.06 + i * 0.04))
	emblem.draw_circle(c, 33.0, UiStyle.INK)
	emblem.draw_circle(c, 29.0, color.darkened(0.15))
	emblem.draw_circle(c + Vector2(0, -6), 20.0, Color(1, 1, 1, 0.08))
	var white := Color.WHITE
	match style:
		WeaponData.Style.GREATSWORD:
			UiStyle.icon_line(emblem, PackedVector2Array([c + Vector2(-16, 18), c + Vector2(16, -18)]), white, 9.0)
			UiStyle.icon_line(emblem, PackedVector2Array([c + Vector2(-17, 5), c + Vector2(-5, 17)]), white, 6.0)
		WeaponData.Style.DAGGERS:
			UiStyle.icon_line(emblem, PackedVector2Array([c + Vector2(-14, 14), c + Vector2(10, -12)]), white, 6.0)
			UiStyle.icon_line(emblem, PackedVector2Array([c + Vector2(14, 14), c + Vector2(-10, -12)]), white, 6.0)
		WeaponData.Style.STAFF:
			UiStyle.icon_line(emblem, PackedVector2Array([c + Vector2(-10, 20), c + Vector2(6, -8)]), white, 6.0)
			emblem.draw_circle(c + Vector2(9, -13), 9.0, UiStyle.INK)
			emblem.draw_circle(c + Vector2(9, -13), 6.0, white)
		_:
			UiStyle.icon_line(emblem, PackedVector2Array([c + Vector2(-4, 18), c + Vector2(16, -16)]), white, 6.0)
			UiStyle.icon_line(emblem, PackedVector2Array([c + Vector2(-6, 4), c + Vector2(6, 14)]), white, 5.0)
			emblem.draw_circle(c + Vector2(-10, 0), 12.0, UiStyle.INK)
			emblem.draw_circle(c + Vector2(-10, 0), 8.5, white)
