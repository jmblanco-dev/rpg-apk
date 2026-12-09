class_name FpsCounter
extends Label
## FPS en pantalla (Ajustes → Mostrar FPS). Se actualiza dos veces por segundo.

var _elapsed: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_theme_font_override("font", UiStyle.font())
	add_theme_font_size_override("font_size", 16)
	add_theme_constant_override("outline_size", 5)
	add_theme_color_override("font_outline_color", UiStyle.INK)
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed < 0.5 and not text.is_empty():
		return
	_elapsed = 0.0
	visible = GameSettings.show_fps
	var fps := Engine.get_frames_per_second()
	text = "%d FPS" % fps
	add_theme_color_override("font_color", Color(0.5, 1.0, 0.5) if fps >= 55 else (Color(1.0, 0.85, 0.4) if fps >= 40 else Color(1.0, 0.45, 0.4)))
