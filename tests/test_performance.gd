extends "res://tests/test_case.gd"
## Ajustes de rendimiento en móvil.


func test_3d_scale_targets_900_px() -> void:
	assert_true(is_equal_approx(GraphicsSettings.scale_for(1080.0), 900.0 / 1080.0), "1080 px → 0,83")
	assert_true(is_equal_approx(GraphicsSettings.scale_for(1440.0), 0.625), "1440 px → 0,625")
	assert_true(GraphicsSettings.scale_for(720.0) == 1.0, "nunca por encima de la nativa")
	assert_true(GraphicsSettings.scale_for(3000.0) == GraphicsSettings.MIN_SCALE, "con un mínimo")
	assert_true(GraphicsSettings.scale_for(0.0) == 1.0, "tamaño desconocido → nativa")


func test_roll_pivot_turns_around_body_center() -> void:
	var model := HeroModel.new()
	model._build()
	assert_true(model.spin != null and model.spin.get_parent() == model.rig, "Rig → Spin → Character")
	# En reposo los pies siguen en el suelo: el pivote sube y el personaje baja lo mismo.
	var feet := model.spin.position + model.character.position
	assert_true(feet.is_zero_approx(), "el personaje queda a ras de suelo")
	model.free()


# --- ModelMerger: piezas del mismo pivote y material en una malla (v0.57.1) -------------

func test_model_merger_fuses_parts_per_pivot_and_material() -> void:
	var root := Node3D.new()
	var pivot := Node3D.new()
	root.add_child(pivot)
	var red := ToonMaterials.toon(Color.RED)
	var blue := ToonMaterials.toon(Color.BLUE)
	var meshes: Array[MeshInstance3D] = []
	var triangles := 0
	for i in 3:
		var part := MeshInstance3D.new()
		part.mesh = SphereMesh.new()
		part.material_override = red
		part.position = Vector3(i, 0, 0)
		part.scale = Vector3(-1, 1, 1) if i == 2 else Vector3.ONE
		pivot.add_child(part)
		meshes.append(part)
		triangles += part.mesh.get_faces().size() / 3
	var other := MeshInstance3D.new()
	other.mesh = BoxMesh.new()
	other.material_override = blue
	pivot.add_child(other)
	meshes.append(other)
	var kept := MeshInstance3D.new()
	kept.mesh = BoxMesh.new()
	kept.material_override = red
	pivot.add_child(kept)
	meshes.append(kept)
	var merged := ModelMerger.merge(meshes, [kept])
	assert_eq(merged.size(), 3, "tres esferas rojas → una; la caja azul y la guardada, igual")
	assert_true(other in merged and kept in merged)
	var fused: MeshInstance3D = merged.filter(func(m: MeshInstance3D) -> bool: return m.name == "Merged")[0]
	assert_eq(fused.mesh.get_faces().size() / 3, triangles, "mismos triángulos")
	assert_eq(fused.material_override, red)
	assert_eq(fused.get_parent(), pivot, "sigue colgando del mismo pivote")
	var aabb := fused.mesh.get_aabb()
	assert_true(aabb.position.x < -0.4 and aabb.end.x > 1.4, "cada pieza en su sitio")
	root.free()


func test_enemy_models_merge_static_parts() -> void:
	var wolf := BeastModel.new()
	wolf.shape = BeastModel.Shape.WOLF
	wolf._build()
	var merged := wolf.get_meshes().size()
	assert_true(merged < 16, "el lobo queda en menos mallas (%d)" % merged)
	for mesh in wolf.get_meshes():
		assert_true(is_instance_valid(mesh) and mesh.get_parent() != null, "get_meshes sólo da mallas vivas")
	wolf.free()


# --- v0.98.0: prendas con piel y piezas de colores en una malla ------------------------

