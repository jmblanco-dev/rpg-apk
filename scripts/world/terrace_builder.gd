class_name TerraceBuilder
extends RefCounted
## Construye una loma (Terrace, v0.85.0) y sus colisiones: el borde (capa 1, mundo) y la
## barrera de enemigos al pie de cada rampa (capa 6).
##
## v0.99.0: las lomas de tierra y las cornisas de la cueva (`natural`) ya no son una caja.
## Son un montículo de talud irregular, más ancho abajo, con su borde de hierba o de roca,
## piedras al pie y medio enterradas, matas y flores (o musgo y estalagmitas en la cueva) y
## el suelo de arriba gastado donde llega la escalera. La escalera es de tierra con troncos
## (o tallada en la roca) entre piedras, y el tobogán es una pendiente de tierra corta y
## empinada, con su derrame de tierra al pie. La grada del templo sigue siendo de losas.
##
## Coste: el montículo con su tobogán es una malla, las piedras y matas con contorno otra,
## la hierba y las flores otra, y los peldaños otra (ModelMerger por color): unas siete
## llamadas de dibujo contando los contornos.
##
## `style`: colores ("top", "side", "step", "slide", "rocks"…; ver EARTH y CAVE).

const WALL_THICKNESS := 0.4
## Lo que sube el borde por encima de la loma (no se salta).
const WALL_EXTRA := 1.4
## Lo que el borde de arriba sobresale del llano que se pisa.
const RIM_GROW := 0.3
const RIM_CORNER := 0.9

const EARTH := {
	"natural": true, "talud": 0.5,
	"top": Color(0.48, 0.72, 0.3), "lip": Color(0.34, 0.55, 0.25), "side": Color(0.52, 0.4, 0.29),
	"step": Color(0.58, 0.46, 0.33), "log": Color(0.42, 0.29, 0.2), "slide": Color(0.6, 0.46, 0.31),
	"path": Color(0.62, 0.52, 0.37), "rocks": Color(0.56, 0.55, 0.52), "grass": Color(0.38, 0.6, 0.29),
	"bush": Color(0.3, 0.52, 0.28), "flowers": [Color(1.0, 0.86, 0.4), Color(0.95, 0.55, 0.62), Color(0.92, 0.94, 1.0)],
}
## La cornisa de la Cresta (v1.0.1): tierra quemada y borde pajizo.
## `wave`: lo que el borde se sale del llano, a ondas (m), para que no sea un rectángulo.
## `skirt`: grosor de más de la colisión por fuera (el talud de una loma alta sobresale y el
## héroe se metía en él). `buried`: lados pegados a la roca, sin adorno (no se ven).
const CREST := {
	"natural": true, "talud": 0.34, "wave": 0.75, "skirt": 0.8, "buried": [Terrace.Side.WEST],
	"spacing": 2.1, "tufts": 0.12,
	"top": Color(0.6, 0.6, 0.32), "lip": Color(0.74, 0.66, 0.36), "side": Color(0.46, 0.37, 0.31),
	"step": Color(0.55, 0.46, 0.37), "log": Color(0.36, 0.27, 0.21), "slide": Color(0.52, 0.42, 0.34),
	"path": Color(0.6, 0.52, 0.4), "rocks": Color(0.54, 0.51, 0.5), "grass": Color(0.52, 0.54, 0.28),
	"bush": Color(0.5, 0.46, 0.27), "flowers": [Color(0.95, 0.8, 0.45)],
}
## Una meseta (v1.0.2): el mismo talud que la cornisa, pero con 140 m de borde en una sola
## malla que se dibuja entera en cuanto asoma. Pocas piedras, sin matas (la hierba de arriba
## es la del bosque) y nada en las caras que dan a la roca del río y al borde del mapa.
static func plateau_earth(height: float = 2.4, buried: Array = []) -> Dictionary:
	var style := CREST.duplicate()
	style["spacing"] = 5.5
	style["tufts"] = 0.0
	style["buried"] = buried
	# En las bajas, el borde ondula menos y la pared de colisión va más pegada.
	var low := clampf(height / 2.4, 0.3, 1.0)
	style["wave"] = float(style.get("wave", 0.0)) * low
	style["skirt"] = minf(float(style.get("skirt", 0.0)), float(style["talud"]) * height + 0.15)
	return style


const CAVE := {
	"natural": true, "talud": 0.32,
	"top": Color(0.5, 0.45, 0.39), "lip": Color(0.42, 0.38, 0.34), "side": Color(0.33, 0.29, 0.28),
	"step": Color(0.5, 0.46, 0.41), "slide": Color(0.48, 0.37, 0.28), "path": Color(0.58, 0.52, 0.45),
	"rocks": Color(0.38, 0.35, 0.35), "moss": Color(0.33, 0.45, 0.36),
}
const TEMPLE := {
	"top": Color(0.66, 0.66, 0.62), "side": Color(0.5, 0.51, 0.48), "step": Color(0.7, 0.7, 0.66),
	"slide": Color(0.5, 0.42, 0.34),
}

## v1.0: tierra con menos adorno en el borde (piedras, matas) y arriba (hierba): para las
## mesetas encerradas entre peñas, donde casi no se ve el talud, y las lomas de los
## miradores. `spacing` multiplica el paso entre piezas del borde; `tufts`, matas por m².
static func sparse_earth(spacing: float, tufts: float) -> Dictionary:
	var style := EARTH.duplicate()
	style["spacing"] = spacing
	style["tufts"] = tufts
	return style


## Las lomas de los miradores (v1.0.1): esquinas anchas y borde a ondas, para que no sean
## una tarta cuadrada.
static func lookout_earth() -> Dictionary:
	var style := sparse_earth(2.2, 0.1)
	style["corner"] = 1.7
	style["wave"] = 0.5
	style["skirt"] = 0.5
	return style


