extends SceneTree
## Hojas de vista previa: fotografía un modelo desde varios ángulos con la luz,
## el sombreado toon y la cámara del juego, y guarda un PNG por modelo. Sirve para
## revisar armas, prendas, enemigos y PNJ sin abrir el editor ni jugar.
##
## Necesita ventana (no funciona con --headless: ese modo no dibuja nada).
##
##   godot --path . -s res://tools/preview/render_preview.gd -- <qué> [opciones]
##
## <qué>:
##   hero [aspecto]             héroe (knight, rogue, barbarian, ranger, mage)
##   weapon <variant_id|all>    héroe con el arma + primer plano del arma sola
##   armor <id[,id…]>           héroe con esas prendas (ids de resources/items/armor)
##   enemy <id|all>             enemigo de scenes/enemies/<id>.tscn
##   npc <bram|rama|pip|sefi|brezo|tilo|cano|tamsa>   PNJ del mundo
##   node <res://….gd|.tscn|.glb>  cualquier Node3D (un modelo nuevo o un .glb tal cual)
##
## Opciones:
##   --weapon <variant_id>  arma del héroe (hero, armor)
##   --armor <id,id…>       prendas del héroe (hero, weapon)
##   --quality <0-5>        calidad del arma: 0 común … 5 mítica (por defecto 0)
##   --anim <clip>          pose (clip de HeroClips; por defecto la espera del arma)
##   --time <s>             instante del clip (por defecto 0)
##   --female               rostro de heroína
##   --leader               enemy: como jefe de grupo (EnemyData.as_leader, v0.54.0)
##   --cell <px>            lado de cada viñeta (por defecto 384)
##   --out <carpeta>        dónde guardar (por defecto res://.preview/)
##
## Hoja: fila 1 = frente, tres cuartos, perfil, espalda (cámara en órbita, con la luz
## girando con ella) y la vista isométrica del juego a TAMAÑO REAL de un móvil
## 1080p. Con `weapon`, fila 2 = el arma sola desde los mismos ángulos y en cenital.

const BACKGROUND := Color(0.3, 0.52, 0.3)
const GROUND := Color(0.36, 0.56, 0.32)
## Sol de scenes/main/main.tscn (misma dirección, color y energía).
const SUN := Transform3D(Basis(Vector3(0.970296, 0, -0.241922), Vector3(-0.198171, 0.573576, -0.79482), Vector3(0.138761, 0.819152, 0.556539)), Vector3(0, 12, 0))
## IsoCamera: cabeceo, guiñada y altura visible.
const ISO_PITCH := -48.0
const ISO_YAW := 45.0
const ISO_VIEW_HEIGHT := 11.5
## Píxeles de alto de la pantalla de referencia (móvil 1080p en horizontal).
const SCREEN_HEIGHT := 1080.0
const ORBIT_YAWS := [0.0, 45.0, 90.0, 180.0]
const ORBIT_LABELS := ["frente", "3/4", "perfil", "espalda"]
const NPCS := {
	"bram": "BramModel",
	"rama": "RamaModel",
	"pip": "ForestNpcModel:0",
	"sefi": "ForestNpcModel:1",
	"brezo": "ForestNpcModel:2",
	"tilo": "ForestNpcModel:3",
	"cano": "ForestNpcModel:4",
	"tamsa": "DunesNpcModel",
}

var _cell: int = 384
var _out: String = "res://.preview/"
var _opts: Dictionary = {}
var _viewport: SubViewport
var _camera: Camera3D
var _light_rig: Node3D
var _sun: DirectionalLight3D
var _stage: Node3D
var _ground: MeshInstance3D
var _stats: String = ""


func _initialize() -> void:
	preload("res://tools/preview/background_window.gd").apply(self)
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		_usage("Falta <qué>." if args.is_empty() else "Sin --headless: hace falta ventana para dibujar.")
		quit(1)
		return
	var positional: Array[String] = []
	var i := 0
	while i < args.size():
		var arg := args[i]
		if arg.begins_with("--"):
			var key := arg.substr(2)
			if key == "female" or key == "leader":
				_opts[key] = true
			elif i + 1 < args.size():
				_opts[key] = args[i + 1]
				i += 1
		else:
			positional.append(arg)
		i += 1
	_cell = int(_opts.get("cell", "384"))
	_out = _opts.get("out", _out)
	if not _out.ends_with("/"):
		_out += "/"
	DisplayServer.window_set_size(Vector2i(240, 160))
	# Por si algo se atasca: el vigilante corta en vez de colgarse.
	_watchdog()
	# En _initialize la raíz aún no está en el árbol: se espera al primer fotograma.
	await process_frame
	_build_studio()
	await _run(positional[0], positional[1] if positional.size() > 1 else "")
	_viewport.free()
	quit()


