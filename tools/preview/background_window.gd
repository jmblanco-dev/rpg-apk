extends RefCounted
## Herramientas con ventana, en segundo plano (v1.0). Con BRILLORIA_BACKGROUND=1 (lo pone
## `tools/godot_bg.sh`) la ventana se minimiza nada más abrirse y el árbol se dibuja a mano
## cada fotograma: Godot no dibuja una ventana minimizada, y así no tapa lo que estés
## haciendo. Capturas y medidas salen iguales. Sin la variable, o con --headless, nada.
##
##   preload("res://tools/preview/background_window.gd").apply(self)   # en _initialize()


static func apply(tree: SceneTree) -> void:
	if OS.get_environment("BRILLORIA_BACKGROUND") != "1" or DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MINIMIZED)
	tree.process_frame.connect(func() -> void:
		if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MINIMIZED:
			RenderingServer.force_draw(false, tree.root.get_process_delta_time()))
