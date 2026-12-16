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