func test_hero_outfit_is_one_mesh_per_material() -> void:
	var model := HeroModel.new()
	model._build()
	var outfit := 0
	var parts := 0
	for mesh in model.get_meshes():
		if mesh.get_parent() == model.skeleton and mesh.has_meta(&"parts"):
			outfit += 1
			parts += SkinMerger.part_names(mesh).size()
			assert_true(mesh.skin != null and mesh.skin.get_bind_count() > 0, "la malla fundida lleva su piel")
			assert_eq(mesh.skeleton, NodePath(".."), "y sigue colgando del esqueleto")
	assert_true(outfit >= 1 and parts >= 4, "las prendas del mismo tinte van juntas (%d mallas, %d piezas)" % [outfit, parts])
	var names: Array = []
	for mesh in model.get_meshes():
		names.append_array(SkinMerger.part_names(mesh))
	var body := names.filter(func(n: String) -> bool: return n.ends_with("_Body"))
	assert_eq(body.size(), 1, "el cuerpo sigue puesto")
	assert_true(model.wears_part(body[0]), "wears_part lo encuentra dentro de la malla fundida")
	# Volver a vestir no deja piezas huérfanas.
	var before := model.skeleton.get_child_count()
	model._dress()
	assert_eq(model.skeleton.get_child_count(), before, "vestir otra vez deja el mismo número de nodos")
	model.free()


func test_model_merger_by_color_keeps_each_color_in_the_vertex() -> void:
	var root := Node3D.new()
	var red := ToonMaterials.toon(Color.RED, 0.3, true)
	var blue := ToonMaterials.toon(Color.BLUE, 0.35, true)
	var glow := ToonMaterials.toon(Color.YELLOW, 0.3, true, Color.YELLOW, 1.0)
	var meshes: Array[MeshInstance3D] = []
	for material: Material in [red, blue, glow]:
		var part := MeshInstance3D.new()
		part.mesh = BoxMesh.new()
		part.material_override = material
		root.add_child(part)
		meshes.append(part)
	var merged := ModelMerger.merge(meshes, [], true)
	assert_eq(merged.size(), 2, "rojo y azul juntos; lo que brilla, aparte")
	var fused: MeshInstance3D = merged.filter(func(m: MeshInstance3D) -> bool: return m.name == "Merged")[0]
	var material := fused.material_override as ShaderMaterial
	assert_true(material.get_shader_parameter(&"use_vertex_color"), "el color va en el vértice")
	assert_true(material.next_pass != null, "con su contorno")
	var colors: PackedColorArray = fused.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	assert_true(Color.RED in colors and Color.BLUE in colors, "cada pieza conserva su color")
	root.free()


func test_enemies_fuse_their_limbs() -> void:
	# Antes, cada pata o brazo era una llamada más (y otra de contorno): 19–22 por enemigo.
	# v1.0.1: el modelo entero es una malla (cuerpo, contorno y mancha de sombra: 3 llamadas).
	for id: String in ["ash_wolf", "armored_beetle", "hop_shroom", "root_wraith", "spore_caster", "slime"]:
		var node: Node3D = load("res://scenes/enemies/%s.tscn" % id).instantiate()
		var model := node.get_node("Model")
		model.apply_data(load("res://resources/enemies/%s.tres" % id))
		var calls := 0
		for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			var material := mesh.material_override
			calls += 2 if material and material.next_pass else 1
		assert_true(calls <= 3, "%s: %d llamadas" % [id, calls])
		node.free()


## v1.0: el héroe del juego usa los niveles de detalle (a ~140 px con el margen normal de
## un píxel dibujaba siempre la malla entera); los retratos y las vistas previas, no.
func test_game_hero_uses_reduced_detail() -> void:
	var model := HeroModel.new()
	model._build()
	var with_lods := 0
	for mesh in model.get_meshes():
		if mesh.mesh and mesh.mesh.get_surface_count() > 0 and mesh.get_parent() == model.skeleton:
			var lods: Array = RenderingServer.mesh_get_surface(mesh.mesh.get_rid(), 0).get("lods", [])
			with_lods += 1 if lods.size() > 0 else 0
	assert_true(with_lods >= 1, "las mallas con piel tienen niveles de detalle (%d)" % with_lods)
	for mesh in model.get_meshes():
		assert_eq(mesh.lod_bias, 1.0, "en una vista previa, detalle completo")
	model.silhouette = true
	for mesh in model._meshes:
		assert_eq(mesh.lod_bias, HeroModel.GAME_LOD_BIAS, "en el juego, el nivel reducido")
	model.free()


