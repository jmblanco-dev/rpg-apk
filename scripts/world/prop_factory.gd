class_name PropFactory
extends RefCounted
## Mallas redondeadas para el decorado, generadas a partir de primitivas de
## Godot (estilo "cartoon": volúmenes blandos, sombreado suave, contorno).
## Sólo los cristales siguen facetados. Se cachean: cada malla se crea una vez.
## Sustituibles por modelos .glb CC0 sin cambiar ArenaBuilder (ver docs/ASSETS.md).

static var _cache: Dictionary = {}


## Convierte una primitiva en una malla de caras planas (look low-poly) y,
## opcionalmente, desplaza sus vértices para que parezca irregular.
static func faceted(source: PrimitiveMesh, jitter: float = 0.0, jitter_seed: int = 0) -> ArrayMesh:
	var arrays := source.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var displaced := PackedVector3Array()
	displaced.resize(vertices.size())
	var bounds := AABB(vertices[0], Vector3.ZERO)
	for i in vertices.size():
		var vertex := vertices[i]
		bounds = bounds.expand(vertex)
		if jitter > 0.0:
			# Semilla por posición: vértices duplicados se desplazan igual (sin grietas).
			var key := Vector3i(roundi(vertex.x * 1000.0), roundi(vertex.y * 1000.0), roundi(vertex.z * 1000.0))
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(key) ^ jitter_seed
			vertex += Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * jitter
		displaced[i] = vertex
	var center := bounds.get_center()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in range(0, indices.size(), 3):
		var a := displaced[indices[t]]
		var b := displaced[indices[t + 1]]
		var c := displaced[indices[t + 2]]
		var normal := (b - a).cross(c - a)
		if normal.length_squared() < 1e-10:
			continue
		normal = normal.normalized()
		if normal.dot((a + b + c) / 3.0 - center) < 0.0:
			normal = -normal
		for vertex in [a, b, c]:
			tool.set_normal(normal)
			tool.add_vertex(vertex)
	return tool.commit()


## Desplaza los vértices de una primitiva para que parezca irregular pero
## conserva sus normales suaves (aspecto blando, sin facetas).
static func smooth(source: PrimitiveMesh, jitter: float = 0.0, jitter_seed: int = 0) -> ArrayMesh:
	var arrays := source.get_mesh_arrays()
	if jitter > 0.0:
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in vertices.size():
			var vertex := vertices[i]
			# Semilla por posición: vértices duplicados se desplazan igual (sin grietas).
			var key := Vector3i(roundi(vertex.x * 1000.0), roundi(vertex.y * 1000.0), roundi(vertex.z * 1000.0))
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(key) ^ jitter_seed
			vertices[i] = vertex * (1.0 + rng.randf_range(-1.0, 1.0) * jitter)
		arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = faces(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_INDEX])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Los índices sin los triángulos de área nula (v1.0.1). Las esferas de Godot traen uno por
## lado en cada polo, y los conos en la punta: no se ven, pero el móvil los procesa. En una
## copa eran 60 de 198.
static func faces(vertices: PackedVector3Array, indices: PackedInt32Array) -> PackedInt32Array:
	var kept := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		var a := vertices[indices[i]]
		if (vertices[indices[i + 1]] - a).cross(vertices[indices[i + 2]] - a).length() > 1e-7:
			kept.append_array([indices[i], indices[i + 1], indices[i + 2]])
	return kept


## Une varias mallas (con su transformación) en una sola.
static func merge(parts: Array) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part: Array in parts:
		tool.append_from(part[0], 0, part[1])
	return tool.commit()


static func _cached(key: String, builder: Callable) -> Mesh:
	if not _cache.has(key):
		_cache[key] = builder.call()
	return _cache[key]


static func cone(radial_segments: int = 14) -> Mesh:
	return _cached("cone%d" % radial_segments, func() -> Mesh:
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.0
		mesh.bottom_radius = 1.0
		mesh.height = 1.0
		mesh.radial_segments = radial_segments
		mesh.rings = 3
		return smooth(mesh, 0.03, radial_segments))


static func trunk() -> Mesh:
	return _cached("trunk", func() -> Mesh:
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.6
		mesh.bottom_radius = 1.0
		mesh.height = 1.0
		mesh.radial_segments = 10
		mesh.rings = 1
		return smooth(mesh))


