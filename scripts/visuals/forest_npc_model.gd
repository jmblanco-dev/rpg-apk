class_name ForestNpcModel
extends Node3D
## Vecinos del Bosque Esmeralda (docs/STORY.md §4 y §8.2), hechos con piezas:
##  - **Pip**: un duendecillo redondo con gorro de hoja que lleva un farol en un
##    palo. El farol está apagado hasta que le devuelves las luciérnagas.
##  - **Sefi**: la cartógrafa, una lechuza con gafas redondas, un mapa enrollado
##    bajo el ala y una pluma de escribir.
## Se balancean un poco (respiran) y miran hacia +Z. Una «!» dorada flota encima
## cuando tienen algo que contarte (`set_mark`).

enum Who { PIP, SEFI }

const EYE := Color(0.1, 0.08, 0.1)
const PIP_BODY := Color(0.86, 0.7, 0.95)
const PIP_FACE := Color(1.0, 0.92, 0.84)
const PIP_LEAF := Color(0.42, 0.72, 0.34)
const LANTERN_OFF := Color(0.5, 0.5, 0.56)
const LANTERN_ON := Color(1.0, 0.92, 0.45)
const SEFI_BODY := Color(0.55, 0.62, 0.86)
const SEFI_BELLY := Color(0.94, 0.88, 0.74)
const SEFI_BEAK := Color(1.0, 0.72, 0.3)
const BRASS := Color(0.86, 0.66, 0.3)
const PAPER := Color(0.97, 0.92, 0.78)

var who: Who = Who.PIP
var _body: Node3D
var _mark: Label3D
var _lantern_material: ShaderMaterial
var _lantern_light: OmniLight3D
var _time: float = 0.0
## Piezas fijas unidas en dos mallas (MergedParts, v0.69.0).
var _parts := MergedParts.new(0.3)


func _init(kind: Who = Who.PIP) -> void:
	who = kind


func _ready() -> void:
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	if who == Who.PIP:
		_build_pip()
	else:
		_build_sefi()
	_parts.build(_body)
	_mark = Label3D.new()
	_mark.name = "QuestMark"
	_mark.text = "!"
	_mark.font_size = 96
	_mark.outline_size = 22
	_mark.modulate = Color(1.0, 0.84, 0.3)
	_mark.outline_modulate = Color(0.25, 0.14, 0.05)
	_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_mark.no_depth_test = true
	_mark.pixel_size = 0.006
	_mark.position = Vector3(0, 1.55 if who == Who.PIP else 1.95, 0)
	_mark.visible = false
	add_child(_mark)


func _process(delta: float) -> void:
	_time += delta
	_body.position.y = absf(sin(_time * (3.2 if who == Who.PIP else 1.6))) * (0.05 if who == Who.PIP else 0.02)
	_body.rotation.z = sin(_time * 1.1) * 0.04
	if _mark.visible:
		_mark.position.y = (1.55 if who == Who.PIP else 1.95) + sin(_time * 3.0) * 0.06


## La «!» de encima: tiene una misión para ti o le toca hablar contigo.
func set_mark(on: bool) -> void:
	if _mark:
		_mark.visible = on


## Pip: el farol se enciende (vuelven las luciérnagas).
func light_lantern(animated: bool = true) -> void:
	if _lantern_material == null:
		return
	if not animated:
		_lantern_material.set_shader_parameter(&"albedo", LANTERN_ON)
		_lantern_light.light_energy = 1.2
		return
	var tween := create_tween().set_parallel(true)
	tween.tween_method(func(c: Color) -> void: _lantern_material.set_shader_parameter(&"albedo", c), LANTERN_OFF, LANTERN_ON, 0.8)
	tween.tween_property(_lantern_light, "light_energy", 1.2, 0.8)


