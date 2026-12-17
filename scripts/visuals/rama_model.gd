class_name RamaModel
extends Node3D
## La Abuela Rama (docs/STORY.md §4): un árbol anciano del Bosque Esmeralda con
## cara amable, barba de musgo y copa de hojas. Con la Penumbra, las hojas están
## grises y los ojos casi cerrados; `set_vigor()` (0–1) las devuelve al verde
## y le abre los ojos. Respira despacio. Mira hacia +Z.

const BARK := Color(0.52, 0.4, 0.3)
const BARK_DARK := Color(0.38, 0.29, 0.22)
const MOSS := Color(0.42, 0.62, 0.3)
const LEAF_DIM := Color(0.56, 0.58, 0.54)
const LEAF_LIVE := Color(0.36, 0.74, 0.3)
const EYE := Color(0.12, 0.09, 0.08)
const FLOWER := Color(1.0, 0.72, 0.82)

var vigor: float = 0.0
var _crown: Node3D
var _leaf_material: ShaderMaterial
var _eyes: Array[MeshInstance3D] = []
var _time: float = 0.0
## Piezas fijas unidas (MergedParts, v0.69.0): las del tronco y las de la copa. Eran 31
## llamadas de dibujo.
var _trunk_parts := MergedParts.new(0.25)
var _crown_parts := MergedParts.new(0.25)


func _ready() -> void:
	_build()
	set_vigor(vigor, false)


func _process(delta: float) -> void:
	_time += delta
	if _crown:
		_crown.scale = Vector3.ONE * (1.0 + sin(_time * 1.3) * 0.02)
		_crown.rotation.z = sin(_time * 0.7) * 0.03


## Cuánta vida le ha vuelto (una hoguera = un tercio): hojas y ojos.
func set_vigor(amount: float, animated: bool = true) -> void:
	vigor = clampf(amount, 0.0, 1.0)
	if _leaf_material == null:
		return
	var color := LEAF_DIM.lerp(LEAF_LIVE, vigor)
	var open := lerpf(0.25, 1.0, vigor)
	if not animated:
		_leaf_material.set_shader_parameter(&"albedo", color)
		for eye in _eyes:
			eye.scale.y = 0.05 * open
		return
	var tween := create_tween().set_parallel(true)
	tween.tween_method(func(c: Color) -> void: _leaf_material.set_shader_parameter(&"albedo", c), _leaf_material.get_shader_parameter(&"albedo"), color, 1.2)
	for eye in _eyes:
		tween.tween_property(eye, "scale:y", 0.05 * open, 0.6)


func _build() -> void:
	add_child(ToonMaterials.make_blob_shadow(1.6))
	# Tronco ancho con raíces que se abren en el suelo.
	_part(self, PropFactory.trunk(), Vector3(0, 1.2, 0), Vector3(1.15, 2.4, 1.05), BARK)
	for i in 6:
		var angle := TAU * i / 6.0 + 0.3
		var direction := Vector3(cos(angle), 0, sin(angle))
		_part(self, PropFactory.blob(i % 4, 0.1), direction * 0.8 + Vector3(0, 0.12, 0), Vector3(0.62, 0.22, 0.3), BARK_DARK, Vector3(0, -angle, 0))
	# Cara: cejas de corteza, ojos (rendijas que se abren), nariz de nudo y boca.
	# (Baja en el tronco y por fuera de él: la copa no la tapa desde la cámara.)
	for side: float in [-1.0, 1.0]:
		_part(self, PropFactory.box(), Vector3(side * 0.24, 1.5, 0.89), Vector3(0.3, 0.08, 0.12), BARK_DARK, Vector3(0, 0, side * -0.25))
		# Los ojos van aparte: se abren con el vigor.
		var eye := MeshInstance3D.new()
		eye.mesh = PropFactory.blob(0, 0.02)
		eye.material_override = ToonMaterials.toon(EYE, 0.25, false)
		eye.position = Vector3(side * 0.24, 1.34, 0.91)
		eye.scale = Vector3(0.1, 0.05, 0.05)
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(eye)
		_eyes.append(eye)
	_part(self, PropFactory.blob(1), Vector3(0, 1.15, 0.96), Vector3(0.13, 0.15, 0.13), BARK.lightened(0.08))
	_part(self, PropFactory.box(), Vector3(0, 0.95, 0.97), Vector3(0.28, 0.05, 0.06), BARK_DARK)
	# Barba de musgo bajo la boca.
	for i in 5:
		var x := (i - 2) * 0.13
		_part(self, PropFactory.blob(i % 4, 0.1), Vector3(x, 0.72 - absf(x) * 0.5, 1.0 - absf(x) * 0.2), Vector3(0.09, 0.2 - absf(x) * 0.3, 0.07), MOSS)
	# Ramas y copa (las hojas comparten un material que cambia de color).
	_crown = Node3D.new()
	_crown.name = "Crown"
	_crown.position = Vector3(0, 2.7, -0.45)
	add_child(_crown)
	for side: float in [-1.0, 1.0]:
		_part(_crown, PropFactory.trunk(), Vector3(side * 0.7, 0.1, 0), Vector3(0.16, 1.4, 0.16), BARK, Vector3(0, 0, side * -0.95))
	_leaf_material = ToonMaterials.toon(LEAF_DIM, 0.3, true).duplicate() as ShaderMaterial
	var clumps := [[Vector3(0, 0.9, -0.1), 1.25], [Vector3(-1.1, 0.55, 0), 0.85], [Vector3(1.1, 0.6, 0), 0.9], [Vector3(-0.5, 1.4, -0.2), 0.8], [Vector3(0.6, 1.35, -0.1), 0.75]]
	# Las cinco matas en una malla, con el material que cambia de color.
	var leaves := []
	for i in clumps.size():
		leaves.append([PropFactory.blob(i % 4), Transform3D(Basis.from_scale(Vector3(1.0, 0.78, 0.95) * float(clumps[i][1])), clumps[i][0])])
	var crown_leaves := MeshInstance3D.new()
	crown_leaves.name = "Leaves"
	crown_leaves.mesh = PropFactory.merge(leaves)
	crown_leaves.material_override = _leaf_material
	crown_leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crown.add_child(crown_leaves)
	for i in 5:
		var angle := TAU * i / 5.0
		_part(_crown, PropFactory.flower(), Vector3(cos(angle) * 0.9, 1.2 + sin(angle * 2.0) * 0.3, sin(angle) * 0.6 + 0.5), Vector3.ONE * 1.6, FLOWER)
	_trunk_parts.build(self)
	_crown_parts.build(_crown)


## `parent`: el propio Rama (tronco) o `_crown` (copa, se mece). Las piezas de más de
## 0,4 m llevan contorno.
func _part(parent: Node3D, mesh: Mesh, at: Vector3, scale_: Vector3, color: Color, rotation_: Vector3 = Vector3.ZERO) -> void:
	(_crown_parts if parent == _crown else _trunk_parts).add_part(mesh, at, scale_, color, scale_.length() > 0.4, rotation_)