## v1.0: en los enemigos, las mallas fundidas y las primitivas sueltas también llevan
## niveles de detalle (antes sólo las de esqueleto): el limo, sobre todo, se dibujaba entero.
func test_enemy_meshes_use_reduced_detail() -> void:
	var slime := (load("res://scenes/enemies/slime.tscn") as PackedScene).instantiate() as Enemy
	var model := slime.get_node("Model")
	if model.has_method("_build") and not model.get("_built"):
		model.call("_build")
	var total := 0
	var with_lods := 0
	for mesh: MeshInstance3D in model.call("get_meshes"):
		if mesh.mesh == null or mesh.mesh.get_surface_count() == 0:
			continue
		total += 1
		var lods: Array = RenderingServer.mesh_get_surface(mesh.mesh.get_rid(), 0).get("lods", [])
		if lods.size() > 0:
			with_lods += 1
			assert_true(is_equal_approx(mesh.lod_bias, ModelMerger.LOD_BIAS), "con el margen de detalle de los enemigos")
	assert_true(total > 0 and with_lods * 2 >= total, "la mayoría de las mallas del limo tienen niveles (%d de %d)" % [with_lods, total])
	slime.free()


## v1.0.1: las piezas repetidas del bosque no llevan triángulos de área nula (los polos de las
## esferas, la punta de los conos): eran hasta un 30 % de una copa.
func test_props_have_no_zero_area_triangles() -> void:
	var pieces := {"copa": PropFactory.crown(0), "pino": PropFactory.pine(false), "peña": PropFactory.crag(0), "piedra": PropFactory.pebble(1), "flor": PropFactory.flower(), "mata": PropFactory.blob_lite(0)}
	for id: String in pieces:
		var arrays := (pieces[id] as Mesh).surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var index: Variant = arrays[Mesh.ARRAY_INDEX]
		var indices: PackedInt32Array = index if index != null else PackedInt32Array(range(vertices.size()))
		assert_true(indices.size() > 0, "%s: tiene triángulos" % id)
		assert_eq(PropFactory.faces(vertices, indices).size(), indices.size(), "%s: ningún triángulo sin área" % id)


## v1.0.1: un foco de Penumbra es una malla (bulto y púas) y conserva su sombra.
func test_corruption_node_is_one_mesh() -> void:
	var node := CorruptionNode.new()
	node._ready()
	var meshes := node._body.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D and not n.is_queued_for_deletion())
	assert_eq(meshes.size(), 1, "bulto y púas van juntos")
	assert_eq((meshes[0] as MeshInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "sigue dando sombra")
	node.free()


## v1.0: los lotes pequeños de decorado quieto se funden en una malla por celda (antes un
## MultiMesh por malla para todo el mapa). El color de la instancia pasa al vértice y la
## dirección del contorno a CUSTOM0 (la tangente la deja Godot perpendicular a la normal).
func test_small_static_batches_bake_into_one_mesh_per_cell() -> void:
	var root := Node3D.new()
	var batch := MeshBatcher.new()
	batch.bake_cell = 20.0
	var material := ToonMaterials.vertex_colored(0.25, true)
	var mesh := PropFactory.blob_lite(1, 0.2)
	var tint := Color(0.9, 0.8, 0.5)
	batch.add(mesh, material, Transform3D(Basis.from_scale(Vector3(2, 1, 2)), Vector3(3, 0, 3)), tint)
	batch.add(PropFactory.box(), material, Transform3D(Basis(), Vector3(5, 0, 3)), Color.WHITE)
	batch.add(mesh, material, Transform3D(Basis(), Vector3(45, 0, 3)), Color.WHITE)
	var swaying := ToonMaterials.vertex_colored_sway(ToonMaterials.Sway.FOLIAGE, 0.25, true)
	batch.add(mesh, swaying, Transform3D(Basis(), Vector3(3, 0, 3)), Color.WHITE)
	batch.commit(root)
	var baked := root.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D)
	var multimeshes := root.get_children().filter(func(n: Node) -> bool: return n is MultiMeshInstance3D)
	assert_eq(baked.size(), 2, "una malla por celda de 20 m (dos celdas)")
	assert_eq(multimeshes.size(), 1, "lo que se mece con el viento sigue en su MultiMesh")
	var first := baked[0] as MeshInstance3D
	if first.get_aabb().position.x > 20.0:
		first = baked[1]
	var arrays: Array = first.mesh.surface_get_arrays(0)
	var color: Color = (arrays[Mesh.ARRAY_COLOR] as PackedColorArray)[0]
	assert_true(Vector3(color.r - tint.r, color.g - tint.g, color.b - tint.b).length() < 0.01, "el color de la instancia va al vértice (%s)" % color)
	var line := (first.material_override as ShaderMaterial).next_pass as ShaderMaterial
	assert_true(line.get_shader_parameter(&"use_custom"), "el contorno lee su dirección de CUSTOM0")
	var directions: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var outward := 0
	for i in vertices.size():
		var direction := Vector3(directions[i * 4], directions[i * 4 + 1], directions[i * 4 + 2])
		var from_center := vertices[i] - Vector3(3, 0, 3) if i < 75 else vertices[i] - Vector3(5, 0, 3)
		if from_center.length() > 0.01 and direction.dot(from_center) > 0.0:
			outward += 1
	assert_true(outward > vertices.size() * 0.9, "el contorno sale hacia fuera de cada pieza (%d de %d)" % [outward, vertices.size()])
	root.free()