## Los temporizadores avanzan aunque no se dibuje: si pasan WATCHDOG_MS sin una foto, se sale.
const WATCHDOG_MS := 30000
var _last_progress: int = 0


func _watchdog() -> void:
	_last_progress = Time.get_ticks_msec()
	while true:
		await create_timer(2.0).timeout
		if Time.get_ticks_msec() - _last_progress > WATCHDOG_MS:
			printerr("Sin avanzar en %d s: se corta." % (WATCHDOG_MS / 1000))
			quit(2)
			return


func _usage(message: String) -> void:
	printerr(message)
	printerr("Uso: godot --path . -s res://tools/preview/render_preview.gd -- <hero|weapon|armor|enemy|npc|node> [id] [opciones]")


# --- Qué se fotografía ----------------------------------------------------------

func _run(kind: String, what: String) -> void:
	match kind:
		"hero":
			await _shoot_hero("hero_%s" % (what if what else "knight"), what, _opts.get("weapon", ""), _opts.get("armor", ""))
		"armor":
			await _shoot_hero("armor_%s" % what.replace(",", "+"), _opts.get("look", "knight"), _opts.get("weapon", ""), what)
		"weapon":
			var ids: Array[String] = []
			if what == "all" or what == "":
				for data: WeaponData in WeaponCatalog.get_default().weapons:
					ids.append(String(data.variant_id))
			else:
				ids.append(what)
			for id in ids:
				await _shoot_hero("weapon_%s" % id, _opts.get("look", "knight"), id, _opts.get("armor", ""), true)
		"enemy":
			var ids: Array[String] = []
			if what == "all" or what == "":
				for file in DirAccess.get_files_at("res://scenes/enemies"):
					if file.ends_with(".tscn"):
						ids.append(file.get_basename())
			else:
				ids.append(what)
			for id in ids:
				await _shoot_enemy(id)
		"npc":
			var ids: Array = NPCS.keys() if what == "all" or what == "" else [what]
			for id: String in ids:
				await _shoot_node("npc_%s" % id, _make_npc(id))
		"node":
			var node: Node3D = null
			if what.ends_with(".tscn") or what.ends_with(".glb"):
				node = (load(what) as PackedScene).instantiate() as Node3D
			elif what.ends_with(".gd"):
				node = (load(what) as GDScript).new() as Node3D
			if node == null:
				_usage("No se pudo crear un Node3D desde «%s»." % what)
				return
			await _shoot_node("node_%s" % what.get_file().get_basename(), node)
		_:
			_usage("No sé fotografiar «%s»." % kind)


func _shoot_hero(sheet_name: String, look: String, weapon_id: String, armor_ids: String, weapon_closeup: bool = false) -> void:
	var appearance_path := "res://resources/appearance/%s.tres" % (look if look else "knight")
	var appearance := load(appearance_path) as HeroAppearance
	if appearance == null:
		_usage("No existe el aspecto «%s»." % look)
		return
	appearance = appearance.duplicate()
	if _opts.get("female", false):
		appearance.sex = CharacterProfile.Sex.FEMALE
	var weapon := WeaponCatalog.get_default().find(StringName(weapon_id)) if weapon_id else WeaponCatalog.get_default().get_fallback()
	if weapon == null:
		_usage("No existe el arma «%s»." % weapon_id)
		return
	var ids: Array = []
	for id in armor_ids.split(",", false):
		if ArmorCatalog.get_default().find(StringName(id)) == null:
			_usage("No existe la prenda «%s» (se ignora)." % id)
		ids.append(StringName(id))
	var model := HeroModel.new()
	model.apply_outfit(Wardrobe.outfit_of(ids) if not ids.is_empty() else Wardrobe.outfit(null))
	model.apply_appearance(appearance)
	_stage.add_child(model)
	model.set_weapon_visual(WeaponInstance.create(weapon, clampi(int(_opts.get("quality", "0")), 0, 5)))
	# Clips calculados en el juego (beber, v0.62.1).
	HeroClips.ensure_drink(model.skeleton)
	if StringName(_opts.get("anim", "")) == HeroClips.DRINK:
		model.show_flask(Color(1.0, 0.4, 0.45), 999.0)
	var player := AnimationPlayer.new()
	_stage.add_child(player)
	player.add_animation_library(&"", HeroClips.library())
	player.root_node = player.get_path_to(model.character)
	var clip := StringName(_opts.get("anim", String(HeroClips.idle(model.style))))
	if not HeroClips.has(clip):
		_usage("No existe el clip «%s»; uso la espera." % clip)
		clip = HeroClips.idle(model.style)
	player.play(clip, 0.0)
	player.seek(float(_opts.get("time", "0")), true)
	player.speed_scale = 0.0
	await _settle()
	var rows: Array = [await _orbit_row(_meshes_of(model), model)]
	if weapon_closeup:
		var weapon_meshes: Array[MeshInstance3D] = []
		for pivot: Node3D in [model.sword, model.offhand]:
			for mesh in pivot.find_children("*", "MeshInstance3D", true, false):
				weapon_meshes.append(mesh as MeshInstance3D)
		var hidden: Array[Node3D] = []
		for node in model.find_children("*", "GeometryInstance3D", true, false):
			if not weapon_meshes.has(node) and (node as Node3D).visible:
				(node as Node3D).visible = false
				hidden.append(node)
		_ground.visible = false
		rows.append(await _orbit_row(weapon_meshes, null, true))
		_ground.visible = true
	_save_sheet(sheet_name, rows)
	_clear_stage()


