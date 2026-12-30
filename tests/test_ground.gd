extends "res://tests/test_case.gd"
## Lomas, escaleras y toboganes (v0.85.0, Terrace y Ground).


func before_each() -> void:
	Ground.reset()


func _hill() -> Terrace:
	# Llano de 4×4 a 1,3 m, escalera al sur y tobogán al este.
	return Terrace.make(Rect2(0, 0, 4, 4), 1.3).add_stairs(Terrace.Side.SOUTH, 0.0, 2.0, 2.6).add_slide(Terrace.Side.EAST, 0.0, 1.6, 3.0)


func test_flat_ground_is_zero() -> void:
	Ground.reset()
	assert_eq(Ground.height_at(Vector3(5, 0, 5)), 0.0)
	assert_eq(Ground.slide_at(Vector3(5, 0, 5)), Vector3.ZERO)


func test_top_of_a_hill_is_raised() -> void:
	Ground.reset()
	Ground.add(_hill())
	assert_eq(Ground.height_at(Vector3(2, 0, 2)), 1.3, "arriba, el alto de la loma")
	assert_eq(Ground.height_at(Vector3(-1, 0, 2)), 0.0, "fuera, el suelo")


func test_stairs_rise_step_by_step() -> void:
	var hill := _hill()
	var ramp := hill.ramps[0]
	var count := hill.steps()
	assert_eq(count, 5, "1,3 m en peldaños de ~0,26")
	var last := -1.0
	var distinct := {}
	for i in 26:
		var z := 6.6 - i * 0.1
		var y := hill.height_at(Vector2(2, z))
		assert_true(y >= last - 0.0001, "nunca baja al subir (%.2f en z %.1f)" % [y, z])
		last = y
		distinct[snappedf(y, 0.01)] = true
	assert_eq(distinct.size(), count + 1, "suelo y cada peldaño, planos")
	assert_true(hill.ramp_rect(ramp).has_point(Vector2(2, 5)), "la escalera sale por el sur")


func test_slide_goes_down_and_outward() -> void:
	Ground.reset()
	Ground.add(_hill())
	var top := Ground.height_at(Vector3(4.1, 0, 2))
	var foot := Ground.height_at(Vector3(6.9, 0, 2))
	assert_true(top > 1.1 and foot < 0.2, "rampa lisa: de %.2f a %.2f" % [top, foot])
	assert_eq(Ground.slide_at(Vector3(5.5, 0, 2)), Vector3(1, 0, 0), "se baja hacia fuera")
	assert_eq(Ground.slide_at(Vector3(2, 0, 5)), Vector3.ZERO, "la escalera no empuja")
	assert_true(Ground.is_raised(Vector3(5.5, 0, 2)) and not Ground.is_raised(Vector3(9, 0, 9)))


## v0.97.1: las nubes las pinta el suelo, no un Decal (en algunos móviles el decal salía
## amarillo pálido sobre todo lo que tocaba, el héroe incluido).
func test_clouds_are_painted_by_the_ground_not_a_decal() -> void:
	var clouds := CloudShadows.create(null, 0.4)
	assert_false((clouds as Object) is Decal, "sin decal")
	var ground := ShaderMaterial.new()
	ground.shader = preload("res://shaders/ground.gdshader")
	CloudShadows.track(ground)
	clouds._apply(0.4)
	var value: Vector4 = ground.get_shader_parameter(&"cloud")
	assert_true(is_equal_approx(value.z, 0.4), "el suelo recibe la fuerza de las nubes")
	assert_eq(value.w, CloudShadows.PERIOD, "y el tamaño del dibujo")
	assert_true(ground.get_shader_parameter(&"cloud_tex") != null, "con su textura")
	clouds._apply(0.0)
	assert_eq((ground.get_shader_parameter(&"cloud") as Vector4).z, 0.0, "sin nubes en la escena, nada")
	clouds.free()


