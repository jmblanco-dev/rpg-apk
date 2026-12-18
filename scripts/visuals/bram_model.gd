class_name BramModel
extends Node3D
## Bram, el herrero de la Plaza del Corazón (docs/STORY.md §3): un tejón grandote con
## delantal de cuero, gafas de forja en la frente y el martillo en la mano. Está junto a
## su yunque y de vez en cuando da un par de golpes (sin partículas: el horno ya echa
## chispas). Hecho con piezas unidas en dos mallas (MergedParts, v0.69.0). Mira hacia +Z. Una «!» dorada
## flota encima cuando toca hablar con él (`set_mark`).
##
## Antes la «Forja de Bram» era sólo un yunque y un horno: no se veía quién mejoraba el
## equipo. Ahora hablar con él es lo que abre la forja (ArenaBuilder._build_forge).

const FUR := Color(0.42, 0.4, 0.44)
const FUR_DARK := Color(0.2, 0.19, 0.22)
const STRIPE := Color(0.96, 0.94, 0.9)
const NOSE := Color(0.12, 0.1, 0.12)
const EYE := Color(0.1, 0.08, 0.1)
const APRON := Color(0.55, 0.33, 0.18)
const STRAP := Color(0.36, 0.22, 0.12)
const IRON := Color(0.42, 0.44, 0.5)
const HANDLE := Color(0.6, 0.42, 0.26)
const GOGGLE := Color(0.86, 0.66, 0.3)
const GLASS := Color(0.55, 0.85, 0.95)
## Un golpe cada tanto: dos martillazos seguidos y una pausa.
const SWING_PERIOD := 3.2

var _body: Node3D
var _arm: Node3D
var _mark: Label3D
var _hint: Label3D
## v0.80.0: chispas del yunque en cada martillazo.
var _sparks: CPUParticles3D
var _was_down := false
var _time: float = 0.0
## Piezas que se están juntando (ver MergedParts): las del cuerpo y las del brazo.
var _body_parts := MergedParts.new(0.3)
var _arm_parts := MergedParts.new(0.3)


func _ready() -> void:
	add_child(ToonMaterials.make_blob_shadow(0.8))
	_body = Node3D.new()
	_body.name = "Body"
	add_child(_body)
	_build()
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
	_mark.position = Vector3(0, 2.15, 0)
	_mark.visible = false
	add_child(_mark)
	_hint = NpcBark.make_hint_label(2.15)
	add_child(_hint)
	_sparks = CPUParticles3D.new()
	_sparks.name = "AnvilSparks"
	_sparks.one_shot = true
	_sparks.emitting = false
	_sparks.amount = 10
	_sparks.lifetime = 0.45
	_sparks.explosiveness = 1.0
	_sparks.direction = Vector3(0, 1, 0)
	_sparks.spread = 70.0
	_sparks.initial_velocity_min = 1.6
	_sparks.initial_velocity_max = 3.2
	_sparks.gravity = Vector3(0, -7.0, 0)
	_sparks.scale_amount_min = 0.03
	_sparks.scale_amount_max = 0.06
	var spark_mesh := SphereMesh.new()
	spark_mesh.radius = 0.5
	spark_mesh.height = 1.0
	spark_mesh.radial_segments = 4
	spark_mesh.rings = 2
	spark_mesh.material = ToonMaterials.unshaded(Color(1.6, 0.85, 0.3), false, false)
	_sparks.mesh = spark_mesh
	add_child(_sparks)


func _process(delta: float) -> void:
	_time += delta
	_body.position.y = absf(sin(_time * 1.4)) * 0.02
	# Martillo: sube despacio y baja de golpe, dos veces, y descansa.
	var t := fmod(_time, SWING_PERIOD)
	var swing := 0.0
	if t < 1.2:
		var beat := fmod(t, 0.6) / 0.6
		swing = sin(beat * PI) if beat < 0.75 else 0.0
	_arm.rotation.x = -0.3 - swing * 1.3
	# El martillo toca el yunque cuando el arco acaba: chispas.
	var down := t < 1.2 and fmod(t, 0.6) / 0.6 >= 0.72
	if down and not _was_down and is_visible_in_tree():
		_sparks.global_position = _arm.to_global(Vector3(0, -0.38, 0.62))
		_sparks.restart()
	_was_down = down
	if _hint.visible:
		_hint.position.y = 2.15 + sin(_time * 3.0) * 0.06
	if _mark.visible:
		_mark.position.y = 2.15 + sin(_time * 3.0) * 0.06


func set_mark(on: bool) -> void:
	_mark.visible = on
	if on:
		_hint.visible = false


## v0.80.0: «+» verde cuando puedes mejorar algo en la forja (la «!» manda).
func set_hint(on: bool) -> void:
	if _hint:
		_hint.visible = on and not _mark.visible


