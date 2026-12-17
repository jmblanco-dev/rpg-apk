class_name CloudShadows
extends Decal
## Sombras de nubes que cruzan el suelo despacio (v0.70.0). Un solo Decal grande
## proyectado desde arriba con ruido sin costuras: oscurece un poco el suelo, el decorado
## y los personajes por donde pasa. Sigue al héroe saltando de periodo en periodo (el
## dibujo se repite cada PERIOD metros), así que las nubes no se arrastran con él: sólo
## avanzan con el viento.
##
## Coste: una lectura de textura por píxel en lo que toca. Los decals no existen en el
## renderizador de compatibilidad (móviles sin Vulkan): ahí simplemente no se ven.

## El dibujo se repite cada PERIOD metros; el decal mide 3 periodos (siempre queda al
## menos medio periodo de margen alrededor del héroe; la cámara ve unos 25 m).
const PERIOD := 32.0
const TILE_PIXELS := 96
## Viento (m/s), del mismo lado que las ondas de la arena y los trazos del suelo.
const DRIFT := Vector2(0.7, 0.28)
const SHADE := Color(0.16, 0.18, 0.32)

static var _texture: Texture2D

var follow: Node3D
var _offset := Vector2.ZERO


## `strength`: cuánto oscurece el centro de una nube (0..1).
static func create(follow_: Node3D, strength: float) -> CloudShadows:
	var clouds := CloudShadows.new()
	clouds.name = "CloudShadows"
	clouds.follow = follow_
	clouds.modulate = Color(1, 1, 1, strength)
	return clouds


func _ready() -> void:
	size = Vector3(PERIOD * 3.0, 40.0, PERIOD * 3.0)
	texture_albedo = cloud_texture()
	albedo_mix = 1.0
	normal_fade = 0.0
	upper_fade = 0.05
	lower_fade = 0.05
	# Siempre activo: lo que no se ve lo recorta la cámara.
	distance_fade_enabled = false
	_place()


func _process(delta: float) -> void:
	_offset = Vector2(fposmod(_offset.x + DRIFT.x * delta, PERIOD), fposmod(_offset.y + DRIFT.y * delta, PERIOD))
	_place()


func _place() -> void:
	if follow == null or not is_instance_valid(follow):
		return
	var at := follow.global_position
	var base := Vector2(floorf(at.x / PERIOD) * PERIOD, floorf(at.z / PERIOD) * PERIOD)
	global_position = Vector3(base.x + _offset.x, at.y, base.y + _offset.y)


## Ruido sin costuras de un periodo, repetido 3×3 (lo que mide el decal). El color es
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
	var image := Image.create(TILE_PIXELS * 3, TILE_PIXELS * 3, false, Image.FORMAT_RGBA8)
	for y in TILE_PIXELS:
		for x in TILE_PIXELS:
			var value := tile.get_pixel(x, y).r
			var cover := smoothstep(0.5, 0.68, value)
			var pixel := Color(SHADE, cover)
			for ty in 3:
				for tx in 3:
					image.set_pixel(x + tx * TILE_PIXELS, y + ty * TILE_PIXELS, pixel)
	_texture = ImageTexture.create_from_image(image)
	return _texture
