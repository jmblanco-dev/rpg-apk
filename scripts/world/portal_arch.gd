class_name PortalArch
extends Node3D
## Portal de viaje entre lugares (Plaza del Corazón ↔ regiones): arco de piedra
## con un velo de luz. Apagado (gris) no se puede cruzar; `light()` lo enciende.
## Las piedras se funden en dos mallas. Mira hacia +Z (girarlo con rotation.y).
## Con `style = &"cave"` (v0.61.0) no hay arco: el velo es la boca oscura de una cueva (el
## escenario pone la roca alrededor) y encendido sólo deja ver un brillo verde al fondo.
##
## v0.64.0: sin luz propia (el velo ya brilla) y con las chispas en coordenadas del portal.
## En un móvil se veía una línea dorada vertical fija sobre el arco del bosque; las chispas
## nacían en el origen del mundo (se precalentaban antes de colocar el portal) y la luz
## puntual era lo único más del arco frente a la fogata, que se ve bien.

const STONE := Color(0.76, 0.75, 0.76)
const STONE_DARK := Color(0.6, 0.6, 0.66)
const DIM_VEIL := Color(0.55, 0.45, 0.7, 0.35)
const RADIUS := 1.55

## Se cruza al interactuar (lo conecta main.gd).
var interactable: Interactable
var lit := false
var _color: Color
var _veil: MeshInstance3D
var _sparks: CPUParticles3D
var _style := &"arch"
## Capa más honda de la boca de la cueva (v0.78.0): se tiñe de verde al encender.
var _deep: MeshInstance3D

const CAVE_MOUTH := Color(0.05, 0.06, 0.06, 0.94)


## `color`: el del velo encendido (el de la región a la que lleva).
func setup(prompt: String, color: Color, style: StringName = &"arch") -> void:
	_color = color
	_style = style
	_build(prompt)


## Se enciende: el velo toma su color y se puede cruzar.
func light(animated: bool = true) -> void:
	if lit:
		return
	lit = true
	interactable.enabled = true
	_sparks.emitting = true
	var material := _veil.material_override as StandardMaterial3D
	var shown := Color(_color.r, _color.g, _color.b, 0.45)
	if _style == &"cave":
		# La boca sigue oscura; al fondo, un poco del verde de la cueva.
		shown = Color(0.13, 0.13, 0.15, 0.96)
		if _deep:
			(_deep.material_override as StandardMaterial3D).albedo_color = CAVE_MOUTH.lerp(Color(_color.r, _color.g, _color.b, CAVE_MOUTH.a), 0.22)
	if not animated:
		material.albedo_color = shown
		return
	var tween := create_tween()
	tween.tween_property(material, "albedo_color", shown, 1.2)
	CombatFX.burst(global_position + Vector3(0, 1.6, 0), Color(_color.r * 1.6, _color.g * 1.6, _color.b * 1.6), 24, 4.0, 0.12, 0.8, 0.0, 180.0)


