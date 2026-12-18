class_name ForestNpcModel
extends Node3D
## Vecinos del Bosque Esmeralda (docs/STORY.md §4 y §8.2), hechos con piezas:
##  - **Pip**: un duendecillo redondo con gorro de hoja que lleva un farol en un
##    palo. El farol está apagado hasta que le devuelves las luciérnagas.
##  - **Sefi**: la cartógrafa, una lechuza con gafas redondas, un mapa enrollado
##    bajo el ala y una pluma de escribir.
##  - **Brezo** (v0.75.0): una eriza herbolaria con púas, delantal y una cesta de hierbas.
##  - **Tilo** (v0.75.0): un sapito turquesa claro (contra la hierba), con un palo de espada.
##  - **Abuelo Cano** (v0.75.0): una tortuga anciana con caparazón, barba y bastón.
##  - **Malva** (v0.79.0): la boticaria de la Plaza, una caracola menta con la concha
##    ámbar cargada de frascos, delantal y un mortero en la mano.
## Se balancean un poco (respiran) y miran hacia +Z. Una «!» dorada flota encima
## cuando tienen algo que contarte (`set_mark`).

enum Who { PIP, SEFI, BREZO, TILO, CANO, MALVA }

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
var _hint: Label3D
## Malva (v0.80.0): la mano del mortero, que gira, y un soplo verde de vez en cuando.
var _pestle: Node3D
var _puff: CPUParticles3D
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
	match who:
		Who.PIP:
			_build_pip()
		Who.SEFI:
			_build_sefi()
		Who.BREZO:
			_build_brezo()
		Who.TILO:
			_build_tilo()
		Who.CANO:
			_build_cano()
		Who.MALVA:
			_build_malva()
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
	_mark.position = Vector3(0, mark_height(), 0)
	_mark.visible = false
	add_child(_mark)
	_hint = NpcBark.make_hint_label(mark_height())
	add_child(_hint)
	if who == Who.MALVA:
		_build_pestle()


func _process(delta: float) -> void:
	_time += delta
	var lively := who in [Who.PIP, Who.TILO]
	_body.position.y = absf(sin(_time * (3.2 if lively else 1.6))) * (0.05 if lively else 0.02)
	_body.rotation.z = sin(_time * (1.1 if who != Who.CANO else 0.6)) * 0.04
	if _mark.visible:
		_mark.position.y = mark_height() + sin(_time * 3.0) * 0.06
	if _hint.visible:
		_hint.position.y = mark_height() + sin(_time * 3.0) * 0.06
	if _pestle:
		_pestle.rotation.y = _time * 2.6
		_body.rotation.x = sin(_time * 2.6) * 0.03
		if fmod(_time, 4.0) < delta and is_visible_in_tree():
			_puff.restart()


func mark_height() -> float:
	match who:
		Who.PIP, Who.TILO:
			return 1.55
		Who.BREZO, Who.CANO:
			return 1.75
		Who.MALVA:
			return 1.7
	return 1.95


## La «!» de encima: tiene una misión para ti o le toca hablar contigo.
func set_mark(on: bool) -> void:
	if _mark:
		_mark.visible = on
		if on and _hint:
			_hint.visible = false


## v0.80.0: «+» verde de «puedes mejorar o comprar algo» (la «!» manda).
func set_hint(on: bool) -> void:
	if _hint:
		_hint.visible = on and not (_mark and _mark.visible)