## v1.0: con `shadow_cell`, las piezas no proyectan sombra cada una: una malla «sólo
## sombra» por celda lleva los triángulos de todas (también lo que se mece), en su sitio.
func test_batch_shadows_go_in_one_proxy_per_cell() -> void:
	var root := Node3D.new()
	var batch := MeshBatcher.new()
	batch.bake_cell = 20.0
	batch.shadow_cell = 40.0
	var mesh := PropFactory.blob_lite(1, 0.2)
	var soup := MeshBatcher.triangle_soup(mesh)
	batch.add(mesh, ToonMaterials.vertex_colored(0.25, true), Transform3D(Basis(), Vector3(3, 0, 3)))
	batch.add(mesh, ToonMaterials.vertex_colored_sway(ToonMaterials.Sway.FOLIAGE, 0.25, true), Transform3D(Basis(), Vector3(10, 0, 3)))
	batch.add(mesh, ToonMaterials.vertex_colored(0.25, true), Transform3D(Basis(), Vector3(60, 0, 3)))
	batch.add(mesh, ToonMaterials.vertex_colored(), Transform3D(Basis(), Vector3(5, 0, 5)), Color.WHITE, false)
	batch.commit(root)
	var proxies: Array = []
	var casting := 0
	for node in root.get_children():
		var geo := node as GeometryInstance3D
		if geo.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			proxies.append(geo)
		elif geo.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			casting += 1
	assert_eq(proxies.size(), 2, "una malla de sombra por celda de 40 m (dos celdas)")
	assert_eq(casting, 0, "las piezas visibles ya no proyectan sombra")
	var near := proxies[0] as MeshInstance3D if (proxies[0] as MeshInstance3D).get_aabb().position.x < 40.0 else proxies[1] as MeshInstance3D
	var vertices: PackedVector3Array = near.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	assert_eq(vertices.size(), soup.size() * 2, "la quieta y la que se mece; la que no daba sombra, no")
	assert_true(vertices[0].is_equal_approx(soup[0] + Vector3(3, 0, 3)) or vertices[0].is_equal_approx(soup[0] + Vector3(10, 0, 3)), "cada pieza en su sitio")
	root.free()


## v1.0.1: preparar los sombreadores del bosque no deja nodos sueltos (se perdía una malla
## por cada entrada al bosque; lo vio tools/region/soak.gd).
func test_forest_warm_up_leaves_no_orphans() -> void:
	var decor := ForestDecor.new()
	decor.materials = {&"solid": ToonMaterials.vertex_colored(0.25, true), &"solid_merged": ToonMaterials.vertex_colored(0.25, true)}
	decor.prepare()
	var before := Node.get_orphan_node_ids()
	var samples := decor.warm_up_node()
	assert_true(samples.get_child_count() > 2, "hay muestras que precalentar")
	samples.free()
	assert_eq(Node.get_orphan_node_ids().size(), before.size(), "al soltarlas no queda ninguna")