## Hasta cuántas plantas de una loma van en su misma malla (las de los miradores de la
## cascada; las lomas de tierra llevan muchas más).
const FEW_PLANTS := 12

static var _log_mesh: CylinderMesh
static var _spike_mesh: CylinderMesh


## Monta la loma bajo `parent` (posiciones del mundo: `parent` debe estar en el origen) y la
## registra en Ground. Devuelve el nodo con todo.
## `turf` (v1.0.1): material del suelo del lugar (ground.gdshader con `vertex_mask`) para el
## llano de arriba: la misma hierba, flores y sombras de nubes que abajo.
static func build(parent: Node3D, terrace: Terrace, style: Dictionary = EARTH, rng_seed: int = 0, turf: Material = null) -> Node3D:
	var root := Node3D.new()
	root.name = "Terrace"
	parent.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed if rng_seed != 0 else hash(terrace.rect)
	var meshes: Array[MeshInstance3D] = []
	if style.get("natural", false):
		var kit := {"rocks": [], "plants": [], "steps": [], "beams": [], "rng": rng, "style": style}
		var center := terrace.rect.get_center()
		# El montículo y sus toboganes, una sola malla (centrada en la loma: el contorno).
		var painter := Painter.new(Vector3(center.x, terrace.height * 0.4, center.y))
		var rim := _mound(painter, terrace, style, rng)
		if turf:
			_turf(root, terrace, rim, turf)
		for ramp in terrace.ramps:
			if not Terrace.is_ramp(ramp):
				continue
			if ramp["slide"]:
				_earth_slide(painter, terrace, ramp, kit)
			else:
				_natural_stairs(terrace, ramp, kit)
		_dress(terrace, kit)
		# v1.0.1: talud, peldaños y piedras en una malla; eran tres, cada una con su contorno.
		# La sombra, como antes, sólo del talud y de los peldaños.
		var solid: Array = [[painter.tool.commit(), Transform3D(Basis.IDENTITY, painter.origin), Color.WHITE]]
		solid.append_array(kit["steps"])
		var parts := solid.duplicate()
		parts.append_array(kit["beams"])
		parts.append_array(kit["rocks"])
		# Unas pocas plantas van dentro, sin contorno. Muchas, aparte: sus triángulos se
		# dibujarían otra vez en la pasada del contorno (hasta 4 700 en una loma de tierra).
		var plants: Array = kit["plants"]
		if plants.size() <= FEW_PLANTS:
			for plant: Array in plants:
				parts.append([plant[0], plant[1], plant[2], false])
		else:
			_commit(root, "Plants", plants, ToonMaterials.vertex_colored(0.2, false), Vector3(center.x, 0, center.y))
		_commit(root, "Mound", parts, ToonMaterials.terrain_pieces(0.27), Vector3(center.x, 0, center.y))
		var shadow := PackedVector3Array()
		for part: Array in solid:
			shadow.append_array((part[1] as Transform3D) * MeshBatcher.triangle_soup(part[0]))
		root.add_child(MeshBatcher.shadow_proxy(shadow))
	else:
		meshes.append_array(_block(root, terrace, style))
	ModelMerger.merge(meshes, [], true)
	_build_colliders(root, terrace, float(style.get("skirt", 0.0)))
	var lean := float(style["talud"]) * terrace.height + 0.22 if style.get("natural", false) else 0.38
	_build_ladders(root, terrace, float(style.get("skirt", 0.0)), lean)
	# Una loma sobre una meseta se construye igual y se sube entera a su base.
	root.position.y = terrace.base
	Ground.add(terrace)
	return root


## Las escalas del llano (v1.0.2), hijas de la loma con el nombre «Ladder_<id>» si lo tienen.
static func _build_ladders(root: Node3D, terrace: Terrace, skirt: float, lean: float) -> void:
	for ramp in terrace.ramps:
		if not Terrace.is_ladder(ramp):
			continue
		var ladder := Ladder.make(terrace.height, ramp["rope"], skirt, lean)
		var id: StringName = ramp["id"]
		ladder.name = "Ladder_%s" % id if id != &"" else "Ladder"
		ladder.set_meta(&"ladder_id", id)
		var at := terrace.ladder_point(ramp)
		var out := Terrace.outward(int(ramp["side"]))
		root.add_child(ladder)
		ladder.global_transform = Transform3D(Basis.looking_at(Vector3(-out.x, 0, -out.y), Vector3.UP), Vector3(at.x, 0, at.y))


# --- Grada de losas (templo) -------------------------------------------------------------

static func _block(root: Node3D, terrace: Terrace, style: Dictionary) -> Array[MeshInstance3D]:
	var meshes: Array[MeshInstance3D] = []
	var h := terrace.height
	var area := terrace.rect
	var center := Vector3(area.get_center().x, 0, area.get_center().y)
	var side_mat := ToonMaterials.toon(style["side"], 0.25, true)
	var top_mat := ToonMaterials.toon(style["top"], 0.3, true)
	var step_mat := ToonMaterials.toon(style["step"], 0.3, true)
	var step_dark := ToonMaterials.toon((style["step"] as Color).darkened(0.12), 0.3, true)
	var slide_mat := ToonMaterials.toon(style["slide"], 0.25, true)
	# El bloque y su tapa (un poco más ancha: se lee el borde de la losa).
	meshes.append(_box(root, center + Vector3(0, h * 0.5, 0), Vector3(area.size.x, h, area.size.y), side_mat))
	meshes.append(_box(root, center + Vector3(0, h + 0.04, 0), Vector3(area.size.x + 0.12, 0.1, area.size.y + 0.12), top_mat))
	for ramp in terrace.ramps:
		if Terrace.is_opening(ramp):
			continue
		if ramp["slide"]:
			meshes.append_array(_slide(root, terrace, ramp, slide_mat, side_mat))
		else:
			meshes.append_array(_stairs(root, terrace, ramp, step_mat, step_dark, side_mat))
	return meshes


