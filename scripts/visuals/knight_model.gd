class_name KnightModel
extends Node3D
## Modelo provisional del caballero, construido con primitivas suaves con
## contorno (proporciones "chibi": cabeza grande, ojos grandes, cuerpo compacto).
##
## Jerarquía articulada (la animan AnimationPlayer/AnimationTree por ruta):
##   Rig                     → sólo código: aplastamiento/estiramiento (scale).
##   └ Body                  → centro del cuerpo (voltereta, saltos, balanceo).
##     ├ LegL/LegR → KneeL/KneeR       (cadera y rodilla)
##     └ Chest                 → cintura: el torso gira respecto a las piernas.
##       ├ Head, Cape
##       ├ ArmL → ElbowL → Offhand    (escudo o segunda arma)
##       └ ArmR → ElbowR → Sword      (arma principal)
## Mira hacia +Z. Los nombres de nodo son parte del contrato con HeroAnimations.

const CENTER_Y := 0.7

@export var tunic_color := Color(0.22, 0.4, 0.82)
@export var cape_color := Color(0.85, 0.22, 0.25)
@export var metal_color := Color(0.78, 0.82, 0.9)
@export var skin_color := Color(1.0, 0.82, 0.68)
@export var leather_color := Color(0.42, 0.27, 0.18)
@export var gold_color := Color(1.0, 0.78, 0.3)
@export var hair_color := Color(0.42, 0.24, 0.14)
@export var hair: HeroAppearance.Hair = HeroAppearance.Hair.SHORT
@export var torso_scale := Vector3.ONE
@export var lashes: bool = false

var rig: Node3D
var body: Node3D
var chest: Node3D
var head: Node3D
var cape: Node3D
var leg_l: Node3D
var leg_r: Node3D
var arm_l: Node3D
var arm_r: Node3D
var elbow_l: Node3D
var elbow_r: Node3D
var knee_l: Node3D
var knee_r: Node3D
## Mano derecha (arma principal) y mano izquierda (escudo, segunda daga…).
var sword: Node3D
var offhand: Node3D
## Estilo del arma visible (lo fija set_weapon_visual).
var style: WeaponData.Style = WeaponData.Style.SWORD_SHIELD
var weapon_accent := Color(1.0, 0.78, 0.3)
var _weapon: WeaponInstance

var _meshes: Array[MeshInstance3D] = []
var _blade_parts: Array[MeshInstance3D] = []


func _ready() -> void:
	_build()


## Aplica el aspecto elegido (sexo) y reconstruye el modelo. Sólo visual.
## Quien use los pivotes (animador) debe configurarse DESPUÉS de llamar aquí.
func apply_appearance(appearance: HeroAppearance) -> void:
	if appearance == null:
		return
	tunic_color = appearance.tunic_color
	cape_color = appearance.cape_color
	skin_color = appearance.skin_color
	hair_color = appearance.hair_color
	hair = appearance.hair
	torso_scale = appearance.torso_scale
	lashes = appearance.lashes
	if is_inside_tree():
		_rebuild()


func _rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_meshes.clear()
	_blade_parts.clear()
	_build()


func get_meshes() -> Array[MeshInstance3D]:
	return _meshes


## Muestra el arma equipada: piezas según su estilo, colores y brillo de calidad.
func set_weapon_visual(weapon: WeaponInstance) -> void:
	if weapon == null or weapon.data == null:
		return
	_weapon = weapon
	style = weapon.data.style
	weapon_accent = weapon.data.accent_color
	if sword != null:
		_build_weapon()


## Superpone un color durante `duration` segundos a todas las piezas.
func flash(color: Color, duration: float) -> void:
	var overlay := ToonMaterials.flash(color)
	for mesh in _meshes:
		mesh.material_overlay = overlay
	await get_tree().create_timer(duration, false).timeout
	if not is_inside_tree():
		return
	for mesh in _meshes:
		mesh.material_overlay = null


# --- Construcción -----------------------------------------------------------