## v1.0.1: que otro haya duplicado antes un material no deja sus piezas fuera del fundido.
func test_whole_takes_pieces_whose_material_was_duplicated() -> void:
	var material := ToonMaterials.toon(Color(0.31, 0.22, 0.13), 0.25, true)
	material.duplicate()
	material.set_shader_parameter(&"dye", Color(1, 1, 1, 0))
	assert_false(ModelMerger._piece_look(material).is_empty(), "el tinte transparente no cuenta")
	material.set_shader_parameter(&"dye", Color(1, 0, 0, 0.5))
	assert_true(ModelMerger._piece_look(material).is_empty(), "el tinte de verdad, sí")
	material.set_shader_parameter(&"dye", null)


## v1.0.1: la boca de una cueva: tres capas de sombra y un solo suelo, sin pasada de contorno.
func test_cave_mouth_floor_is_one_mesh() -> void:
	var door := PortalArch.new()
	door.setup("Entrar", Color.WHITE, &"cave")
	var meshes := door.find_children("*", "MeshInstance3D", false, false)
	var solid := meshes.filter(func(node: MeshInstance3D) -> bool: return node.material_override is ShaderMaterial)
	assert_eq(solid.size(), 1, "el suelo, una malla")
	assert_true((solid[0] as MeshInstance3D).material_override.next_pass == null, "sin contorno")
	assert_eq(meshes.size(), 4, "y las tres capas de la boca")
	door.free()


