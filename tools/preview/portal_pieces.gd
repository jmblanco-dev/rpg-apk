extends Node3D
## Arco de viaje (PortalArch) para render_preview.gd (`node`).
##
##   PIECES=lit tools/godot_bg.sh --path . -s res://tools/preview/render_preview.gd -- node res://tools/preview/portal_pieces.gd
##
## PIECES: lit (encendido, dorado; por defecto), forest (encendido, verde del bosque), off.


func _init() -> void:
	var piece := OS.get_environment("PIECES")
	var arch := PortalArch.new()
	add_child(arch)
	arch.setup("Portal", Color(0.45, 0.9, 0.5) if piece == "forest" else Color(1.0, 0.86, 0.5))
	arch.interactable.visible = false
	if piece != "off":
		arch.light(false)