func test_slides_are_shorter_than_their_stairs_and_sit_against_rock() -> void:
	# v0.99.0: el tobogán se baja de un resbalón (más corto y empinado que la escalera) y
	# las lomas están apoyadas en algo: la cornisa en la pared de la cueva, el rellano del
	# bosque en el escarpe.
	var ledge := CaveBuilder.ledge()
	var scarp: Terrace = ForestLayout.hills()[0]
	for hill: Terrace in [ledge, scarp]:
		var stairs_run := 0.0
		var slide_run := 0.0
		for ramp in hill.ramps:
			if ramp["slide"]:
				slide_run = ramp["run"]
			else:
				stairs_run = ramp["run"]
		assert_true(slide_run > 0.0 and slide_run < stairs_run, "tobogán %.1f < escalera %.1f" % [slide_run, stairs_run])
	assert_true(ledge.rect.end.y >= RegionOne.CAVE_HALF - 0.5, "la cornisa llega a la pared de +Z")
	var chest: Vector3 = RegionOne.CHESTS[&"c_cave"][2]
	assert_true(ledge.rect.has_point(Vector2(chest.x, chest.z)), "el cofre de la cueva, arriba")
	chest = RegionOne.CHESTS[&"c_scarp"][2]
	assert_true(scarp.rect.has_point(Vector2(chest.x, chest.z)), "el cofre del escarpe, arriba")


func test_natural_terrace_is_a_mound_not_a_box() -> void:
	var holder := Node3D.new()
	var node := TerraceBuilder.build(holder, _hill(), TerraceBuilder.EARTH)
	var mound := node.get_node_or_null("Mound") as MeshInstance3D
	assert_true(mound != null, "un montículo de una pieza")
	var box := mound.get_aabb()
	# El talud sale más allá del llano (no es un bloque de paredes rectas).
	assert_true(box.size.x > 4.0 + 0.6 and box.size.z > 4.0 + 0.6, "el talud ensancha la base (%s)" % box.size)
	# v1.0.1: talud, peldaños y piedras, en una malla con contorno por pieza; las muchas
	# plantas de una loma de tierra, aparte y sin él; la sombra, en la suya.
	assert_eq(node.find_children("*", "MeshInstance3D", true, false).size(), 3, "la loma, sus plantas y su sombra")
	assert_eq(mound.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	assert_true(mound.mesh.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0] != null, "cada pieza guarda la dirección de su contorno")
	assert_true(node.get_node_or_null("Plants") != null, "hierba y flores")
	holder.free()
	Ground.reset()


## v1.0: un hueco en el borde (para un puente) no baja ni sube: sin rampa ni pared.
func test_an_opening_is_a_gap_in_the_edge_without_a_ramp() -> void:
	Ground.reset()
	var hill := Terrace.make(Rect2(0, 0, 4, 4), 2.0).add_opening(Terrace.Side.EAST, 0.0, 1.4)
	Ground.add(hill)
	assert_eq(Ground.height_at(Vector3(4.6, 0, 2)), 0.0, "fuera del hueco no hay escalón")
	assert_false(hill.covers(Vector2(4.6, 2), 0.0), "el hueco no ocupa suelo")
	var holder := Node3D.new()
	TerraceBuilder._build_colliders(holder, hill)
	var east_walls := 0
	for body in holder.get_children():
		for shape in body.get_children():
			var at: Vector3 = (shape as CollisionShape3D).position
			if at.x > 4.0 and absf(at.z - 2.0) < 0.6:
				east_walls += 1
	assert_eq(east_walls, 0, "en el hueco no hay pared")
	holder.free()
	Ground.reset()


