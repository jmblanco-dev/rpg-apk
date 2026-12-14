extends SceneTree
## Genera los PNG de icono y splash a partir del arte original de assets/branding/source/.
## Uso: godot --headless --path . -s res://tools/branding/render_icons.gd
##
## app_icon.png (1024x1024) trae el cristal sobre una baldosa redondeada con un marco
## alrededor. Android pone su propia forma al icono, así que se recorta el interior de la
## baldosa. En el icono adaptativo sólo se ve el 66 % central de la capa: el recorte se
## elige para que ese centro caiga dentro de la baldosa y el cristal quepa entero.

const SOURCE := "res://assets/branding/source/app_icon.png"
const OUT := "res://assets/branding/"
## Interior de la baldosa (sin el marco brillante) en la imagen original.
const TILE := Rect2i(196, 190, 640, 640)
## Recorte para la capa adaptativa: su 66 % central = TILE.
const ADAPTIVE := Rect2i(36, 30, 960, 960)


func _initialize() -> void:
	var source := Image.load_from_file(SOURCE)
	source.convert(Image.FORMAT_RGB8)
	_save(_crop(source, TILE, 192), "icon_192.png")
	_save(_crop(source, TILE, 512), "icon_512.png")
	# Capa de fondo con todo el arte; la de primer plano, transparente.
	_save(_crop(source, ADAPTIVE, 432), "icon_background_432.png")
	var empty := Image.create_empty(432, 432, false, Image.FORMAT_RGBA8)
	_save(empty, "icon_foreground_432.png")
	_save(_loading_first_frame(), "splash.png")
	quit()


## Splash = primer fotograma de la pantalla de carga (v0.50.3). Antes era el icono
## centrado sobre azul, y al abrir el juego se veía el icono y luego la carga. Ahora
## es la ilustración del portal en penumbra, como la pinta LoadingScreen al empezar
## (zoom de portada, velo oscuro y sombras arriba y abajo): al arrancar Godot sólo
## aparecen encima el título y la barra. 19,5:9, como los móviles a los que apunta el
## HUD; en pantallas más cuadradas Godot añade franjas de boot_splash/bg_color.
## No se toca project.godot: sólo cambia esta imagen (y, por tanto, la huella nativa:
## hace falta APK nuevo).
func _loading_first_frame() -> Image:
	var size := Vector2i(2340, 1080)
	var art := Image.load_from_file(LoadingScreen.ART.resource_path)
	art.convert(Image.FORMAT_RGBA8)
	var cover := maxf(float(size.x) / art.get_width(), float(size.y) / art.get_height())
	var drawn := Vector2i(Vector2(art.get_size()) * cover)
	art.resize(drawn.x, drawn.y, Image.INTERPOLATE_LANCZOS)
	var frame := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	frame.blit_rect(art, Rect2i((drawn - size) / 2, size), Vector2i.ZERO)
	# Los mismos velos que LoadingScreen._draw con _shown = 0.
	var veil := Color(0.08, 0.06, 0.2, 0.42)
	var top := Color(0.06, 0.05, 0.18, 0.4)
	var bottom := Color(0.04, 0.08, 0.06, 0.6)
	for y in size.y:
		var t := float(y) / size.y
		var shade := Color(0, 0, 0, 0)
		if t < 0.36:
			shade = Color(top, top.a * (1.0 - t / 0.36))
		elif t > 0.7:
			shade = Color(bottom, bottom.a * (t - 0.7) / 0.3)
		for x in size.x:
			var color := frame.get_pixel(x, y)
			color = color.lerp(Color(veil, 1.0), veil.a)
			color = color.lerp(Color(shade, 1.0), shade.a)
			frame.set_pixel(x, y, Color(color, 1.0))
	frame.convert(Image.FORMAT_RGB8)
	return frame


func _crop(source: Image, rect: Rect2i, side: int) -> Image:
	var image := source.get_region(rect)
	image.resize(side, side, Image.INTERPOLATE_LANCZOS)
	return image


func _save(image: Image, name: String) -> void:
	print(name, " ", image.save_png(OUT + name), " ", image.get_size())