func _shoot_enemy(id: String) -> void:
	var scene := load("res://scenes/enemies/%s.tscn" % id) as PackedScene
	if scene == null:
		_usage("No existe el enemigo «%s»." % id)
		return
	var body := scene.instantiate()
	var model := body.get_node("Model") as Node3D
	var data: EnemyData = body.get("data")
	body.remove_child(model)
	body.free()
	_stage.add_child(model)
	if data and _opts.get("leader", false):
		data = data.as_leader("Jefe")
	if data:
		if model.has_method("apply_data"):
			model.call("apply_data", data)
		model.scale = Vector3.ONE * data.model_scale
	await _settle()
	_save_sheet("enemy_%s%s" % [id, "_leader" if _opts.get("leader", false) else ""], [await _orbit_row(_meshes_of(model), model)])
	_clear_stage()


func _shoot_node(sheet_name: String, node: Node3D) -> void:
	if node == null:
		_usage("No sé construir «%s»." % sheet_name)
		return
	_stage.add_child(node)
	await _settle()
	# Lo que baja del origen (una hoja de arma hacia −Y) quedaría bajo el suelo: se apoya encima.
	var low := _bounds(_meshes_of(node)).position.y
	if low < 0.0:
		node.position.y -= low
	_save_sheet(sheet_name, [await _orbit_row(_meshes_of(node), node)])
	_clear_stage()


func _make_npc(id: String) -> Node3D:
	var spec: String = NPCS.get(id, "")
	if spec == "":
		return null
	var parts := spec.split(":")
	match parts[0]:
		"BramModel":
			return BramModel.new()
		"RamaModel":
			return RamaModel.new()
		"ForestNpcModel":
			return ForestNpcModel.new(int(parts[1]))
		"DunesNpcModel":
			return DunesNpcModel.new()
	return null


# --- Estudio y cámara ----------------------------------------------------------

func _build_studio() -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(_cell, _cell)
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_viewport)
	# El mismo entorno que scenes/main/main.tscn.
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = BACKGROUND
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.7, 0.7, 0.84)
	environment.ambient_light_energy = 0.56
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	environment.glow_enabled = true
	environment.glow_intensity = 0.45
	environment.glow_bloom = 0.03
	environment.glow_hdr_threshold = 1.1
	environment.adjustment_enabled = true
	environment.adjustment_contrast = 1.04
	environment.adjustment_saturation = 1.08
	var world_env := WorldEnvironment.new()
	world_env.environment = environment
	_viewport.add_child(world_env)
	_light_rig = Node3D.new()
	_viewport.add_child(_light_rig)
	_sun = DirectionalLight3D.new()
	_sun.transform = SUN
	_sun.light_color = Color(1, 0.95, 0.86)
	_sun.light_energy = 0.7
	_sun.shadow_enabled = true
	_sun.shadow_bias = 0.08
	_sun.shadow_normal_bias = 2.5
	_sun.shadow_opacity = 0.55
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 36.0
	_light_rig.add_child(_sun)
	_ground = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 40)
	_ground.mesh = plane
	var ground_material := StandardMaterial3D.new()
	ground_material.albedo_color = GROUND
	ground_material.roughness = 1.0
	_ground.material_override = ground_material
	_viewport.add_child(_ground)
	_stage = Node3D.new()
	_viewport.add_child(_stage)
	_camera = Camera3D.new()
	_viewport.add_child(_camera)
	_camera.current = true


## Deja que se compilen los shaders y se aplique la pose.
func _settle() -> void:
	for _i in 8:
		await _draw_frame()


## Un fotograma procesado y dibujado. Se fuerza el dibujo: macOS se lo salta si cree
## que la ventana no se ve, y entonces frame_post_draw no llegaría nunca.
func _draw_frame() -> void:
	await process_frame
	RenderingServer.force_draw(false, 0.0)