## v1.0: lo alto de la cascada y la Peña del Alba están a la misma altura; el tronco
## caído las une y sólo entonces se anda de una a otra por arriba.
func test_falls_top_and_dawn_rock_are_joined_by_the_fallen_tree() -> void:
	Ground.reset()
	var top := ForestLayout.falls_top()
	var rock := ForestLayout.dawn_rock()
	Ground.add(top)
	Ground.add(rock)
	var h := ForestLayout.FALLS_TOP_HEIGHT
	assert_eq(top.height, rock.height, "a la misma altura")
	var stairs: Dictionary = top.ramps[0]
	assert_false(stairs["slide"], "lo alto se sube por una escalera")
	var middle := Vector3((top.rect.end.x + rock.rect.position.x) * 0.5, 0, ForestLayout.DAWN_BRIDGE_Z)
	assert_eq(Ground.height_at(middle), 0.0, "sin el árbol, el barranco está abajo")
	Ground.add(ForestLayout.dawn_bridge())
	for t in 11:
		var x := lerpf(top.rect.end.x - 0.5, rock.rect.position.x + 0.5, t / 10.0)
		assert_eq(Ground.height_at(Vector3(x, 0, ForestLayout.DAWN_BRIDGE_Z)), h, "por el tronco se anda arriba (x %.1f)" % x)
	var chest: Vector3 = RegionOne.CHESTS[&"e_falls_top"][2]
	assert_true(rock.rect.has_point(Vector2(chest.x, chest.z)), "el cofre épico, en la Peña")
	chest = RegionOne.CHESTS[&"r_millers_view"][2]
	assert_true(top.rect.has_point(Vector2(chest.x, chest.z)), "el del mirador, en lo alto")
	var bed: Vector3 = SapSpots.SPOTS[&"sd_falls"]["bed"]
	assert_true(top.rect.has_point(Vector2(bed.x, bed.z)) and is_equal_approx(bed.y, h), "el semillero está arriba")
	Ground.reset()


## v1.0: cada mirador con loma se ve desde arriba: el punto está en lo alto, y al pie de la
## loma todavía no cuenta.
func test_lookouts_sit_on_hills() -> void:
	Ground.reset()
	for hill in ForestLayout.hills():
		Ground.add(hill)
	for id: StringName in ForestLayout.LOOKOUT_HILLS:
		var at: Vector3 = SideQuests.LOOKOUTS[id][1]
		assert_eq(Ground.height_at(at), 1.3, "%s: el mirador está en lo alto" % id)
		assert_eq(Ground.height_at(RegionOne.CHESTS[SideQuests.lookout_chest(id)][2]), 1.3, "%s: su cofre, también" % id)
		var foot := at + Vector3(2.8, 0, 2.8)
		assert_true(Vector2(foot.x - at.x, foot.z - at.z).length() > SideQuests.LOOKOUT_RADIUS, "%s: desde el pie no cuenta" % id)
	Ground.reset()


## v1.0.1: la cornisa de la Cresta. Se sube por el sur y se baja por el este, lejos una rampa
## de la otra; arriba, el mirador y su cofre; ni camino ni campamento debajo.
func test_crest_shelf() -> void:
	Ground.reset()
	var crest := ForestLayout.crest()
	Ground.add(crest)
	var lookout: Vector3 = SideQuests.LOOKOUTS[&"ridge"][1]
	var chest: Vector3 = RegionOne.CHESTS[&"c_look_ridge"][2]
	assert_eq(Ground.height_at(lookout), ForestLayout.CREST_HEIGHT, "el mirador, arriba")
	assert_eq(Ground.height_at(chest), ForestLayout.CREST_HEIGHT, "su cofre, arriba")
	var stairs := crest.ramp_rect(crest.ramps[0]).get_center()
	var slide := crest.ramp_rect(crest.ramps[1]).get_center()
	assert_true(stairs.distance_to(slide) > 10.0, "escalera y pendiente, separadas (%.1f m)" % stairs.distance_to(slide))
	assert_true(crest.ramps[0]["side"] != crest.ramps[1]["side"], "en caras distintas")
	for path: Array in ForestLayout.PATHS:
		for i in path.size() - 1:
			for k in 21:
				assert_false(crest.rect.has_point((path[i] as Vector2).lerp(path[i + 1], k / 20.0)), "ningún camino pasa por debajo")
	for camp: Dictionary in RegionOne.camps_for(RegionOne.FOREST, 0):
		assert_false(crest.covers(Vector2(camp["at"].x, camp["at"].z), 2.0), "el combate, abajo")
	Ground.reset()