## Esfera blanda e irregular: copas de árbol, arbustos, rocas.
static func blob(variant: int = 0, roughness: float = 0.12) -> Mesh:
	return _cached("blob%d_%.2f" % [variant, roughness], func() -> Mesh:
		var mesh := SphereMesh.new()
		mesh.radius = 1.0
		mesh.height = 2.0
		mesh.radial_segments = 18
		mesh.rings = 10
		return smooth(mesh, roughness * 0.4, 1000 + variant))


## Como `blob` pero más ligera (v0.68.1), para el decorado de los mapas: matas, rocas,
## montículos. Desde la cámara alta no se distingue y cuesta menos de un tercio (unos 110
## triángulos en vez de 396; los que llevan contorno se dibujan dos veces). Los modelos de
## personajes siguen con `blob`.
static func blob_lite(variant: int = 0, roughness: float = 0.12) -> Mesh:
	return _cached("blob_lite%d_%.2f" % [variant, roughness], func() -> Mesh:
		var mesh := SphereMesh.new()
		mesh.radius = 1.0
		mesh.height = 2.0
		# Desde la cámara alta el contorno lo dan los lados, no los anillos: 14 lados
		# mantienen redondas las rocas grandes; con 3 anillos basta para el sombreado toon.
		mesh.radial_segments = 14
		mesh.rings = 3
		return smooth(mesh, roughness * 0.4, 1000 + variant))


## Término medio (v0.75.0), para los vecinos del bosque: 14 lados y 6 anillos (unos 170
## triángulos). Cuerpos y cabezas redondos de lado y de frente sin el coste de `blob`.
static func blob_mid(variant: int = 0, roughness: float = 0.12) -> Mesh:
	return _cached("blob_mid%d_%.2f" % [variant, roughness], func() -> Mesh:
		var mesh := SphereMesh.new()
		mesh.radius = 1.0
		mesh.height = 2.0
		mesh.radial_segments = 14
		mesh.rings = 6
		return smooth(mesh, roughness * 0.4, 1000 + variant))


## Montículo grande y achatado (v0.68.1): los 18 lados de `blob` (el contorno, lo que se
## ve desde arriba, sale igual de redondo) con 4 anillos: unos 180 triángulos en vez de 396.
static func mound(variant: int = 0, roughness: float = 0.12) -> Mesh:
	return _cached("mound%d_%.2f" % [variant, roughness], func() -> Mesh:
		var mesh := SphereMesh.new()
		mesh.radius = 1.0
		mesh.height = 2.0
		mesh.radial_segments = 18
		mesh.rings = 4
		return smooth(mesh, roughness * 0.4, 1000 + variant))


## Piedrecita suelta (v0.68.1): 80 triángulos. Para lo que mide menos de medio metro
## y no lleva contorno (antes era un `blob` de 396).
static func pebble(variant: int = 0) -> Mesh:
	return _cached("pebble%d" % variant, func() -> Mesh:
		var mesh := SphereMesh.new()
		mesh.radius = 1.0
		mesh.height = 2.0
		mesh.radial_segments = 8
		mesh.rings = 4
		return smooth(mesh, 0.09, 1000 + variant))


static func prism_column(variant: int = 0) -> Mesh:
	return _cached("column%d" % variant, func() -> Mesh:
		var mesh := CylinderMesh.new()
		mesh.top_radius = 1.0
		mesh.bottom_radius = 1.0
		mesh.height = 1.0
		mesh.radial_segments = 14
		mesh.rings = 3
		return smooth(mesh, 0.04, 2000 + variant))


static func flagstone() -> Mesh:
	return _cached("flagstone", func() -> Mesh:
		var mesh := CylinderMesh.new()
		mesh.top_radius = 1.0
		mesh.bottom_radius = 1.0
		mesh.height = 1.0
		mesh.radial_segments = 16
		mesh.rings = 1
		return smooth(mesh, 0.05, 77))


static func crystal() -> Mesh:
	return _cached("crystal", func() -> Mesh:
		var mesh := SphereMesh.new()
		mesh.radius = 1.0
		mesh.height = 2.0
		mesh.radial_segments = 6
		mesh.rings = 2
		return faceted(mesh))