func _build_pestle() -> void:
	var mortar := Vector3(0.3, 0.62, 0.32)
	_pestle = Node3D.new()
	_pestle.name = "Pestle"
	_pestle.position = mortar + Vector3(0, 0.06, 0)
	_body.add_child(_pestle)
	var stick := MeshInstance3D.new()
	stick.mesh = PropFactory.box()
	stick.material_override = ToonMaterials.toon(Color(0.82, 0.8, 0.84), 0.3, false)
	stick.scale = Vector3(0.035, 0.22, 0.035)
	stick.position = Vector3(0.03, 0.08, 0)
	stick.rotation.z = -0.35
	stick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pestle.add_child(stick)
	_puff = CPUParticles3D.new()
	_puff.one_shot = true
	_puff.emitting = false
	_puff.amount = 6
	_puff.lifetime = 1.2
	_puff.explosiveness = 0.8
	_puff.direction = Vector3(0, 1, 0)
	_puff.spread = 25.0
	_puff.initial_velocity_min = 0.3
	_puff.initial_velocity_max = 0.6
	_puff.gravity = Vector3(0, 0.25, 0)
	_puff.scale_amount_min = 0.06
	_puff.scale_amount_max = 0.12
	var bubble := SphereMesh.new()
	bubble.radius = 0.5
	bubble.height = 1.0
	bubble.radial_segments = 6
	bubble.rings = 3
	bubble.material = ToonMaterials.unshaded(Color(0.6, 1.2, 0.6, 0.8))
	_puff.mesh = bubble
	_puff.position = mortar + Vector3(0, 0.12, 0)
	_body.add_child(_puff)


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
	_part(PropFactory.blob_mid(0, 0.04), Vector3(0, 0.42, 0), Vector3(0.31, 0.3, 0.28), PIP_BODY)
	_part(PropFactory.blob_mid(1, 0.02), Vector3(0, 0.5, 0.2), Vector3(0.21, 0.18, 0.1), PIP_FACE)
	for side: float in [-1.0, 1.0]:
		_part(PropFactory.blob_lite(0, 0.0), Vector3(side * 0.1, 0.54, 0.3), Vector3(0.04, 0.055, 0.025), EYE)
		_part(PropFactory.blob_lite(0, 0.0), Vector3(side * 0.1 + 0.025, 0.575, 0.33), Vector3(0.013, 0.015, 0.01), Color.WHITE)
		_part(PropFactory.blob_lite(2, 0.02), Vector3(side * 0.19, 0.45, 0.28), Vector3(0.03, 0.018, 0.01), Color(1.0, 0.62, 0.7))
		# Pies y orejas de hoja.
		_part(PropFactory.blob_lite(3, 0.04), Vector3(side * 0.16, 0.06, 0.08), Vector3(0.08, 0.05, 0.1), PIP_BODY.darkened(0.15))
		_part(PropFactory.cone(6), Vector3(side * 0.3, 0.72, 0), Vector3(0.1, 0.28, 0.05), PIP_LEAF, Vector3(0, 0, side * -1.0))
	_part(PropFactory.box(), Vector3(0, 0.42, 0.33), Vector3(0.09, 0.03, 0.02), EYE.lightened(0.2))
	# Gorro: una hoja grande con el rabito hacia arriba.
	_part(PropFactory.blob_mid(2, 0.03), Vector3(0, 0.86, -0.02), Vector3(0.26, 0.1, 0.25), PIP_LEAF, Vector3(-0.15, 0, 0))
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
	_part(PropFactory.blob_mid(0, 0.04), Vector3(0, 0.62, 0), Vector3(0.41, 0.475, 0.37), SEFI_BODY)
	_part(PropFactory.blob_mid(1, 0.02), Vector3(0, 0.52, 0.2), Vector3(0.28, 0.31, 0.18), SEFI_BELLY)
	# Cabeza con orejas de pluma.
	_part(PropFactory.blob_mid(0, 0.03), Vector3(0, 1.22, 0), Vector3(0.38, 0.31, 0.33), SEFI_BODY)
	_part(PropFactory.blob_mid(1, 0.02), Vector3(0, 1.2, 0.22), Vector3(0.3, 0.21, 0.12), SEFI_BELLY)
	for side: float in [-1.0, 1.0]:
		_part(PropFactory.cone(6), Vector3(side * 0.28, 1.56, -0.02), Vector3(0.1, 0.26, 0.08), SEFI_BODY.darkened(0.2), Vector3(0, 0, side * -0.35))
		# Ojos grandes y gafas redondas de latón.
		_part(PropFactory.blob_lite(0, 0.0), Vector3(side * 0.15, 1.25, 0.34), Vector3(0.075, 0.075, 0.03), Color.WHITE)
		_part(PropFactory.blob_lite(0, 0.0), Vector3(side * 0.15, 1.25, 0.38), Vector3(0.035, 0.04, 0.02), EYE)
		_part(_lens_ring(), Vector3(side * 0.15, 1.25, 0.4), Vector3.ONE * 0.1, BRASS, Vector3(PI * 0.5, 0, 0))
		# Alas y patas.
		_part(PropFactory.blob_mid(2, 0.05), Vector3(side * 0.4, 0.66, -0.02), Vector3(0.1, 0.31, 0.23), SEFI_BODY.darkened(0.12), Vector3(0, 0, side * 0.18))
		_part(PropFactory.blob_lite(3, 0.04), Vector3(side * 0.16, 0.06, 0.12), Vector3(0.08, 0.04, 0.1), SEFI_BEAK)
	_part(PropFactory.box(), Vector3(0, 1.25, 0.4), Vector3(0.1, 0.03, 0.03), BRASS)
	_part(PropFactory.cone(6), Vector3(0, 1.1, 0.42), Vector3(0.09, 0.16, 0.09), SEFI_BEAK, Vector3(PI, 0, 0))
	# Mapa enrollado bajo el ala izquierda (+X) y una pluma de escribir tras la oreja.
	_part(PropFactory.trunk(), Vector3(0.5, 0.62, 0.22), Vector3(0.11, 0.7, 0.11), PAPER, Vector3(0.0, 0.0, 1.2))
	_part(PropFactory.box(), Vector3(0.5, 0.62, 0.22), Vector3(0.05, 0.06, 0.24), Color(0.85, 0.35, 0.3))
	_part(PropFactory.cone(6), Vector3(-0.32, 1.62, -0.1), Vector3(0.05, 0.42, 0.03), Color(0.98, 0.98, 1.0), Vector3(0, 0, 0.5))
	# Bolsa de cartógrafa.
	_part(PropFactory.box(), Vector3(-0.38, 0.4, 0.2), Vector3(0.26, 0.24, 0.12), Color(0.62, 0.42, 0.26))
	_part(PropFactory.box(), Vector3(0.0, 0.8, 0.36), Vector3(0.05, 0.9, 0.03), Color(0.5, 0.33, 0.2), Vector3(0, 0, 0.75))


