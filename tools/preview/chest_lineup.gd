extends Node3D
## Los cuatro cofres (ChestModel) en fila, cerrados delante y abiertos detrás, para
## render_preview: `node res://tools/preview/chest_lineup.gd`.


func _ready() -> void:
	for tier in 4:
		var closed := ChestModel.new(tier)
		closed.position = Vector3(-2.4 + tier * 1.6, 0, 0.8)
		add_child(closed)
		var opened := ChestModel.new(tier)
		opened.position = Vector3(-2.4 + tier * 1.6, 0, -1.2)
		add_child(opened)
		opened.open(false)