## Prisma triangular (v0.85.0): el frontón de un tejado a dos aguas. Ancho 1 en X, alto 1
## (la cumbrera arriba, en x = 0), fondo 1 en Z; la base en y = 0. Caras planas.
static func gable() -> Mesh:
	return _cached("gable", func() -> Mesh:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var l := Vector3(-0.5, 0, 0)
		var r := Vector3(0.5, 0, 0)
		var t := Vector3(0, 1, 0)
		var front := Vector3(0, 0, 0.5)
		var back := Vector3(0, 0, -0.5)
		var faces := [
			[l + front, r + front, t + front], [r + back, l + back, t + back],
			[l + back, l + front, t + front], [l + back, t + front, t + back],
			[r + front, r + back, t + back], [r + front, t + back, t + front],
			[l + back, r + back, r + front], [l + back, r + front, l + front],
		]
		# Las caras están en sentido antihorario vistas desde fuera; Godot pinta las horarias.
		for face: Array in faces:
			var normal: Vector3 = ((face[1] as Vector3) - (face[0] as Vector3)).cross((face[2] as Vector3) - (face[0] as Vector3)).normalized()
			for v: Vector3 in [face[0], face[2], face[1]]:
				tool.set_normal(normal)
				tool.add_vertex(v)
		return tool.commit())


static func box() -> Mesh:
	return _cached("box", func() -> Mesh:
		var mesh := BoxMesh.new()
		mesh.size = Vector3.ONE
		return mesh)


static var _meadow_noise: FastNoiseLite


## Cuánta hierba crece en un punto del mundo (v0.68.0): de 0,12 (calvas) a 1 (prado
## espeso). Los constructores intentan más matas y se quedan con esta proporción: la
## hierba sale en manchas y no repartida por igual. Igual en todos los mapas.
static func meadow(x: float, z: float) -> float:
	if _meadow_noise == null:
		_meadow_noise = FastNoiseLite.new()
		_meadow_noise.seed = 3
		_meadow_noise.frequency = 0.075
		_meadow_noise.fractal_octaves = 2
	var n := _meadow_noise.get_noise_2d(x, z) * 0.5 + 0.5
	return lerpf(0.12, 1.0, smoothstep(0.32, 0.68, n))


## Mata de hierba (v0.68.0): seis hojas planas y afiladas de alturas distintas, abiertas
## hacia fuera, con el pie oscuro y la punta clara (color de vértice: la instancia pone el
## tono). Normales hacia arriba: se ilumina como el suelo y no parpadea al girar. Cada hoja
## lleva sus dos caras (el material recorta las traseras). 36 triángulos.
static func grass_tuft() -> Mesh:
	return _cached("grass", func() -> Mesh:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		const BLADES := 6
		for i in BLADES:
			var angle := TAU * i / BLADES + rng.randf_range(-0.35, 0.35)
			var out := Vector3(cos(angle), 0, sin(angle))
			var side := out.cross(Vector3.UP)
			var height := rng.randf_range(0.24, 0.44) * (1.15 if i % 3 == 0 else 1.0)
			var width := rng.randf_range(0.035, 0.05)
			var root := out * rng.randf_range(0.0, 0.07)
			var lean := out * height * rng.randf_range(0.25, 0.5)
			var base_l := root - side * width
			var base_r := root + side * width
			var mid := root + Vector3(0, height * 0.55, 0) + lean * 0.35
			var mid_l := mid - side * width * 0.65
			var mid_r := mid + side * width * 0.65
			var tip := root + Vector3(0, height, 0) + lean
			var dark := Color(0.58, 0.58, 0.58)
			var middle := Color(0.82, 0.82, 0.82)
			var light := Color(1.0, 1.0, 1.0)
			var triangles := [
				[base_l, dark, base_r, dark, mid_r, middle],
				[base_l, dark, mid_r, middle, mid_l, middle],
				[mid_l, middle, mid_r, middle, tip, light],
			]
			for tri: Array in triangles:
				# Cara delantera y trasera.
				for order: Array in [[0, 2, 4], [0, 4, 2]]:
					for k: int in order:
						tool.set_normal(Vector3.UP)
						tool.set_color(tri[k + 1])
						tool.add_vertex(tri[k])
		return tool.commit())


## Flor (v0.70.0): cinco pétalos planos y anchos y un botón amarillo en el centro. Antes los
## pétalos medían 5 cm y desde la cámara alta casi no se veían; ahora la flor mide ~0,25 m
## y cuesta menos (96 triángulos en vez de 150). El color de la instancia tiñe los pétalos
## (blancos en la malla); el botón se queda amarillento.
static func flower() -> Mesh:
	return _cached("flower", func() -> Mesh:
		var petal := SphereMesh.new()
		petal.radius = 1.0
		petal.height = 2.0
		petal.radial_segments = 4
		petal.rings = 1
		var parts := []
		for i in 5:
			var angle := TAU * i / 5.0 + 0.3
			var out := Vector3(cos(angle), 0, sin(angle))
			# Alargado hacia fuera, aplastado y un poco levantado en la punta.
			var basis := Basis.looking_at(out, Vector3.UP) * Basis.from_scale(Vector3(0.05, 0.016, 0.075))
			var lift := Basis(out.cross(Vector3.UP).normalized(), -0.25)
			parts.append([petal, Transform3D(lift * basis, out * 0.075 + Vector3(0, 0.13, 0)), Color.WHITE])
		parts.append([petal, Transform3D(Basis.from_scale(Vector3(0.04, 0.03, 0.04)), Vector3(0, 0.145, 0)), Color(1.0, 0.84, 0.32)])
		return painted(parts))