func _build_pip() -> void:
	add_child(ToonMaterials.make_blob_shadow(0.5))
	_part(PropFactory.blob(0, 0.04), Vector3(0, 0.42, 0), Vector3(0.31, 0.3, 0.28), PIP_BODY)
	_part(PropFactory.blob(1, 0.02), Vector3(0, 0.5, 0.2), Vector3(0.21, 0.18, 0.1), PIP_FACE)
	for side: float in [-1.0, 1.0]:
		_part(PropFactory.blob(0, 0.0), Vector3(side * 0.1, 0.54, 0.3), Vector3(0.04, 0.055, 0.025), EYE)
		_part(PropFactory.blob(0, 0.0), Vector3(side * 0.1 + 0.025, 0.575, 0.33), Vector3(0.013, 0.015, 0.01), Color.WHITE)
		_part(PropFactory.blob(2, 0.02), Vector3(side * 0.19, 0.45, 0.28), Vector3(0.03, 0.018, 0.01), Color(1.0, 0.62, 0.7))
		# Pies y orejas de hoja.
		_part(PropFactory.blob(3, 0.04), Vector3(side * 0.16, 0.06, 0.08), Vector3(0.08, 0.05, 0.1), PIP_BODY.darkened(0.15))
		_part(PropFactory.cone(6), Vector3(side * 0.3, 0.72, 0), Vector3(0.1, 0.28, 0.05), PIP_LEAF, Vector3(0, 0, side * -1.0))
	_part(PropFactory.box(), Vector3(0, 0.42, 0.33), Vector3(0.09, 0.03, 0.02), EYE.lightened(0.2))
	# Gorro: una hoja grande con el rabito hacia arriba.
	_part(PropFactory.blob(2, 0.03), Vector3(0, 0.86, -0.02), Vector3(0.26, 0.1, 0.25), PIP_LEAF, Vector3(-0.15, 0, 0))
	_part(PropFactory.cone(6), Vector3(0, 1.02, -0.05), Vector3(0.04, 0.18, 0.04), PIP_LEAF.darkened(0.3))
	# Farol en un palo, en la mano derecha (lado -X visto desde la cámara).
	_part(PropFactory.box(), Vector3(-0.38, 0.6, 0.12), Vector3(0.04, 1.0, 0.04), Color(0.6, 0.42, 0.26), Vector3(0, 0, 0.2))
	var hook := Vector3(-0.5, 1.08, 0.12)
	_part(PropFactory.box(), hook + Vector3(0, 0.12, 0), Vector3(0.2, 0.03, 0.03), Color(0.6, 0.42, 0.26))
	var frame := hook + Vector3(-0.1, -0.06, 0)
	_part(PropFactory.box(), frame + Vector3(0, 0.12, 0), Vector3(0.2, 0.04, 0.2), BRASS)
	_part(PropFactory.box(), frame + Vector3(0, -0.12, 0), Vector3(0.2, 0.04, 0.2), BRASS)
	# El cristal del farol va aparte: cambia de color al encenderse.
	var core := MeshInstance3D.new()
	core.mesh = PropFactory.blob(0, 0.0)
	core.position = frame
	core.scale = Vector3(0.075, 0.1, 0.075)
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lantern_material = ToonMaterials.toon(LANTERN_OFF, 0.6, false).duplicate() as ShaderMaterial
	core.material_override = _lantern_material
	_body.add_child(core)
	_lantern_light = OmniLight3D.new()
	_lantern_light.light_color = Color(1.0, 0.9, 0.5)
	_lantern_light.light_energy = 0.0
	_lantern_light.omni_range = 3.5
	_lantern_light.position = frame
	_body.add_child(_lantern_light)