static func _box(parent: Node3D, at: Vector3, size: Vector3, material: Material, basis: Basis = Basis.IDENTITY) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = PropFactory.box()
	mesh.material_override = material
	mesh.transform = Transform3D(basis * Basis.from_scale(size), at)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mesh)
	return mesh


## Punto de la rampa: `t` 0 al pie, 1 arriba; `lateral` en metros desde su eje.
static func ramp_point(terrace: Terrace, ramp: Dictionary, t: float, lateral: float) -> Vector3:
	var area := terrace.ramp_rect(ramp)
	var run: float = ramp["run"]
	var out := Terrace.outward(int(ramp["side"]))
	var across := Vector2(-out.y, out.x)
	var mid := area.get_center()
	var point := mid + out * (run * (0.5 - t)) + across * lateral
	return Vector3(point.x, 0, point.y)


## Base de giro de una pieza de rampa: su Z local va hacia fuera (hacia el pie).
static func _ramp_basis(ramp: Dictionary, pitch: float = 0.0) -> Basis:
	var out := Terrace.outward(int(ramp["side"]))
	var forward := Vector3(out.x, 0, out.y)
	var yawed := Basis.looking_at(-forward, Vector3.UP)
	# Inclinada hacia el pie: el extremo de fuera (+Z local) queda abajo.
	return yawed * Basis(Vector3.RIGHT, pitch)


static func _stairs(root: Node3D, terrace: Terrace, ramp: Dictionary, light: Material, dark: Material, cheek: Material) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	var count := terrace.steps()
	var run: float = ramp["run"]
	var width: float = ramp["width"]
	var h := terrace.height
	var basis := _ramp_basis(ramp)
	for k in range(1, count + 1):
		var t := (k - 0.5) / count
		var rise := h * k / count
		var at := ramp_point(terrace, ramp, t, 0.0) + Vector3(0, rise * 0.5, 0)
		result.append(_box(root, at, Vector3(width, rise, run / count + 0.02), light if k % 2 == 1 else dark, basis))
		# Pretiles a los lados: un poco más altos que el peldaño.
		for side: float in [-1.0, 1.0]:
			var post := ramp_point(terrace, ramp, t, side * (width * 0.5 + 0.17)) + Vector3(0, (rise + 0.3) * 0.5, 0)
			result.append(_box(root, post, Vector3(0.34, rise + 0.3, run / count + 0.02), cheek, basis))
	return result


static func _slide(root: Node3D, terrace: Terrace, ramp: Dictionary, earth: Material, berm: Material) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	var run: float = ramp["run"]
	var width: float = ramp["width"]
	var h := terrace.height
	var pitch := atan2(h, run)
	var length := sqrt(run * run + h * h)
	var basis := _ramp_basis(ramp, pitch)
	var mid := ramp_point(terrace, ramp, 0.5, 0.0) + Vector3(0, h * 0.5 - 0.1, 0)
	result.append(_box(root, mid, Vector3(width, 0.24, length + 0.1), earth, basis))
	var fill := _ramp_basis(ramp)
	for k in 3:
		var t := (k + 0.5) / 3.0
		var rise := h * t
		result.append(_box(root, ramp_point(terrace, ramp, t, 0.0) + Vector3(0, rise * 0.5 - 0.12, 0), Vector3(width, maxf(0.05, rise - 0.24), run / 3.0), berm, fill))
	for side: float in [-1.0, 1.0]:
		var edge := mid + ramp_point(terrace, ramp, 0.5, side * (width * 0.5 + 0.15)) - ramp_point(terrace, ramp, 0.5, 0.0) + Vector3(0, 0.2, 0)
		result.append(_box(root, edge, Vector3(0.3, 0.5, length), berm, basis))
	return result


# --- Montículo natural (v0.99.0) ---------------------------------------------------------

## Malla de triángulos con color por vértice y sombreado plano (cada cara su normal).
class Painter:
	var tool := SurfaceTool.new()
	var origin := Vector3.ZERO

	func _init(at: Vector3) -> void:
		origin = at
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)

	## Un triángulo que mira hacia `facing` (el orden de los vértices se arregla solo).
	func tri(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color, facing: Vector3) -> void:
		var normal := (b - a).cross(c - a)
		if normal.length_squared() < 1e-10:
			return
		# Godot dibuja la cara delantera en sentido horario: su normal es la contraria.
		if normal.dot(facing) > 0.0:
			var swap := b
			b = c
			c = swap
			var swap_color := cb
			cb = cc
			cc = swap_color
			normal = -normal
		normal = -normal.normalized()
		for pair: Array in [[a, ca], [b, cb], [c, cc]]:
			tool.set_normal(normal)
			tool.set_color(pair[1])
			tool.add_vertex((pair[0] as Vector3) - origin)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color, cc: Color, cd: Color, facing: Vector3) -> void:
		tri(a, b, c, ca, cb, cc, facing)
		tri(a, c, d, ca, cc, cd, facing)

	func commit(parent: Node3D, node_name: String, material: Material, shadow: bool) -> MeshInstance3D:
		var mesh := MeshInstance3D.new()
		mesh.name = node_name
		mesh.mesh = tool.commit()
		mesh.material_override = material
		mesh.position = origin
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mesh)
		return mesh