# --- Piezas pintadas (v0.53.0) -------------------------------------------------------------
# Una sola malla con el color de cada parte en los vértices (ToonMaterials.vertex_colored lo
# multiplica por el de la instancia): una pieza de varios colores es una sola instancia del
# MultiMesh. La instancia sólo aclara u oscurece (gris cerca de 1).

## Une partes [malla, Transform3D, Color] en una malla con color de vértice. Si la malla ya
## trae color de vértice (otra pieza pintada), se multiplica por el de la parte.
## `directions` (v1.0): guarda en la tangente de cada vértice la dirección de contorno de su
## pieza suelta (su posición local girada a donde queda), para ToonMaterials.tangent_outline:
## así cada pieza conserva su contorno aunque la malla junta no esté centrada en ella.
## `custom` (v1.0.1): la dirección va en CUSTOM0 (la tangente la recorta Godot), para
## ToonMaterials.custom_outline. Una parte con un cuarto valor `false` no lleva contorno.
static func painted(parts: Array, directions: bool = false, custom: bool = false) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	if custom:
		tool.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	for part: Array in parts:
		var arrays := (part[0] as Mesh).surface_get_arrays(0)
		var xform: Transform3D = part[1]
		var color: Color = part[2]
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		indices = faces(vertices, indices)
		var normal_basis := xform.basis.inverse().transposed()
		var count := indices.size() if indices.size() > 0 else vertices.size()
		for k in count:
			var i := indices[k] if indices.size() > 0 else k
			tool.set_color(color * colors[i] if colors.size() > i else color)
			tool.set_normal((normal_basis * normals[i]).normalized())
			if custom and part.size() > 3 and not part[3]:
				tool.set_custom(0, Color(0, 0, 0, 0))
			elif directions or custom:
				var direction := xform.basis * (vertices[i] if vertices[i].length_squared() > 1e-8 else normals[i])
				direction = direction.normalized() if direction.length_squared() > 1e-10 else Vector3.UP
				if custom:
					tool.set_custom(0, Color(direction.x, direction.y, direction.z, 0))
				else:
					tool.set_tangent(Plane(direction, 1.0))
			tool.add_vertex(xform * vertices[i])
	return tool.commit()


## `base`: con la tapa de abajo; sin ella si va enterrada o pegada a otra pieza (v1.0.1).
static func _cylinder(top: float, bottom: float, height: float, segments: int, jitter: float = 0.0, jitter_seed: int = 0, base: bool = true) -> Mesh:
	var mesh := CylinderMesh.new()
	mesh.cap_bottom = base
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = segments
	# v1.0: sin deformar, el anillo del medio queda en línea recta y no se ve: una sola
	# banda (la mitad de triángulos en los lados). Con jitter sí hace falta para la curva.
	mesh.rings = 1 if jitter > 0.0 else 0
	return smooth(mesh, jitter, jitter_seed) if jitter > 0.0 else mesh


static func _sphere(segments: int, rings: int, jitter: float = 0.0, jitter_seed: int = 0) -> Mesh:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = segments
	mesh.rings = rings
	return smooth(mesh, jitter, jitter_seed) if jitter > 0.0 else mesh


## Rama o tronco de `from` a `to` (cilindro afilado con su eje en el tramo).
static func _limb(from: Vector3, to: Vector3, bottom: float, top: float, segments: int = 6) -> Array:
	var axis := to - from
	var up := axis.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var basis := Basis(side, up * axis.length(), side.cross(up))
	return [_cylinder(top, bottom, 1.0, segments), Transform3D(basis, (from + to) * 0.5)]


## Raíz que asoma del suelo (v0.70.0): un arco bajo de tres tramos que se afina, entra y
## sale de la tierra. Mide ~1 m de largo con escala 1; unos 70 triángulos.
static func root_arc() -> Mesh:
	return _cached("root_arc", func() -> Mesh:
		var points := [Vector3(-0.55, -0.06, 0.0), Vector3(-0.22, 0.1, 0.04), Vector3(0.18, 0.08, -0.03), Vector3(0.52, -0.05, 0.02)]
		var widths := [0.09, 0.075, 0.055, 0.035]
		var parts := []
		for i in points.size() - 1:
			parts.append(_limb(points[i], points[i + 1], widths[i], widths[i + 1], 6))
		return merge(parts))