## v1.0: en muchas GPU de móvil pow() con base negativa, atan(0, 0) y normalize() de un
## vector nulo dan NaN, y el resplandor (glow) extiende ese píxel en franjas de luz amarilla
## o blanca por media pantalla. Ningún sombreador puede usar pow sin acotar la base.
func test_shaders_avoid_nan_math() -> void:
	var sources := {}
	for file: String in DirAccess.get_files_at("res://shaders"):
		if file.ends_with(".gdshader") or file.ends_with(".gdshaderinc"):
			sources[file] = FileAccess.get_file_as_string("res://shaders/" + file)
	sources["light_shafts.gd"] = FileAccess.get_file_as_string("res://scripts/world/light_shafts.gd")
	var safe := RegEx.create_from_string("pow\\((max\\(|abs\\(|clamp\\(|1\\.0 - clamp\\()")
	var any := RegEx.create_from_string("pow\\(")
	for file: String in sources:
		var code: String = sources[file]
		for line: String in code.split("\n"):
			if line.strip_edges().begins_with("//") or line.strip_edges().begins_with("#"):
				continue
			assert_eq(any.search_all(line).size(), safe.search_all(line).size(), "%s: pow con base sin acotar: %s" % [file, line.strip_edges()])
			if line.contains("atan("):
				assert_true(line.contains("+ 0.00001") or line.contains("STROKE_WIND"), "%s: atan puede recibir (0, 0): %s" % [file, line.strip_edges()])


## v1.0: el suelo del bosque usa dos triángulos donde un bloque no cambia por dentro y
## guarda la rejilla fina en el borde de los caminos.
func test_forest_ground_blocks_keep_detail_only_at_edges() -> void:
	var row := ForestDecor.GROUND_BLOCK + 1
	var flat := PackedColorArray()
	var edge := PackedColorArray()
	var heights := PackedFloat32Array()
	for iz in row:
		for ix in row:
			flat.append(Color(0.0, 0.5, 0.3, 0.0))
			# Un camino que entra por la mitad del bloque (borde en 0,42–0,56).
			edge.append(Color(1.0 if ix >= 2 else 0.0, 0.5, 0.3, 0.0))
			heights.append(0.0)
	assert_true(ForestDecor._block_is_smooth(flat, heights, row, 0, 0, ForestDecor.GROUND_BLOCK), "un bloque liso va con dos triángulos")
	assert_false(ForestDecor._block_is_smooth(edge, heights, row, 0, 0, ForestDecor.GROUND_BLOCK), "el borde de un camino guarda el detalle")
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in row:
		for ix in row:
			tool.add_vertex(Vector3(ix, 0, iz))
	ForestDecor._ground_block(tool, flat, heights, row, 0, 0, ForestDecor.GROUND_BLOCK)
	assert_eq(tool.commit().surface_get_arrays(0)[Mesh.ARRAY_INDEX].size(), 6, "un bloque liso son 2 triángulos (antes 32)")


## v1.0.1: el llano de una loma lleva el suelo del lugar, a ras y sin salirse del borde.
func test_hill_top_wears_the_ground_material() -> void:
	var holder := Node3D.new()
	var material := ShaderMaterial.new()
	var hill := _hill()
	var node := TerraceBuilder.build(holder, hill, TerraceBuilder.EARTH, 0, material)
	var turf := node.get_node_or_null("Turf") as MeshInstance3D
	assert_true(turf != null and turf.material_override == material, "la hierba de arriba es la del suelo")
	if turf:
		var box := turf.get_aabb()
		assert_true(turf.position.y + box.end.y < hill.height + 0.06, "a ras del llano")
		assert_true(box.size.x < hill.rect.size.x + 1.2, "no sobresale del borde")
	assert_true(TerraceBuilder.build(holder, hill, TerraceBuilder.EARTH).get_node_or_null("Turf") == null, "sin material, como antes (cueva)")
	holder.free()
	Ground.reset()


## v1.0.1: una parte de `painted` puede ir sin contorno dentro de una malla que lo lleva.
func test_painted_part_can_skip_the_outline() -> void:
	var mesh := PropFactory.painted([
		[PropFactory.box(), Transform3D.IDENTITY, Color.WHITE],
		[PropFactory.box(), Transform3D(Basis.IDENTITY, Vector3(3, 0, 0)), Color.WHITE, false],
	], false, true)
	var arrays := mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var directions: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
	for i in vertices.size():
		var direction := Vector3(directions[i * 4], directions[i * 4 + 1], directions[i * 4 + 2])
		if vertices[i].x > 1.5:
			assert_true(direction.is_zero_approx(), "la segunda, sin contorno")
		else:
			assert_true(direction.dot(vertices[i]) > 0.0, "la primera, hacia fuera")