## Punto y normal (hacia fuera) a la distancia `s` del contorno de un rectángulo con las
## esquinas redondeadas, empezando por el lado de −Z.
static func _rounded(area: Rect2, radius: float, s: float) -> Array:
	var x0 := area.position.x
	var z0 := area.position.y
	var x1 := area.end.x
	var z1 := area.end.y
	var straight_x := area.size.x - radius * 2.0
	var straight_z := area.size.y - radius * 2.0
	var arc := PI * 0.5 * radius
	var pieces := [
		["line", Vector2(x0 + radius, z0), Vector2(1, 0), Vector2(0, -1), straight_x],
		["arc", Vector2(x1 - radius, z0 + radius), -PI * 0.5],
		["line", Vector2(x1, z0 + radius), Vector2(0, 1), Vector2(1, 0), straight_z],
		["arc", Vector2(x1 - radius, z1 - radius), 0.0],
		["line", Vector2(x1 - radius, z1), Vector2(-1, 0), Vector2(0, 1), straight_x],
		["arc", Vector2(x0 + radius, z1 - radius), PI * 0.5],
		["line", Vector2(x0, z1 - radius), Vector2(0, -1), Vector2(-1, 0), straight_z],
		["arc", Vector2(x0 + radius, z0 + radius), PI],
	]
	var left := s
	for piece: Array in pieces:
		var length: float = piece[4] if piece[0] == "line" else arc
		if left <= length or piece == pieces[-1]:
			if piece[0] == "line":
				return [(piece[1] as Vector2) + (piece[2] as Vector2) * left, piece[3]]
			var angle: float = piece[2] + left / maxf(radius, 0.001)
			var normal := Vector2(cos(angle), sin(angle))
			return [(piece[1] as Vector2) + normal * radius, normal]
		left -= length
	return [area.position, Vector2(0, -1)]


## 0 en la boca de una rampa (ahí el borde cae a plomo y sin piedras), 1 lejos de ellas.
static func _open_weight(terrace: Terrace, point: Vector2, normal: Vector2, margin: float = 0.3) -> float:
	var weight := 1.0
	for ramp in terrace.ramps:
		var out := Terrace.outward(int(ramp["side"]))
		if normal.dot(out) < 0.5:
			continue
		var across := Vector2(-out.y, out.x)
		# Junto a una escala el borde también va recto y limpio: se apoya en él.
		var middle := terrace.ladder_point(ramp) if Terrace.is_ladder(ramp) else terrace.ramp_rect(ramp).get_center()
		var along := absf((point - middle).dot(across))
		var d := along - ((0.5 if Terrace.is_ladder(ramp) else float(ramp["width"]) * 0.5) + margin)
		weight = minf(weight, clampf(d / 0.8, 0.0, 1.0))
	return weight


## Lo que el borde se sale del llano en ese punto (`wave` del estilo; 0 en casi todas).
static func _wave(style: Dictionary, flat: Vector2, normal: Vector2) -> float:
	var reach: float = style.get("wave", 0.0)
	if reach <= 0.0:
		return 0.0
	var s := flat.dot(normal.orthogonal())
	return reach * clampf(0.5 + 0.38 * sin(s * 1.15 + 0.7) + 0.24 * sin(s * 2.6), 0.0, 1.0)


static func _tint(color: Color, amount: float) -> Color:
	return color.lightened(amount) if amount >= 0.0 else color.darkened(-amount)


## El montículo: el llano de arriba con su borde, y el talud en anillos hasta el suelo.
## Devuelve el contorno del llano.
static func _mound(painter: Painter, terrace: Terrace, style: Dictionary, rng: RandomNumberGenerator) -> PackedVector3Array:
	var h := terrace.height
	var area := terrace.rect
	var center2 := area.get_center()
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.45
	var earth: bool = style.has("grass")
	var talud: float = float(style["talud"]) * h
	var top: Color = style["top"]
	var lip: Color = style["lip"]
	var side: Color = style["side"]
	# Anillos del talud: [alto, salida, ruido, color]. El de arriba es el borde del llano.
	var rings: Array = [
		[h, 0.0, 0.05, top.lightened(0.05)],
		[h - (0.14 if earth else 0.09), 0.1 if earth else 0.04, 0.05, lip],
		[h * 0.7, talud * 0.3, 0.14, side.lightened(0.07)],
		[h * 0.38, talud * 0.65, 0.2, side.darkened(0.04)],
		[-0.06, talud, 0.28, side.darkened(0.2)],
	]
	var outline := area.grow(RIM_GROW)
	var corner: float = style.get("corner", RIM_CORNER)
	var perimeter := 2.0 * (outline.size.x + outline.size.y) - 8.0 * corner + TAU * corner
	var count := maxi(24, int(perimeter / 0.42))
	var points: Array = []
	for k in count:
		var sample: Array = _rounded(outline, corner, perimeter * k / count)
		var flat: Vector2 = sample[0]
		var normal: Vector2 = sample[1]
		var open := _open_weight(terrace, flat, normal)
		# En la boca de una rampa el borde vuelve al del llano: el peldaño de arriba empieza ahí.
		flat += normal * (_wave(style, flat, normal) * open - RIM_GROW * (1.0 - open))
		var ring: Array = []
		for r in rings.size():
			var spec: Array = rings[r]
			var bump := (noise.get_noise_2d(flat.x * 1.3, flat.y * 1.3 + r * 17.0) * 0.5 + 0.5) * float(spec[2])
			var push := (float(spec[1]) + bump) * open
			var at := flat + normal * push
			var y: float = spec[0]
			if r > 0 and r < rings.size() - 1:
				y += noise.get_noise_2d(flat.x * 2.1 + 40.0, flat.y * 2.1) * 0.06 * open
			var shade := noise.get_noise_2d(flat.x * 3.0 + r * 9.0, flat.y * 3.0) * 0.07
			ring.append([Vector3(at.x, y, at.y), _tint(spec[3], shade), normal])
		points.append(ring)
	# Talud: cada franja entre dos anillos.
	for k in count:
		var a: Array = points[k]
		var b: Array = points[(k + 1) % count]
		var facing := Vector3((a[0][2] as Vector2).x, 0.3, (a[0][2] as Vector2).y)
		for r in rings.size() - 1:
			painter.quad(a[r][0], b[r][0], b[r + 1][0], a[r + 1][0], a[r][1], b[r][1], b[r + 1][1], a[r + 1][1], facing)
	# El llano: un anillo de dentro (manchas de color) y el centro.
	var middle := Vector3(center2.x, h, center2.y)
	var inner: Array = []
	for k in count:
		var rim_point: Vector3 = points[k][0][0]
		var at := middle.lerp(rim_point, 0.62)
		var shade := noise.get_noise_2d(at.x * 0.9 + 70.0, at.z * 0.9) * 0.1
		inner.append([at, _tint(top, shade)])
	for k in count:
		var n := (k + 1) % count
		painter.tri(middle, inner[k][0], inner[n][0], top, inner[k][1], inner[n][1], Vector3.UP)
		painter.quad(inner[k][0], points[k][0][0], points[n][0][0], inner[n][0], inner[k][1], points[k][0][1], points[n][0][1], inner[n][1], Vector3.UP)
	# Suelo gastado donde llega cada escalera, y unas manchas de hierba más clara u oscura.
	for ramp in terrace.ramps:
		if ramp["slide"] or not Terrace.is_ramp(ramp):
			continue
		var out := Terrace.outward(int(ramp["side"]))
		var head := ramp_point(terrace, ramp, 1.0, 0.0)
		var spot := Vector2(head.x, head.z) - out * 0.85
		_patch(painter, Vector3(spot.x, h + 0.02, spot.y), Vector2(-out.y, out.x), float(ramp["width"]) * 0.42, 1.15, style["path"], rng)
	for i in (3 if earth else 2):
		var spot := Vector3(rng.randf_range(area.position.x + 1.0, area.end.x - 1.0), h + 0.015, rng.randf_range(area.position.y + 1.0, area.end.y - 1.0))
		var color: Color = top.darkened(0.1) if i % 2 == 0 else top.lightened(0.07)
		if not earth and style.has("moss"):
			color = style["moss"]
		_patch(painter, spot, Vector2(1, 0).rotated(rng.randf() * TAU), rng.randf_range(0.5, 0.8), rng.randf_range(0.6, 1.0), color, rng)
	var rim := PackedVector3Array()
	for ring: Array in points:
		rim.append(ring[0][0])
	return rim