## Seta gigante de la Hondonada: pie claro con bulbo, sombrero en cúpula con borde, láminas
## debajo y lunares. Mide ~1,6 m con escala 1. `cap`: color del sombrero.
static func giant_mushroom(cap: Color) -> Mesh:
	return _cached("giant_mushroom|%s" % cap.to_html(), func() -> Mesh:
		var stalk := Color(0.92, 0.88, 0.8)
		var gills := cap.lerp(Color(0.95, 0.9, 0.85), 0.55)
		var spot := cap.lerp(Color.WHITE, 0.82)
		var parts := [
			[_sphere(7, 3), Transform3D(Basis.from_scale(Vector3(0.26, 0.16, 0.26)), Vector3(0, 0.1, 0)), stalk.darkened(0.06)],
			[_cylinder(0.12, 0.19, 1.0, 7, 0.05, 3), Transform3D(Basis(), Vector3(0, 0.55, 0)), stalk],
			[_cylinder(0.16, 0.86, 0.16, 12), Transform3D(Basis(), Vector3(0, 1.02, 0)), gills],
			[_sphere(12, 5, 0.03, 9), Transform3D(Basis.from_scale(Vector3(0.95, 0.52, 0.95)), Vector3(0, 1.1, 0)), cap],
		]
		for i in 5:
			var angle := TAU * i / 5.0 + 0.4
			var polar := 0.55 if i % 2 == 0 else 1.0
			var normal := Vector3(sin(polar) * cos(angle) / 0.95, cos(polar) / 0.52, sin(polar) * sin(angle) / 0.95).normalized()
			var at := Vector3(sin(polar) * cos(angle) * 0.95, cos(polar) * 0.52, sin(polar) * sin(angle) * 0.95) + Vector3(0, 1.1, 0)
			var basis := Basis(Quaternion(Vector3.UP, normal)) * Basis.from_scale(Vector3(0.14, 0.04, 0.14) * (1.0 if i % 2 == 0 else 0.75))
			parts.append([_sphere(5, 2), Transform3D(basis, at), spot])
		return painted(parts))


## Seta pequeña y barata (v0.54.0): pie, sombrero en cúpula y dos motas. Para los corros
## de los destellos y las setas de luz. Mide 1 m; se escala al ponerla.
static func toadstool(cap: Color) -> Mesh:
	return _cached("toadstool|%s" % cap.to_html(), func() -> Mesh:
		var stalk := Color(0.92, 0.88, 0.8)
		var spot := cap.lerp(Color.WHITE, 0.82)
		var parts := [
			[_cylinder(0.14, 0.2, 0.62, 6), Transform3D(Basis(), Vector3(0, 0.31, 0)), stalk],
			[_sphere(8, 3), Transform3D(Basis.from_scale(Vector3(0.55, 0.36, 0.55)), Vector3(0, 0.66, 0)), cap],
			[_sphere(5, 2), Transform3D(Basis.from_scale(Vector3(0.12, 0.05, 0.12)), Vector3(0.2, 0.93, 0.08)), spot],
			[_sphere(5, 2), Transform3D(Basis.from_scale(Vector3(0.09, 0.04, 0.09)), Vector3(-0.14, 0.95, -0.14)), spot],
		]
		return painted(parts))


## Pino de tres pisos con el tronco a la vista. `dry`: pino de ceniza de la Cresta (copas
## ralas y caídas, color pajizo, la punta pelada).
static func pine(dry: bool) -> Mesh:
	return _cached("pine|%s" % dry, func() -> Mesh:
		var wood := Color(0.44, 0.33, 0.26) if dry else Color(0.6, 0.45, 0.33)
		var leaf := Color(0.46, 0.5, 0.3) if dry else Color(0.24, 0.56, 0.36)
		var parts := [[_cylinder(0.08, 0.24, 3.4 if dry else 1.6, 7, 0.04, 5), Transform3D(Basis(), Vector3(0, 1.7 if dry else 0.8, 0)), wood]]
		var tiers := [[1.25, 1.2, 1.15], [0.98, 1.05, 1.9], [0.68, 0.9, 2.6]]
		for t in tiers.size():
			var tier: Array = tiers[t]
			var width: float = tier[0] * (0.92 if dry else 1.0)
			var tall: float = tier[1] * (0.72 if dry else 1.0)
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = 1.0
			cone.height = 1.0
			cone.radial_segments = 7 if dry else 10
			cone.rings = 1
			var shape := smooth(cone, 0.16 if dry else 0.05, 40 + t)
			var color := leaf.lightened(0.06 * t)
			parts.append([shape, Transform3D(Basis(Vector3.UP, 0.7 * t).scaled(Vector3(width, tall, width)), Vector3(0, float(tier[2]) - (0.15 if dry else 0.0), 0)), color])
		if dry:
			var snag := _limb(Vector3(0, 2.4, 0), Vector3(0.55, 2.9, 0.1), 0.05, 0.02, 5)
			parts.append([snag[0], snag[1], wood])
		return painted(parts))


