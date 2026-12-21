class_name CloudShadows
extends Node
## Sombras de nubes que cruzan el suelo despacio (v0.70.0): oscurecen un poco el suelo
## por donde pasan y avanzan con el viento.
##
## v0.97.1: antes eran un Decal de 96 × 96 m. En algunos móviles (un Galaxy S24 Ultra)
## el decal se pintaba mal: todo lo que tocaba, el héroe incluido, salía de un amarillo
## pálido con un borde recto donde acababa la caja, y si la caja cubría la pantalla, la
## pantalla entera. Ahora las pinta el sombreador del suelo (`cloud` en ground.gdshader):
## una lectura de textura por píxel de suelo, sin decals, y también con OpenGL. Ya no
## oscurecen el decorado ni a los personajes.

## El dibujo se repite cada PERIOD metros.
const PERIOD := 32.0
const TILE_PIXELS := 96
## Viento (m/s), del mismo lado que las ondas de la arena y los trazos del suelo.
const DRIFT := Vector2(0.7, 0.28)
const SHADE := Color(0.16, 0.18, 0.32)

static var _texture: Texture2D
## Materiales de suelo que reciben las nubes (débiles: se van con su escena).
static var _grounds: Array[WeakRef] = []

var strength := 0.0
var _offset := Vector2.ZERO


## `strength`: cuánto oscurece el centro de una nube (0..1).
static func create(_follow: Node3D, strength_: float) -> CloudShadows:
	var clouds := CloudShadows.new()
	clouds.name = "CloudShadows"
	clouds.strength = strength_
	return clouds


## Apunta un material de suelo (ground.gdshader) para las nubes. Sin nubes en la escena,
## su `cloud.z` se queda en 0 y no hace nada.
static func track(material: ShaderMaterial) -> void:
	material.set_shader_parameter(&"cloud_tex", cloud_texture())
	material.set_shader_parameter(&"cloud_shade", Color(SHADE.r, SHADE.g, SHADE.b))
	_grounds.append(weakref(material))


func _process(delta: float) -> void:
	_offset = Vector2(fposmod(_offset.x + DRIFT.x * delta, PERIOD), fposmod(_offset.y + DRIFT.y * delta, PERIOD))
	_apply(strength)


func _exit_tree() -> void:
	_apply(0.0)


func _apply(amount: float) -> void:
	var value := Vector4(_offset.x, _offset.y, amount, PERIOD)
	var index := _grounds.size() - 1
	while index >= 0:
		var material := _grounds[index].get_ref() as ShaderMaterial
		if material == null:
			_grounds.remove_at(index)
		else:
			material.set_shader_parameter(&"cloud", value)
		index -= 1


## Ruido sin costuras de un periodo (el suelo lo repite). El color es
## una sombra fría; el alfa, la forma de las nubes: manchas grandes de borde suave y
## huecos claros entre ellas.
static func cloud_texture() -> Texture2D:
	if _texture:
		return _texture
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.035
	noise.fractal_octaves = 3
	var tile := noise.get_seamless_image(TILE_PIXELS, TILE_PIXELS, false, false, 0.15)
	var image := Image.create(TILE_PIXELS, TILE_PIXELS, false, Image.FORMAT_RGBA8)
	for y in TILE_PIXELS:
		for x in TILE_PIXELS:
			var value := tile.get_pixel(x, y).r
			var cover := smoothstep(0.5, 0.68, value)
			image.set_pixel(x, y, Color(SHADE, cover))
	_texture = ImageTexture.create_from_image(image)
	return _texture