## El suelo del bosque sobre el llano: una capa a ras, con la máscara en el color del vértice
## (R = camino). Donde llega cada escalera, tierra pisada que se deshace en la hierba.
static func _turf(root: Node3D, terrace: Terrace, rim: PackedVector3Array, material: Material) -> void:
	const LIFT := Vector3(0, 0.035, 0)
	var center2 := terrace.rect.get_center()
	var painter := Painter.new(Vector3(center2.x, terrace.height, center2.y))
	var middle := Vector3(center2.x, terrace.height, center2.y) + LIFT
	var grass := Color(0.0, 0.5, 0.0, 0.0)
	for k in rim.size():
		painter.tri(middle, rim[k] + LIFT, rim[(k + 1) % rim.size()] + LIFT, grass, grass, grass, Vector3.UP)
	for ramp in terrace.ramps:
		if ramp["slide"] or not Terrace.is_ramp(ramp):
			continue
		var out := Terrace.outward(int(ramp["side"]))
		var across := Vector2(-out.y, out.x)
		var head := ramp_point(terrace, ramp, 1.0, 0.0)
		var spot := Vector3(head.x - out.x * 0.5, terrace.height + 0.045, head.z - out.y * 0.5)
		const SIDES := 12
		for i in SIDES:
			var corners: Array[Vector3] = []
			for step: int in [i, i + 1]:
				var angle: float = TAU * step / SIDES
				# Hacia la escalera no sobresale del borde.
				var flat := across * cos(angle) * float(ramp["width"]) * 0.7 + out * sin(angle) * (0.5 if sin(angle) > 0.0 else 1.7)
				corners.append(spot + Vector3(flat.x, 0, flat.y))
			painter.tri(spot, corners[0], corners[1], Color(0.9, 0.5, 0, 0), Color(0.3, 0.5, 0, 0), Color(0.3, 0.5, 0, 0), Vector3.UP)
	painter.commit(root, "Turf", material, false)


## Mancha plana e irregular sobre el llano (`across` = su eje ancho).
static func _patch(painter: Painter, at: Vector3, across: Vector2, half_across: float, half_along: float, color: Color, rng: RandomNumberGenerator) -> void:
	var along := Vector2(-across.y, across.x)
	var corners: Array[Vector3] = []
	const SIDES := 10
	for i in SIDES:
		var angle := TAU * i / SIDES
		var reach := rng.randf_range(0.8, 1.1)
		var flat := across * cos(angle) * half_across * reach + along * sin(angle) * half_along * reach
		corners.append(at + Vector3(flat.x, 0, flat.y))
	var edge := color.darkened(0.04)
	for i in SIDES:
		painter.tri(at, corners[i], corners[(i + 1) % SIDES], color.lightened(0.05), edge, edge, Vector3.UP)


# --- Escaleras y tobogán naturales -------------------------------------------------------