## Árbol muerto retorcido: tronco en tres tramos, raíces abiertas y ramas que salen del
## tronco hacia arriba (con una ramita cada una). ~2,8 m.
static func dead_tree(variant: int) -> Mesh:
	return _cached("dead_tree%d" % variant, func() -> Mesh:
		var rng := RandomNumberGenerator.new()
		rng.seed = 300 + variant
		var wood := Color(0.6, 0.45, 0.33)
		var dark := Color(0.44, 0.33, 0.26)
		var parts := []
		var points: Array[Vector3] = [Vector3.ZERO]
		for i in 3:
			points.append(points[-1] + Vector3(rng.randf_range(-0.18, 0.18), 0.95, rng.randf_range(-0.18, 0.18)))
		var radii := [0.26, 0.19, 0.13, 0.07]
		for i in 3:
			var limb := _limb(points[i], points[i + 1], radii[i], radii[i + 1], 7)
			parts.append([limb[0], limb[1], wood])
		for i in 4:
			var angle := TAU * i / 4.0 + rng.randf() * 0.6
			var foot := Vector3(cos(angle), 0, sin(angle))
			var limb := _limb(Vector3(0, 0.35, 0) + foot * 0.05, foot * 0.62 + Vector3(0, 0.02, 0), 0.12, 0.04, 5)
			parts.append([limb[0], limb[1], dark])
		for i in 4:
			var level := 1 + (i % 3)
			var base: Vector3 = points[level].lerp(points[level - 1], rng.randf_range(0.0, 0.4))
			var angle := TAU * i / 4.0 + rng.randf_range(-0.4, 0.4)
			var out := Vector3(cos(angle), 0, sin(angle))
			var tip := base + out * rng.randf_range(0.7, 1.1) + Vector3(0, rng.randf_range(0.45, 0.8), 0)
			var limb := _limb(base, tip, 0.07, 0.025, 5)
			parts.append([limb[0], limb[1], dark])
			var twig_tip := tip.lerp(base, 0.4) + out.rotated(Vector3.UP, 0.9) * 0.4 + Vector3(0, 0.3, 0)
			var twig := _limb(tip.lerp(base, 0.4), twig_tip, 0.035, 0.015, 4)
			parts.append([twig[0], twig[1], dark])
		return painted(parts))


## Mata de juncos: hojas altas y finas y tres espadañas con su mazorca marrón. ~1,5 m.
static func reeds() -> Mesh:
	return _cached("reeds", func() -> Mesh:
		var rng := RandomNumberGenerator.new()
		rng.seed = 71
		var green := Color(0.52, 0.6, 0.3)
		var parts := []
		var blade := _blade_wedge(0.09, 1.0, 0.03)
		for i in 8:
			var angle := TAU * i / 8.0 + rng.randf() * 0.5
			var height := rng.randf_range(0.9, 1.4)
			var lean := Basis(Vector3(-sin(angle), 0, cos(angle)), rng.randf_range(0.1, 0.3))
			var basis := lean * Basis(Vector3.UP, angle) * Basis.from_scale(Vector3(1, height, 1))
			parts.append([blade, Transform3D(basis, Vector3(cos(angle), 0, sin(angle)) * 0.14 + basis.y * 0.5), green.lightened(rng.randf_range(-0.05, 0.08))])
		for i in 3:
			var angle := TAU * i / 3.0 + 0.5
			var foot := Vector3(cos(angle), 0, sin(angle)) * 0.08
			var top := foot + Vector3(cos(angle) * 0.12, rng.randf_range(1.35, 1.6), sin(angle) * 0.12)
			# v1.0: tallo de tres caras sin tapas (con 2 cm de grosor no se ven) y espiga
			# de cinco caras, de una sola banda: 244 → 117 triángulos por mata, y en la ciénaga hay cientos.
			var stem := _limb(foot, top, 0.018, 0.014, 3)
			var stem_mesh := stem[0] as CylinderMesh
			stem_mesh.cap_top = false
			stem_mesh.cap_bottom = false
			stem_mesh.rings = 0
			parts.append([stem_mesh, stem[1], green.darkened(0.1)])
			var head := _limb(top - (top - foot).normalized() * 0.3, top - (top - foot).normalized() * 0.04, 0.055, 0.05, 5)
			(head[0] as CylinderMesh).cap_bottom = false
			(head[0] as CylinderMesh).rings = 0
			parts.append([head[0], head[1], Color(0.46, 0.3, 0.2)])
		return painted(parts))