func _build(prompt: String) -> void:
	var stones: Array = []
	var columns: Array = []
	stones.append([PropFactory.box(), Transform3D(Basis.from_scale(Vector3(4.0, 0.2, 1.0)), Vector3(0, 0.1, 0))])
	var count := 11
	for i in count:
		var angle := PI * i / (count - 1)
		var at := Vector3(cos(angle) * RADIUS, 0.25 + sin(angle) * RADIUS * 1.15, 0)
		stones.append([PropFactory.box(), Transform3D(Basis(Vector3.BACK, angle - PI * 0.5) * Basis.from_scale(Vector3(0.5, 0.42, 0.5)), at)])
	for side: float in [-1.0, 1.0]:
		columns.append([PropFactory.prism_column(1), Transform3D(Basis.from_scale(Vector3(0.42, 0.6, 0.42)), Vector3(side * RADIUS, 0.3, 0))])
	for step: float in [1.0, 1.8]:
		columns.append([PropFactory.flagstone(), Transform3D(Basis.from_scale(Vector3(0.7, 0.06, 0.5)), Vector3(0, 0.04, step))])
	if _style != &"cave":
		_add_mesh(PropFactory.merge(stones), ToonMaterials.toon(STONE, 0.25, true))
		_add_mesh(PropFactory.merge(columns), ToonMaterials.toon(STONE_DARK, 0.25, true))
	_veil = MeshInstance3D.new()
	_veil.name = "Veil"
	var disc := CylinderMesh.new()
	disc.top_radius = RADIUS - 0.25
	disc.bottom_radius = RADIUS - 0.25
	disc.height = 0.02
	disc.radial_segments = 24
	_veil.mesh = disc
	if _style == &"cave":
		_veil.material_override = ToonMaterials.unshaded(CAVE_MOUTH, true, false).duplicate()
	else:
		_veil.material_override = ToonMaterials.unshaded(DIM_VEIL, true, true).duplicate()
	_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_veil.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(1, 1, 1.15)), Vector3(0, 0.25 + RADIUS * 0.55, 0))
	if _style == &"cave":
		# Boca ancha y apoyada en el suelo, un poco metida en la roca.
		_veil.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(1.3, 1, 1.45)), Vector3(0, 0.9, -0.35))
	add_child(_veil)
	if _style == &"cave":
		_veil.material_override.albedo_color = Color(0.13, 0.13, 0.15, 0.96)
		# v0.78.0: hondura. Capas cada vez más pequeñas, oscuras y altas (el fondo de un túnel
		# se ve más arriba desde la cámara alta); la última es la que se tiñe al encender.
		for k in 2:
			var layer := MeshInstance3D.new()
			layer.mesh = disc
			layer.material_override = ToonMaterials.unshaded(Color(0.07, 0.07, 0.08, 0.97) if k == 0 else CAVE_MOUTH, true, false).duplicate()
			layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var shrink := 0.78 - 0.24 * k
			layer.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(1.3 * shrink, 1, 1.45 * shrink * 0.9)), Vector3(0, 0.9 + 0.14 * (k + 1), -0.3 + 0.04 * (k + 1)))
			add_child(layer)
			_deep = layer
		# Suelo que entra: tierra que se oscurece hacia la boca.
		var floor_pieces: Array[MeshInstance3D] = []
		for k in 3:
			var ground := MeshInstance3D.new()
			ground.mesh = PropFactory.box()
			ground.material_override = ToonMaterials.unshaded(Color(0.3, 0.27, 0.23).lerp(Color(0.05, 0.05, 0.06), 0.3 + 0.3 * k), false, false)
			ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ground.transform = Transform3D(Basis.from_scale(Vector3(2.2 - k * 0.35, 0.02, 0.4)), Vector3(0, 0.03, 0.45 - k * 0.38))
			add_child(ground)
			floor_pieces.append(ground)
		# v1.0.1: los tres tramos, una malla (eran tres llamadas en cada boca de cueva).
		for piece in ModelMerger.whole(self, floor_pieces, [], true):
			piece.material_override = ToonMaterials.toon_pieces(false)
	_sparks = CPUParticles3D.new()
	_sparks.amount = 16
	_sparks.lifetime = 2.0
	_sparks.preprocess = 2.0
	# Se mueven con el portal: si no, el precalentado las deja en el origen del mundo.
	_sparks.local_coords = true
	var mote := SphereMesh.new()
	mote.radius = 0.05
	mote.height = 0.1
	mote.radial_segments = 4
	mote.rings = 2
	_sparks.mesh = mote
	_sparks.material_override = ToonMaterials.unshaded(Color(_color.r * 1.6, _color.g * 1.6, _color.b * 1.6), true, true)
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_sparks.emission_sphere_radius = 1.0
	_sparks.gravity = Vector3(0, 0.3, 0)
	_sparks.initial_velocity_max = 0.25
	_sparks.position = Vector3(0, 1.4, 0)
	_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sparks.emitting = false
	add_child(_sparks)
	interactable = Interactable.new()
	interactable.name = "Portal"
	interactable.prompt = prompt
	interactable.kind = Interactable.Kind.DOOR
	interactable.radius = 2.8
	interactable.enabled = false
	add_child(interactable)
	var marker := MinimapMarker.new()
	marker.kind = MinimapMarker.Kind.POINT_OF_INTEREST
	marker.pin_to_edge = false
	interactable.add_child(marker)


func _add_mesh(mesh: Mesh, material: Material) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	add_child(instance)
