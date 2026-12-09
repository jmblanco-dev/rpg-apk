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
	# Splash: la baldosa centrada sobre el color de fondo del arte.
	var bg := source.get_pixel(TILE.position.x + 20, TILE.position.y + TILE.size.y / 2)
	print("color de fondo del splash: ", bg.to_html(false))
	var splash := Image.create_empty(1920, 1080, false, Image.FORMAT_RGB8)
	splash.fill(bg)
	var tile := _crop(source, TILE, 460)
	splash.blit_rect(tile, Rect2i(Vector2i.ZERO, tile.get_size()), Vector2i((1920 - 460) / 2, (1080 - 460) / 2))
	_save(splash, "splash.png")
	quit()


func _crop(source: Image, rect: Rect2i, side: int) -> Image:
	var image := source.get_region(rect)
	image.resize(side, side, Image.INTERPOLATE_LANCZOS)
	return image


func _save(image: Image, name: String) -> void:
	print(name, " ", image.save_png(OUT + name), " ", image.get_size())