## Hoja de junco (v1.0): la misma cuña que un PrismMesh de ese tamaño (punta arriba,
## centrada en el origen), pero sin la base, que queda bajo tierra: 6 triángulos.
static func _blade_wedge(width: float, height: float, depth: float) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := width * 0.5
	var h := height * 0.5
	var d := depth * 0.5
	var tip_f := Vector3(0, h, d)
	var tip_b := Vector3(0, h, -d)
	var left_f := Vector3(-w, -h, d)
	var left_b := Vector3(-w, -h, -d)
	var right_f := Vector3(w, -h, d)
	var right_b := Vector3(w, -h, -d)
	for tri: Array in [[left_f, right_f, tip_f], [right_b, left_b, tip_b], [left_b, left_f, tip_f], [left_b, tip_f, tip_b], [right_f, right_b, tip_b], [right_f, tip_b, tip_f]]:
		for v: Vector3 in tri:
			tool.add_vertex(v)
	tool.generate_normals()
	return tool.commit()


## Mancha de suelo (v1.0.1): un cuadrado que ground_patch.gdshader recorta con el borde
## roto; a escala 1, la mancha mide ~1 m de radio. Charcos y ceniza.
static func ground_patch() -> Mesh:
	return _cached("ground_patch", func() -> Mesh:
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE * 2.7
		return plane)


## Peña de acantilado: un bloque alto de seis caras algo inclinado con dos más bajos al
## lado (un grupo, no una torre), la cara de arriba más clara y musgo en el bajo. ~1 m de
## ancho y ~2 m de alto con escala 1.
static func crag(variant: int) -> Mesh:
	return _cached("crag%d" % variant, func() -> Mesh:
		var rng := RandomNumberGenerator.new()
		rng.seed = 500 + variant
		var stone := Color(0.58, 0.57, 0.62)
		var top := stone.lightened(0.18)
		var parts := []
		# [radio, alto, desplazamiento, inclinación]
		var blocks := [[0.62, 2.0, Vector3(0, 0, 0), 0.06], [0.5, 1.15, Vector3(0.62, 0, 0.18), -0.1], [0.38, 0.62, Vector3(-0.36, 0, 0.5), 0.12]]
		for i in blocks.size():
			var block: Array = blocks[i]
			var radius: float = block[0] * rng.randf_range(0.92, 1.08)
			var height: float = block[1] * rng.randf_range(0.9, 1.1)
			var lean := Basis(Vector3(1, 0, 0.4).normalized(), float(block[3])) * Basis(Vector3.UP, rng.randf() * TAU)
			var base: Vector3 = block[2]
			parts.append([_cylinder(radius * 0.82, radius, height, 6, 0.05, 510 + variant * 7 + i, false), Transform3D(lean, base + lean.y * height * 0.5), stone.darkened(0.04 * i)])
			parts.append([_cylinder(radius * 0.8, radius * 0.82, 0.06, 6, 0.0, 0, false), Transform3D(lean, base + lean.y * (height + 0.02)), top])
			if i == 1:
				parts.append([_sphere(8, 4, 0.12, 520 + variant), Transform3D(lean * Basis.from_scale(Vector3(0.36, 0.1, 0.32)), base + lean.y * (height + 0.06)), Color(0.42, 0.6, 0.34)])
		return painted(parts))


