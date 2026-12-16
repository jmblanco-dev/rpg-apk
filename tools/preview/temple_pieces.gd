extends Node3D
## Puertas del templo-mazmorra (v0.55.0, TempleDoor) para render_preview.gd (`node`).
##
##   PIECES=lock Godot --path . -s res://tools/preview/render_preview.gd -- node res://tools/preview/temple_pieces.gd
##
## PIECES: lock, boss, seal, open, bars (una por hoja; por defecto lock).


func _init() -> void:
	var piece := OS.get_environment("PIECES")
	piece = piece if piece else "lock"
	var door := TempleDoor.new()
	door.setup(&"preview", &"lock" if piece == "bars" else StringName(piece))
	add_child(door)
	# La hoja encuadra MeshInstance3D: el brillo del Interactable no cuenta.
	door.ready.connect(func() -> void:
		if door.interactable:
			door.interactable.visible = false
		if piece == "bars":
			door.set_barred(true, false), CONNECT_DEFERRED | CONNECT_ONE_SHOT)
