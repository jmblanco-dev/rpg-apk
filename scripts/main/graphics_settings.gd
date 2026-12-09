class_name GraphicsSettings
extends RefCounted
## Ajustes de rendimiento en tiempo de ejecución (no en project.godot, para que
## las actualizaciones sigan siendo un parche y no un APK nuevo).
##
## - FPS fijos a 60: muchas pantallas de móvil van a 90/120 Hz; si el juego
##   oscila entre 120 y 60 se nota como tirones aunque la media sea alta.
## - El 3D se dibuja a ~900 px de alto y se escala; la interfaz sigue a la
##   resolución nativa (en un móvil de 1440 px, ~40 % de los píxeles).

const TARGET_FPS := 60
const TARGET_3D_HEIGHT := 900.0
const MIN_SCALE := 0.6


static func apply(viewport: Viewport) -> void:
	if not OS.has_feature("mobile"):
		return
	Engine.max_fps = TARGET_FPS
	var height := float(mini(DisplayServer.screen_get_size().x, DisplayServer.screen_get_size().y))
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = scale_for(height)


## Escala 3D para una pantalla de `short_side` píxeles en su lado corto.
static func scale_for(short_side: float) -> float:
	if short_side <= 0.0:
		return 1.0
	return clampf(TARGET_3D_HEIGHT / short_side, MIN_SCALE, 1.0)
