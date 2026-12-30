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


## Toon con el color en el vértice y el mismo contorno de personaje que `toon` (piezas de
## enemigo fundidas por ModelMerger con `by_color`, v0.98.0).
## v0.99.1: el contorno sigue la dirección guardada en la tangente de cada vértice (la de
## la pieza suelta: ModelMerger), así una pieza fundida o con esqueleto no lo pierde.
## `custom` (v1.0.1): la dirección va en CUSTOM0, sin el recorte que Godot hace a la tangente.
static func toon_vertex(rim: float = 0.3, outlined: bool = false, gloss: float = 0.0, custom: bool = false) -> ShaderMaterial:
	var key := "tvertex|%.2f|%s|%.2f|%s" % [rim, outlined, gloss, custom]
	if _cache.has(key):
		return _cache[key]
	var material := ShaderMaterial.new()
	material.shader = TOON_SHADER
	material.set_shader_parameter(&"use_vertex_color", true)
	material.set_shader_parameter(&"rim", rim)
	material.set_shader_parameter(&"gloss", gloss)
	if outlined:
		material.next_pass = custom_outline(CHARACTER_OUTLINE) if custom else tangent_outline(CHARACTER_OUTLINE)
	_cache[key] = material
	return material


## Contorno que se extruye por la dirección guardada en CUSTOM0 (piezas fundidas por color).
static func custom_outline(width: float = CHARACTER_OUTLINE) -> ShaderMaterial:
	var key := "outline_custom|%.2f" % width
	if not _cache.has(key):
		var material := outline(width).duplicate() as ShaderMaterial
		material.set_shader_parameter(&"use_custom", true)
		_cache[key] = material
	return _cache[key]


## Contorno que se extruye por la tangente del vértice (piezas fundidas, v0.99.1).
static func tangent_outline(width: float = CHARACTER_OUTLINE) -> ShaderMaterial:
	var key := "outline_tangent|%.2f" % width
	if _cache.has(key):
		return _cache[key]
	var material := outline(width).duplicate() as ShaderMaterial
	material.set_shader_parameter(&"use_tangent", true)
	_cache[key] = material
	return material


## Un modelo entero en una malla (ModelMerger.whole, v1.0.1): color, borde, brillo, emisión y
## contorno van en cada vértice, así que basta un material para todos los enemigos.
## `outlined = false`: para lo que no lleva contorno en ninguna pieza (se ahorra esa pasada).
static func toon_pieces(outlined: bool = true) -> ShaderMaterial:
	if not outlined:
		if not _cache.has("toon_pieces_bare"):
			var bare := ShaderMaterial.new()
			bare.shader = preload("res://shaders/toon_pieces.gdshader")
			_cache["toon_pieces_bare"] = bare
		return _cache["toon_pieces_bare"]
	if not _cache.has("toon_pieces"):
		var material := ShaderMaterial.new()
		material.shader = preload("res://shaders/toon_pieces.gdshader")
		var line := outline(CHARACTER_OUTLINE).duplicate() as ShaderMaterial
		line.set_shader_parameter(&"by_piece", true)
		material.next_pass = line
		_cache["toon_pieces"] = material
	return _cache["toon_pieces"]


## Color liso para mallas con esqueleto (pelo, cejas y barba de HairKit): contorno
## extruido por la normal, como el resto del personaje.
static func toon_skinned(color: Color, rim: float = 0.3) -> ShaderMaterial:
	var key := "toon_skinned|%s|%.2f" % [color.to_html(), rim]
	if _cache.has(key):
		return _cache[key]
	var material := ShaderMaterial.new()
	material.shader = TOON_SHADER
	material.set_shader_parameter(&"albedo", color)
	material.set_shader_parameter(&"rim", rim)
	material.next_pass = skinned_outline(CHARACTER_OUTLINE)
	_cache[key] = material
	return material


