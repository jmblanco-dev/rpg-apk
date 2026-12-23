extends SceneTree
## Coste de dibujo de un combate, medido sin ruido: el héroe no puede caer, se mide la
## escena vacía y luego cada tipo de enemigo de los campamentos, uno a uno y en grupo.
## Dice cuántas llamadas y triángulos añade cada enemigo y de dónde salen (mallas,
## contornos y sombras).
##
##   Godot --path . -s res://tools/preview/measure_combat.gd -- [lugar] [x,z] [--group N]
##
## Por defecto: el bosque en la pelea junto a la tercera higuera (−40, −30) y un grupo de
## cinco enemigos. Sin --headless (no dibujaría).

const SAVE_DIR := "user://tests/measure_combat"


func _initialize() -> void:
	preload("res://tools/preview/background_window.gd").apply(self)
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	# El lugar es el primer argumento que no sea una opción ni unas coordenadas («50,-70»).
	var place := "forest"
	if args.size() > 0 and not args[0].begins_with("-") and not args[0].contains(","):
		place = args[0]
	var at := Vector3(-40, 0, -30)
	for arg in args:
		if arg.contains(",") and not arg.begins_with("--"):
			var parts := arg.split(",")
			at = Vector3(float(parts[0]), 0.0, float(parts[1]))
	var group := 5
	var group_at := args.find("--group")
	if group_at >= 0 and group_at + 1 < args.size():
		group = int(args[group_at + 1])
	GameSession.use_storage(SAVE_DIR)
	GameSession.delete_hero()
	GameSession.start_new("Lia", CharacterProfile.Sex.FEMALE, "rogue")
	var story := GameSession.progression.story
	for quest_id in StoryProgress.PROLOGUE_QUESTS + [&"arena_bram"]:
		story.profile.story["done"][String(quest_id)] = true
	story.start_available()
	story.profile.story["seen"] = {}
	story.set_location(place)
	GameSession.save_now()
	Guides.enabled = false
	change_scene_to_file("res://scenes/main/main.tscn")
	for i in 90:
		await process_frame
	var main := current_scene
	var hud := main.get_node("HUD")
	hud.dialogue.skip_all()
	var player := main.get_node("Player") as Player
	player.health.invulnerable = true
	var spawner := main.get("spawner") as EnemySpawner
	player.global_position = at
	# Cámara quieta: si se corriera hacia el enemigo cambiaría el decorado que se ve y la
	# diferencia no sería del enemigo.
	var camera := main.get_node("Camera") as IsoCamera
	camera.frame_share = 0.0
	camera.snap_to_target()
	for i in 60:
		await process_frame
		hud.dialogue.skip_all()
	# Fuera los campamentos (salen tras la bienvenida): sólo cuentan los de la herramienta.
	spawner.clear_camps(false)
	spawner.camps = []
	_clear_enemies(main)
	for i in 30:
		await process_frame
	var base: Vector3i = await _cost()
	print("Escena sin enemigos en %s (%.0f, %.0f): %d llamadas (+%d de sombras) · %d triángulos" % [place, at.x, at.z, base.y, base.z, base.x])
	player.visible = false
	var no_hero: Vector3i = await _cost()
	player.visible = true
	print("  héroe: +%d llamadas (+%d de sombras) · +%d triángulos" % [base.y - no_hero.y, base.z - no_hero.z, base.x - no_hero.x])
	if args.has("--census"):
		_census(main, camera)
	if args.has("--casters"):
		_casters(main, at)
	if args.has("--shadow-split"):
		await _shadow_split(main, base)
	if args.has("--loose"):
		# Mallas sueltas colgadas directamente del mapa (sin lote ni fundido).
		var arena := main.get_node_or_null("Arena")
		var count := 0
		for child in arena.get_children() if arena else []:
			if child is MeshInstance3D and (child as MeshInstance3D).is_visible_in_tree():
				count += 1
				var mi := child as MeshInstance3D
				print("  suelta %s en (%.1f, %.1f, %.1f) · %s · sombra %s" % [mi.name, mi.global_position.x, mi.global_position.y, mi.global_position.z, mi.mesh.get_class() if mi.mesh else "-", mi.cast_shadow != 0])
		print("Mallas sueltas en el mapa: %d" % count)
		# Nodos del mapa con muchas mallas propias (hijas directas): candidatos a fundir.
		var heavy := []
		for node in (arena.find_children("*", "Node3D", true, false) if arena else []):
			if String(node.get_path()).contains("Chunks"):
				continue
			var own := 0
			var outlined := 0
			var shadowed := 0
			for child in node.get_children():
				if child is MeshInstance3D and (child as MeshInstance3D).visible:
					own += 1
					var mat := (child as MeshInstance3D).material_override
					if mat and mat.next_pass:
						outlined += 1
					if (child as MeshInstance3D).cast_shadow != 0:
						shadowed += 1
			if own >= 5:
				var n3 := node as Node3D
				heavy.append([own + outlined + shadowed, own, outlined, shadowed, "%s%s en (%.0f, %.0f)" % [node.name, " (%s)" % (node.get_script() as Script).resource_path.get_file() if node.get_script() else "", n3.global_position.x, n3.global_position.z]])
		heavy.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		print("Nodos con 5+ mallas propias (llamadas aprox = mallas + contornos + sombras):")
		for row: Array in heavy.slice(0, 40):
			print("  ~%3d · %2d mallas · %2d contornos · %2d sombras · %s" % row)
	await _cost()
	var kinds: Array = spawner.camp_scenes.keys()
	kinds.sort()
	for kind: StringName in kinds:
		var foe := _spawn(main, spawner, kind, at + Vector3(3, 0, -2))
		if foe == null:
			continue
		for i in 40:
			await process_frame
		# Quieto (sin pensar ni atacar): sólo cuesta su modelo.
		foe.process_mode = Node.PROCESS_MODE_DISABLED
		var cost: Vector3i = await _cost()
		if OS.get_cmdline_user_args().has("--parts"):
			_list_parts(foe)
		print("  %-10s +%3d llamadas (+%2d de sombras) · +%5d triángulos   %s" % [kind, cost.y - base.y, cost.z - base.z, cost.x - base.x, _describe(foe)])
		foe.queue_free()
		for i in 10:
			await process_frame
	# Sin campamentos (la plaza): no hay grupo que medir.
	if kinds.is_empty():
		print("Sin enemigos de campamento en %s: no se mide el grupo." % place)
		quit()
		return
	# Un grupo mezclado como los de los campamentos.
	for k in group:
		var kind: StringName = kinds[k % kinds.size()]
		var angle := TAU * k / group
		_spawn(main, spawner, kind, at + Vector3(cos(angle), 0, sin(angle)) * 3.5)
	for i in 30:
		await process_frame
	var crowd: Vector3i = await _cost()
	print("Grupo de %d: %d llamadas (+%d de sombras) · %d triángulos (+%d llamadas · +%d triángulos)" % [group, crowd.y, crowd.z, crowd.x, crowd.y - base.y, crowd.x - base.x])
	# --shot <nombre>: guarda la pantalla con el grupo en .preview/combat_<nombre>.png
	# (para comparar el aspecto de los enemigos tal como los dibuja el juego).
	var shot_at := args.find("--shot")
	if shot_at >= 0 and shot_at + 1 < args.size():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.preview/combat_%s.png" % args[shot_at + 1])
	GameSession.delete_hero()
	quit()


