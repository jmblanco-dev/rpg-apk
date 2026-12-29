extends Node3D
## Piezas del bosque de la región 1 para render_preview.gd (`node`), hechas con el mismo
## código que los trozos (ForestDecor): lo que sale en la hoja es lo que dibuja el juego.
##
##   Godot --path . -s res://tools/preview/render_preview.gd -- node res://tools/preview/forest_pieces.gd
##
## Las instancias de los lotes salen como MeshInstance3D sueltas (con su color en una copia
## del material), que es lo que encuadra y mide la hoja.
##
## Variable de entorno PIECES: lista separada por comas (por defecto, todas en fila):
## mushroom, pine, dry_pine, dead_tree, round_tree, bush, stump, boulder, rock, cliff,
## puddle, reeds, grass.

const ALL := ["mushroom", "pine", "dry_pine", "dead_tree", "round_tree", "bush", "stump", "boulder", "rock", "cliff", "puddle", "reeds", "grass"]
const SPACING := 3.4


func _init() -> void:
	var decor := ForestDecor.new()
	decor.materials = {
		&"solid": ToonMaterials.vertex_colored_sway(ToonMaterials.Sway.NONE, 0.25, true),
		&"foliage": ToonMaterials.vertex_colored_sway(ToonMaterials.Sway.FOLIAGE, 0.25, true),
		&"grass": ToonMaterials.vertex_colored_sway(ToonMaterials.Sway.GRASS, 0.0, false),
		&"flat": ToonMaterials.vertex_colored_sway(ToonMaterials.Sway.NONE, 0.0, false),
		&"contact": ToonMaterials.contact_shadow(),
		&"puddle": ToonMaterials.ground_patch(true),
	}
	decor.prepare()
	var wanted := OS.get_environment("PIECES")
	var names: Array = Array(wanted.split(",", false)) if wanted else ALL
	var ctx := {"batches": {}, "obstacles": []}
	for i in names.size():
		var at := Vector2((i - (names.size() - 1) * 0.5) * SPACING, 0.0)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5 + i
		decor.preview_piece(ctx, String(names[i]), at, rng)
	var packed := Node3D.new()
	decor.pack_into(ctx["batches"], packed)
	for node in packed.get_children():
		var batch := node as MultiMeshInstance3D
		var multimesh := batch.multimesh
		for i in multimesh.instance_count:
			var piece := MeshInstance3D.new()
			piece.mesh = multimesh.mesh
			piece.transform = multimesh.get_instance_transform(i)
			piece.cast_shadow = batch.cast_shadow
			var material := batch.material_override.duplicate() as Material
			if material is ShaderMaterial:
				(material as ShaderMaterial).set_shader_parameter(&"albedo", multimesh.get_instance_color(i))
			piece.material_override = material
			add_child(piece)
	packed.free()