## Material toon con la paleta en textura (personajes KayKit, con esqueleto):
## el contorno se extruye por la normal.
static func toon_textured(texture: Texture2D, rim: float = 0.3, outlined: bool = true, tint: Color = Color.WHITE, dye: Color = Color(1, 1, 1, 0), trim: Color = Color(1, 1, 1, 0), trim_glow: float = 0.0, dye_ref: float = 0.0) -> ShaderMaterial:
	var key := "textured|%d|%.2f|%s|%s|%s|%s|%.2f|%.2f" % [texture.get_rid().get_id() if texture else 0, rim, outlined, tint.to_html(), dye.to_html(), trim.to_html(), trim_glow, dye_ref]
	if _cache.has(key):
		return _cache[key]
	var material := ShaderMaterial.new()
	material.shader = TOON_SHADER
	material.set_shader_parameter(&"albedo", tint)
	material.set_shader_parameter(&"rim", rim)
	if dye.a > 0.0:
		material.set_shader_parameter(&"dye", dye)
	if trim.a > 0.0 and dye.a > 0.0:
		# Ribete de las prendas de conjunto (ArmorData.trim) y su brillo (ArmorData.glow).
		material.set_shader_parameter(&"trim", trim)
		material.set_shader_parameter(&"trim_glow", trim_glow)
	if dye_ref > 0.0 and dye.a > 0.0:
		material.set_shader_parameter(&"dye_ref", dye_ref)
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
## `outline_width`: PROP_OUTLINE para decorado, CHARACTER_OUTLINE para personajes
## hechos de piezas unidas (MergedParts).
static func vertex_colored(rim: float = 0.0, outlined: bool = false, outline_width: float = PROP_OUTLINE) -> ShaderMaterial:
	var key := "vertex|%.2f|%s|%.2f" % [rim, outlined, outline_width]
	if _cache.has(key):
		return _cache[key]
	var material := ShaderMaterial.new()
	material.shader = TOON_SHADER
	material.set_shader_parameter(&"use_vertex_color", true)
	material.set_shader_parameter(&"rim", rim)
	if outlined:
		# Contorno propio (no el compartido de los objetos): se trama con la pieza.
		material.next_pass = outline(outline_width).duplicate()
		# Decorado grande (lleva contorno): se ve a través si tapa al héroe (v0.96.0).
		track_cutaway(material)
	_cache[key] = material
	return material


## Terreno con color de vértice (taludes y rampas de las lomas, v0.99.0): contorno fino
## de decorado y sin hueco para el héroe (se pisa por encima). `normal_outline`: para
## piezas fundidas que no están centradas en su origen (piedras y matas de una loma).
static func terrain(rim: float = 0.2, normal_outline: bool = false) -> ShaderMaterial:
	var key := "terrain|%.2f|%s" % [rim, normal_outline]
	if _cache.has(key):
		return _cache[key]
	var material := ShaderMaterial.new()
	material.shader = TOON_SHADER
	material.set_shader_parameter(&"use_vertex_color", true)
	material.set_shader_parameter(&"rim", rim)
	var line := outline(PROP_OUTLINE).duplicate() as ShaderMaterial
	if normal_outline:
		line.set_shader_parameter(&"use_normal", true)
	material.next_pass = line
	_cache[key] = material
	return material


## Una loma entera (talud, peldaños, piedras y matas) en una malla (v1.0.1): el contorno de
## cada pieza sale de CUSTOM0 (PropFactory.painted con `custom`), así una roca de caras planas
## lo conserva entero. Por la normal, cada arista lo abría.
static func terrain_pieces(rim: float = 0.3) -> ShaderMaterial:
	var key := "terrain_pieces|%.2f" % rim
	if not _cache.has(key):
		var material := terrain(rim, true).duplicate() as ShaderMaterial
		material.next_pass = custom_outline(PROP_OUTLINE)
		_cache[key] = material
	return _cache[key]


## Vegetación que se mece con el viento (shaders/wind.gdshaderinc): hierba y flores
## (`GRASS`) o copas de árbol y arbustos (`FOLIAGE`). Material y contorno propios,
## compartidos por todas las piezas del mismo tipo.
enum Sway { NONE, GRASS, FOLIAGE }
## [desplazamiento por metro de altura, altura del mundo desde la que empieza a moverse].
## Hierba: el pie fijo y la punta se mueve. Copas: desde media altura del tronco, así no
## se despegan de él y la punta del árbol es lo que más se mece.
const SWAY_PARAMS := {Sway.GRASS: [0.4, 0.02], Sway.FOLIAGE: [0.07, 0.7]}


## Materiales de hierba que se apartan del héroe (v0.68.0). Débiles: los que se borran
## con su escena desaparecen solos de la lista.
static var _pushed: Array[WeakRef] = []
const PUSH_RADIUS := 0.9


## Apunta un material de hierba (y su contorno, si tiene) para el empuje del héroe. Los
## constructores que duplican el material llaman a esto con su copia.
static func track_push(material: ShaderMaterial) -> void:
	var current := material
	while current:
		_pushed.append(weakref(current))
		current = current.next_pass as ShaderMaterial


## Decorado alto que se ve a través si tapa al héroe (v0.96.0). Débiles, como `_pushed`.
static var _cut: Array[WeakRef] = []
const CUTAWAY_RADIUS := 1.7