## Peldaños de tierra con un tronco delante (bosque) o tallados en la roca (cueva), entre
## piedras que hacen de pretil.
static func _natural_stairs(terrace: Terrace, ramp: Dictionary, kit: Dictionary) -> void:
	var style: Dictionary = kit["style"]
	var rng: RandomNumberGenerator = kit["rng"]
	var count := terrace.steps()
	var run: float = ramp["run"]
	var width: float = ramp["width"]
	var h := terrace.height
	var depth := run / count
	var basis := _ramp_basis(ramp)
	var logs: bool = style.has("log")
	var step: Color = style["step"]
	for k in range(1, count + 1):
		var t := (k - 0.5) / count
		var rise := h * k / count
		var tone := 0.0 if k % 2 == 1 else -0.08
		var jitter := Basis(Vector3.UP, rng.randf_range(-0.04, 0.04)) if not logs else Basis.IDENTITY
		var size := Vector3(width + rng.randf_range(-0.06, 0.1), rise, depth + 0.02)
		var at := ramp_point(terrace, ramp, t, rng.randf_range(-0.04, 0.04)) + Vector3(0, rise * 0.5, 0)
		(kit["steps"] as Array).append([PropFactory.box(), Transform3D(basis * jitter * Basis.from_scale(size), at), _tint(step, tone)])
		if logs:
			# El tronco que sujeta la tierra del peldaño, en su borde de fuera.
			var front := ramp_point(terrace, ramp, float(k - 1) / count + 0.04 / run, 0.0) + Vector3(0, rise - 0.06, 0)
			(kit["beams"] as Array).append([_log(), Transform3D(basis * Basis(Vector3.FORWARD, PI * 0.5) * Basis.from_scale(Vector3(1, width + 0.16, 1)), front), style["log"]])
		# Piedras a los lados, a la altura del peldaño: no hace falta pretil.
		for lateral: float in [-1.0, 1.0]:
			var stone := ramp_point(terrace, ramp, t, lateral * (width * 0.5 + 0.22))
			var size_r := rng.randf_range(0.3, 0.38) + rise * 0.12
			stone.y = rise - size_r * 0.35
			_rock(kit, stone, size_r, rng.randf_range(0.65, 0.85))


static func _log() -> CylinderMesh:
	if _log_mesh == null:
		_log_mesh = CylinderMesh.new()
		_log_mesh.top_radius = 0.09
		_log_mesh.bottom_radius = 0.09
		_log_mesh.height = 1.0
		_log_mesh.radial_segments = 7
		_log_mesh.rings = 1
	return _log_mesh


## v1.0.1: el derrame acaba en arco (más corto por los lados); antes, una cuña recta.
static func _spill_reach(t: float, u: float) -> float:
	return t if t >= 0.0 else t * (1.25 - 0.8 * u * u)


## El tobogán: una pendiente de tierra corta con los bordes un poco altos, faldones que
## bajan al suelo por los lados y un derrame de tierra al pie (lo que ha ido cayendo).
static func _earth_slide(painter: Painter, terrace: Terrace, ramp: Dictionary, kit: Dictionary) -> void:
	var style: Dictionary = kit["style"]
	var rng: RandomNumberGenerator = kit["rng"]
	var h := terrace.height
	var width: float = ramp["width"]
	var dirt: Color = style["slide"]
	var bank: Color = style["lip"]
	var side: Color = style["side"]
	# A lo largo (t: <0 el derrame, 1 arriba) y de lado a lado (u en −1..1 del ancho).
	var along := [-0.45, -0.22, 0.0, 0.18, 0.36, 0.54, 0.72, 0.88, 1.0]
	var across := [-1.0, -0.72, -0.3, 0.0, 0.3, 0.72, 1.0]
	var grid: Array = []
	for t: float in along:
		var row: Array = []
		var spill := clampf(-t / 0.45, 0.0, 1.0)
		var half := width * 0.5 * (1.0 + 0.18 * (1.0 - clampf(t, 0.0, 1.0)) + 0.5 * spill)
		var base := maxf(h * t, 0.0) + (0.03 if spill < 1.0 else -0.03) + (0.05 * (1.0 - spill) if t < 0.0 else 0.0)
		for u: float in across:
			var lift := 0.0
			if absf(u) > 0.9:
				lift = 0.12
			elif absf(u) > 0.6:
				lift = 0.05
			elif absf(u) < 0.1:
				lift = -0.03
			lift *= 1.0 - spill
			var at := ramp_point(terrace, ramp, _spill_reach(t, u), u * half + rng.randf_range(-0.03, 0.03))
			at.y = base + lift
			var color: Color = dirt
			if absf(u) > 0.9:
				color = bank if t > 0.0 else dirt.darkened(0.1)
			elif absf(u) < 0.5:
				color = dirt.darkened(0.12 if absf(u) < 0.1 else 0.04)
			color = color.lerp(dirt.darkened(0.18), spill)
			row.append([at, color])
		grid.append(row)
	for i in along.size() - 1:
		for j in across.size() - 1:
			var a: Array = grid[i][j]
			var b: Array = grid[i][j + 1]
			var c: Array = grid[i + 1][j + 1]
			var d: Array = grid[i + 1][j]
			painter.quad(a[0], b[0], c[0], d[0], a[1], b[1], c[1], d[1], Vector3.UP)
	# Faldones: del borde al suelo, más anchos cuanto más alto (tierra que se escurre).
	for edge: int in [0, across.size() - 1]:
		var sign_u := -1.0 if edge == 0 else 1.0
		var skirt: Array = []
		for i in along.size():
			var t: float = along[i]
			var top_point: Vector3 = grid[i][edge][0]
			var spill := clampf(-t / 0.45, 0.0, 1.0)
			var half := width * 0.5 * (1.0 + 0.18 * (1.0 - clampf(t, 0.0, 1.0)) + 0.5 * spill)
			var foot := ramp_point(terrace, ramp, _spill_reach(t, 1.0), sign_u * (half + 0.2 + top_point.y * 0.6))
			foot.y = -0.04
			skirt.append([foot, side.darkened(0.15 + 0.1 * (1.0 - clampf(t, 0.0, 1.0)))])
		for i in along.size() - 1:
			var top_a: Array = grid[i][edge]
			var top_b: Array = grid[i + 1][edge]
			painter.quad(top_a[0], top_b[0], skirt[i + 1][0], skirt[i][0], (top_a[1] as Color).darkened(0.05), (top_b[1] as Color).darkened(0.05), skirt[i + 1][1], skirt[i][1], Vector3.UP)
	# Cantos que han rodado hasta el pie, en abanico (sólo en los desprendimientos grandes).
	if style.has("wave"):
		for spot: Array in [[-0.5, -0.5, 0.5], [-0.62, 0.15, 0.36], [-0.4, 0.75, 0.55], [-0.2, -0.95, 0.4], [0.45, 0.72, 0.42], [0.7, -0.75, 0.46]]:
			var rolled := ramp_point(terrace, ramp, spot[0], float(spot[1]) * width)
			rolled.y = h * maxf(spot[0], 0.0) * 0.9 + 0.05
			_rock(kit, rolled, spot[2], 0.7)
	# Piedrecitas en el derrame.
	for i in 5:
		var at := ramp_point(terrace, ramp, rng.randf_range(-0.42, 0.05), rng.randf_range(-width * 0.7, width * 0.7))
		var size := rng.randf_range(0.07, 0.13)
		(kit["plants"] as Array).append([PropFactory.pebble(i % 3), Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3(size, size * 0.6, size)), at + Vector3(0, 0.03, 0)), (style["rocks"] as Color).lightened(0.1)])