func _build_brezo() -> void:
	var quills := Color(0.42, 0.3, 0.24)
	var fur := Color(0.93, 0.8, 0.62)
	var apron := Color(0.96, 0.55, 0.42)
	add_child(ToonMaterials.make_blob_shadow(0.55))
	_part(PropFactory.blob_mid(0, 0.04), Vector3(0, 0.5, 0), Vector3(0.36, 0.4, 0.33), fur)
	# Púas: conos inclinados hacia atrás sobre la espalda y la cabeza.
	for row in 3:
		for k in 7:
			var angle := -1.35 + k * 0.45
			var lift := 0.42 + row * 0.26
			var at := Vector3(sin(angle) * (0.34 - row * 0.05), lift + cos(angle) * 0.18, -0.2 + row * 0.02)
			_part(PropFactory.cone(4), at, Vector3(0.09, 0.36, 0.09), quills.darkened(row * 0.08), Vector3(-1.3 + row * 0.25, 0, -angle * 0.7))
	_part(PropFactory.blob_mid(1, 0.03), Vector3(0, 0.98, 0.02), Vector3(0.27, 0.24, 0.25), fur)
	_part(PropFactory.cone(6), Vector3(0, 0.95, 0.3), Vector3(0.08, 0.16, 0.08), fur.darkened(0.1), Vector3(PI * 0.5, 0, 0))
	_part(PropFactory.blob_lite(0, 0.0), Vector3(0, 0.95, 0.4), Vector3(0.04, 0.035, 0.03), EYE)
	for side: float in [-1.0, 1.0]:
		_part(PropFactory.blob_lite(0, 0.0), Vector3(side * 0.1, 1.04, 0.24), Vector3(0.035, 0.045, 0.02), EYE)
		_part(PropFactory.blob_lite(2, 0.02), Vector3(side * 0.17, 0.95, 0.22), Vector3(0.035, 0.02, 0.01), Color(1.0, 0.6, 0.62))
		_part(PropFactory.blob_lite(3, 0.04), Vector3(side * 0.15, 0.06, 0.1), Vector3(0.08, 0.05, 0.1), quills)
		_part(PropFactory.blob_lite(0, 0.03), Vector3(side * 0.18, 1.2, -0.02), Vector3(0.07, 0.07, 0.04), quills)
	# Delantal y pañuelo.
	_part(PropFactory.box(), Vector3(0, 0.45, 0.3), Vector3(0.42, 0.42, 0.04), apron, Vector3(0.1, 0, 0))
	_part(PropFactory.box(), Vector3(0, 0.72, 0.28), Vector3(0.5, 0.06, 0.05), apron.darkened(0.2))
	# Cesta de hierbas en el brazo (+X) con brotes que asoman.
	var basket := Vector3(0.42, 0.42, 0.14)
	_part(PropFactory.trunk(), basket, Vector3(0.2, 0.18, 0.2), Color(0.72, 0.52, 0.3))
	_part(PropFactory.box(), basket + Vector3(0, 0.2, 0), Vector3(0.03, 0.2, 0.24), Color(0.6, 0.42, 0.24))
	for k in 3:
		_part(PropFactory.cone(4), basket + Vector3(-0.06 + k * 0.06, 0.16, 0.0), Vector3(0.05, 0.16, 0.05), Color(0.55, 0.85, 0.4).darkened(k * 0.1))