## v1.0.1: compuertas y palancas de los dos canales, una malla: cada hueso sigue a su nodo.
func test_moving_canal_pieces_are_one_mesh() -> void:
	var forest := ForestBuilder.new()
	var pivots: Array[Node3D] = []
	for i in 6:
		var pivot := Node3D.new()
		pivot.position = Vector3(i * 4.0, 0.0, 1.0)
		forest.add_child(pivot)
		pivots.append(pivot)
	forest.add_moving(BoxMesh.new(), Color.GRAY, pivots.slice(0, 3), Transform3D.IDENTITY)
	forest.add_moving(PropFactory.trunk(), Color.BROWN, pivots.slice(3), Transform3D.IDENTITY)
	forest._merge_moving()
	var meshes := forest.find_children("*", "MeshInstance3D", true, false)
	assert_eq(meshes.size(), 1, "una sola malla")
	assert_eq((meshes[0] as MeshInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "con su sombra")
	var driver := forest.get_node("RigDriver") as ModelMerger.RigDriver
	driver._process(0.0)
	pivots[4].position.y = 2.0
	driver._process(0.0)
	assert_eq(driver.skeleton.get_bone_pose(4).origin.y, 2.0, "el hueso sigue a su nodo")
	forest.free()


## v1.0.1: las listas que viven entre viajes no engordan: ni repiten ni guardan lo ya liberado.
func test_caches_between_trips_do_not_grow() -> void:
	var line := ShaderMaterial.new()
	var first := ShaderMaterial.new()
	first.next_pass = line
	ToonMaterials.track_cutaway(first)
	var size := ToonMaterials._cut.size()
	ToonMaterials.track_cutaway(first)
	assert_eq(ToonMaterials._cut.size(), size, "un material ya apuntado no se repite")
	var cache := {1: weakref(first), 2: weakref(ShaderMaterial.new())}
	ModelMerger.drop_dead(cache)
	assert_eq(cache.keys(), [1], "lo que ya no existe sale de la caché")
	for i in UiStyle.MAX_BOXES + 10:
		UiStyle.box(Color8(i % 256, i / 256, 7), 3)
	assert_true(UiStyle._boxes.size() <= UiStyle.MAX_BOXES, "las cajas de interfaz tienen tope")


## v1.0.1: una fogata o una llama sin encender no cuenta entre las luces que se calculan.
func test_unlit_fires_keep_their_light_off() -> void:
	var fires: Array[Node3D] = [RegionCampfire.new(), GuardianFlame.new()]
	for fire in fires:
		fire.call("_ready")
		var light := fire.get("_light") as OmniLight3D
		assert_false(light.visible, "apagada: su luz no se calcula")
		fire.call("light", false)
		assert_true(light.visible and light.light_energy > 0.0, "encendida: alumbra")
		fire.free()


## v1.0: un trozo del bosque proyecta toda su sombra con una malla (antes una por variante
## de copa, pino y el sólido fundido).
func test_forest_chunk_casts_one_shadow() -> void:
	var decor := ForestDecor.new()
	var ground := ShaderMaterial.new()
	ground.shader = ArenaBuilder.GROUND_SHADER
	decor.materials = {
		&"solid": ToonMaterials.vertex_colored(0.25, true),
		&"solid_merged": ToonMaterials.vertex_colored(0.25, true),
		&"foliage": ToonMaterials.vertex_colored_sway(ToonMaterials.Sway.FOLIAGE, 0.25, true),
		&"grass": ToonMaterials.vertex_colored_sway(ToonMaterials.Sway.GRASS),
		&"flat": ToonMaterials.vertex_colored(),
		&"contact": ToonMaterials.contact_shadow(),
		&"puddle": ToonMaterials.ground_patch(true),
		&"ground": ground,
	}
	decor.prepare()
	var chunk: Dictionary = decor.build(Vector2i(-2, -2))
	var node := chunk["node"] as Node3D
	var proxies := 0
	var casting := 0
	for geo in node.find_children("*", "GeometryInstance3D", true, false):
		var setting := (geo as GeometryInstance3D).cast_shadow
		if setting == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			proxies += 1
		elif setting != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			casting += 1
	assert_eq(proxies, 1, "una malla de sombra por trozo")
	assert_eq(casting, 0, "ni copas ni sólido proyectan la suya")
	node.free()


## v1.0: en el juego (silueta) las mallas con piel del héroe se cambian por una versión
## ligera; al quitar la silueta (retratos, vistas previas) vuelve la entera.
func test_game_hero_swaps_to_light_meshes() -> void:
	var model := HeroModel.new()
	model._build()
	var full := _skinned_triangles(model)
	model.silhouette = true
	var light := _skinned_triangles(model)
	assert_true(light < full * 0.5, "en el juego, menos de la mitad (%d de %d)" % [light, full])
	model.silhouette = false
	assert_eq(_skinned_triangles(model), full, "sin silueta, la malla entera otra vez")
	model.free()


func _skinned_triangles(model: HeroModel) -> int:
	var total := 0
	for mesh in model.get_meshes():
		if mesh.mesh is ArrayMesh and mesh.get_parent() == model.skeleton:
			var indices: Variant = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
			total += (indices as PackedInt32Array).size() / 3 if indices != null else 0
	return total


## v1.0: en Baja y Media los modelos pasan antes a sus versiones ligeras.
func test_lower_quality_uses_lighter_models_sooner() -> void:
	var saved := GameSettings.quality
	var thresholds: Array[float] = []
	for quality in [GameSettings.Quality.HIGH, GameSettings.Quality.MEDIUM, GameSettings.Quality.LOW]:
		GameSettings.quality = quality
		thresholds.append(GraphicsSettings.lod_threshold())
	GameSettings.quality = saved
	assert_true(thresholds[0] < thresholds[1] and thresholds[1] < thresholds[2], "Alta < Media < Baja (%s)" % [thresholds])


## v1.0: un modelo dentro de un enemigo no se monta en su _ready (Enemy._ready llama a
## apply_data justo después, con sus colores): antes se montaba dos veces.
func test_enemy_model_builds_once() -> void:
	var wolf: Enemy = load("res://scenes/enemies/ash_wolf.tscn").instantiate()
	var model := wolf.get_node("Model") as BeastModel
	model._ready()
	assert_eq(model.get_child_count(), 0, "dentro de un enemigo, _ready no monta el modelo")
	model.apply_data(wolf.data if wolf.data else EnemyData.new())
	assert_true(model.get_child_count() > 0, "apply_data lo monta")
	var loose := BeastModel.new()
	loose._ready()
	assert_true(loose.get_child_count() > 0, "suelto (vistas previas), se monta en _ready")
	loose.free()
	wolf.free()


## v1.0: dos lobos comparten la malla con esqueleto. Las piezas fundidas morían al montarla
## y cada lobo o espectro volvía a fundir y montar su piel (20–27 ms con el renderizador).
func test_second_enemy_reuses_rigged_mesh() -> void:
	var meshes: Array = []
	var wolves: Array = []
	for n in 2:
		var wolf: Enemy = load("res://scenes/enemies/ash_wolf.tscn").instantiate()
		wolves.append(wolf)
		var model := wolf.get_node("Model") as BeastModel
		model.apply_data(wolf.data)
		var skinned: Array = []
		for mesh_instance: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			if mesh_instance.skin:
				skinned.append(mesh_instance.mesh)
		meshes.append(skinned)
	assert_true(not meshes[0].is_empty() and meshes[0] == meshes[1], "el segundo lobo usa las mismas mallas con esqueleto")
	for wolf: Node in wolves:
		wolf.free()


## v1.0.1: las piezas nuevas del bosque sustituyen a otras sin gastar más.
func test_carved_rock_and_crowns_stay_cheap() -> void:
	for variant in 2:
		var rock := MeshBatcher.triangle_soup(PropFactory.boulder(variant)).size() / 3
		assert_true(rock > 20 and rock <= 60, "roca tallada: %d triángulos (la esfera eran 112)" % rock)
		var crown := MeshBatcher.triangle_soup(PropFactory.crown(variant)).size() / 3
		assert_true(crown > 60 and crown <= 200, "copa de lóbulos: %d triángulos" % crown)


## Las motas de ambiente comparten material: uno normal y otro aditivo.
func test_soft_particles_share_material() -> void:
	assert_true(ToonMaterials.soft_particle(true) == ToonMaterials.soft_particle(true), "aditivo compartido")
	assert_true(ToonMaterials.soft_particle(true) != ToonMaterials.soft_particle(false), "y distinto del normal")


## La higuera entera (dormida) cabe en un puñado de mallas.
func test_fig_tree_is_a_few_meshes() -> void:
	var fig := FigTree.new()
	fig.call(&"_build")
	var meshes := fig.find_children("*", "MeshInstance3D", true, false).size()
	assert_true(meshes <= 7, "la higuera son %d mallas" % meshes)
	fig.free()


## v1.0.1: un lote partido en celdas de pocas piezas también se funde (la Plaza eran ~46
## mallas sueltas de lo quieto), y lo que mece el viento, no.
func test_batcher_bakes_small_split_cells() -> void:
	for split: int in [0, 24]:
		var root := Node3D.new()
		var batch := MeshBatcher.new()
		batch.cell_size = 10.0
		batch.split_min = 4
		batch.bake_cell = 10.0
		batch.bake_split = split
		for i in 12:
			var at := Transform3D(Basis.IDENTITY, Vector3(5.0 + 10.0 * (i % 3), 0, 5))
			batch.add(PropFactory.box(), ToonMaterials.vertex_colored(0.25, true), at, Color.RED, false)
			batch.add(PropFactory.trunk(), ToonMaterials.vertex_colored(0.25, true), at, Color.BLUE, false)
			batch.add(PropFactory.grass_tuft(), ToonMaterials.vertex_colored_sway(ToonMaterials.Sway.GRASS, 0.0, false), at, Color.GREEN, false)
		batch.commit(root)
		var lots := root.find_children("*", "MultiMeshInstance3D", false, false).size()
		var baked := root.find_children("*", "MeshInstance3D", false, false).size()
		assert_eq(lots, 9 if split == 0 else 3, "lotes sueltos con bake_split %d" % split)
		assert_eq(baked, 0 if split == 0 else 3, "mallas fundidas con bake_split %d" % split)
		root.free()


## v1.0.1: al fundir el modelo entero, cada pieza conserva su color, su borde, su brillo, su
## emisión y si lleva contorno; lo transparente queda suelto; y los huesos siguen a su pivote.
func test_whole_model_keeps_each_piece_look() -> void:
	var model := Node3D.new()
	var meshes: Array[MeshInstance3D] = []
	var looks: Array[Material] = [ToonMaterials.toon(Color.RED, 0.3, true, Color.BLACK, 1.0, 0.5),
		ToonMaterials.toon(Color.BLUE, 0.2, false, Color.BLUE, 1.6), ToonMaterials.unshaded(Color.GREEN),
		ToonMaterials.unshaded(Color(1, 1, 1, 0.5), true)]
	for i in looks.size():
		var pivot := Node3D.new()
		pivot.position.x = i
		model.add_child(pivot)
		var part := MeshInstance3D.new()
		part.mesh = BoxMesh.new()
		part.material_override = looks[i]
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(part)
		meshes.append(part)
	var pivots := model.get_children()
	var result := ModelMerger.whole(model, meshes)
	assert_eq(result.size(), 2, "una malla, y lo transparente aparte")
	var fused: MeshInstance3D = result.filter(func(m: MeshInstance3D) -> bool: return m.name == "Whole")[0]
	var arrays := fused.mesh.surface_get_arrays(0)
	var seen := {}
	for i in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
		var light: Vector2 = arrays[Mesh.ARRAY_TEX_UV][i]
		var extra: Vector2 = arrays[Mesh.ARRAY_TEX_UV2][i]
		seen["%s %.1f %.1f %.1f %.0f" % [(arrays[Mesh.ARRAY_COLOR][i] as Color).to_html(false), light.x, light.y, extra.x, extra.y]] = true
	var keys := seen.keys()
	keys.sort()
	assert_eq(keys, ["0000ff 0.2 0.0 1.6 0", "00ff00 0.0 0.0 -1.0 0", "ff0000 0.3 0.5 0.0 1"], "lo propio de cada pieza, en su vértice")
	(pivots[1] as Node3D).rotation.x = 0.6
	model.get_node("RigDriver")._process(0.0)
	assert_true((fused.get_parent() as Skeleton3D).get_bone_pose(1).is_equal_approx((pivots[1] as Node3D).transform), "el hueso sigue a su pivote")
	model.free()


## v1.0.1: el brillo de un jefe cambia en la pelea: sus piezas conservan el material que
## mueve set_glow, y el resto del cuerpo va en una malla.
func test_bosses_keep_their_live_glow() -> void:
	for id: String in ["ash_stag", "withered_root", "sylvaryn"]:
		var node: Node3D = load("res://scenes/enemies/%s.tscn" % id).instantiate()
		var model := node.get_node("Model")
		if not model.get("_built"):
			model.call("_build")
		model.call("set_glow", 2.0)
		var bodies := 0
		var bright := 0
		for mesh: MeshInstance3D in model.call("get_meshes"):
			var material := mesh.material_override as ShaderMaterial
			bodies += int(mesh.name == "Whole")
			bright += int(material.get_shader_parameter(&"emission_energy") != null and float(material.get_shader_parameter(&"emission_energy")) > 3.0)
		assert_eq(bodies, 1, "%s: el cuerpo, en una malla" % id)
		assert_true(bright > 0, "%s: set_glow sigue llegando a sus piezas" % id)
		node.free()


## v1.0.1: el contorno de una pieza fundida por color sale hacia fuera de esa pieza.
func test_merged_outline_points_outwards() -> void:
	var root := Node3D.new()
	var meshes: Array[MeshInstance3D] = []
	for i in 2:
		var part := MeshInstance3D.new()
		part.mesh = SphereMesh.new() if i == 0 else PropFactory.blob_lite(0, 0.1)
		part.material_override = ToonMaterials.toon(Color.RED if i == 0 else Color.BLUE, 0.3, true)
		part.position.x = i * 6.0
		root.add_child(part)
		meshes.append(part)
	var fused := ModelMerger.merge(meshes, [], true)[0]
	var arrays := fused.mesh.surface_get_arrays(0)
	var outward := 0
	var total := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for i in total:
		var at: Vector3 = arrays[Mesh.ARRAY_VERTEX][i]
		var custom: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
		var direction := Vector3(custom[i * 4], custom[i * 4 + 1], custom[i * 4 + 2])
		outward += int(direction.dot((at - Vector3(6.0 if at.x > 3.0 else 0.0, 0, 0)).normalized()) > 0.6)
	assert_true(outward > total * 0.95, "%d de %d vértices" % [outward, total])
	assert_true((fused.material_override as ShaderMaterial).next_pass.get_shader_parameter(&"use_custom"), "y el contorno la lee de ahí")
	root.free()