# --- Adorno: piedras, matas, flores, musgo -----------------------------------------------

static func _rock(kit: Dictionary, at: Vector3, size: float, squash: float) -> void:
	var rng: RandomNumberGenerator = kit["rng"]
	var style: Dictionary = kit["style"]
	var basis := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(size, size * squash, size * rng.randf_range(0.8, 1.1)))
	var color := _tint(style["rocks"], rng.randf_range(-0.08, 0.08))
	# Las pequeñas, de pocas caras (desde arriba no se nota y son muchas).
	var mesh := PropFactory.boulder(rng.randi() % 4) if size > 0.45 else PropFactory.pebble(rng.randi() % 4)
	(kit["rocks"] as Array).append([mesh, Transform3D(basis, at), color])


## ¿Mira ese borde a un lado tapado por la roca?
static func _buried(style: Dictionary, normal: Vector2) -> bool:
	for side: int in style.get("buried", []):
		if normal.dot(Terrace.outward(side)) > 0.7:
			return true
	return false


static func _dress(terrace: Terrace, kit: Dictionary) -> void:
	var rng: RandomNumberGenerator = kit["rng"]
	var style: Dictionary = kit["style"]
	var h := terrace.height
	var talud: float = float(style["talud"]) * h
	var earth: bool = style.has("grass")
	var outline := terrace.rect.grow(RIM_GROW)
	var corner: float = style.get("corner", RIM_CORNER)
	var perimeter := 2.0 * (outline.size.x + outline.size.y) - 8.0 * corner + TAU * corner
	var plants: Array = kit["plants"]
	var s := rng.randf() * 0.5
	while s < perimeter:
		var sample: Array = _rounded(outline, corner, s)
		var flat: Vector2 = sample[0]
		var normal: Vector2 = sample[1]
		s += rng.randf_range(0.42, 0.8) * float(style.get("spacing", 1.0))
		var open := _open_weight(terrace, flat, normal, 0.55)
		if open < 0.6 or _buried(style, normal):
			continue
		flat += normal * _wave(style, flat, normal) * open
		# Al pie del talud, medio enterradas; a veces dos juntas.
		var size := rng.randf_range(0.3, 0.62)
		var foot := flat + normal * (talud * 0.85 + 0.12 + size * 0.45 + rng.randf_range(0.0, 0.2))
		_rock(kit, Vector3(foot.x, size * 0.12, foot.y), size, rng.randf_range(0.55, 0.8))
		if rng.randf() < 0.3:
			var twin := foot + normal.rotated(PI * 0.5) * size * 1.1 + normal * 0.15
			_rock(kit, Vector3(twin.x, 0.0, twin.y), size * 0.6, 0.7)
		# Alguna clavada en la cara del talud.
		if rng.randf() < 0.45:
			var lift := rng.randf_range(0.3, 0.6)
			var face := flat + normal * (talud * (1.0 - lift) + 0.12)
			_rock(kit, Vector3(face.x, h * lift, face.y), rng.randf_range(0.3, 0.45), 0.75)
		if earth:
			# Hierba al pie y colgando del borde de arriba.
			for i in 2:
				var grass := foot + normal * rng.randf_range(0.1, 0.4) + normal.rotated(PI * 0.5) * rng.randf_range(-0.4, 0.4)
				plants.append(_tuft(style["grass"], Vector3(grass.x, 0.0, grass.y), rng.randf_range(0.8, 1.2), rng))
			var rim := flat - normal * rng.randf_range(0.05, 0.3)
			plants.append(_tuft((style["grass"] as Color).lightened(0.06), Vector3(rim.x, h, rim.y), rng.randf_range(0.7, 1.0), rng))
			if rng.randf() < 0.22:
				var bush := flat + normal * (talud + 0.45)
				var size_b := rng.randf_range(0.45, 0.7)
				(kit["rocks"] as Array).append([PropFactory.blob_lite(rng.randi() % 4, 0.2), Transform3D(Basis.from_scale(Vector3(size_b, size_b * 0.8, size_b)), Vector3(bush.x, size_b * 0.55, bush.y)), _tint(style["bush"], rng.randf_range(-0.05, 0.05))])
			if rng.randf() < 0.3:
				var petals: Array = style["flowers"]
				var bloom := foot + normal * rng.randf_range(0.3, 0.7)
				plants.append([PropFactory.flower(), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.9, 1.2)), Vector3(bloom.x, 0.0, bloom.y)), petals[rng.randi() % petals.size()]])
		else:
			# Cueva: piedrecitas sueltas, musgo en el borde y alguna estalagmita.
			var pebble := foot + normal * rng.randf_range(0.25, 0.6)
			var size_p := rng.randf_range(0.08, 0.15)
			plants.append([PropFactory.pebble(rng.randi() % 3), Transform3D(Basis.from_scale(Vector3(size_p, size_p * 0.6, size_p)), Vector3(pebble.x, 0.02, pebble.y)), (style["rocks"] as Color).lightened(0.12)])
			if rng.randf() < 0.35:
				var moss := flat - normal * 0.05
				var size_m := rng.randf_range(0.3, 0.5)
				(kit["rocks"] as Array).append([PropFactory.blob_lite(rng.randi() % 4, 0.2), Transform3D(Basis.from_scale(Vector3(size_m, 0.12, size_m)), Vector3(moss.x, h - 0.02, moss.y)), style["moss"]])
			if rng.randf() < 0.14:
				var spike := foot + normal * rng.randf_range(0.35, 0.6)
				var tall := rng.randf_range(0.45, 0.85)
				(kit["rocks"] as Array).append([_spike(), Transform3D(Basis.from_scale(Vector3(1, tall, 1)), Vector3(spike.x, tall * 0.5, spike.y)), _tint(style["rocks"], 0.08)])
	if earth:
		# Matas sueltas arriba, lejos del centro (ahí suele haber algo que coger).
		for i in int(terrace.rect.get_area() * float(style.get("tufts", 0.3))):
			var at := Vector2(rng.randf_range(terrace.rect.position.x + 0.2, terrace.rect.end.x - 0.2), rng.randf_range(terrace.rect.position.y + 0.2, terrace.rect.end.y - 0.2))
			if at.distance_to(terrace.rect.get_center()) < 1.2:
				continue
			plants.append(_tuft(style["grass"], Vector3(at.x, h, at.y), rng.randf_range(0.7, 1.0), rng))