func _build_tilo() -> void:
	var skin := Color(0.42, 0.88, 0.82)
	var belly := Color(0.98, 0.95, 0.72)
	add_child(ToonMaterials.make_blob_shadow(0.42))
	_part(PropFactory.blob_mid(0, 0.04), Vector3(0, 0.36, 0), Vector3(0.3, 0.26, 0.28), skin)
	_part(PropFactory.blob_mid(1, 0.02), Vector3(0, 0.32, 0.16), Vector3(0.22, 0.18, 0.12), belly)
	_part(PropFactory.blob_mid(0, 0.03), Vector3(0, 0.72, 0.02), Vector3(0.3, 0.2, 0.26), skin)
	for side: float in [-1.0, 1.0]:
		# Ojos saltones encima de la cabeza.
		_part(PropFactory.blob_lite(0, 0.0), Vector3(side * 0.13, 0.9, 0.08), Vector3(0.09, 0.09, 0.08), skin.lightened(0.1))
		_part(PropFactory.blob_lite(0, 0.0), Vector3(side * 0.13, 0.91, 0.15), Vector3(0.06, 0.065, 0.03), Color.WHITE)
		_part(PropFactory.blob_lite(0, 0.0), Vector3(side * 0.13, 0.91, 0.18), Vector3(0.03, 0.035, 0.015), EYE)
		_part(PropFactory.blob_lite(2, 0.02), Vector3(side * 0.2, 0.68, 0.2), Vector3(0.035, 0.02, 0.01), Color(1.0, 0.6, 0.66))
		_part(PropFactory.blob_lite(3, 0.04), Vector3(side * 0.17, 0.05, 0.12), Vector3(0.1, 0.04, 0.12), skin.darkened(0.15))
	_part(PropFactory.box(), Vector3(0, 0.64, 0.27), Vector3(0.16, 0.025, 0.02), EYE.lightened(0.25))
	# Casco de cáscara de bellota y un palo que hace de espada (en la mano -X).
	_part(PropFactory.blob_mid(2, 0.02), Vector3(0, 0.86, -0.04), Vector3(0.22, 0.1, 0.2), Color(0.66, 0.44, 0.24))
	_part(PropFactory.cone(4), Vector3(0, 0.98, -0.05), Vector3(0.03, 0.08, 0.03), Color(0.45, 0.3, 0.18))
	_part(PropFactory.box(), Vector3(-0.32, 0.5, 0.2), Vector3(0.04, 0.6, 0.04), Color(0.62, 0.44, 0.26), Vector3(0.25, 0, 0.35))
	_part(PropFactory.box(), Vector3(-0.27, 0.34, 0.15), Vector3(0.18, 0.035, 0.035), Color(0.55, 0.38, 0.22), Vector3(0, 0, 0.35))
	# Capa corta (una hoja) a la espalda.
	_part(PropFactory.blob_mid(2, 0.03), Vector3(0, 0.45, -0.22), Vector3(0.24, 0.26, 0.05), Color(1.0, 0.72, 0.3))


