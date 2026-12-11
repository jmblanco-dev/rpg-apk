class_name ToonMaterials
extends RefCounted
## Fábrica de materiales estilizados compartidos. Se cachean para que todas
## las piezas del mismo color usen el mismo material (menos cambios de estado
## en la GPU, importante en móvil).
##
## Estilo: sombreado "cel" suave con sombra fría (shaders/toon.gdshader) y
## contorno oscuro de grosor constante en pantalla (shaders/outline.gdshader).

const TOON_SHADER := preload("res://shaders/toon.gdshader")
const OUTLINE_SHADER := preload("res://shaders/outline.gdshader")
const OUTLINE_COLOR := Color(0.14, 0.08, 0.1)
## Grosor del contorno en píxeles (pantalla de 720 px de alto).
const CHARACTER_OUTLINE := 3.4
const PROP_OUTLINE := 2.4

static var _cache: Dictionary = {}


## Material sombreado tipo "toon" con brillo de borde.
static func toon(color: Color, rim: float = 0.3, outlined: bool = false, emission: Color = Color.BLACK, emission_energy: float = 1.0, gloss: float = 0.0) -> ShaderMaterial:
	var key := "toon|%s|%.2f|%s|%s|%.2f|%.2f" % [color.to_html(), rim, outlined, emission.to_html(), emission_energy, gloss]
	if _cache.has(key):
		return _cache[key]
	var material := ShaderMaterial.new()
	material.shader = TOON_SHADER
	material.set_shader_parameter(&"albedo", color)
	material.set_shader_parameter(&"rim", rim)
	material.set_shader_parameter(&"gloss", gloss)
	if emission != Color.BLACK:
		material.set_shader_parameter(&"emission", emission)
		material.set_shader_parameter(&"emission_energy", emission_energy)
	if outlined:
		material.next_pass = outline(CHARACTER_OUTLINE)
	_cache[key] = material
	return material


## Material toon con la paleta en textura (personajes KayKit, con esqueleto):
## el contorno se extruye por la normal.
static func toon_textured(texture: Texture2D, rim: float = 0.3, outlined: bool = true, tint: Color = Color.WHITE, dye: Color = Color(1, 1, 1, 0)) -> ShaderMaterial:
	var key := "textured|%d|%.2f|%s|%s|%s" % [texture.get_rid().get_id() if texture else 0, rim, outlined, tint.to_html(), dye.to_html()]
	if _cache.has(key):
		return _cache[key]
	var material := ShaderMaterial.new()
	material.shader = TOON_SHADER
	material.set_shader_parameter(&"albedo", tint)
	material.set_shader_parameter(&"rim", rim)
	if dye.a > 0.0:
		material.set_shader_parameter(&"dye", dye)
	if texture:
		material.set_shader_parameter(&"use_texture", true)
		material.set_shader_parameter(&"albedo_texture", texture)
	if outlined:
		material.next_pass = skinned_outline(CHARACTER_OUTLINE)
	_cache[key] = material
	return material


## Contorno para mallas no centradas en el origen (se extruye por la normal).
static func skinned_outline(width: float = CHARACTER_OUTLINE) -> ShaderMaterial:
	var key := "outline_normal|%.2f" % width
	if _cache.has(key):
		return _cache[key]
	var material := outline(width).duplicate() as ShaderMaterial
	material.set_shader_parameter(&"use_normal", true)
	_cache[key] = material
	return material


## Material cuyo color viene del vértice o de la instancia del MultiMesh.
static func vertex_colored(rim: float = 0.0, outlined: bool = false) -> ShaderMaterial:
	var key := "vertex|%.2f|%s" % [rim, outlined]
	if _cache.has(key):
		return _cache[key]
	var material := ShaderMaterial.new()
	material.shader = TOON_SHADER
	material.set_shader_parameter(&"use_vertex_color", true)
	material.set_shader_parameter(&"rim", rim)
	if outlined:
		material.next_pass = outline(PROP_OUTLINE)
	_cache[key] = material
	return material


## Sin iluminación (ojos, brillos, efectos).
static func unshaded(color: Color, transparent: bool = false, additive: bool = false) -> StandardMaterial3D:
	var key := "unshaded|%s|%s|%s" % [color.to_html(), transparent, additive]
	if _cache.has(key):
		return _cache[key]
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	if transparent or additive:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.no_depth_test = false
		material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if additive:
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_cache[key] = material
	return material


## Contorno oscuro de grosor constante en pantalla.
static func outline(width: float = CHARACTER_OUTLINE) -> ShaderMaterial:
	var key := "outline|%.2f" % width
	if _cache.has(key):
		return _cache[key]
	var material := ShaderMaterial.new()
	material.shader = OUTLINE_SHADER
	material.set_shader_parameter(&"color", OUTLINE_COLOR)
	material.set_shader_parameter(&"width", width)
	_cache[key] = material
	return material


## Sombra circular difuminada bajo personajes (sustituye a la sombra
## proyectada, que en mallas pequeñas se ve ruidosa).
static func blob_shadow() -> StandardMaterial3D:
	if _cache.has("blob_shadow"):
		return _cache["blob_shadow"]
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.1, 0.08, 0.2, 0.42))
	gradient.set_color(1, Color(0.1, 0.08, 0.2, 0.0))
	gradient.add_point(0.55, Color(0.1, 0.08, 0.2, 0.34))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 64
	texture.height = 64
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	material.albedo_texture = texture
	_cache["blob_shadow"] = material
	return material


## Crea el nodo de sombra circular (radio en metros).
static func make_blob_shadow(radius: float) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = "BlobShadow"
	var plane := PlaneMesh.new()
	plane.size = Vector2(2, 2)
	mesh.mesh = plane
	mesh.material_override = blob_shadow()
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.scale = Vector3(radius, 1, radius)
	mesh.position.y = 0.025
	return mesh


## Superposición blanca para el destello al recibir daño.
static func flash(color: Color = Color(1, 1, 1, 0.85)) -> StandardMaterial3D:
	return unshaded(color, true)