static func _tuft(color: Color, at: Vector3, size: float, rng: RandomNumberGenerator) -> Array:
	return [PropFactory.grass_tuft(), Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), at), color]


static func _spike() -> CylinderMesh:
	if _spike_mesh == null:
		_spike_mesh = CylinderMesh.new()
		_spike_mesh.top_radius = 0.02
		_spike_mesh.bottom_radius = 0.2
		_spike_mesh.height = 1.0
		_spike_mesh.radial_segments = 6
		_spike_mesh.rings = 1
	return _spike_mesh


static func _commit(root: Node3D, node_name: String, parts: Array, material: Material, center: Vector3) -> void:
	var mesh := MeshInstance3D.new()
	mesh.name = node_name
	# Centrada en la loma: la cámara la descarta con su caja.
	var local: Array = []
	for part: Array in parts:
		var moved := part.duplicate()
		moved[1] = (part[1] as Transform3D).translated(-center)
		local.append(moved)
	mesh.mesh = PropFactory.painted(local, false, node_name == "Mound")
	mesh.position = center
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh)


# --- Colisiones -----------------------------------------------------------------------

static func _body(root: Node3D, name: String, layer: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = name
	body.collision_layer = 1 << (layer - 1)
	body.collision_mask = 0
	root.add_child(body)
	return body


static func _shape(body: StaticBody3D, center: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = center + Vector3(0, size.y * 0.5, 0)
	body.add_child(shape)


static func _build_colliders(root: Node3D, terrace: Terrace, skirt: float = 0.0) -> void:
	var walls := _body(root, "Edge", 1)
	var area := terrace.rect
	var tall := terrace.height + WALL_EXTRA
	# Cada lado del rectángulo, con los huecos de sus rampas.
	for side in [Terrace.Side.SOUTH, Terrace.Side.NORTH, Terrace.Side.EAST, Terrace.Side.WEST]:
		var horizontal: bool = side == Terrace.Side.SOUTH or side == Terrace.Side.NORTH
		var start := area.position.x if horizontal else area.position.y
		var end := area.end.x if horizontal else area.end.y
		var middle := area.get_center().x if horizontal else area.get_center().y
		var gaps: Array = []
		for ramp in terrace.ramps:
			if int(ramp["side"]) == side and not Terrace.is_ladder(ramp):
				gaps.append([middle + float(ramp["offset"]) - float(ramp["width"]) * 0.5, middle + float(ramp["offset"]) + float(ramp["width"]) * 0.5])
		gaps.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var cursor := start
		var pieces: Array = []
		for gap: Array in gaps:
			if gap[0] > cursor:
				pieces.append([cursor, gap[0]])
			cursor = maxf(cursor, gap[1])
		if cursor < end:
			pieces.append([cursor, end])
		var line: float
		match side:
			Terrace.Side.SOUTH:
				line = area.end.y + WALL_THICKNESS * 0.25
			Terrace.Side.NORTH:
				line = area.position.y - WALL_THICKNESS * 0.25
			Terrace.Side.EAST:
				line = area.end.x + WALL_THICKNESS * 0.25
			_:
				line = area.position.x - WALL_THICKNESS * 0.25
		for piece: Array in pieces:
			var length: float = piece[1] - piece[0]
			var mid: float = (piece[0] + piece[1]) * 0.5
			# `skirt`: la pared engorda hacia fuera, hasta media cara del talud.
			var out := Terrace.outward(side) * skirt * 0.5
			if horizontal:
				_shape(walls, Vector3(mid, 0, line + out.y), Vector3(length + WALL_THICKNESS, tall, WALL_THICKNESS + skirt))
			else:
				_shape(walls, Vector3(line + out.x, 0, mid), Vector3(WALL_THICKNESS + skirt, tall, length + WALL_THICKNESS))
	for ramp in terrace.ramps:
		if not Terrace.is_ramp(ramp):
			continue
		var run: float = ramp["run"]
		var width: float = ramp["width"]
		var horizontal_ramp: bool = int(ramp["side"]) == Terrace.Side.SOUTH or int(ramp["side"]) == Terrace.Side.NORTH
		# Lados de la rampa (no se sube ni se baja por el costado).
		for lateral: float in [-1.0, 1.0]:
			var at := ramp_point(terrace, ramp, 0.5, lateral * (width * 0.5 + 0.2))
			_shape(walls, at, Vector3(WALL_THICKNESS, tall, run) if horizontal_ramp else Vector3(run, tall, WALL_THICKNESS))
		# v1.0.2: por una escalinata suben también los enemigos (antes una barrera los
		# paraba al pie). Lo que debe quedar tranquilo se sube por una escala (Ladder).