func mark_height() -> float:
	return 2.15


func _build() -> void:
	# Cuerpo ancho y barriga con el delantal de cuero.
	_part(PropFactory.blob(0, 0.04), Vector3(0, 0.72, 0), Vector3(0.52, 0.56, 0.44), FUR)
	_part(PropFactory.box(), Vector3(0, 0.62, 0.36), Vector3(0.62, 0.78, 0.08), APRON)
	_part(PropFactory.box(), Vector3(0, 0.88, 0.4), Vector3(0.22, 0.14, 0.03), APRON.darkened(0.2))
	for side: float in [-1.0, 1.0]:
		_part(PropFactory.box(), Vector3(side * 0.2, 1.12, 0.26), Vector3(0.06, 0.4, 0.04), STRAP, false, Vector3(-0.4, 0, 0))
		# Patas cortas.
		_part(PropFactory.blob_lite(3, 0.04), Vector3(side * 0.22, 0.08, 0.1), Vector3(0.14, 0.08, 0.18), FUR_DARK)
	# Cabeza: gris con la franja blanca del tejón y antifaz oscuro.
	var head := Vector3(0, 1.42, 0.06)
	_part(PropFactory.blob(0, 0.03), head, Vector3(0.38, 0.32, 0.36), FUR)
	_part(PropFactory.blob(1, 0.02), head + Vector3(0, 0.04, 0.12), Vector3(0.11, 0.3, 0.26), STRIPE)
	_part(PropFactory.blob(1, 0.02), head + Vector3(0, -0.1, 0.26), Vector3(0.2, 0.13, 0.16), STRIPE)
	_part(PropFactory.blob_lite(0, 0.0), head + Vector3(0, -0.06, 0.42), Vector3(0.07, 0.05, 0.05), NOSE)
	for side: float in [-1.0, 1.0]:
		_part(PropFactory.blob_lite(2, 0.02), head + Vector3(side * 0.17, 0.0, 0.22), Vector3(0.1, 0.07, 0.1), FUR_DARK)
		_part(PropFactory.blob_lite(0, 0.0), head + Vector3(side * 0.15, 0.02, 0.32), Vector3(0.035, 0.04, 0.02), EYE)
		_part(PropFactory.blob_lite(0, 0.0), head + Vector3(side * 0.15 + 0.012, 0.035, 0.335), Vector3(0.012, 0.014, 0.01), Color.WHITE)
		_part(PropFactory.blob_lite(0, 0.03), head + Vector3(side * 0.3, 0.2, -0.04), Vector3(0.09, 0.08, 0.05), FUR_DARK)
		# Gafas de forja en la frente.
		_part(PropFactory.blob_lite(0, 0.0), head + Vector3(side * 0.11, 0.24, 0.24), Vector3(0.08, 0.07, 0.04), GOGGLE)
		_part(PropFactory.blob_lite(0, 0.0), head + Vector3(side * 0.11, 0.24, 0.27), Vector3(0.055, 0.05, 0.02), GLASS)
	_part(PropFactory.box(), head + Vector3(0, 0.24, 0.0), Vector3(0.74, 0.05, 0.5), STRAP)
	# Brazo izquierdo (+X) en jarras; el derecho (-X) lleva el martillo y se mueve.
	_part(PropFactory.blob(2, 0.04), Vector3(0.5, 0.86, 0.1), Vector3(0.12, 0.26, 0.12), FUR_DARK, false, Vector3(0, 0, 0.5))
	_arm = Node3D.new()
	_arm.name = "HammerArm"
	_arm.position = Vector3(-0.46, 1.08, 0.08)
	_body.add_child(_arm)
	_part(PropFactory.blob(2, 0.04), Vector3(0, -0.2, 0.06), Vector3(0.12, 0.26, 0.12), FUR_DARK, true)
	var hammer := Vector3(0, -0.38, 0.22)
	_part(PropFactory.box(), hammer + Vector3(0, 0, 0.16), Vector3(0.05, 0.05, 0.42), HANDLE, true)
	_part(PropFactory.box(), hammer + Vector3(0, 0, 0.4), Vector3(0.24, 0.13, 0.14), IRON, true)
	_body_parts.build(_body)
	_arm_parts.build(_arm)


## `on_arm`: pieza del brazo del martillo (se mueve con él). Las de más de 0,35 m llevan
## contorno.
func _part(mesh: Mesh, at: Vector3, scale_: Vector3, color: Color, on_arm: bool = false, rotation_: Vector3 = Vector3.ZERO) -> void:
	(_arm_parts if on_arm else _body_parts).add_part(mesh, at, scale_, color, scale_.length() > 0.35, rotation_)