func _spawn(main: Node, spawner: EnemySpawner, kind: StringName, where: Vector3) -> Enemy:
	var scene: PackedScene = spawner.camp_scenes.get(kind)
	if scene == null:
		return null
	var foe := scene.instantiate() as Enemy
	main.add_child(foe)
	foe.global_position = where
	return foe


func _clear_enemies(main: Node) -> void:
	# find_children no filtra por class_name: se mira cada nodo.
	for node in main.find_children("*", "CharacterBody3D", true, false):
		if node is Enemy:
			node.queue_free()


## Mallas del enemigo: cuántas, cuántas con contorno y cuántas proyectan sombra.
func _describe(foe: Node) -> String:
	var meshes := 0
	var outlined := 0
	var shadows := 0
	var skinned := 0
	for node in foe.find_children("*", "GeometryInstance3D", true, false):
		var geo := node as GeometryInstance3D
		if not geo.is_visible_in_tree():
			continue
		meshes += 1
		if geo.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			shadows += 1
		var material: Material = geo.material_override
		if material == null and geo is MeshInstance3D and (geo as MeshInstance3D).mesh and (geo as MeshInstance3D).mesh.get_surface_count() > 0:
			material = (geo as MeshInstance3D).get_active_material(0)
		if material and material.next_pass:
			outlined += 1
		if geo is MeshInstance3D and (geo as MeshInstance3D).skin:
			skinned += 1
	return "[%d mallas · %d con contorno · %d con sombra · %d con piel]" % [meshes, outlined, shadows, skinned]


## Mediana de 15 fotogramas (las sombras no se redibujan en todos): x = triángulos de la
## pasada visible, y = llamadas de la pasada visible (lo que cuenta capture_place y el
## presupuesto de docs/ASSETS.md), z = llamadas de las sombras.
func _cost() -> Vector3i:
	var vp := root.get_viewport().get_viewport_rid()
	var rows: Array[Vector3i] = []
	for i in 15:
		await process_frame
		rows.append(Vector3i(
			RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
			RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)))
	rows.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.y < b.y)
	return rows[7]


