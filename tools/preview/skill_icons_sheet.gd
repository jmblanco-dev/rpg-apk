extends SceneTree
## Hoja de los iconos de acción del HUD (v1.0.1): los veinticinco de habilidad sobre su
## botón, a tamaño real (secundaria 46 px, principal 54), más las armas del botón de
## ataque, rodar y parpadear. Para revisar el dibujo de cada uno sin entrar en el juego.
##
##   tools/godot_bg.sh --path . -s res://tools/preview/skill_icons_sheet.gd
##
## Sale en .preview/skill_icons.png. Sin --headless.

const OUT := "res://.preview/skill_icons.png"
const COLUMNS := 5
const CELL := Vector2(210, 170)


func _initialize() -> void:
	preload("res://tools/preview/background_window.gd").apply(self)
	_run.call_deferred()


func _run() -> void:
	var skills := _skills()
	# --zoom N: la misma hoja N veces más grande, para mirar el dibujo de cerca.
	var args := OS.get_cmdline_user_args()
	var zoom := float(args[args.find("--zoom") + 1]) if args.has("--zoom") else 1.0
	var rows := ceili(skills.size() / float(COLUMNS)) + 1
	var size := Vector2i(Vector2(CELL.x * COLUMNS, CELL.y * rows + 30) * zoom)
	root.size = size
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var sheet := Control.new()
	sheet.size = size
	sheet.draw.connect(func() -> void:
		sheet.draw_set_transform(Vector2.ZERO, 0.0, Vector2(zoom, zoom))
		size = Vector2i(Vector2(size) / zoom)
		sheet.draw_rect(Rect2(Vector2.ZERO, size), Color(0.36, 0.6, 0.3))
		sheet.draw_rect(Rect2(0, 0, size.x * 0.5, size.y), Color(0.3, 0.3, 0.34))
		for i in skills.size():
			var skill: WeaponSkill = skills[i]
			var cell := Vector2(i % COLUMNS, i / COLUMNS) * CELL
			var center := cell + Vector2(CELL.x * 0.5, 74)
			var main := skill.slot == 1 or skill.id == &"" and i % 2 == 1
			var r := 54.0 if main else 46.0
			UiStyle.round_button(sheet, center, r, skill.color)
			SkillIcons.draw(sheet, skill, center - Vector2(0, r * 0.07), r * 1.12)
			sheet.draw_string(UiStyle.font(), cell + Vector2(0, 156), skill.display_name, HORIZONTAL_ALIGNMENT_CENTER, CELL.x, 15, Color.WHITE)
		var y := (rows - 1) * CELL.y
		for style in 5:
			var center := Vector2(CELL.x * 0.5 * (style + 0.7), y + 96)
			UiStyle.round_button(sheet, center, 74.0, Color(0.72, 0.52, 1.0))
			SkillIcons.weapon(sheet, style as WeaponData.Style, center - Vector2(0, 5), 75.0, Color(0.72, 0.52, 1.0))
		for i in 2:
			var center := Vector2(size.x - 220 + i * 140, y + 96)
			var color := UiStyle.ACCENT if i == 0 else DodgeButton.BLINK_COLOR
			UiStyle.round_button(sheet, center, 56.0, color)
			SkillIcons.glyph(sheet, &"dodge" if i == 0 else &"blink", center - Vector2(0, 4), 58.0, color))
	root.add_child(sheet)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	root.get_texture().get_image().save_png(OUT)
	print("Hoja: %s (%d habilidades)" % [OUT, skills.size()])
	quit()


## Las dos de cada arma y las del catálogo, sin repetir.
func _skills() -> Array:
	var out: Array = []
	var seen := {}
	var per_style := {}
	for file in DirAccess.get_files_at("res://resources/weapons"):
		if not file.ends_with(".tres"):
			continue
		var weapon := load("res://resources/weapons/" + file) as WeaponData
		if weapon == null:
			continue
		for skill: WeaponSkill in [weapon.skill, weapon.ultimate]:
			if skill and not seen.has(skill.display_name):
				seen[skill.display_name] = true
				if not per_style.has(weapon.style):
					per_style[weapon.style] = []
				per_style[weapon.style].append(skill)
	var catalog: Resource = load("res://resources/progression/skills/catalog.tres")
	for property in catalog.get_property_list():
		var value: Variant = catalog.get(property.name)
		if value is Array:
			for skill in value:
				if skill is WeaponSkill and not seen.has(skill.display_name):
					seen[skill.display_name] = true
					if not per_style.has(skill.style):
						per_style[skill.style] = []
					per_style[skill.style].append(skill)
	for style in per_style:
		out.append_array(per_style[style])
	return out
