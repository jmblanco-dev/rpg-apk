class_name DunesNpcModel
extends Node3D
## Tamsa, la caravanera de las Dunas Doradas (fase D, docs/STORY.md §6.1 cap. 2), hecha
## con piezas como los vecinos del bosque: un fénec del desierto con orejas enormes (se
## leen en la silueta desde la cámara alta), pañuelo turquesa al cuello, chaleco de
## cuero con hebilla de latón y un bastón de caravana con una campanilla. Respira, mueve
## las orejas y mira hacia +Z. Una «!» dorada flota encima cuando tiene algo que contarte.

const EYE := Color(0.1, 0.08, 0.1)
const FUR := Color(0.95, 0.74, 0.46)
const FUR_LIGHT := Color(1.0, 0.93, 0.8)
const EAR_INNER := Color(1.0, 0.68, 0.62)
const SCARF := Color(0.2, 0.72, 0.72)
const VEST := Color(0.52, 0.33, 0.2)
const BRASS := Color(0.86, 0.66, 0.3)
const WOOD := Color(0.6, 0.42, 0.26)
const MARK_HEIGHT := 1.9

var _body: Node3D
var _ears: Array[MeshInstance3D] = []
var _mark: Label3D
var _time := 0.0


func _ready() -> void:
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
	_mark.position = Vector3(0, MARK_HEIGHT, 0)
	_mark.visible = false
	add_child(_mark)


func _process(delta: float) -> void:
	_time += delta
	_body.position.y = absf(sin(_time * 1.8)) * 0.025
	_body.rotation.z = sin(_time * 1.1) * 0.035
	# Las orejas se mueven a destiempo, como si escuchara la tormenta.
	for i in _ears.size():
		var side := -1.0 if i == 0 else 1.0
		_ears[i].rotation.z = side * (-0.38 + sin(_time * 2.3 + i * 1.7) * 0.07)
	if _mark.visible:
		_mark.position.y = MARK_HEIGHT + sin(_time * 3.0) * 0.06


## La «!» de encima: tiene una misión para ti o le toca hablar contigo.
func set_mark(on: bool) -> void:
	if _mark:
		_mark.visible = on


func is_marked() -> bool:
	return _mark != null and _mark.visible


func _build() -> void:
	add_child(ToonMaterials.make_blob_shadow(0.6))
	# Cuerpo con un abrigo de caravana de cuero, abierto por delante (barriga clara), y
	# un cinturón con hebilla de latón.
	_part(PropFactory.blob(0, 0.04), Vector3(0, 0.55, 0), Vector3(0.34, 0.42, 0.3), VEST)
	_part(PropFactory.blob(1, 0.02), Vector3(0, 0.56, 0.15), Vector3(0.19, 0.34, 0.17), FUR_LIGHT)
	_part(PropFactory.prism_column(1), Vector3(0, 0.42, 0), Vector3(0.335, 0.06, 0.3), VEST.darkened(0.35))
	_part(PropFactory.box(), Vector3(0, 0.42, 0.3), Vector3(0.1, 0.08, 0.04), BRASS)
	# Cabeza: hocico fino y orejas grandes.
	_part(PropFactory.blob(0, 0.03), Vector3(0, 1.1, 0.02), Vector3(0.3, 0.26, 0.27), FUR)
	_part(PropFactory.blob(1, 0.02), Vector3(0, 1.03, 0.2), Vector3(0.2, 0.15, 0.12), FUR_LIGHT)
	var snout := _part(PropFactory.cone(6), Vector3(0, 1.03, 0.36), Vector3(0.09, 0.16, 0.09), FUR_LIGHT)
	snout.rotation.x = PI * 0.5
	_part(PropFactory.blob(0, 0.0), Vector3(0, 1.04, 0.47), Vector3(0.04, 0.035, 0.03), EYE)
	for side: float in [-1.0, 1.0]:
		_part(PropFactory.blob(0, 0.0), Vector3(side * 0.12, 1.15, 0.26), Vector3(0.05, 0.06, 0.03), EYE)
		_part(PropFactory.blob(0, 0.0), Vector3(side * 0.12 + 0.02, 1.18, 0.285), Vector3(0.015, 0.018, 0.01), Color.WHITE)
		var ear := _part(PropFactory.cone(6), Vector3(side * 0.23, 1.47, -0.02), Vector3(0.19, 0.48, 0.06), FUR)
		ear.rotation.z = side * -0.38
		_ears.append(ear)
		var inner := _part(PropFactory.cone(6), Vector3(0, -0.04, 0.5), Vector3(0.6, 0.78, 0.4), EAR_INNER)
		inner.reparent(ear, false)
		inner.position = Vector3(0, -0.04, 0.55)
		inner.scale = Vector3(0.62, 0.8, 0.5)
		# Patas.
		_part(PropFactory.blob(3, 0.04), Vector3(side * 0.14, 0.06, 0.08), Vector3(0.08, 0.05, 0.11), VEST.darkened(0.2))
	# Pañuelo turquesa al cuello con la punta colgando.
	_part(PropFactory.blob(2, 0.03), Vector3(0, 0.88, 0.02), Vector3(0.28, 0.1, 0.26), SCARF)
	var tip := _part(PropFactory.cone(6), Vector3(0.08, 0.76, 0.24), Vector3(0.1, 0.18, 0.05), SCARF)
	tip.rotation = Vector3(0.0, 0.0, PI + 0.3)
	# Cola gorda y clara por detrás.
	var tail := _part(PropFactory.blob(1, 0.03), Vector3(0.18, 0.32, -0.32), Vector3(0.14, 0.14, 0.3), FUR)
	tail.rotation = Vector3(0.6, 0.5, 0.0)
	_part(PropFactory.blob(0, 0.02), Vector3(0.28, 0.42, -0.52), Vector3(0.09, 0.09, 0.1), FUR_LIGHT)
	# Bastón de caravana con una campanilla de latón (lado -X visto desde la cámara).
	var staff := _part(PropFactory.box(), Vector3(-0.4, 0.7, 0.14), Vector3(0.045, 1.4, 0.045), WOOD)
	staff.rotation.z = 0.08
	_part(PropFactory.box(), Vector3(-0.46, 1.4, 0.14), Vector3(0.2, 0.035, 0.035), WOOD)
	var bell := _part(PropFactory.cone(8), Vector3(-0.54, 1.27, 0.14), Vector3(0.09, 0.12, 0.09), BRASS)
	bell.material_override = ToonMaterials.toon(BRASS, 0.4, true, Color.BLACK, 1.0, 0.6)
	# Brazo que sujeta el bastón.
	var arm := _part(PropFactory.blob(1, 0.03), Vector3(-0.3, 0.68, 0.1), Vector3(0.08, 0.2, 0.08), FUR)
	arm.rotation.z = -0.5


func _part(mesh: Mesh, at: Vector3, scale_: Vector3, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = ToonMaterials.toon(color, 0.3, scale_.length() > 0.35)
	instance.position = at
	instance.scale = scale_
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(instance)
	return instance
