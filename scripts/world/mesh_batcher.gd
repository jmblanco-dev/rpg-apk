class_name MeshBatcher
extends RefCounted
## Agrupa instancias de la misma malla+material en un MultiMeshInstance3D.
## Cientos de piezas de decorado cuestan unas pocas llamadas de dibujo.
##
## Con `cell_size` > 0 (v0.52.0) los lotes grandes (más de `split_min` piezas: hierba,
## copas, troncos…) se parten en celdas de ese lado: cada MultiMesh tiene la caja de su
## celda y la cámara deja de dibujar las que no ve (un lote para todo el mapa se dibujaba
## siempre entero). Los pequeños siguen en uno: partirlos sólo sumaba llamadas de dibujo.

var cell_size := 0.0
var split_min := 24
## Para escenarios pequeños (el templo, v0.57.1): los lotes partidos no proyectan sombra
## cada celda por su cuenta, sino un único lote «sólo sombra» con todas las piezas. La
## sombra cuesta una llamada por malla en lugar de una por celda. En el bosque no: la
## sombra dibujaría el mapa entero.
var shadow_whole := false
var _batches: Dictionary = {}


func add(mesh: Mesh, material: Material, xform: Transform3D, color: Color = Color.WHITE, cast_shadow: bool = true) -> void:
	var key := "%d|%d|%s" % [mesh.get_instance_id(), material.get_instance_id(), cast_shadow]
	if not _batches.has(key):
		_batches[key] = {"mesh": mesh, "material": material, "shadow": cast_shadow, "xforms": [], "colors": []}
	_batches[key]["xforms"].append(xform)
	_batches[key]["colors"].append(color)


func commit(parent: Node3D) -> void:
	for key: String in _batches:
		var batch: Dictionary = _batches[key]
		var xforms: Array = batch["xforms"]
		if cell_size <= 0.0 or xforms.size() <= split_min:
			_emit(parent, batch, xforms, batch["colors"])
			continue
		var cells := {}
		for i in xforms.size():
			var origin: Vector3 = (xforms[i] as Transform3D).origin
			var cell := Vector2i(floori(origin.x / cell_size), floori(origin.z / cell_size))
			if not cells.has(cell):
				cells[cell] = [[], []]
			cells[cell][0].append(xforms[i])
			cells[cell][1].append(batch["colors"][i])
		var whole_shadow: bool = shadow_whole and batch["shadow"]
		for cell: Vector2i in cells:
			_emit(parent, batch, cells[cell][0], cells[cell][1], GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if whole_shadow else -1)
		if whole_shadow:
			_emit(parent, batch, xforms, batch["colors"], GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	_batches.clear()


## `shadow`: -1 sigue al lote; si no, un `ShadowCastingSetting`.
func _emit(parent: Node3D, batch: Dictionary, xforms: Array, colors: Array, shadow: int = -1) -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	# v1.0: con niveles de detalle (MeshLod): desde la cámara del juego no se nota.
	multimesh.mesh = MeshLod.of(batch["mesh"])
	multimesh.instance_count = xforms.size()
	for i in xforms.size():
		multimesh.set_instance_transform(i, xforms[i])
		multimesh.set_instance_color(i, colors[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	instance.material_override = batch["material"]
	if shadow >= 0:
		instance.cast_shadow = shadow as GeometryInstance3D.ShadowCastingSetting
	else:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if batch["shadow"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
