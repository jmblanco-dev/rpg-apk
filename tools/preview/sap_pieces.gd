extends Node3D
## Piezas del Cántaro de savia (v0.56.0) para render_preview.gd (`node`).
##
##   PIECES=jug Godot --path . -s res://tools/preview/render_preview.gd -- node res://tools/preview/sap_pieces.gd
##
## PIECES: jug, seedbed, seedbed_grown, pit, pit_open, ledge, ledge_open, stone, stone_open,
## grate, grate_open (una por hoja; por defecto jug). Los pasos llevan su semillero a 4 m.


func _init() -> void:
	var piece := OS.get_environment("PIECES")
	piece = piece if piece else "jug"
	match piece:
		"jug":
			add_child(SapJugModel.new())
		"seedbed", "seedbed_grown":
			var bed := Seedbed.new()
			bed.setup(&"preview", piece == "seedbed_grown")
			add_child(bed)
			_hide_glints(bed)
		_:
			var kind := StringName(piece.trim_suffix("_open"))
			var seed := Vector3(-0.8, 0, 4.0 if kind != &"pit" else 5.2)
			var door := TempleDoor.new()
			door.setup(&"preview", kind, seed)
			add_child(door)
			var bed := Seedbed.new()
			bed.setup(&"preview", piece.ends_with("_open"))
			bed.position = seed
			add_child(bed)
			_hide_glints(bed)
			if piece.ends_with("_open"):
				door.ready.connect(func() -> void: door.grow(false), CONNECT_DEFERRED | CONNECT_ONE_SHOT)
			_hide_glints(door)


## La hoja encuadra MeshInstance3D: el brillo de los Interactable no cuenta.
func _hide_glints(node: Node) -> void:
	node.ready.connect(func() -> void:
		for child in node.find_children("*", "Interactable", true, false):
			(child as Node3D).visible = false, CONNECT_DEFERRED)
