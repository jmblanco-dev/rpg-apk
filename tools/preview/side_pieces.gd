extends Node3D
## Piezas de las secundarias de la v0.60.0 (SideProps) para render_preview.gd (`node`):
##
##   PIECES=lookout Godot --path . -s res://tools/preview/render_preview.gd -- node res://tools/preview/side_pieces.gd
##
## PIECES: canal_gate (compuerta con su palanca), lookout (mirador de Sefi), dusk (el círculo de la Penumbra:
## suelo, piedras con runas, la piedra de la Prueba y la entrada; sin las raíces del anillo,
## que pone el decorado).


func _init() -> void:
	var piece := OS.get_environment("PIECES")
	piece = piece if piece else "lookout"
	var forest := ForestBuilder.new()
	# Sin build(): sólo la pieza. Su colisión necesita el cuerpo del escenario.
	forest._body = StaticBody3D.new()
	forest.add_child(forest._body)
	var built := SideProps.Built.new()
	var at := Vector3.ZERO
	match piece:
		"canal_gate":
			SideProps._canal_gate(forest, built, 1)
			at = SideQuests.CANAL_GATES[1]
		"lookout":
			SideProps._lookout(forest, built, &"withered")
			at = SideQuests.LOOKOUTS[&"withered"][1]
		"dusk":
			SideProps._dusk_circle(forest, built)
			at = SideQuests.DUSK_CENTER
	forest._batch.commit(forest)
	if OS.get_environment("NO_OUTLINE") == "1":
		for child in forest.get_children():
			if child is MultiMeshInstance3D:
				var material := (child.material_override as ShaderMaterial).duplicate() as ShaderMaterial
				material.next_pass = null
				child.material_override = material
	if OS.get_environment("NO_PENUMBRA") == "1":
		for child in forest.get_children():
			if child is MultiMeshInstance3D:
				var material := (child.material_override as ShaderMaterial).duplicate() as ShaderMaterial
				material.set_shader_parameter(&"penumbra", 0.0)
				child.material_override = material
	# Lo que va al lote del bosque (MultiMesh: render_preview no lo cuenta).
	var tris := 0
	var lots := 0
	for child in forest.get_children():
		var multi := child as MultiMeshInstance3D
		if multi == null:
			continue
		lots += 1
		var mesh := multi.multimesh.mesh
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var count := indices.size() if indices.size() > 0 else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			tris += count / 3 * multi.multimesh.instance_count
	print("    lote del bosque: triángulos %d · multimallas %d" % [tris, lots])
	var host := Node3D.new()
	host.position = -at
	add_child(host)
	for child in forest.get_children():
		if child is Interactable or child is Light3D or child == forest._body:
			continue
		forest.remove_child(child)
		host.add_child(child)
	forest.free()