## Copa de árbol redondo y mata (v1.0.1): un lóbulo grande y tres menores a distinta altura,
## con los bajos en sombra. El tono va en los vértices y el verde lo pone la instancia.
## Sustituye a la esfera única (`blob_lite`), que de lejos parecía una canica.
static func crown(variant: int = 0) -> Mesh:
	return _cached("crown%d" % variant, func() -> Mesh:
		var rng := RandomNumberGenerator.new()
		rng.seed = 860 + variant
		var parts := [[_sphere(9, 3, 0.07, 861 + variant), Transform3D(Basis.from_scale(Vector3(0.8, 0.82, 0.8)), Vector3(0.0, 0.2, 0.0)), Color.WHITE]]
		var start := rng.randf() * TAU
		for i in 3:
			var angle := start + TAU * i / 3.0 + rng.randf_range(-0.25, 0.25)
			var size := rng.randf_range(0.5, 0.64)
			var tone := 0.8 + 0.06 * i
			parts.append([_sphere(7, 2, 0.07, 870 + variant * 4 + i), Transform3D(Basis.from_scale(Vector3(size, size * 0.86, size)), Vector3(cos(angle) * 0.56, -0.3 + 0.1 * i, sin(angle) * 0.56)), Color(tone, tone, tone)])
		return painted(parts))


## Roca tallada (v1.0.1): siete lados desiguales, bisel y cara de arriba, con la base oscura
## y el canto claro en los vértices (se multiplica por el color de la instancia). Habla el
## mismo idioma que `crag`; antes las rocas sueltas eran esferas aplastadas (112 triángulos).
## Centrada y de radio ~1, como `blob_lite`: se cambia una por otra sin tocar medidas.
static func boulder(variant: int = 0) -> Mesh:
	return _cached("boulder%d" % variant, func() -> Mesh:
		var rng := RandomNumberGenerator.new()
		rng.seed = 730 + variant
		const SIDES := 7
		# [alto, radio] de abajo arriba, y el tono de la banda que sube desde cada anillo.
		var rings := [[-0.75, 0.86], [-0.1, 1.02], [0.5, 0.8], [0.8, 0.46]]
		var tones := [0.7, 0.84, 0.94]
		var lean := Vector2(rng.randf_range(-0.16, 0.16), rng.randf_range(-0.16, 0.16))
		var points: Array = []
		var turns := PackedFloat32Array()
		for side in SIDES:
			turns.append(TAU * (side + rng.randf_range(-0.28, 0.28)) / SIDES)
		for ring in rings.size():
			var row := PackedVector3Array()
			for side in SIDES:
				var radius: float = rings[ring][1] * rng.randf_range(0.9, 1.08)
				var y: float = rings[ring][0] + (rng.randf_range(-0.1, 0.1) if ring > 0 else 0.0)
				row.append(Vector3(cos(turns[side]) * radius + lean.x * y, y, sin(turns[side]) * radius + lean.y * y))
			points.append(row)
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for ring in rings.size() - 1:
			for side in SIDES:
				var next := (side + 1) % SIDES
				var tone: float = tones[ring] + (0.05 if side % 2 == 0 else 0.0)
				_facet(tool, points[ring][side], points[ring][next], points[ring + 1][next], tone)
				_facet(tool, points[ring][side], points[ring + 1][next], points[ring + 1][side], tone)
		var top: PackedVector3Array = points[rings.size() - 1]
		for side in range(1, SIDES - 1):
			_facet(tool, top[0], top[side], top[side + 1], 1.0)
		return tool.commit())


## Triángulo de cara plana que mira hacia fuera del origen, en gris `tone`.
static func _facet(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tone: float) -> void:
	var normal := Plane(a, b, c).normal
	if normal.dot(a + b + c) < 0.0:
		var swap := b
		b = c
		c = swap
		normal = -normal
	for point: Vector3 in [a, b, c]:
		tool.set_color(Color(tone, tone, tone))
		tool.set_normal(normal)
		tool.add_vertex(point)


## Tocón con raíces y la cara del corte clara con un anillo.
static func stump() -> Mesh:
	return _cached("stump", func() -> Mesh:
		var wood := Color(0.6, 0.45, 0.33)
		var parts := [
			[_cylinder(0.5, 0.6, 0.6, 10, 0.04, 61), Transform3D(Basis(), Vector3(0, 0.3, 0)), wood],
			[_cylinder(0.48, 0.48, 0.04, 10), Transform3D(Basis(), Vector3(0, 0.61, 0)), Color(0.84, 0.74, 0.58)],
			[_cylinder(0.26, 0.26, 0.045, 10), Transform3D(Basis(), Vector3(0, 0.615, 0)), Color(0.7, 0.56, 0.42)],
		]
		for i in 4:
			var angle := TAU * i / 4.0 + 0.4
			var foot := Vector3(cos(angle), 0, sin(angle))
			var limb := _limb(foot * 0.35 + Vector3(0, 0.28, 0), foot * 0.85 + Vector3(0, 0.02, 0), 0.14, 0.05, 5)
			parts.append([limb[0], limb[1], wood.darkened(0.12)])
		return painted(parts))
