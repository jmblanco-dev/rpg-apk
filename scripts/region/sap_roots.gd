class_name SapRoots
extends RefCounted
## Raíces vivas del Cántaro de savia (v0.56.0): tramos de un cilindro recto de 7 lados
## que siguen una lista de puntos y adelgazan, con hojitas. Devuelve piezas para
## PropFactory.painted (colores por vértice): quien las usa las junta en una sola malla.

const ROOT := Color(0.5, 0.36, 0.24)
const ROOT_LIVE := Color(0.42, 0.62, 0.3)
const LEAF := Color(0.5, 0.85, 0.4)

static var _tube: Mesh
static var _leaf: Mesh


static func tube() -> Mesh:
	if _tube == null:
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 1.0
		cylinder.bottom_radius = 1.0
		cylinder.height = 1.0
		cylinder.radial_segments = 7
		cylinder.rings = 1
		_tube = cylinder
	return _tube


static func leaf() -> Mesh:
	if _leaf == null:
		var sphere := SphereMesh.new()
		sphere.radius = 1.0
		sphere.height = 2.0
		sphere.radial_segments = 6
		sphere.rings = 3
		_leaf = sphere
	return _leaf


## Un tramo de `a` a `b` de radio `radius` (algo más largo: sin juntas a la vista).
static func segment(a: Vector3, b: Vector3, radius: float, color: Color) -> Array:
	var axis := b - a
	var up := axis.normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	# Base diestra (x × y = z): si no, las caras quedan del revés.
	var basis := Basis(side * radius, axis * 1.08, side.cross(up).normalized() * radius)
	return [tube(), Transform3D(basis, (a + b) * 0.5), color]


## Una raíz por `points`, de `thick` a `thin`, con una hoja cada `leaf_every` tramos.
static func vine(points: Array, thick: float, thin: float, color: Color = ROOT_LIVE, leaf_every: int = 2) -> Array:
	var parts: Array = []
	var count := points.size() - 1
	for i in count:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var radius := lerpf(thick, thin, float(i) / maxf(1.0, count - 1))
		parts.append(segment(a, b, radius, color.lerp(ROOT, float(i % 3) * 0.12)))
		if leaf_every > 0 and i % leaf_every == 1:
			var mid := a.lerp(b, 0.5) + Vector3(0, radius * 0.9, 0)
			parts.append([leaf(), Transform3D(Basis.from_euler(Vector3(0.3, i * 1.3, 0.2)) * Basis.from_scale(Vector3(0.16, 0.05, 0.09)), mid), LEAF])
	return parts


## Curva de `from` a `to` que se arquea `lift` m hacia arriba (`steps` tramos).
static func arc(from: Vector3, to: Vector3, lift: float, steps: int = 8, wobble: float = 0.08) -> Array:
	var points: Array = []
	for i in steps + 1:
		var t := float(i) / steps
		var point := from.lerp(to, t)
		point.y += sin(PI * t) * lift
		var across := Vector3(-(to - from).z, 0, (to - from).x).normalized()
		point += across * sin(t * TAU * 1.5) * wobble
		points.append(point)
	return points
