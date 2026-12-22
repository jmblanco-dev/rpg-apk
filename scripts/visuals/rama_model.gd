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
const LANTERN := Color(1.0, 0.8, 0.42)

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
	add_child(ToonMaterials.make_blob_shadow(2.0))
	# v1.0: un árbol anciano de verdad. El tronco son tres tramos nudosos que se tuercen un
	# poco, con contrafuertes de raíz que se hunden en el suelo y un hueco oscuro a la espalda.
	var body := PropFactory._limb(Vector3.ZERO, Vector3(0.0, 2.7, -0.18), 1.02, 0.6, 10)
	_trunk_parts.add(body[0], body[1], BARK, true)
	# El pie se ensancha (sin escalón entre el tronco y las raíces) y un par de nudos.
	_part(self, PropFactory.blob_mid(2, 0.18), Vector3(0, 0.12, 0), Vector3(1.22, 0.42, 1.15), BARK_DARK)
	_part(self, PropFactory.blob_mid(1, 0.2), Vector3(-0.78, 1.55, 0.2), Vector3(0.2, 0.24, 0.2), BARK_DARK)
	_part(self, PropFactory.blob_mid(3, 0.2), Vector3(0.74, 0.95, -0.35), Vector3(0.18, 0.2, 0.18), BARK_DARK)
	# Contrafuertes: raíces gruesas que bajan del tronco al suelo y se abren.
	for i in 6:
		var angle := TAU * i / 6.0 + 0.5
		var out := Vector3(cos(angle), 0, sin(angle))
		var reach := 1.3 + (i % 3) * 0.18
		var a := PropFactory._limb(out * 0.7 + Vector3(0, 0.45, 0), out * reach + Vector3(0, 0.02, 0), 0.32, 0.13, 6)
		_trunk_parts.add(a[0], a[1], BARK_DARK if i % 2 == 0 else BARK, true)
	# Musgo sobre las raíces y un chal de musgo sobre los «hombros».
	for i in 5:
		var angle := TAU * i / 5.0 + 0.9
		var out := Vector3(cos(angle), 0, sin(angle))
		_part(self, PropFactory.blob_mid(i % 4, 0.2), out * 0.95 + Vector3(0, 0.28, 0), Vector3(0.36, 0.13, 0.3), MOSS, Vector3(0, -angle, 0))
	for side: float in [-1.0, 1.0]:
		_part(self, PropFactory.blob_mid(1 if side > 0 else 2, 0.2), Vector3(side * 0.5, 2.2, 0.05), Vector3(0.42, 0.2, 0.5), MOSS, Vector3(0, 0, side * -0.45))
	_part(self, PropFactory.blob_mid(3, 0.2), Vector3(0, 2.42, -0.1), Vector3(0.6, 0.18, 0.5), MOSS.darkened(0.08))
	# El hueco de la espalda.
	_part(self, PropFactory.blob_mid(0, 0.1), Vector3(-0.1, 0.55, -0.84), Vector3(0.24, 0.42, 0.1), Color(0.14, 0.09, 0.07))
	# Cara: anillos claros de mejillas, cejas de corteza gruesas, ojos (rendijas que se
	# abren), nariz de nudo, boca que sonríe y barba de musgo larga. Grande: se lee desde
	# la cámara del juego a pesar de la copa.
	for side: float in [-1.0, 1.0]:
		_part(self, PropFactory.box(), Vector3(side * 0.27, 1.6, 0.9), Vector3(0.38, 0.11, 0.16), BARK_DARK, Vector3(0, 0, side * -0.3))
		var eye := MeshInstance3D.new()
		eye.mesh = PropFactory.blob_mid(0, 0.02)
		eye.material_override = ToonMaterials.toon(EYE, 0.25, false)
		eye.position = Vector3(side * 0.27, 1.42, 0.9)
		eye.scale = Vector3(0.13, 0.05, 0.05)
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(eye)
		_eyes.append(eye)
	_part(self, PropFactory.blob_mid(1), Vector3(0, 1.22, 0.95), Vector3(0.15, 0.17, 0.15), BARK.lightened(0.1))
	for k in 5:
		var x := (k - 2) * 0.075
		_part(self, PropFactory.box(), Vector3(x, 0.99 + absf(x) * 0.55, 0.91), Vector3(0.09, 0.05, 0.08), BARK_DARK, Vector3(0, 0, -x * 4.0))
	for i in 7:
		var x := (i - 3) * 0.11
		var hang := 0.32 - absf(x) * 0.55
		_part(self, PropFactory.blob_mid(i % 4, 0.15), Vector3(x, 0.78 - hang * 0.5, 0.92 - absf(x) * 0.25), Vector3(0.08, hang, 0.07), MOSS if i % 2 == 0 else MOSS.lightened(0.1))
	# Setas y flores al pie, entre las raíces.
	for i in 4:
		var angle := TAU * i / 4.0 + 1.6
		var out := Vector3(cos(angle), 0, sin(angle))
		_part(self, PropFactory.toadstool(FLOWER.darkened(0.25) if i % 2 == 0 else Color(0.95, 0.62, 0.3)), out * 1.25, Vector3.ONE * (0.32 + i * 0.05), Color.WHITE)
	# Ramas y copa (se mecen; las hojas comparten un material que cambia de color).
	_crown = Node3D.new()
	_crown.name = "Crown"
	_crown.position = Vector3(0, 2.6, -0.2)
	add_child(_crown)
	# Dos brazos que se abren hacia los lados, con codo, y un tercero hacia atrás.
	var arms := [[Vector3(0.2, -0.2, 0), Vector3(1.05, 0.25, 0.15), Vector3(1.75, 0.15, 0.45)], [Vector3(-0.2, -0.2, 0), Vector3(-1.0, 0.35, 0.05), Vector3(-1.6, 0.75, -0.1)], [Vector3(0, -0.1, -0.1), Vector3(0.1, 0.6, -0.7), Vector3(-0.2, 1.0, -1.1)]]
	for arm: Array in arms:
		for j in 2:
			var piece := PropFactory._limb(arm[j], arm[j + 1], 0.24 - j * 0.08, 0.15 - j * 0.07, 6)
			_crown_parts.add(piece[0], piece[1], BARK, true)
	# Musgo que cuelga de las ramas.
	for hang: Array in [[Vector3(1.3, 0.05, 0.3), 0.55], [Vector3(-1.25, 0.35, 0.0), 0.45], [Vector3(0.6, 0.05, 0.1), 0.35]]:
		_part(_crown, PropFactory.box(), hang[0] - Vector3(0, float(hang[1]) * 0.5, 0), Vector3(0.06, hang[1], 0.06), MOSS.lightened(0.08))
	_leaf_material = ToonMaterials.toon(LEAF_DIM, 0.3, true).duplicate() as ShaderMaterial
	var clumps := [[Vector3(0, 1.25, -0.45), 1.3], [Vector3(-1.35, 0.95, -0.2), 0.95], [Vector3(1.45, 0.75, 0.05), 0.95],
		[Vector3(-0.65, 1.75, -0.7), 0.85], [Vector3(0.75, 1.7, -0.65), 0.85], [Vector3(-0.1, 1.0, -1.25), 0.9],
		[Vector3(1.9, 0.35, 0.5), 0.55], [Vector3(-1.95, 0.85, 0.15), 0.5]]
	var leaves := []
	for i in clumps.size():
		leaves.append([PropFactory.blob_mid(i % 4, 0.16), Transform3D(Basis.from_scale(Vector3(1.0, 0.72, 0.95) * float(clumps[i][1])), clumps[i][0])])
	var crown_leaves := MeshInstance3D.new()
	crown_leaves.name = "Leaves"
	crown_leaves.mesh = PropFactory.merge(leaves)
	crown_leaves.material_override = _leaf_material
	crown_leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crown.add_child(crown_leaves)
	for i in 7:
		var angle := TAU * i / 7.0
		_part(_crown, PropFactory.flower(), Vector3(cos(angle) * 1.3, 1.45 + sin(angle * 2.0) * 0.35, sin(angle) * 0.6 + 0.15), Vector3.ONE * 1.8, FLOWER)
	# Un farol colgado del brazo derecho: la luz de la aldea (brilla aparte).
	_part(_crown, PropFactory.box(), Vector3(1.62, -0.05, 0.42), Vector3(0.03, 0.4, 0.03), BARK_DARK)
	_part(_crown, PropFactory.box(), Vector3(1.62, -0.28, 0.42), Vector3(0.24, 0.05, 0.24), BARK_DARK)
	_part(_crown, PropFactory.box(), Vector3(1.62, -0.62, 0.42), Vector3(0.26, 0.05, 0.26), BARK_DARK)
	var glow := MeshInstance3D.new()
	glow.name = "Lantern"
	glow.mesh = PropFactory.box()
	glow.material_override = ToonMaterials.toon(LANTERN, 0.5, false, LANTERN, 1.2, 0.0)
	glow.position = Vector3(1.62, -0.45, 0.42)
	glow.scale = Vector3(0.2, 0.3, 0.2)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crown.add_child(glow)
	_trunk_parts.build(self)
	_crown_parts.build(_crown)


## `parent`: el propio Rama (tronco) o `_crown` (copa, se mece). Las piezas de más de
## 0,4 m llevan contorno.
func _part(parent: Node3D, mesh: Mesh, at: Vector3, scale_: Vector3, color: Color, rotation_: Vector3 = Vector3.ZERO) -> void:
	(_crown_parts if parent == _crown else _trunk_parts).add_part(mesh, at, scale_, color, scale_.length() > 0.4, rotation_)