## Recuento sin ruido de lo que entra en el encuadre: cada GeometryInstance3D visible cuya
## caja toca el frustum, con sus superficies, pasadas (contorno = otra) y triángulos,
## agrupado por el nodo del que cuelga (el hijo de la escena o del mapa, o su script).
func _census(main: Node, camera: Camera3D) -> void:
	var planes := camera.get_frustum()
	var groups := {}
	var details := {}
	var args_detail := OS.get_cmdline_user_args().has("--detail")
	for node in main.find_children("*", "GeometryInstance3D", true, false):
		var geo := node as GeometryInstance3D
		if not geo.is_visible_in_tree():
			continue
		var box := geo.global_transform * geo.get_aabb()
		if not _in_frustum(box, planes):
			continue
		var surfaces := 0
		var passes := 0
		var triangles := 0
		var instances := 1
		var mesh: Mesh = null
		if geo is MeshInstance3D:
			mesh = (geo as MeshInstance3D).mesh
		elif geo is MultiMeshInstance3D and (geo as MultiMeshInstance3D).multimesh:
			var mm := (geo as MultiMeshInstance3D).multimesh
			mesh = mm.mesh
			instances = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		elif geo is GPUParticles3D or geo is CPUParticles3D:
			surfaces = 1
			passes = 1
		if mesh:
			for k in mesh.get_surface_count():
				surfaces += 1
				var material: Material = geo.material_override
				if material == null and geo is MeshInstance3D:
					material = (geo as MeshInstance3D).get_active_material(k)
				if material == null:
					material = mesh.surface_get_material(k)
				var count := 1
				while material and material.next_pass:
					count += 1
					material = material.next_pass
				passes += count
				var arrays := mesh.surface_get_arrays(k)
				var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var tris := index.size() / 3 if index.size() > 0 else verts.size() / 3
				triangles += tris * count * instances
		var key := _owner_key(main, geo)
		if args_detail:
			var mesh_label := "?"
			if mesh:
				mesh_label = mesh.resource_name if mesh.resource_name != "" else mesh.get_class()
				var mesh_box := mesh.get_aabb().size
				mesh_label += " %.1fx%.1fx%.1f" % [mesh_box.x, mesh_box.y, mesh_box.z]
			mesh_label = "%s/%s %s [%s]" % [geo.get_parent().name, geo.name, mesh_label, (geo.material_override.get_instance_id() if geo.material_override else 0)]
			var detail_key := "%s → %s ×%d" % [key, mesh_label, instances]
			var drow: Array = details.get(detail_key, [0, 0, 0])
			drow[0] += 1
			drow[1] += passes
			drow[2] += triangles
			details[detail_key] = drow
		var row: Array = groups.get(key, [0, 0, 0])
		row[0] += 1
		row[1] += passes
		row[2] += triangles
		groups[key] = row
	var rows := []
	var total := [0, 0, 0]
	for key: String in groups:
		rows.append([key] + groups[key])
		for k in 3:
			total[k] += groups[key][k]
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
	print("Recuento del encuadre: %d nodos · ~%d pasadas · ~%d triángulos" % total)
	for row: Array in rows.slice(0, 40):
		print("  %7d tri · %3d pasadas · %3d nodos · %s" % [row[3], row[2], row[1], row[0]])
	if args_detail:
		# --only <texto>: sólo las mallas cuyo nodo dueño contiene ese texto, todas.
		var args := OS.get_cmdline_user_args()
		var only_at := args.find("--only")
		var only: String = args[only_at + 1] if only_at >= 0 and only_at + 1 < args.size() else ""
		var drows := []
		for key: String in details:
			if only == "" or key.contains(only):
				drows.append([key] + details[key])
		drows.sort_custom(func(a: Array, b: Array) -> bool: return a[3] > b[3])
		print("Detalle por malla:")
		for row: Array in (drows if only != "" else drows.slice(0, 45)):
			print("  %7d tri · %3d pasadas · %3d nodos · %s" % [row[3], row[2], row[1], row[0]])


func _in_frustum(box: AABB, planes: Array[Plane]) -> bool:
	for plane in planes:
		var far_corner := Vector3(
			box.position.x + (box.size.x if plane.normal.x < 0 else 0.0),
			box.position.y + (box.size.y if plane.normal.y < 0 else 0.0),
			box.position.z + (box.size.z if plane.normal.z < 0 else 0.0))
		if plane.distance_to(far_corner) > 0.0:
			return false
	return true


## Nombre del grupo: el camino hasta dos niveles bajo la escena o el mapa, con el script.
func _owner_key(main: Node, node: Node) -> String:
	var chain: Array[Node] = []
	var current := node
	while current and current != main:
		chain.push_front(current)
		current = current.get_parent()
	var depth := 2 if chain.size() > 1 and chain[0].name == &"Arena" else 1
	var top := chain[mini(depth, chain.size()) - 1]
	var label := String(top.name)
	if top.get_script():
		label += " (%s)" % (top.get_script() as Script).resource_path.get_file()
	elif chain.size() > depth:
		label += "/" + String(chain[depth].name)
	return label