func _build_sefi() -> void:
	add_child(ToonMaterials.make_blob_shadow(0.7))
	_part(PropFactory.blob(0, 0.04), Vector3(0, 0.62, 0), Vector3(0.41, 0.475, 0.37), SEFI_BODY)
	_part(PropFactory.blob(1, 0.02), Vector3(0, 0.52, 0.2), Vector3(0.28, 0.31, 0.18), SEFI_BELLY)
	# Cabeza con orejas de pluma.
	_part(PropFactory.blob(0, 0.03), Vector3(0, 1.22, 0), Vector3(0.38, 0.31, 0.33), SEFI_BODY)
	_part(PropFactory.blob(1, 0.02), Vector3(0, 1.2, 0.22), Vector3(0.3, 0.21, 0.12), SEFI_BELLY)
	for side: float in [-1.0, 1.0]:
		_part(PropFactory.cone(6), Vector3(side * 0.28, 1.56, -0.02), Vector3(0.1, 0.26, 0.08), SEFI_BODY.darkened(0.2), Vector3(0, 0, side * -0.35))
		# Ojos grandes y gafas redondas de latón.
		_part(PropFactory.blob(0, 0.0), Vector3(side * 0.15, 1.25, 0.34), Vector3(0.075, 0.075, 0.03), Color.WHITE)
		_part(PropFactory.blob(0, 0.0), Vector3(side * 0.15, 1.25, 0.38), Vector3(0.035, 0.04, 0.02), EYE)
		_part(_lens_ring(), Vector3(side * 0.15, 1.25, 0.4), Vector3.ONE * 0.1, BRASS, Vector3(PI * 0.5, 0, 0))
		# Alas y patas.
		_part(PropFactory.blob(2, 0.05), Vector3(side * 0.4, 0.66, -0.02), Vector3(0.1, 0.31, 0.23), SEFI_BODY.darkened(0.12), Vector3(0, 0, side * 0.18))
		_part(PropFactory.blob(3, 0.04), Vector3(side * 0.16, 0.06, 0.12), Vector3(0.08, 0.04, 0.1), SEFI_BEAK)
	_part(PropFactory.box(), Vector3(0, 1.25, 0.4), Vector3(0.1, 0.03, 0.03), BRASS)
	_part(PropFactory.cone(6), Vector3(0, 1.1, 0.42), Vector3(0.09, 0.16, 0.09), SEFI_BEAK, Vector3(PI, 0, 0))
	# Mapa enrollado bajo el ala izquierda (+X) y una pluma de escribir tras la oreja.
	_part(PropFactory.trunk(), Vector3(0.5, 0.62, 0.22), Vector3(0.11, 0.7, 0.11), PAPER, Vector3(0.0, 0.0, 1.2))
	_part(PropFactory.box(), Vector3(0.5, 0.62, 0.22), Vector3(0.05, 0.06, 0.24), Color(0.85, 0.35, 0.3))
	_part(PropFactory.cone(6), Vector3(-0.32, 1.62, -0.1), Vector3(0.05, 0.42, 0.03), Color(0.98, 0.98, 1.0), Vector3(0, 0, 0.5))
	# Bolsa de cartógrafa.
	_part(PropFactory.box(), Vector3(-0.38, 0.4, 0.2), Vector3(0.26, 0.24, 0.12), Color(0.62, 0.42, 0.26))
	_part(PropFactory.box(), Vector3(0.0, 0.8, 0.36), Vector3(0.05, 0.9, 0.03), Color(0.5, 0.33, 0.2), Vector3(0, 0, 0.75))


## Las piezas de más de 0,35 m llevan contorno.
func _part(mesh: Mesh, at: Vector3, scale_: Vector3, color: Color, rotation_: Vector3 = Vector3.ZERO) -> void:
	_parts.add_part(mesh, at, scale_, color, scale_.length() > 0.35, rotation_)


static var _ring_mesh: TorusMesh


## Aro de las gafas de Sefi, de radio 1,3–1,6 (con escala 0,1 queda en 0,13–0,16).
static func _lens_ring() -> Mesh:
	if _ring_mesh == null:
		_ring_mesh = TorusMesh.new()
		_ring_mesh.inner_radius = 1.3
		_ring_mesh.outer_radius = 1.6
		_ring_mesh.rings = 16
		_ring_mesh.ring_segments = 6
	return _ring_mesh
