extends Node3D
## Piezas de la v0.54.0 para render_preview.gd (`node`): las barreras de los atajos
## (ShortcutGate), el corro de setas de los destellos y la seta de luz.
##
##   PIECES=root Godot --path . -s res://tools/preview/render_preview.gd -- node res://tools/preview/region_extras.gd
##
## PIECES: root, root_open, log, log_open, ring, glowcap (una por hoja; por defecto root).

const MATERIAL_RIM := 0.25


func _init() -> void:
	var piece := OS.get_environment("PIECES")
	var material := ToonMaterials.vertex_colored_sway(ToonMaterials.Sway.NONE, MATERIAL_RIM, true)
	match piece if piece else "root":
		"root", "root_open":
			_gate(&"sc_root_south", material, piece == "root_open")
		"log", "log_open":
			_gate(&"sc_log", material, piece == "log_open")
		"ring":
			var ring := MeshInstance3D.new()
			var parts := []
			for k in 7:
				var angle := TAU * k / 7.0 + 0.3
				var size := 0.34 + 0.1 * (k % 3)
				parts.append([PropFactory.toadstool(ForestExtras.RING_CAP), Transform3D(Basis(Vector3.UP, angle).scaled(Vector3.ONE * size), Vector3(cos(angle), 0, sin(angle)) * 1.5), Color.WHITE])
			ring.mesh = PropFactory.painted(parts)
			ring.material_override = material
			add_child(ring)
		"glowcap":
			var cap := MeshInstance3D.new()
			cap.mesh = PropFactory.toadstool(RegionPickup.GLOWCAP_COLOR)
			cap.scale = Vector3.ONE * 0.5
			cap.material_override = ToonMaterials.vertex_colored(0.5, true)
			add_child(cap)


func _gate(id: StringName, material: Material, opened: bool) -> void:
	var gate := ShortcutGate.new()
	gate.setup(id, material)
	add_child(gate)
	var data: Dictionary = ForestLayout.SHORTCUTS[id]
	var mid: Vector2 = (data["barrier"][0] + data["barrier"][1]) * 0.5
	gate.position = -Vector3(mid.x, 0, mid.y)
	if opened:
		gate.ready.connect(func() -> void: gate.open(false), CONNECT_ONE_SHOT)
	# La hoja encuadra MeshInstance3D: el brillo del Interactable no cuenta.
	gate.ready.connect(func() -> void: gate.interactable.visible = false, CONNECT_DEFERRED | CONNECT_ONE_SHOT)
