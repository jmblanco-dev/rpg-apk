class_name SapJugModel
extends Node3D
## El Cántaro de savia (v0.56.0, objeto del Templo del Bosque): cántaro de barro achatado
## con una faja oscura, asa de lazo, cuello con tapón de corcho y una hoja, y una
## ventana redonda por la que se ve el núcleo verde de savia que brilla. Dos mallas: el
## barro (colores por vértice, con contorno) y el núcleo (emisivo). Mira hacia +Z (la
## ventana) con el pivote en el suelo; mide `HEIGHT` m.
##
## Lo usan el pedestal del Rey Limo, el héroe al regar (RegionDirector) y el icono del
## botón (sólo el dibujo 2D, SapJugButton).

const HEIGHT := 0.62
const CLAY := Color(0.78, 0.47, 0.3)
const CLAY_DARK := Color(0.5, 0.28, 0.2)
const CORK := Color(0.72, 0.58, 0.38)
const LEAF := Color(0.45, 0.78, 0.36)
const SAP := Color(0.45, 1.0, 0.5)

static var _clay_mesh: Mesh
static var _core_mesh: Mesh

var core: MeshInstance3D
var _pulse := 0.0


func _ready() -> void:
	var clay := MeshInstance3D.new()
	clay.name = "Clay"
	clay.mesh = clay_mesh()
	clay.material_override = ToonMaterials.vertex_colored(0.3, true)
	clay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(clay)
	core = MeshInstance3D.new()
	core.name = "Core"
	core.mesh = core_mesh()
	core.material_override = ToonMaterials.toon(SAP, 0.6, true, SAP, 1.8, 0.7)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(core)


func _process(delta: float) -> void:
	_pulse += delta
	core.scale = Vector3.ONE * (1.0 + 0.05 * sin(_pulse * 3.2))


static func _ball() -> Mesh:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 12
	sphere.rings = 7
	return sphere


static func _ring(inner: float, outer: float, sides: int = 14, rings: int = 6) -> Mesh:
	var torus := TorusMesh.new()
	torus.inner_radius = inner
	torus.outer_radius = outer
	torus.rings = sides
	torus.ring_segments = rings
	return torus


static func _tube(top: float, bottom: float, sides: int = 12) -> Mesh:
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = top
	cylinder.bottom_radius = bottom
	cylinder.height = 1.0
	cylinder.radial_segments = sides
	cylinder.rings = 1
	return cylinder


static func _at(mesh: Mesh, at: Vector3, size: Vector3, color: Color, rotation_: Vector3 = Vector3.ZERO) -> Array:
	return [mesh, Transform3D(Basis.from_euler(rotation_) * Basis.from_scale(size), at), color]


## Barro: cuerpo, faja, cuello, labio, asa, tapón y hoja (alto 0,62 m).
static func clay_mesh() -> Mesh:
	if _clay_mesh == null:
		var parts: Array = []
		var ball := _ball()
		# Cuerpo achatado, más ancho abajo.
		parts.append(_at(ball, Vector3(0, 0.22, 0), Vector3(0.24, 0.21, 0.24), CLAY))
		parts.append(_at(_tube(0.16, 0.13), Vector3(0, 0.03, 0), Vector3(1, 0.06, 1), CLAY_DARK))
		# Faja oscura por el ecuador y la ventana redonda del núcleo.
		parts.append(_at(_ring(0.17, 0.2, 16, 4), Vector3(0, 0.36, 0), Vector3.ONE, CLAY_DARK))
		parts.append(_at(_ring(0.085, 0.115, 14, 4), Vector3(0, 0.21, 0.215), Vector3.ONE, CLAY_DARK, Vector3(PI * 0.5, 0, 0)))
		# Cuello, labio y tapón de corcho con una hoja.
		parts.append(_at(_tube(0.075, 0.1), Vector3(0, 0.46, 0), Vector3(1, 0.12, 1), CLAY))
		parts.append(_at(_ring(0.07, 0.11, 14, 4), Vector3(0, 0.52, 0), Vector3.ONE, CLAY.lightened(0.08)))
		parts.append(_at(_tube(0.06, 0.075, 8), Vector3(0, 0.565, 0), Vector3(1, 0.09, 1), CORK))
		parts.append(_at(ball, Vector3(0.07, 0.6, 0.02), Vector3(0.11, 0.02, 0.05), LEAF, Vector3(0, 0.4, 0.35)))
		# Asa de lazo en el costado (−X).
		parts.append(_at(_ring(0.09, 0.125, 12, 4), Vector3(-0.22, 0.38, 0), Vector3.ONE, CLAY, Vector3(PI * 0.5, 0, PI * 0.5)))
		# Zarcillo verde enrollado en el cuello.
		parts.append(_at(_ring(0.1, 0.12, 12, 3), Vector3(0, 0.44, 0), Vector3(1, 1, 1), LEAF.darkened(0.15), Vector3(0.25, 0, 0.15)))
		_clay_mesh = PropFactory.painted(parts)
	return _clay_mesh


## Núcleo de savia: asoma por la ventana y por la boca.
static func core_mesh() -> Mesh:
	if _core_mesh == null:
		var parts: Array = []
		var ball := _ball()
		parts.append(_at(ball, Vector3(0, 0.21, 0.2), Vector3(0.09, 0.09, 0.06), Color.WHITE))
		# Una gota de savia en la boca, bajo la hoja.
		parts.append(_at(ball, Vector3(-0.03, 0.62, -0.02), Vector3(0.035, 0.03, 0.035), Color.WHITE))
		_core_mesh = PropFactory.painted(parts)
	return _core_mesh