## Apunta un material (y su contorno) para verse a través alrededor del héroe. Quien
## duplique uno ya apuntado llama a esto con su copia.
static func track_cutaway(material: ShaderMaterial) -> void:
	# v1.0.1: fuera los de lugares que ya se dejaron.
	_cut = _cut.filter(func(held: WeakRef) -> bool: return held.get_ref() != null)
	var current := material
	while current:
		if not _cut.any(func(held: WeakRef) -> bool: return held.get_ref() == current):
			_cut.append(weakref(current))
		current = current.next_pass as ShaderMaterial


## Dónde está el héroe para ver a través del decorado que lo tape.
static func set_cutaway(at: Vector3) -> void:
	var value := Vector4(at.x, at.y, at.z, CUTAWAY_RADIUS)
	var index := _cut.size() - 1
	while index >= 0:
		var material := _cut[index].get_ref() as ShaderMaterial
		if material == null:
			_cut.remove_at(index)
		else:
			material.set_shader_parameter(&"cutaway", value)
		index -= 1


## Dónde está el héroe: la hierba cercana se aparta. Barato: unos pocos materiales.
static func set_push(at: Vector3) -> void:
	var value := Vector4(at.x, at.y, at.z, PUSH_RADIUS)
	var index := _pushed.size() - 1
	while index >= 0:
		var material := _pushed[index].get_ref() as ShaderMaterial
		if material == null:
			_pushed.remove_at(index)
		else:
			material.set_shader_parameter(&"push", value)
		index -= 1


static func vertex_colored_sway(sway: Sway, rim: float = 0.0, outlined: bool = false) -> ShaderMaterial:
	if sway == Sway.NONE:
		return vertex_colored(rim, outlined)
	var key := "vertex_sway|%d|%.2f|%s" % [sway, rim, outlined]
	if _cache.has(key):
		return _cache[key]
	var params: Array = SWAY_PARAMS[sway]
	var material := vertex_colored(rim, false).duplicate() as ShaderMaterial
	material.set_shader_parameter(&"sway", params[0])
	material.set_shader_parameter(&"sway_floor", params[1])
	if outlined:
		var line := outline(PROP_OUTLINE).duplicate() as ShaderMaterial
		line.set_shader_parameter(&"sway", params[0])
		line.set_shader_parameter(&"sway_floor", params[1])
		material.next_pass = line
	if sway == Sway.GRASS:
		track_push(material)
	elif outlined:
		track_cutaway(material)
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


## Mota suave que mira a la cámara (v1.0.1), para partículas de ambiente y salpicaduras:
## el color lo pone cada partícula. `additive`: luciérnagas, chispas y brasas.
static func soft_particle(additive: bool) -> StandardMaterial3D:
	var key := "soft_particle|%s" % additive
	if _cache.has(key):
		return _cache[key]
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45 if additive else 0.75), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 32
	texture.height = 32
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = texture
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


## Oclusión de contacto falsa: mancha oscura y fría, muy difuminada, en la base de
## árboles, rocas y columnas para que "asienten" en el suelo (más suave que blob_shadow).
static func ground_patch(wet: bool) -> ShaderMaterial:
	var key := "ground_patch|%s" % wet
	if not _cache.has(key):
		var material := ShaderMaterial.new()
		material.shader = preload("res://shaders/ground_patch.gdshader")
		material.set_shader_parameter(&"foam_tex", WaterFX.FOAM)
		material.set_shader_parameter(&"wet", 1.0 if wet else 0.0)
		material.set_shader_parameter(&"rim", 0.0)
		if wet:
			material.set_shader_parameter(&"inner", Color(0.17, 0.38, 0.44))
			material.set_shader_parameter(&"outer", Color(0.42, 0.36, 0.25))
		# Debajo de las sombras de contacto y del agua.
		material.render_priority = -1
		_cache[key] = material
	return _cache[key]


static func contact_shadow() -> StandardMaterial3D:
	if _cache.has("contact_shadow"):
		return _cache["contact_shadow"]
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.12, 0.1, 0.22, 0.5))
	gradient.set_color(1, Color(0.12, 0.1, 0.22, 0.0))
	gradient.add_point(0.5, Color(0.12, 0.1, 0.22, 0.32))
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
	_cache["contact_shadow"] = material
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
## Silueta del héroe cuando algo lo tapa (v1.0, hero_silhouette.gdshader): va como
## `material_overlay` de sus mallas. Una para todos.
static var _silhouette: ShaderMaterial


static func hero_silhouette() -> ShaderMaterial:
	if _silhouette == null:
		_silhouette = ShaderMaterial.new()
		_silhouette.shader = preload("res://shaders/hero_silhouette.gdshader")
		_silhouette.render_priority = 10
	return _silhouette


static func flash(color: Color = Color(1, 1, 1, 0.85)) -> StandardMaterial3D:
	return unshaded(color, true)