func _build_cano() -> void:
	var skin := Color(0.72, 0.78, 0.58)
	var shell := Color(0.5, 0.36, 0.26)
	var beard := Color(0.96, 0.96, 0.94)
	add_child(ToonMaterials.make_blob_shadow(0.65))
	# Caparazón bajo y ancho con placas claras encima.
	_part(PropFactory.blob_mid(0, 0.05), Vector3(0, 0.62, -0.08), Vector3(0.46, 0.4, 0.42), shell)
	for k in 5:
		var angle := TAU * k / 5.0
		_part(PropFactory.prism_column(k % 3), Vector3(cos(angle) * 0.22, 0.92, -0.08 + sin(angle) * 0.2), Vector3(0.12, 0.04, 0.12), shell.lightened(0.25), Vector3(0.3 * sin(angle), 0, -0.3 * cos(angle)))
	_part(PropFactory.blob_mid(1, 0.03), Vector3(0, 0.5, 0.22), Vector3(0.3, 0.32, 0.14), Color(0.9, 0.82, 0.58))
	_part(PropFactory.blob_mid(0, 0.03), Vector3(0, 1.08, 0.18), Vector3(0.22, 0.2, 0.22), skin)
	for side: float in [-1.0, 1.0]:
		_part(PropFactory.blob_lite(0, 0.0), Vector3(side * 0.08, 1.12, 0.37), Vector3(0.03, 0.02, 0.015), EYE)
		# Cejas blancas y pobladas.
		_part(PropFactory.box(), Vector3(side * 0.09, 1.17, 0.36), Vector3(0.09, 0.03, 0.03), beard, Vector3(0, 0, side * -0.25))
		_part(PropFactory.blob_lite(3, 0.04), Vector3(side * 0.22, 0.08, 0.12), Vector3(0.12, 0.08, 0.13), skin.darkened(0.1))
	_part(PropFactory.cone(6), Vector3(0, 0.92, 0.32), Vector3(0.12, 0.24, 0.08), beard, Vector3(PI, 0, 0))
	# Bastón nudoso en la mano +X.
	_part(PropFactory.box(), Vector3(0.42, 0.62, 0.26), Vector3(0.05, 1.2, 0.05), Color(0.48, 0.34, 0.22), Vector3(0, 0, -0.08))
	_part(PropFactory.blob_lite(2, 0.03), Vector3(0.37, 1.24, 0.26), Vector3(0.08, 0.07, 0.08), Color(0.48, 0.34, 0.22))
	# Sombrero de paja ancho (se lee bien desde arriba) con una cinta.
	var straw := Color(0.95, 0.82, 0.45)
	_part(PropFactory.prism_column(2), Vector3(0, 1.26, 0.16), Vector3(0.36, 0.03, 0.36), straw, Vector3(0.12, 0, 0))
	_part(PropFactory.prism_column(1), Vector3(0, 1.34, 0.15), Vector3(0.17, 0.12, 0.17), straw.darkened(0.06), Vector3(0.12, 0, 0))
	_part(PropFactory.prism_column(0), Vector3(0, 1.3, 0.155), Vector3(0.18, 0.035, 0.18), Color(0.85, 0.36, 0.34), Vector3(0.12, 0, 0))


