class_name GraphicsSettings
extends RefCounted
## Ajustes de rendimiento en tiempo de ejecución (no en project.godot, para que
## las actualizaciones sigan siendo un parche y no un APK nuevo).
##
## - FPS fijos a 60: muchas pantallas de móvil van a 90/120 Hz; si el juego
##   oscila entre 120 y 60 se nota como tirones aunque la media sea alta.
## - El 3D se dibuja a ~900 px de alto y se escala; la interfaz sigue a la
##   resolución nativa (en un móvil de 1440 px, ~40 % de los píxeles).

##
## Calidad gráfica (Ajustes, v0.70.0 con tres niveles):
##
## | | Baja | Media | Alta |
## |---|---|---|---|
## | Alto del 3D | 620 px | 760 px | 900 px |
## | Sombras del sol | no | sí | sí |
## | Hierba, flores y adornos | 60 % | 80 % | 100 % |
## | Partículas de combate | 50 % | 75 % | 100 % |
## | Sombras de nubes | no | sí | sí |
## | Rayos de luz del bosque | no | no | sí |
## | Detalle del agua | no | sí | sí |
## | Versiones ligeras de los modelos (margen) | 4 px | 2 px | 1 px |
##
## La resolución y las sombras cambian al momento; la hierba y los adornos, al cambiar de
## lugar (se colocan al construirlo).

const TARGET_FPS := 60
const TARGET_3D_HEIGHT := 900.0
## Calidad baja (Ajustes): menos píxeles 3D, para móviles modestos o ahorrar batería.
const LOW_3D_HEIGHT := 620.0
const MEDIUM_3D_HEIGHT := 760.0
const MIN_SCALE := 0.6


static func apply(viewport: Viewport) -> void:
	GameSettings.ensure_loaded()
	WaterFX.apply_quality()
	# v1.0: en Baja y Media, los modelos cambian antes a sus versiones ligeras.
	viewport.mesh_lod_threshold = lod_threshold()
	if not OS.has_feature("mobile"):
		return
	Engine.max_fps = TARGET_FPS
	var height := float(mini(DisplayServer.screen_get_size().x, DisplayServer.screen_get_size().y))
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = scale_for(height, target_height())


## Lo que no depende del móvil: sombras del sol de la escena en curso.
static func apply_scene(scene: Node) -> void:
	var sun := scene.find_child("Sun", false, false) as DirectionalLight3D if scene else null
	if sun:
		sun.shadow_enabled = shadows()


static func target_height() -> float:
	match GameSettings.quality:
		GameSettings.Quality.LOW:
			return LOW_3D_HEIGHT
		GameSettings.Quality.MEDIUM:
			return MEDIUM_3D_HEIGHT
	return TARGET_3D_HEIGHT


## Margen de error (px) con el que Godot elige el nivel de detalle de cada malla.
static func lod_threshold() -> float:
	return [4.0, 2.0, 1.0][GameSettings.quality]


static func shadows() -> bool:
	return GameSettings.quality != GameSettings.Quality.LOW


## Parte de la hierba, las flores y los adornos que se colocan.
static func decor_scale() -> float:
	return [0.6, 0.8, 1.0][GameSettings.quality]


## Parte de las partículas de los efectos de combate.
static func particle_scale() -> float:
	return [0.5, 0.75, 1.0][GameSettings.quality]


static func clouds() -> bool:
	return GameSettings.quality != GameSettings.Quality.LOW


static func light_shafts() -> bool:
	return GameSettings.quality == GameSettings.Quality.HIGH


## Escala 3D para una pantalla de `short_side` píxeles en su lado corto.
static func scale_for(short_side: float, target_height: float = TARGET_3D_HEIGHT) -> float:
	if short_side <= 0.0:
		return 1.0
	var minimum := MIN_SCALE if target_height >= TARGET_3D_HEIGHT else 0.4
	return clampf(target_height / short_side, minimum, 1.0)