func _clear_stage() -> void:
	for child in _stage.get_children():
		_stage.remove_child(child)
		child.free()


func _meshes_of(node: Node) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mesh := child as MeshInstance3D
		if mesh.is_visible_in_tree() and mesh.mesh != null:
			result.append(mesh)
	return result


func _bounds(meshes: Array[MeshInstance3D]) -> AABB:
	var box := AABB()
	var first := true
	for mesh in meshes:
		if not mesh.is_visible_in_tree() or mesh.mesh == null:
			continue
		var part := mesh.global_transform * mesh.get_aabb()
		box = part if first else box.merge(part)
		first = false
	return box


## Cuatro vistas en órbita + la isométrica del juego (o cenital si `closeup`).
func _orbit_row(meshes: Array[MeshInstance3D], _subject: Node3D, closeup: bool = false) -> Array[Image]:
	if not closeup:
		_stats = _measure(meshes)
	var box := _bounds(meshes)
	var center := box.get_center()
	var radius := maxf(box.size.length() * 0.5, 0.05)
	var images: Array[Image] = []
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.fov = 30.0
	var distance := radius / sin(deg_to_rad(_camera.fov * 0.5)) * 1.08
	for yaw: float in ORBIT_YAWS:
		var dir := Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(0, 0.22, 1).normalized()
		_place_camera(center + dir * distance, center)
		# La luz gira con la cámara: cada vista se ilumina como el frente en el juego.
		_light_rig.rotation.y = deg_to_rad(yaw - ISO_YAW)
		images.append(await _grab())
	_light_rig.rotation.y = 0.0
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	if closeup:
		# Cenital: así se lee el arma desde la cámara del juego, en grande.
		_camera.size = radius * 2.2
		_place_camera(center + Vector3(0, 1, 0.001) * 10.0, center)
	else:
		# Vista del juego a tamaño real: los mismos metros por píxel que IsoCamera en 1080p.
		_camera.size = ISO_VIEW_HEIGHT * _cell / SCREEN_HEIGHT
		_camera.rotation_degrees = Vector3(ISO_PITCH, ISO_YAW, 0)
		_camera.position = center + _camera.global_transform.basis.z * 30.0
	images.append(await _grab())
	return images


## Coste en móvil: triángulos, mallas (≈ llamadas de dibujo; cada contorno añade otra)
## y materiales distintos. Presupuesto en docs/ASSETS.md.
func _measure(meshes: Array[MeshInstance3D]) -> String:
	var triangles := 0
	var materials := {}
	for mesh in meshes:
		triangles += mesh.mesh.get_faces().size() / 3
		if mesh.material_override:
			materials[mesh.material_override] = true
		for surface in mesh.get_surface_override_material_count():
			var material := mesh.get_surface_override_material(surface)
			if material:
				materials[material] = true
	return "triángulos %d · mallas %d · materiales %d · alto %.2f m" % [triangles, meshes.size(), materials.size(), _bounds(meshes).size.y]


func _place_camera(eye: Vector3, target: Vector3) -> void:
	_camera.position = eye
	var up := Vector3.FORWARD if absf((target - eye).normalized().y) > 0.99 else Vector3.UP
	_camera.look_at(target, up)


func _grab() -> Image:
	await _draw_frame()
	await _draw_frame()
	var image := _viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	_last_progress = Time.get_ticks_msec()
	return image


func _save_sheet(sheet_name: String, rows: Array) -> void:
	var gap := 4
	var columns := 0
	for row: Array in rows:
		columns = maxi(columns, row.size())
	var sheet := Image.create_empty(columns * (_cell + gap) - gap, rows.size() * (_cell + gap) - gap, false, Image.FORMAT_RGB8)
	sheet.fill(Color(0.1, 0.1, 0.12))
	for r in rows.size():
		var row: Array = rows[r]
		for c in row.size():
			sheet.blit_rect(row[c], Rect2i(Vector2i.ZERO, Vector2i(_cell, _cell)), Vector2i(c * (_cell + gap), r * (_cell + gap)))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	var dir := ProjectSettings.globalize_path(_out)
	if _out.begins_with("res://.preview") and not FileAccess.file_exists(dir + ".gdignore"):
		FileAccess.open(dir + ".gdignore", FileAccess.WRITE).store_string("")
	var path := dir + sheet_name.validate_filename() + ".png"
	var error := sheet.save_png(path)
	print("%s  %s" % ["OK" if error == OK else "ERROR %d" % error, path])
	print("    " + _stats)
	print("    fila 1: %s, isométrica del juego a tamaño real (1080p)%s" % [", ".join(ORBIT_LABELS), "\n    fila 2: el arma sola, mismos ángulos + cenital" if rows.size() > 1 else ""])
