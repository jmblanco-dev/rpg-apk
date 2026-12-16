extends Node3D
## Piezas de los puzzles encadenados del templo (v0.57.0) para render_preview.gd (`node`).
##
##   PIECES=crank Godot --path . -s res://tools/preview/render_preview.gd -- node res://tools/preview/chain_pieces.gd
##
## PIECES: crank (manivela del tragaluz), drain, drain_open (sumidero), pool (poza de savia).


func _init() -> void:
	var piece := OS.get_environment("PIECES")
	piece = piece if piece else "crank"
	var builder := TempleBuilder.new()
	# Sin build(): sólo la pieza. Su colisión necesita el cuerpo del escenario.
	builder._body = StaticBody3D.new()
	builder.add_child(builder._body)
	var at := Vector3.ZERO
	match piece:
		"crank":
			builder._build_crank()
			at = RegionOne.SKYLIGHT_CRANK
		"drain", "drain_open":
			builder._build_drain()
			at = RegionOne.DRAIN
			if piece == "drain_open":
				builder.set_drained(true)
		"pool":
			builder._build_pool()
			at = RegionOne.SAP_POOL
	# Fuera del árbol: así TempleBuilder no hace build() (el piso entero). Se pasan sus
	# piezas a un nodo propio, sin interactuables ni luces.
	var host := Node3D.new()
	host.position = -at
	add_child(host)
	for child in builder.get_children():
		if child is Interactable or child is Light3D or child == builder._body:
			continue
		builder.remove_child(child)
		host.add_child(child)
	builder.free()