func _build_malva() -> void:
	var skin := Color(0.62, 0.88, 0.76)
	var shell := Color(0.95, 0.6, 0.3)
	var apron := Color(0.98, 0.9, 0.8)
	var trim := Color(0.85, 0.42, 0.62)
	add_child(ToonMaterials.make_blob_shadow(0.55))
	# Pie largo de caracol y el cuerpo que se levanta delante.
	_part(PropFactory.blob_mid(0, 0.03), Vector3(0, 0.13, 0.05), Vector3(0.26, 0.14, 0.52), skin.darkened(0.08))
	_part(PropFactory.blob_mid(1, 0.03), Vector3(0, 0.52, 0.2), Vector3(0.22, 0.36, 0.2), skin)
	_part(PropFactory.blob_mid(0, 0.02), Vector3(0, 0.96, 0.24), Vector3(0.23, 0.21, 0.21), skin)
	for side: float in [-1.0, 1.0]:
		# Ojos en lo alto de sus antenas.
		_part(PropFactory.box(), Vector3(side * 0.08, 1.2, 0.24), Vector3(0.035, 0.3, 0.035), skin, Vector3(0, 0, -side * 0.2))
		_part(PropFactory.blob_lite(0, 0.0), Vector3(side * 0.11, 1.36, 0.25), Vector3(0.07, 0.07, 0.07), Color.WHITE)
		_part(PropFactory.blob_lite(0, 0.0), Vector3(side * 0.11, 1.36, 0.31), Vector3(0.035, 0.04, 0.02), EYE)
		_part(PropFactory.blob_lite(2, 0.02), Vector3(side * 0.13, 0.93, 0.43), Vector3(0.04, 0.025, 0.01), Color(1.0, 0.6, 0.66))
	_part(PropFactory.box(), Vector3(0, 0.9, 0.45), Vector3(0.1, 0.02, 0.02), EYE.lightened(0.3))
	# Concha ámbar con su espiral (anillos más oscuros a cada lado).
	_part(PropFactory.blob_mid(1, 0.02), Vector3(0, 0.6, -0.22), Vector3(0.25, 0.42, 0.42), shell)
	for side: float in [-1.0, 1.0]:
		for k in 3:
			var r := 0.34 - k * 0.1
			_part(PropFactory.prism_column(2), Vector3(side * (0.24 + k * 0.012), 0.62 + k * 0.02, -0.22 - k * 0.02), Vector3(r, 0.025, r), shell.darkened(0.18 + k * 0.08), Vector3(0, 0, PI * 0.5))
	# Frascos atados a la concha: rojo (vida) y azul (maná), con correa.
	_part(PropFactory.box(), Vector3(0, 1.0, -0.22), Vector3(0.5, 0.04, 0.06), Color(0.55, 0.36, 0.24))
	for spot: Array in [[Vector3(-0.13, 1.1, -0.22), Color(1.0, 0.32, 0.4)], [Vector3(0.13, 1.1, -0.22), Color(0.36, 0.58, 1.0)], [Vector3(0.0, 1.13, -0.3), Color(0.5, 0.95, 0.55)]]:
		_part(PropFactory.crystal(), spot[0], Vector3(0.07, 0.13, 0.07), spot[1])
	# Delantal con ribete y un bolsillo con una cuchara de madera.
	_part(PropFactory.box(), Vector3(0, 0.5, 0.37), Vector3(0.32, 0.4, 0.04), apron, Vector3(0.12, 0, 0))
	_part(PropFactory.box(), Vector3(0, 0.71, 0.36), Vector3(0.36, 0.05, 0.05), trim)
	_part(PropFactory.box(), Vector3(0.08, 0.42, 0.4), Vector3(0.12, 0.1, 0.03), trim.lightened(0.2), Vector3(0.12, 0, 0))
	_part(PropFactory.box(), Vector3(0.1, 0.5, 0.41), Vector3(0.025, 0.2, 0.02), Color(0.72, 0.52, 0.3), Vector3(0.12, 0, 0.2))
	# Mortero de piedra en la mano (+X) con su mano de mortero.
	var mortar := Vector3(0.3, 0.62, 0.32)
	_part(PropFactory.trunk(), mortar, Vector3(0.12, 0.1, 0.12), Color(0.72, 0.72, 0.76))
	_part(PropFactory.prism_column(2), mortar + Vector3(0, 0.05, 0), Vector3(0.1, 0.01, 0.1), Color(0.55, 0.85, 0.45))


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
