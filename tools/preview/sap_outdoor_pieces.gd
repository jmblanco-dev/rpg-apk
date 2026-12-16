extends Node3D
## Pasos del Cántaro de savia fuera del templo (v0.59.0, SapSpots) para render_preview.gd
## (`node`), cerrados o con la raíz ya crecida:
##
##   PIECES=river_open Godot --path . -s res://tools/preview/render_preview.gd -- node res://tools/preview/sap_outdoor_pieces.gd
##
## PIECES: river, stone, ledge, shaft (cerrados) y *_open (crecidos); heart (el corazón de
## raíz de las Raíces hondas).


func _init() -> void:
	var piece := OS.get_environment("PIECES")
	piece = piece if piece else "river_open"
	if piece == "heart":
		_heart()
		return
	var kind := StringName(piece.trim_suffix("_open"))
	var door := TempleDoor.new()
	# El semillero, a 3,4 m del paso (como en el bosque).
	door.setup(&"preview", kind, Vector3(0, 0, 3.4), true)
	add_child(door)
	var bed := Seedbed.new()
	bed.setup(&"preview", piece.ends_with("_open"))
	bed.position = Vector3(0, 0, 3.4)
	add_child(bed)
	if piece.ends_with("_open"):
		door.ready.connect(func() -> void: door.open(false))


## El corazón de raíz: lo construye el CaveBuilder en su lote (sin el piso entero).
func _heart() -> void:
	var builder := CaveBuilder.new()
	builder._body = StaticBody3D.new()
	builder.add_child(builder._body)
	builder._build_root_heart()
	builder._batch.commit(builder)
	var host := Node3D.new()
	host.position = -RegionOne.ROOT_HEART
	add_child(host)
	for child in builder.get_children():
		if child == builder._body:
			continue
		builder.remove_child(child)
		host.add_child(child)
	builder.free()