func _pivot(parent: Node3D, node_name: String, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = at
	parent.add_child(node)
	return node


func _part(parent: Node3D, mesh: Mesh, color: Color, at: Vector3, scale_: Vector3 = Vector3.ONE, rotation_: Vector3 = Vector3.ZERO, outlined: bool = true, rim: float = 0.35, gloss: float = 0.0) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = ToonMaterials.toon(color, rim, outlined, Color.BLACK, 1.0, gloss)
	instance.position = at
	instance.scale = scale_
	instance.rotation = rotation_
	# La sombra la da BlobShadow: la proyectada en piezas pequeñas se ve ruidosa.
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	_meshes.append(instance)
	return instance


## Pieza sin iluminación (ojos, brillos, mejillas).
func _flat(parent: Node3D, mesh: Mesh, color: Color, at: Vector3, scale_: Vector3 = Vector3.ONE, rotation_: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var instance := _part(parent, mesh, color, at, scale_, rotation_, false, 0.0)
	instance.material_override = ToonMaterials.unshaded(color)
	return instance


static func _sphere(radius: float, segments: int = 20) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = segments
	mesh.rings = maxi(4, int(segments / 2.0))
	return mesh


static func _capsule(radius: float, height: float) -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mesh.rings = 6
	return mesh


static func _cylinder(top: float, bottom: float, height: float, segments: int = 18) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = segments
	mesh.rings = 1
	return mesh


static func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


## Pelo bajo el casco (mechones laterales) y, en su caso, coleta y pestañas.
func _build_hair(head_pivot: Node3D, ink: Color) -> void:
	for side in [-1.0, 1.0]:
		_part(head_pivot, _sphere(0.11, 12), hair_color, Vector3(0.33 * side, 0.36, 0.08), Vector3(0.6, 1.25, 0.9), Vector3(0, 0, 0.25 * side), true, 0.3)
	if hair == HeroAppearance.Hair.PONYTAIL:
		_part(head_pivot, _sphere(0.13, 14), gold_color, Vector3(0, 0.42, -0.45), Vector3(1, 1, 0.8), Vector3.ZERO, true, 0.4, 0.5)
		var sizes := [0.17, 0.15, 0.12, 0.08]
		for i in sizes.size():
			var radius: float = sizes[i]
			_part(head_pivot, _sphere(radius, 14), hair_color, Vector3(0, 0.36 - i * 0.17, -0.55 - i * 0.05), Vector3(0.95, 1.2, 0.95), Vector3.ZERO, true, 0.3)
	if lashes:
		for side in [-1.0, 1.0]:
			# Dos pestañas cortas en la esquina exterior de cada ojo, hacia fuera y arriba.
			for j in 2:
				_flat(head_pivot, _capsule(0.012, 0.055), ink, Vector3((0.185 + j * 0.012) * side, 0.385 - j * 0.035, 0.355), Vector3.ONE, Vector3(0, 0, (0.75 + j * 0.45) * side))


## Convierte una altura sobre el suelo en coordenada local del pivote `body`.
static func _y(height: float) -> float:
	return height - CENTER_Y


## Altura de la cintura (pivote `chest`).
const WAIST_Y := 0.5


## Convierte una altura sobre el suelo en coordenada local del pivote `chest`.
static func _c(height: float) -> float:
	return height - WAIST_Y


func _build() -> void:
	add_child(ToonMaterials.make_blob_shadow(0.62))
	rig = _pivot(self, "Rig", Vector3.ZERO)
	body = _pivot(rig, "Body", Vector3(0, CENTER_Y, 0))
	var boot := leather_color.darkened(0.35)

	# Piernas cortas y rechonchas: muslo (pivote en la cadera) y espinilla con bota (rodilla).
	leg_l = _pivot(body, "LegL", Vector3(0.14, _y(0.42), 0))
	leg_r = _pivot(body, "LegR", Vector3(-0.14, _y(0.42), 0))
	var trousers := leather_color.darkened(0.1)
	for leg in [leg_l, leg_r]:
		_part(leg, _capsule(0.115, 0.24), trousers, Vector3(0, -0.04, 0))
		var knee := _pivot(leg, "Knee" + ("L" if leg == leg_l else "R"), Vector3(0, -0.14, 0))
		_part(knee, _capsule(0.11, 0.22), trousers, Vector3(0, -0.06, 0))
		_part(knee, _sphere(0.13), boot, Vector3(0, -0.19, 0.05), Vector3(1.0, 0.72, 1.35))
		if leg == leg_l:
			knee_l = knee
		else:
			knee_r = knee

	# Cinturón y hebilla en la cadera; el resto del torso cuelga de la cintura.
	_part(body, _cylinder(0.3, 0.32, 0.1), leather_color, Vector3(0, _y(0.5), 0), Vector3(1, 1, 0.9), Vector3.ZERO, false)
	_part(body, _box(Vector3(0.13, 0.1, 0.05)), gold_color, Vector3(0, _y(0.5), 0.28), Vector3.ONE, Vector3.ZERO, true, 0.4, 0.6)
	chest = _pivot(body, "Chest", Vector3(0, _y(WAIST_Y), 0))
	_part(chest, _capsule(0.31, 0.7), tunic_color, Vector3(0, _c(0.7), 0), Vector3(1, 1, 0.88) * torso_scale)
	_part(chest, _sphere(0.28), metal_color, Vector3(0, _c(0.8), 0.07), Vector3(1.08, 0.92, 0.74) * torso_scale, Vector3.ZERO, true, 0.5, 0.6)

	# Capa.
	cape = _pivot(chest, "Cape", Vector3(0, _c(0.98), -0.22))
	_part(cape, _capsule(0.27, 0.72), cape_color, Vector3(0, -0.3, -0.03), Vector3(1.0, 1.0, 0.12), Vector3(0.12, 0, 0))

	# Cabeza grande (chibi): cara, casco redondo con visera abierta y penacho.
	head = _pivot(chest, "Head", Vector3(0, _c(1.0), 0))
	_part(head, _sphere(0.4), skin_color, Vector3(0, 0.37, 0.02), Vector3(1.0, 0.96, 0.96), Vector3.ZERO, true, 0.25)
	_part(head, _sphere(0.45), metal_color, Vector3(0, 0.47, -0.06), Vector3(1.05, 0.86, 1.02), Vector3.ZERO, true, 0.5, 0.7)
	_part(head, _cylinder(0.47, 0.47, 0.06), metal_color.darkened(0.18), Vector3(0, 0.4, -0.06), Vector3(1.0, 1.0, 0.98), Vector3(0.18, 0, 0), true, 0.3, 0.4)
	_part(head, _box(Vector3(0.07, 0.12, 0.2)), gold_color, Vector3(0, 0.68, 0.32), Vector3.ONE, Vector3(-0.4, 0, 0), true, 0.4, 0.6)
	# Penacho: tres plumas curvadas hacia atrás.
	for i in 3:
		var plume := _part(head, _capsule(0.07, 0.42), cape_color, Vector3(0, 0.92 - i * 0.06, -0.12 - i * 0.14), Vector3(0.75, 1.0, 1.0), Vector3(-0.5 - i * 0.45, 0, 0))
		plume.scale *= 1.0 - i * 0.12
	# Ojos grandes con brillo, cejas y mejillas.
	var ink := Color(0.1, 0.07, 0.12)
	for side in [-1.0, 1.0]:
		_flat(head, _capsule(0.055, 0.17), ink, Vector3(0.13 * side, 0.32, 0.37), Vector3(1.0, 1.0, 0.5))
		_flat(head, _sphere(0.025, 8), Color(1, 1, 1), Vector3(0.115 * side + 0.02, 0.36, 0.405))
		_flat(head, _sphere(0.055, 10), Color(1.0, 0.6, 0.58), Vector3(0.24 * side, 0.22, 0.31), Vector3(1.0, 0.55, 0.35))
	_flat(head, _capsule(0.018, 0.08), ink, Vector3(0, 0.17, 0.39), Vector3.ONE, Vector3(0, 0, PI * 0.5))
	_build_hair(head, ink)

	# Brazo izquierdo: escudo o segunda arma (+X es la izquierda del personaje al mirar a +Z).
	# Brazo = hombrera + brazo (pivote en el hombro) y antebrazo + mano (codo).
	arm_l = _pivot(chest, "ArmL", Vector3(0.37, _c(0.9), 0))
	elbow_l = _build_arm(arm_l, "ElbowL")
	offhand = _pivot(elbow_l, "Offhand", Vector3(0, -0.18, 0.02))

	# Brazo derecho: arma principal (más grande y legible a distancia).
	arm_r = _pivot(chest, "ArmR", Vector3(-0.37, _c(0.9), 0))
	elbow_r = _build_arm(arm_r, "ElbowR")
	sword = _pivot(elbow_r, "Sword", Vector3(0, -0.18, 0.02))
	_build_weapon()


func _build_arm(shoulder: Node3D, elbow_name: String) -> Node3D:
	_part(shoulder, _sphere(0.16), metal_color, Vector3(0, 0.02, 0), Vector3(1.0, 0.85, 1.0), Vector3.ZERO, true, 0.5, 0.6)
	_part(shoulder, _capsule(0.095, 0.22), tunic_color, Vector3(0, -0.08, 0))
	var elbow := _pivot(shoulder, elbow_name, Vector3(0, -0.17, 0))
	_part(elbow, _capsule(0.09, 0.2), tunic_color, Vector3(0, -0.05, 0))
	_part(elbow, _sphere(0.1), leather_color, Vector3(0, -0.17, 0))
	return elbow


# --- Armas ------------------------------------------------------------------------

## Construye las piezas del arma según su estilo en `sword` (mano derecha)
## y `offhand` (mano izquierda: escudo, segunda daga…).
func _build_weapon() -> void:
	for pivot: Node3D in [sword, offhand]:
		for mesh in pivot.find_children("*", "MeshInstance3D", true, false):
			_meshes.erase(mesh)
		for child in pivot.get_children():
			pivot.remove_child(child)
			child.queue_free()
	_blade_parts.clear()
	sword.rotation = Vector3(0.2, 0, 0)
	offhand.rotation = Vector3.ZERO
	match style:
		WeaponData.Style.GREATSWORD:
			_build_greatsword()
		WeaponData.Style.DAGGERS:
			_build_dagger(sword)
			_build_dagger(offhand)
			offhand.rotation = Vector3(0.2, 0, 0)
		WeaponData.Style.STAFF:
			_build_staff()
		_:
			_build_sword()
			_build_shield()
	_apply_blade_material()


func _build_sword() -> void:
	_part(sword, _cylinder(0.035, 0.035, 0.18, 8), leather_color, Vector3(0, 0.03, 0), Vector3.ONE, Vector3.ZERO, false)
	_part(sword, _sphere(0.055, 10), gold_color, Vector3(0, 0.14, 0), Vector3.ONE, Vector3.ZERO, true, 0.4, 0.6)
	_part(sword, _capsule(0.05, 0.34), gold_color, Vector3(0, -0.08, 0), Vector3(1.0, 1.0, 0.8), Vector3(0, 0, PI * 0.5), true, 0.4, 0.6)
	_blade_parts.append(_part(sword, _box(Vector3(0.1, 0.74, 0.035)), metal_color, Vector3(0, -0.47, 0)))
	_blade_parts.append(_part(sword, _tip(0.1, 0.16), metal_color, Vector3(0, -0.92, 0), Vector3.ONE, Vector3(0, 0, PI)))


func _build_shield() -> void:
	var shield := _pivot(offhand, "Shield", Vector3(0.12, 0.09, 0.04))
	shield.rotation = Vector3(0, -0.45, 0)
	_part(shield, _cylinder(0.34, 0.34, 0.07), gold_color, Vector3.ZERO, Vector3.ONE, Vector3(0, 0, PI * 0.5), true, 0.4, 0.5)
	_part(shield, _cylinder(0.28, 0.28, 0.08), tunic_color.darkened(0.05), Vector3(0.014, 0, 0), Vector3.ONE, Vector3(0, 0, PI * 0.5), false)
	_part(shield, _box(Vector3(0.02, 0.36, 0.08)), gold_color, Vector3(0.06, 0, 0), Vector3.ONE, Vector3.ZERO, false)
	_part(shield, _box(Vector3(0.02, 0.08, 0.36)), gold_color, Vector3(0.06, 0.04, 0), Vector3.ONE, Vector3.ZERO, false)


func _build_greatsword() -> void:
	var accent := weapon_accent
	_part(sword, _cylinder(0.04, 0.04, 0.3, 8), leather_color, Vector3(0, 0.08, 0), Vector3.ONE, Vector3.ZERO, false)
	_part(sword, _sphere(0.07, 10), accent, Vector3(0, 0.25, 0), Vector3.ONE, Vector3.ZERO, true, 0.4, 0.6)
	_part(sword, _capsule(0.06, 0.56), accent, Vector3(0, -0.08, 0), Vector3(1.0, 1.0, 0.8), Vector3(0, 0, PI * 0.5), true, 0.4, 0.6)
	_blade_parts.append(_part(sword, _box(Vector3(0.18, 1.2, 0.05)), metal_color, Vector3(0, -0.72, 0)))
	_blade_parts.append(_part(sword, _tip(0.18, 0.26), metal_color, Vector3(0, -1.45, 0), Vector3.ONE, Vector3(0, 0, PI)))
	# Acanaladura central más oscura.
	_part(sword, _box(Vector3(0.04, 0.95, 0.056)), metal_color.darkened(0.35), Vector3(0, -0.68, 0), Vector3.ONE, Vector3.ZERO, false)


func _build_dagger(pivot: Node3D) -> void:
	_part(pivot, _cylinder(0.03, 0.03, 0.14, 8), leather_color, Vector3(0, 0.03, 0), Vector3.ONE, Vector3.ZERO, false)
	_part(pivot, _capsule(0.035, 0.2), weapon_accent, Vector3(0, -0.05, 0), Vector3(1.0, 1.0, 0.8), Vector3(0, 0, PI * 0.5), true, 0.4, 0.6)
	_blade_parts.append(_part(pivot, _box(Vector3(0.08, 0.34, 0.03)), metal_color, Vector3(0, -0.24, 0)))
	_blade_parts.append(_part(pivot, _tip(0.08, 0.14), metal_color, Vector3(0, -0.48, 0), Vector3.ONE, Vector3(0, 0, PI)))


## Tramos de hoja que dejan estela: [[pivote, base_local, punta_local], ...].
func get_trail_segments() -> Array:
	match style:
		WeaponData.Style.GREATSWORD:
			return [[sword, Vector3(0, -0.3, 0), Vector3(0, -1.55, 0)]]
		WeaponData.Style.DAGGERS:
			return [[sword, Vector3(0, -0.12, 0), Vector3(0, -0.52, 0)], [offhand, Vector3(0, -0.12, 0), Vector3(0, -0.52, 0)]]
		WeaponData.Style.STAFF:
			return [[sword, Vector3(0, 0.85, 0), Vector3(0, 1.18, 0)]]
	return [[sword, Vector3(0, -0.2, 0), Vector3(0, -0.98, 0)]]


func _build_staff() -> void:
	sword.rotation = Vector3(0.35, 0, 0)
	var wood := weapon_accent
	_part(sword, _cylinder(0.04, 0.045, 1.55, 8), wood, Vector3(0, 0.12, 0), Vector3.ONE, Vector3.ZERO, true, 0.3)
	_part(sword, _sphere(0.06, 8), wood.darkened(0.25), Vector3(0, -0.66, 0))
	# Cabezal: dos garras doradas sujetando una gema que brilla.
	for side in [-1.0, 1.0]:
		_part(sword, _capsule(0.03, 0.3), gold_color, Vector3(0.09 * side, 0.94, 0), Vector3.ONE, Vector3(0, 0, -0.45 * side), true, 0.4, 0.6)
	_blade_parts.append(_part(sword, _sphere(0.13, 14), metal_color, Vector3(0, 1.04, 0)))


static func _tip(width: float, height: float) -> PrismMesh:
	var tip := PrismMesh.new()
	tip.size = Vector3(width, height, 0.035)
	return tip


func _apply_blade_material() -> void:
	if _weapon == null or _weapon.data == null:
		return
	var glow := WeaponQuality.color(_weapon.quality)
	var energy := 0.15 + 0.25 * _weapon.quality
	if style == WeaponData.Style.STAFF:
		# La gema del bastón siempre brilla con el color del Éter.
		glow = _weapon.data.slash_color
		energy = 0.9 + 0.25 * _weapon.quality
	var blade := ToonMaterials.toon(_weapon.data.blade_color, 0.6, true, glow, energy, 0.8)
	for part in _blade_parts:
		part.material_override = blade