## Cada malla del enemigo: clase, pasadas (contorno incluido), sombra y triángulos.
func _list_parts(foe: Node) -> void:
	for node in foe.find_children("*", "GeometryInstance3D", true, false):
		var geo := node as GeometryInstance3D
		if not geo.is_visible_in_tree():
			continue
		var passes := 1
		var material: Material = geo.material_override
		if material == null and geo is MeshInstance3D and (geo as MeshInstance3D).mesh and (geo as MeshInstance3D).mesh.get_surface_count() > 0:
			material = (geo as MeshInstance3D).get_active_material(0)
		while material and material.next_pass:
			passes += 1
			material = material.next_pass
		var surfaces := (geo as MeshInstance3D).mesh.get_surface_count() if geo is MeshInstance3D and (geo as MeshInstance3D).mesh else 1
		print("      %-28s %-18s superficies %d · pasadas %d · sombra %s · transparencia %s" % [String(foe.get_path_to(geo)).right(28), geo.get_class(), surfaces, passes, geo.cast_shadow != 0, geo.transparency > 0.0 or (material is BaseMaterial3D and (material as BaseMaterial3D).transparency != 0)])


## Lo que proyecta sombra cerca del héroe (la sombra del sol cubre más que el encuadre):
## cada nodo con sombra, su malla, instancias y triángulos, por tamaño de caja.
## De dónde salen las llamadas de sombra: apaga la sombra de cada grupo (por el nodo del que
## cuelga, como en --census) y mide cuántas se van. `--shadow-split`.
func _shadow_split(main: Node, base: Vector3i) -> void:
	var groups := {}
	for node in main.find_children("*", "GeometryInstance3D", true, false):
		var geo := node as GeometryInstance3D
		if not geo.is_visible_in_tree() or geo.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			continue
		var key: String = _owner_key(main, geo)
		if String(geo.get_path()).contains("Chunks"):
			key = "Chunks · %s" % geo.get_class()
		elif key.begins_with("@"):
			# Sin nombre: por el nodo del que cuelga.
			key = "%s · %s" % [String(geo.get_parent().get_path()).trim_prefix(String(main.get_path()) + "/"), geo.get_class()]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(geo)
	var rows := []
	for key: String in groups:
		var list: Array = groups[key]
		var saved := []
		for geo: GeometryInstance3D in list:
			saved.append(geo.cast_shadow)
			geo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cost: Vector3i = await _cost()
		for k in list.size():
			(list[k] as GeometryInstance3D).cast_shadow = saved[k]
		if base.z - cost.z > 0:
			rows.append([base.z - cost.z, key, list.size()])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("Llamadas de sombra por grupo (de %d):" % base.z)
	for row: Array in rows:
		print("  %3d  %s (%d nodos)" % row)


func _casters(main: Node, at: Vector3) -> void:
	var rows := []
	for node in main.find_children("*", "GeometryInstance3D", true, false):
		var geo := node as GeometryInstance3D
		if not geo.is_visible_in_tree() or geo.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			continue
		var box := geo.global_transform * geo.get_aabb()
		var center := box.get_center()
		if Vector2(center.x - at.x, center.z - at.z).length() > 40.0 + box.size.length() * 0.5:
			continue
		var instances := 1
		var mesh: Mesh = null
		if geo is MeshInstance3D:
			mesh = (geo as MeshInstance3D).mesh
		elif geo is MultiMeshInstance3D and (geo as MultiMeshInstance3D).multimesh:
			mesh = (geo as MultiMeshInstance3D).multimesh.mesh
			instances = (geo as MultiMeshInstance3D).multimesh.instance_count
		var tris := 0
		var mesh_size := Vector3.ZERO
		if mesh:
			mesh_size = mesh.get_aabb().size
			for k in mesh.get_surface_count():
				var arrays := mesh.surface_get_arrays(k)
				var index: Variant = arrays[Mesh.ARRAY_INDEX]
				tris += (index as PackedInt32Array).size() / 3 if index != null else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		var key := _owner_key(main, geo)
		rows.append([key, geo.get_class(), instances, tris * instances, mesh_size, Vector2(center.x - at.x, center.z - at.z).length()])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[4].length() < b[4].length())
	print("Sombras a menos de 40 m: %d nodos" % rows.size())
	for row: Array in rows:
		print("  %-40s %-20s ×%-3d %6d tri · pieza %.1f×%.1f×%.1f m · a %.0f m" % [row[0], row[1], row[2], row[3], row[4].x, row[4].y, row[4].z, row[5]])
