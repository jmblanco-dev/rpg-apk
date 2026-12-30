class_name HeroModel
extends Node3D
## Modelo del héroe: personaje KayKit (CC0, esqueleto Rig_Medium) con nuestro
## sombreado toon y contorno, y las armas procedurales en las manos.
## Del personaje elegido (HeroAppearance) sólo queda la cara: el resto lo visten
## las prendas puestas (Wardrobe, apply_outfit), o ropa sencilla si la ranura está vacía.
##
##   HeroModel
##   ├ BlobShadow
##   └ Rig                       → sólo código: aplastamiento/estiramiento (scale)
##     └ Spin                    → sólo código: giro de la voltereta, en el centro del cuerpo
##       └ Character             → escena .glb (raíz de las animaciones)
##         └ Rig_Medium/Skeleton3D
##         ├ mallas del personaje
##         ├ HandR (BoneAttachment3D handslot.r) → GripR → Sword
##         └ HandL (BoneAttachment3D handslot.l) → GripL → Offhand
## Mira hacia +Z. Las animaciones (HeroClips) se resuelven desde Character.

const MODEL_SCALE := 0.78
## Nuestras armas se diseñaron para el modelo anterior: se escalan para que
## mantengan su tamaño en pantalla dentro del personaje escalado.
const WEAPON_SCALE := 1.18
const DEFAULT_SCENE := "res://assets/characters/kaykit/Knight.glb"
## Altura del eje de la voltereta (centro del cuerpo encogido).
const SPIN_CENTER := 0.55

@export var metal_color := Color(0.78, 0.82, 0.9)
@export var leather_color := Color(0.42, 0.27, 0.18)
@export var gold_color := Color(1.0, 0.78, 0.3)
@export var shield_color := Color(0.22, 0.4, 0.82)

var rig: Node3D
var spin: Node3D
var character: Node3D
var skeleton: Skeleton3D
## Mano derecha (arma principal) y mano izquierda (escudo, segunda daga…).
var sword: Node3D
var offhand: Node3D
## Estilo del arma visible (lo fija set_weapon_visual).
var style: WeaponData.Style = WeaponData.Style.SWORD_SHIELD
var weapon_accent := Color(1.0, 0.78, 0.3)
var appearance: HeroAppearance

var _weapon: WeaponInstance
var _scene: PackedScene
var _grip_r: Node3D
var _grip_l: Node3D
var _meshes: Array[MeshInstance3D] = []
var _weapon_meshes: Array[MeshInstance3D] = []
var _blade_parts: Array[MeshInstance3D] = []
var _flash_serial: int = 0
var _weapon_glow_serial: int = 0
## Ranura → [aspecto, tinte] (Wardrobe.outfit). Collar y anillo → colores.
var _outfit: Dictionary = {}
var _face: MeshInstance3D
## Cabeza KayKit de la que sale el rostro (HairKit.FACE_SOURCE, según el sexo).
var _face_source: StringName = &"knight"
## Piezas puestas por las prendas (se rehacen al cambiar de equipo).
var _outfit_nodes: Array[Node] = []
## Capa que ondea (v0.70.0, Wardrobe._cape): hueso «cape» y su muelle (x: hacia atrás,
## y: de lado), movido por la marcha del héroe.
var _cape_bone := -1
var _cape_angle := Vector2.ZERO
var _cape_speed := Vector2.ZERO
var _cape_last := Vector3.INF
var _cape_time := 0.0


## Nivel de detalle del héroe del juego (v1.0). Con la cámara alta el héroe mide unos
## 140 px y Godot, con el margen normal de un píxel, dibujaba siempre la malla entera
## (~19 000 triángulos con contornos y ~28 000 con la silueta; presupuesto 3 000). Con 0,25
## usa los niveles reducidos que trae el .glb (y los que rehace Wardrobe.with_lods): la
## mitad de triángulos y, a ese tamaño, se ve igual (.preview/hero_lod_*.png). Sólo el
## héroe del jugador: en retratos y vistas previas, que se ven grandes, se queda en 1.
const GAME_LOD_BIAS := 0.25
## v1.0: además, en el juego cada malla con piel se cambia por una versión ligera con este
## tanto de sus triángulos (el nivel reducido más cercano por encima, ya generado; si la
## malla no trae niveles, como la cabeza y el pelo, se generan). Con el contorno y la
## silueta cada triángulo se dibuja tres veces, y el elegido por GAME_LOD_BIAS sólo
## llegaba a la mitad. Retratos y vistas previas siguen con la malla entera.
const GAME_DETAIL := 0.22
## Malla entera → su versión ligera (débil: se va con la malla).
static var _lite_cache: Dictionary = {}

## Silueta cuando algo lo tapa (v1.0): sólo el héroe del jugador, no retratos ni vistas
## previas. Las mallas la llevan como `material_overlay`; los destellos la sustituyen un
## momento y la devuelven al acabar (`_rest_overlay`). El arma no la lleva.
var silhouette := false:
	set(value):
		silhouette = value
		_apply_silhouette()


func _ready() -> void:
	if rig == null:
		_build()


## Cambia de personaje. Sólo visual. Quien anime el modelo debe configurarse
## DESPUÉS de llamar aquí (la escena del personaje se sustituye).
func apply_appearance(value: HeroAppearance) -> void:
	if value == null:
		return
	appearance = value
	_scene = value.model_scene
	if is_inside_tree():
		_rebuild()


func _rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	rig = null
	_outfit_nodes.clear()
	_build()


## Lo que lleva una malla sin destello: la silueta si es del cuerpo (el arma no: pocas
## llamadas de dibujo más y la silueta del cuerpo ya basta).
func _rest_overlay(mesh: MeshInstance3D) -> Material:
	return ToonMaterials.hero_silhouette() if silhouette and mesh in _meshes else null


func _apply_silhouette() -> void:
	for mesh in _meshes:
		if is_instance_valid(mesh):
			mesh.lod_bias = GAME_LOD_BIAS if silhouette else 1.0
			_use_lite(mesh, silhouette)
		if is_instance_valid(mesh) and (mesh.material_overlay == null or mesh.material_overlay == ToonMaterials.hero_silhouette()):
			mesh.material_overlay = _rest_overlay(mesh)


## Mallas del personaje y del arma.
func get_meshes() -> Array[MeshInstance3D]:
	var all: Array[MeshInstance3D] = _meshes.duplicate()
	all.append_array(_weapon_meshes)
	return all


## Muestra el arma equipada: piezas según su estilo, colores y brillo de calidad.
func set_weapon_visual(weapon: WeaponInstance) -> void:
	if weapon == null or weapon.data == null:
		return
	_weapon = weapon
	style = weapon.data.style
	weapon_accent = weapon.data.accent_color
	if sword != null:
		_build_weapon()


## Viste al héroe con el equipo (Wardrobe.outfit / Wardrobe.outfit_of).
func apply_outfit(outfit: Dictionary) -> void:
	if outfit == _outfit and not _outfit_nodes.is_empty():
		return
	_outfit = outfit.duplicate()
	if skeleton != null:
		_dress()


## Aspecto puesto en una ranura (&"" si nada). Para tests y vistas previas.
func worn_look(slot: int) -> StringName:
	var entry: Variant = _outfit.get(slot)
	return entry[0] if entry is Array and entry.size() >= 2 and entry[0] is StringName else &""


## Superpone un color durante `duration` segundos a todas las piezas.
## Brillo sólo en la mano izquierda (el escudo en la Embestida). Transparente = quitar.
## Frasco de poción en la mano izquierda durante `seconds` (gesto de beber, v0.62.1).
## Mientras, se esconde lo que lleve esa mano (escudo, daga, arco).
var _flask: MeshInstance3D
var _flask_tween: Tween


func show_flask(color: Color, seconds: float) -> void:
	if _grip_l == null:
		return
	if _flask == null:
		_flask = MeshInstance3D.new()
		_flask.name = "Flask"
		_flask.mesh = PropFactory.crystal()
		_flask.scale = Vector3(0.12, 0.2, 0.12)
		_flask.position = Vector3(0, 0.02, 0.04)
		_flask.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_grip_l.add_child(_flask)
	_flask.material_override = ToonMaterials.toon(color, 0.5, true, color, 0.6, 0.7)
	_flask.visible = true
	if offhand:
		offhand.visible = false
	if _flask_tween:
		_flask_tween.kill()
	_flask_tween = create_tween()
	_flask_tween.tween_interval(seconds)
	_flask_tween.tween_callback(func() -> void:
		_flask.visible = false
		if offhand:
			offhand.visible = true)


func glow_offhand(color: Color) -> void:
	if offhand == null:
		return
	var overlay: Material = ToonMaterials.flash(color) if color.a > 0.0 else null
	for mesh in offhand.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_overlay = overlay


## Brillo del arma al preparar una habilidad: la mano del arma (y la segunda daga)
## se tiñen del color de la habilidad `duration` segundos y sueltan chispas.
## El escudo no: lo usa la Embestida con su propio brillo.
func glow_weapon(color: Color, duration: float) -> void:
	_weapon_glow_serial += 1
	var serial := _weapon_glow_serial
	var meshes := _hand_meshes()
	var overlay := ToonMaterials.flash(Color(color, 0.8))
	for mesh in meshes:
		mesh.material_overlay = overlay
	for pivot in _glow_pivots():
		CombatFX.burst(pivot.global_position, Color(color.r * 1.5, color.g * 1.5, color.b * 1.5), 6, 2.5, 0.07, 0.3, 0.0, 180.0)
	await get_tree().create_timer(duration, false).timeout
	if not is_inside_tree() or serial != _weapon_glow_serial:
		return
	for mesh in meshes:
		if is_instance_valid(mesh) and mesh.material_overlay == overlay:
			mesh.material_overlay = null


func _glow_pivots() -> Array[Node3D]:
	var pivots: Array[Node3D] = [sword]
	if style == WeaponData.Style.DAGGERS:
		pivots.append(offhand)
	return pivots


func _hand_meshes() -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for pivot in _glow_pivots():
		for mesh in pivot.find_children("*", "MeshInstance3D", true, false):
			result.append(mesh as MeshInstance3D)
	return result


func flash(color: Color, duration: float) -> void:
	_flash_serial += 1
	var serial := _flash_serial
	var overlay := ToonMaterials.flash(color)
	for mesh in get_meshes():
		mesh.material_overlay = overlay
	await get_tree().create_timer(duration, false).timeout
	if not is_inside_tree() or serial != _flash_serial:
		return
	for mesh in get_meshes():
		if is_instance_valid(mesh):
			mesh.material_overlay = _rest_overlay(mesh)


# --- Construcción -----------------------------------------------------------

func _build() -> void:
	add_child(ToonMaterials.make_blob_shadow(0.62))
	rig = Node3D.new()
	rig.name = "Rig"
	add_child(rig)
	spin = _pivot(rig, "Spin", Vector3(0, SPIN_CENTER, 0))
	_meshes.clear()
	var scene := _scene if _scene else load(DEFAULT_SCENE) as PackedScene
	character = scene.instantiate() as Node3D
	character.name = "Character"
	character.scale = Vector3.ONE * MODEL_SCALE
	character.position.y = -SPIN_CENTER
	spin.add_child(character)
	skeleton = character.get_node(HeroClips.SKELETON) as Skeleton3D
	# El hueso de la capa existe antes de vestir, para que la piel de la capa lo encuentre.
	_cape_bone = skeleton.find_bone(String(Wardrobe.CAPE_BONE))
	if _cape_bone < 0 and skeleton.find_bone("chest") >= 0:
		skeleton.add_bone(String(Wardrobe.CAPE_BONE))
		_cape_bone = skeleton.find_bone(String(Wardrobe.CAPE_BONE))
		skeleton.set_bone_parent(_cape_bone, skeleton.find_bone("chest"))
	# Del personaje sólo queda el rostro (sin pelo ni barba: HairKit); lo demás lo
	# visten las prendas y el peinado elegido.
	_face = null
	_face_source = HairKit.face_source(appearance.sex if appearance else CharacterProfile.Sex.MALE)
	for node in character.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if _face == null and String(mesh.name).ends_with("_Head"):
			_face = mesh
		else:
			mesh.get_parent().remove_child(mesh)
			mesh.queue_free()
	if _outfit.is_empty():
		_outfit = Wardrobe.outfit(null)
	_dress()

	_grip_r = _hand("HandR", "handslot.r", "GripR")
	_grip_l = _hand("HandL", "handslot.l", "GripL")
	sword = _pivot(_grip_r, "Sword", Vector3.ZERO)
	offhand = _pivot(_grip_l, "Offhand", Vector3.ZERO)
	_build_weapon()


## Pone las piezas de cada prenda sobre el esqueleto (y quita las anteriores).
func _dress() -> void:
	for node in _outfit_nodes:
		if is_instance_valid(node):
			node.get_parent().remove_child(node)
			node.queue_free()
	_outfit_nodes.clear()
	_meshes.clear()
	var head_look: StringName = worn_look(GearSlot.Slot.HEAD)
	if _face:
		_face.visible = not Wardrobe.replaces_head(head_look)
		var cover := Wardrobe.head_cover(head_look)
		var face_part := HairKit.masked_face(_face_source) if cover == Wardrobe.Cover.FACE else HairKit.part(_face_source, HairKit.Part.FACE)
		if not face_part.is_empty() and _face.mesh != face_part.mesh:
			_face.mesh = face_part.mesh
			_face.skin = face_part.skin
			_restyle(_face)
		if _face.visible:
			_meshes.append(_face)
			_add_head_pieces(cover, head_look)
	for slot: int in Wardrobe.BODY_SLOTS:
		var entry: Variant = _outfit.get(slot)
		if not entry is Array or entry.size() < 2:
			continue
		# Prendas de conjunto: [aspecto, tinte, ribete, brillo, adorno] (Wardrobe.entry_for).
		var trim: Color = entry[2] if entry.size() > 2 else Color(1, 1, 1, 0)
		var trim_glow: float = entry[3] if entry.size() > 3 else 0.0
		var dye_ref: float = entry[5] if entry.size() > 5 else 0.0
		var cape: Color = entry[6] if entry.size() > 6 else Color(1, 1, 1, 0)
		if entry.size() > 4 and entry[4] != &"":
			_add_ornament(slot, entry[4], entry[1], trim)
		for part: Dictionary in Wardrobe.parts(entry[0]):
			var mesh := MeshInstance3D.new()
			mesh.name = part.name
			mesh.mesh = part.mesh
			mesh.skin = part.skin
			if part.has("cape_rest") and _cape_bone >= 0:
				skeleton.set_bone_rest(_cape_bone, part.cape_rest)
				skeleton.reset_bone_pose(_cape_bone)
			skeleton.add_child(mesh)
			mesh.skeleton = NodePath("..")
			if cape.a > 0.0 and String(part.name).ends_with("_Cape"):
				# La capa entera va de un color (el del ribete si la prenda no dice otro): es lo
				# que más se ve desde arriba.
				_restyle(mesh, Color(cape.r, cape.g, cape.b, maxf(cape.a, entry[1].a)), Color(1, 1, 1, 0), 0.0, dye_ref)
			else:
				_restyle(mesh, entry[1], trim, trim_glow, dye_ref)
			_meshes.append(mesh)
			_outfit_nodes.append(mesh)
	_add_trinkets()
	_add_aura()
	_add_face_features(head_look)
	_merge_outfit()
	_apply_silhouette()


## Funde las prendas que comparten material (SkinMerger, v0.98.0): menos llamadas de
## dibujo. El rostro no, porque se cambia de malla al vestir.
func _merge_outfit() -> void:
	var skinned: Array[MeshInstance3D] = []
	for mesh in _meshes:
		if mesh != _face and mesh.get_parent() == skeleton:
			skinned.append(mesh)
	var merged := SkinMerger.merge(skinned)
	var kept: Array[MeshInstance3D] = []
	for mesh in _meshes:
		if is_instance_valid(mesh) and not mesh in skinned:
			kept.append(mesh)
	kept.append_array(merged)
	_meshes = kept
	var nodes: Array[Node] = []
	for node in _outfit_nodes:
		if is_instance_valid(node):
			nodes.append(node)
	for mesh in merged:
		if not mesh in nodes:
			nodes.append(mesh)
	_outfit_nodes = nodes


## ¿Lleva puesta esta pieza (p. ej. "Knight_Body"), suelta o fundida con otras?
func wears_part(part_name: String) -> bool:
	for mesh in _meshes:
		if is_instance_valid(mesh) and part_name in SkinMerger.part_names(mesh):
			return true
	return false


## Cráneo, cejas, pelo y barba (HairKit) según lo que tape la cabeza:
## con capucha o yelmo no hay pelo; con máscara, tampoco barba.
func _add_head_pieces(cover: Wardrobe.Cover, head_look: StringName) -> void:
	var hair_tone: StringName = appearance.hair_color if appearance else &"brown"
	var hair_id: StringName = appearance.hair if appearance else &"short"
	var pieces: Array = [[HairKit.part(_face_source, HairKit.Part.BROWS), HairKit.brow_color(hair_tone)]]
	if Wardrobe.shows_hair(head_look, hair_id):
		pieces.append([HairKit.skull(hair_id == &"shaved"), null])
		pieces.append([HairKit.hairstyle(hair_id), HairKit.hair_color(hair_tone)])
	if cover != Wardrobe.Cover.FACE and appearance and appearance.beard != &"none":
		pieces.append([HairKit.beard(appearance.beard), HairKit.hair_color(appearance.beard_color)])
	for entry: Array in pieces:
		var part: Dictionary = entry[0]
		if part.is_empty():
			continue
		var mesh := MeshInstance3D.new()
		mesh.name = "Head_%d" % _outfit_nodes.size()
		mesh.mesh = part.mesh
		mesh.skin = part.skin
		skeleton.add_child(mesh)
		mesh.skeleton = NodePath("..")
		if entry[1] == null:
			_restyle(mesh)
		else:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mesh.material_override = ToonMaterials.toon_skinned(entry[1])
		_meshes.append(mesh)
		_outfit_nodes.append(mesh)


## Rasgos de heroína sobre cualquier cara: pestañas y colorete (las cabezas KayKit
## son iguales para los dos sexos). Bajo una máscara sólo quedan las pestañas.
## Posiciones en el hueso de la cabeza (esqueleto compartido: ojos en ±0,19 / 0,35 / 0,43).
const LASH_COLOR := Color(0.12, 0.08, 0.1)
const BLUSH_COLOR := Color(1.0, 0.55, 0.58)


func _add_face_features(head_look: StringName) -> void:
	if appearance == null or appearance.sex != CharacterProfile.Sex.FEMALE or _face == null or not _face.visible:
		return
	var holder := _bone_holder("FaceFeatures", "head")
	var lashes: Array[MeshInstance3D] = []
	for side: float in [-1.0, 1.0]:
		# Dos pestañas que salen del rabillo del ojo hacia arriba y afuera.
		for k in 2:
			var lash := _feature(holder, PropFactory.box(), LASH_COLOR, Vector3(side * (0.255 + k * 0.03), 0.39 + k * 0.025, 0.448 - k * 0.015), Vector3(0.075, 0.022, 0.02))
			lash.rotation = Vector3(0, side * -0.35, side * (0.55 + k * 0.35))
			lashes.append(lash)
		if Wardrobe.head_cover(head_look) != Wardrobe.Cover.FACE:
			var blush := _feature(holder, _sphere(1.0, 10), BLUSH_COLOR, Vector3(side * 0.29, 0.255, 0.425), Vector3(0.075, 0.04, 0.02))
			blush.rotation = Vector3(0, side * 0.45, 0)
			blush.transparency = 0.45
	# Las cuatro pestañas, una malla (v0.98.0).
	for lash in lashes:
		_meshes.erase(lash)
	_meshes.append_array(ModelMerger.merge(lashes))


func _feature(parent: Node3D, mesh: Mesh, color: Color, at: Vector3, scale_: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = ToonMaterials.toon(color, 0.0, false)
	instance.position = at
	instance.scale = scale_
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	_meshes.append(instance)
	return instance


## Collar (colgante en el pecho) y anillo (en la mano izquierda), con sus colores.
func _add_trinkets() -> void:
	var neck: Variant = _outfit.get(GearSlot.Slot.NECK)
	if neck is Array:
		var holder := _bone_holder("Necklace", "chest")
		_trinket(holder, _torus(0.25, 0.28), neck[1].darkened(0.1), Vector3(0, NECK_CHAIN_Y, NECK_CHAIN_Z), Vector3(NECK_TILT, 0, 0))
		_trinket(holder, _sphere(0.055, 10), neck[0], Vector3(0, NECK_GEM_Y, NECK_GEM_Z), Vector3.ZERO, 0.6)
	var ring: Variant = _outfit.get(GearSlot.Slot.RING)
	if ring is Array:
		var holder := _bone_holder("Ring", "hand.l")
		_trinket(holder, _torus(0.04, 0.055), ring[1], Vector3(0, 0.04, 0), Vector3(0, 0, PI * 0.5))
		_trinket(holder, _sphere(0.035, 8), ring[0], Vector3(0.05, 0.04, 0), Vector3.ZERO, 0.8)


## Posición del collar respecto al hueso «chest» (ajustada con capturas).
const NECK_CHAIN_Y := 0.2
const NECK_CHAIN_Z := 0.1
const NECK_TILT := 0.7
const NECK_GEM_Y := 0.06
const NECK_GEM_Z := 0.42


func _bone_holder(node_name: String, bone: String) -> Node3D:
	var attachment := BoneAttachment3D.new()
	attachment.name = node_name
	skeleton.add_child(attachment)
	attachment.bone_name = bone
	_outfit_nodes.append(attachment)
	return attachment


func _trinket(parent: Node3D, mesh: Mesh, color: Color, at: Vector3, rotation_: Vector3 = Vector3.ZERO, glow: float = 0.0) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = ToonMaterials.toon(color, 0.5, true, color if glow > 0.0 else Color.BLACK, glow, 0.7)
	instance.position = at
	instance.rotation = rotation_
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	_meshes.append(instance)


static func _torus(inner: float, outer: float) -> TorusMesh:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 16
	mesh.ring_segments = 6
	return mesh


## Sustituye el material del .glb por el toon con su paleta, contorno y el tinte de la prenda
## (y, en las de conjunto, su ribete y el brillo del ribete).
func _restyle(mesh: MeshInstance3D, dye: Color = Color(1, 1, 1, 0), trim: Color = Color(1, 1, 1, 0), trim_glow: float = 0.0, dye_ref: float = 0.0) -> void:
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for surface in mesh.mesh.get_surface_count():
		var source := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
		var texture: Texture2D = source.albedo_texture if source else null
		mesh.set_surface_override_material(surface, ToonMaterials.toon_textured(texture, 0.3, true, Color.WHITE, dye, trim, trim_glow, dye_ref))


# --- Adornos y aura de los conjuntos avanzados (docs/EQUIPMENT.md §7c) ---------------------

const ORNAMENT_PATH := "res://assets/armor/%s.glb"
## Ranura → hueso del que cuelga su adorno. Sólo cabeza y torso: dos adornos por conjunto
## como mucho, que cada uno son dos llamadas de dibujo más.
const ORNAMENT_BONES := {GearSlot.Slot.HEAD: "head", GearSlot.Slot.CHEST: "chest"}
## Verde de hoja o musgo de los adornos (piezas «Leaf»): claro y saturado, para que no se
## pierda contra la hierba.
const ORNAMENT_LEAF := Color(0.56, 0.86, 0.3)
const AURA_SHADER := preload("res://shaders/set_aura.gdshader")
const AURA_RADIUS := 0.95


## Adorno rígido de una prenda (cuernos, hombreras), hecho en Sculta. Sus piezas se pintan
## por el nombre: Base (el tinte de la prenda), Dark (el tinte oscurecido), Trim (el ribete),
## Glow (el ribete, con luz propia), Leaf (verde hoja) y Gold.
func _add_ornament(slot: int, id: StringName, dye: Color, trim: Color) -> void:
	var path := ORNAMENT_PATH % id
	if not ORNAMENT_BONES.has(slot) or not ResourceLoader.exists(path):
		return
	var holder := _bone_holder("Ornament_%s" % id, ORNAMENT_BONES[slot])
	var model := (load(path) as PackedScene).instantiate() as Node3D
	holder.add_child(model)
	var base := Color(dye.r, dye.g, dye.b)
	var edge := Color(trim.r, trim.g, trim.b)
	var parts: Array[MeshInstance3D] = []
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		parts.append(mesh)
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var part := String(mesh.name)
		# Lo que no brilla comparte borde y brillo: así ModelMerger lo funde en una malla
		# aunque cambie el color.
		var color := base
		if part.begins_with("Glow"):
			mesh.material_override = ToonMaterials.toon(edge, 0.5, false, edge, 1.1, 0.7)
			continue
		elif part.begins_with("Trim"):
			color = edge
		elif part.begins_with("Gold"):
			color = gold_color
		elif part.begins_with("Dark"):
			color = base.darkened(0.45)
		elif part.begins_with("Leaf"):
			color = ORNAMENT_LEAF
		mesh.material_override = ToonMaterials.toon(color, 0.4, true, Color.BLACK, 1.0, 0.3)
	# Todo lo que no brilla, una sola malla (el color va en el vértice); lo que brilla, otra.
	_meshes.append_array(ModelMerger.merge(parts, [], true))


## Aura del conjunto avanzado completo: un anillo de luz que gira bajo los pies y unas
## motas que suben. Va en la raíz del modelo (no gira con la voltereta).
func _add_aura() -> void:
	var color: Variant = _outfit.get(Wardrobe.AURA)
	if not color is Color:
		return
	var aura := Node3D.new()
	aura.name = "SetAura"
	add_child(aura)
	_outfit_nodes.append(aura)
	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	var plane := PlaneMesh.new()
	plane.size = Vector2(2, 2)
	ring.mesh = plane
	var material := ShaderMaterial.new()
	material.shader = AURA_SHADER
	material.set_shader_parameter(&"tint", color)
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.scale = Vector3(AURA_RADIUS, 1, AURA_RADIUS)
	ring.position.y = 0.04
	aura.add_child(ring)
	var motes := CPUParticles3D.new()
	motes.name = "Motes"
	motes.amount = 10
	motes.lifetime = 1.5
	var mote := SphereMesh.new()
	mote.radius = 0.035
	mote.height = 0.07
	mote.radial_segments = 4
	mote.rings = 2
	motes.mesh = mote
	motes.material_override = ToonMaterials.unshaded(Color(color.r * 1.5, color.g * 1.5, color.b * 1.5), true, true)
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	motes.emission_ring_axis = Vector3.UP
	motes.emission_ring_radius = AURA_RADIUS * 0.7
	motes.emission_ring_inner_radius = AURA_RADIUS * 0.45
	motes.emission_ring_height = 0.05
	motes.direction = Vector3.UP
	motes.spread = 10.0
	motes.gravity = Vector3.ZERO
	motes.initial_velocity_min = 0.5
	motes.initial_velocity_max = 0.9
	motes.scale_amount_min = 0.6
	motes.scale_amount_max = 1.2
	motes.position.y = 0.05
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aura.add_child(motes)


func _hand(node_name: String, bone: String, grip_name: String) -> Node3D:
	var attachment := BoneAttachment3D.new()
	attachment.name = node_name
	skeleton.add_child(attachment)
	attachment.bone_name = bone
	var grip := Node3D.new()
	grip.name = grip_name
	attachment.add_child(grip)
	return grip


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
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	_weapon_meshes.append(instance)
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
	# Empuñaduras y guardas miden 3-6 cm: 8 lados bastan (v0.98.0; eran 672 triángulos cada una).
	mesh.radial_segments = 8 if radius < 0.08 else 16
	mesh.rings = 2 if radius < 0.08 else 6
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


static var _blades: Dictionary = {}

## Hoja recta con su punta, en una pieza (v1.0.1): `size` es la caja del filo, centrada en el
## origen, y la punta sale hacia −Y. Eran una caja y un prisma pegados: al fundir el arma, las
## caras de la unión, que quedan por dentro, asomaban en el contorno como una raya oscura.
static func _blade(size: Vector3, tip: float) -> ArrayMesh:
	var key := [size, tip]
	if _blades.has(key):
		return _blades[key]
	var half := size * 0.5
	var outline: Array[Vector2] = [Vector2(-half.x, half.y), Vector2(half.x, half.y), Vector2(half.x, -half.y), Vector2(0, -half.y - tip), Vector2(-half.x, -half.y)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := func(a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
		# Godot dibuja la cara delantera en sentido horario.
		for point: Vector3 in ([a, c, b] if (b - a).cross(c - a).dot(normal) > 0.0 else [a, b, c]):
			tool.set_normal(normal)
			tool.add_vertex(point)
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var out := Vector2(b.y - a.y, a.x - b.x).normalized()
		var normal := Vector3(out.x, out.y, 0) * (1.0 if out.dot(a + b) > 0.0 else -1.0)
		tri.call(Vector3(a.x, a.y, half.z), Vector3(b.x, b.y, half.z), Vector3(b.x, b.y, -half.z), normal)
		tri.call(Vector3(a.x, a.y, half.z), Vector3(b.x, b.y, -half.z), Vector3(a.x, a.y, -half.z), normal)
	for side: float in [-1.0, 1.0]:
		var z := half.z * side
		for i in range(1, outline.size() - 1):
			tri.call(Vector3(outline[0].x, outline[0].y, z), Vector3(outline[i].x, outline[i].y, z), Vector3(outline[i + 1].x, outline[i + 1].y, z), Vector3(0, 0, side))
	_blades[key] = tool.commit()
	return _blades[key]


# --- Armas ------------------------------------------------------------------------
# Las piezas se construyen con la hoja hacia -Y del pivote (empuñadura en el
# origen). En el hueco de la mano de KayKit el arma sale hacia +Y, así que el
# agarre gira media vuelta (salvo el bastón, cuyo cabezal ya está en +Y).

const FLIP := Vector3(0, 0, PI)
## El bastón se lleva casi vertical, no como una lanza.
const STAFF_TILT := Vector3(0, 0, 1.2)


func _build_weapon() -> void:
	for pivot: Node3D in [sword, offhand]:
		for child in pivot.get_children():
			pivot.remove_child(child)
			child.queue_free()
	_weapon_meshes.clear()
	_blade_parts.clear()
	var weapon_scale := Vector3.ONE * (WEAPON_SCALE / MODEL_SCALE)
	_grip_r.rotation = FLIP
	_grip_r.scale = weapon_scale
	_grip_l.rotation = FLIP
	_grip_l.scale = weapon_scale
	sword.rotation = Vector3.ZERO
	sword.position = Vector3.ZERO
	offhand.rotation = Vector3.ZERO
	offhand.position = Vector3.ZERO
	var custom: PackedScene = _weapon.data.model if _weapon and _weapon.data else null
	match style:
		WeaponData.Style.GREATSWORD:
			if custom:
				_build_model(sword, custom)
			else:
				_build_greatsword()
		WeaponData.Style.DAGGERS:
			for pivot: Node3D in [sword, offhand]:
				if custom:
					_build_model(pivot, custom)
				else:
					_build_dagger(pivot)
		WeaponData.Style.STAFF:
			_grip_r.rotation = STAFF_TILT
			if custom:
				_build_model(sword, custom)
			else:
				_build_staff()
		WeaponData.Style.BOW:
			_build_bow()
		_:
			if custom:
				_build_model(sword, custom)
			else:
				_build_sword()
			_build_shield()
	_apply_blade_material()
	_merge_weapon()


## Las piezas del arma se funden en una malla por mano (v1.0.1; en la v1.0, una por material:
## las dagas eran 10 llamadas de dibujo y ahora son 4). La hoja brilla con la calidad y las
## demás piezas con lo suyo: cada valor va en su vértice (ModelMerger.whole). `_blade_parts`
## queda con las mallas que llevan hoja.
func _merge_weapon() -> void:
	var merged: Array[MeshInstance3D] = []
	var bladed: Array[MeshInstance3D] = []
	for pivot: Node3D in [sword, offhand]:
		var held: Array[MeshInstance3D] = []
		var blade: MeshInstance3D = null
		for mesh in _weapon_meshes:
			if pivot.is_ancestor_of(mesh):
				held.append(mesh)
				if mesh in _blade_parts:
					blade = mesh
		if held.is_empty():
			continue
		var bladed_here := blade != null
		var blade_name: String = blade.name if blade else ""
		held = ModelMerger.whole(pivot, held, [], true)
		merged.append_array(held)
		if bladed_here:
			# Una sola pieza no se funde y sigue siendo la suya.
			if not is_instance_valid(blade):
				blade = held[-1]
				blade.name = blade_name
			bladed.append(blade)
	_weapon_meshes = merged
	_blade_parts = bladed


## Pieza de un modelo propio (WeaponData.model) → material. La hoja recibe el de la
## calidad (_apply_blade_material); el núcleo y la gema brillan con el color del tajo.
## Gold es oro fijo (gold_color) y Haft un asta de gel del color de acento que brilla un poco.
enum ModelRole { BLADE, GLOW, METAL, GRIP, GOLD, HAFT }
const MODEL_ROLES := {
	"Blade": ModelRole.BLADE,
	"Core": ModelRole.GLOW,
	"Gem": ModelRole.GLOW,
	"Guard": ModelRole.METAL,
	"Pommel": ModelRole.METAL,
	"Grip": ModelRole.GRIP,
	"Gold": ModelRole.GOLD,
	"Haft": ModelRole.HAFT,
}


## Arma hecha en Blender: instancia el .glb en el pivote y viste cada pieza con
## nuestros materiales toon según su nombre (los del .glb no se usan).
func _build_model(pivot: Node3D, scene: PackedScene) -> void:
	var model := scene.instantiate() as Node3D
	pivot.add_child(model)
	var glow_color := _weapon.data.slash_color
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_weapon_meshes.append(mesh)
		var role: int = _model_role(mesh.name)
		match role:
			ModelRole.BLADE:
				_blade_parts.append(mesh)
			ModelRole.GLOW:
				mesh.material_override = ToonMaterials.toon(glow_color, 0.5, mesh.name.begins_with("Gem"), glow_color, 0.9, 0.7)
			ModelRole.GRIP:
				mesh.material_override = ToonMaterials.toon(leather_color, 0.3, false)
			ModelRole.GOLD:
				mesh.material_override = ToonMaterials.toon(gold_color, 0.4, true, Color.BLACK, 1.0, 0.6)
			ModelRole.HAFT:
				mesh.material_override = ToonMaterials.toon(weapon_accent, 0.45, true, weapon_accent, 0.25, 0.7)
			_:
				mesh.material_override = ToonMaterials.toon(weapon_accent, 0.4, true, Color.BLACK, 1.0, 0.6)


static func _model_role(node_name: String) -> int:
	for prefix: String in MODEL_ROLES:
		if node_name.begins_with(prefix):
			return MODEL_ROLES[prefix]
	push_warning("Pieza de arma sin papel conocido: %s (se pinta como metal)" % node_name)
	return ModelRole.METAL


func _build_sword() -> void:
	_part(sword, _cylinder(0.035, 0.035, 0.18, 8), leather_color, Vector3(0, 0.03, 0), Vector3.ONE, Vector3.ZERO, false)
	_part(sword, _sphere(0.055, 10), gold_color, Vector3(0, 0.14, 0), Vector3.ONE, Vector3.ZERO, true, 0.4, 0.6)
	_part(sword, _capsule(0.05, 0.34), gold_color, Vector3(0, -0.08, 0), Vector3(1.0, 1.0, 0.8), Vector3(0, 0, PI * 0.5), true, 0.4, 0.6)
	_blade_parts.append(_part(sword, _blade(Vector3(0.1, 0.74, 0.035), 0.16), metal_color, Vector3(0, -0.47, 0)))


## Escudo redondo en el antebrazo izquierdo. Su orientación se calculó con la
## mano en la espera (Idle_A): el disco mira hacia fuera, a la izquierda del héroe.
const SHIELD_ROTATION := Vector3(0.968, -3.114, -1.542)
const SHIELD_OFFSET := Vector3(0.0, -0.07, 0.1)


func _build_shield() -> void:
	var shield := _pivot(offhand, "Shield", SHIELD_OFFSET)
	# Las piezas tienen la cara decorada hacia -X: media vuelta para que mire hacia fuera.
	shield.basis = Basis.from_euler(SHIELD_ROTATION) * Basis(Vector3.UP, PI)
	var custom: PackedScene = _weapon.data.offhand_model if _weapon and _weapon.data else null
	if custom:
		_build_model(shield, custom)
		return
	_part(shield, _cylinder(0.34, 0.34, 0.07), gold_color, Vector3.ZERO, Vector3.ONE, Vector3(0, 0, PI * 0.5), true, 0.4, 0.5)
	_part(shield, _cylinder(0.28, 0.28, 0.08), shield_color.darkened(0.05), Vector3(-0.014, 0, 0), Vector3.ONE, Vector3(0, 0, PI * 0.5), false)
	_part(shield, _box(Vector3(0.02, 0.36, 0.08)), gold_color, Vector3(-0.06, 0, 0), Vector3.ONE, Vector3.ZERO, false)
	_part(shield, _box(Vector3(0.02, 0.08, 0.36)), gold_color, Vector3(-0.06, 0.04, 0), Vector3.ONE, Vector3.ZERO, false)


func _build_greatsword() -> void:
	var accent := weapon_accent
	_part(sword, _cylinder(0.04, 0.04, 0.3, 8), leather_color, Vector3(0, 0.08, 0), Vector3.ONE, Vector3.ZERO, false)
	_part(sword, _sphere(0.07, 10), accent, Vector3(0, 0.25, 0), Vector3.ONE, Vector3.ZERO, true, 0.4, 0.6)
	_part(sword, _capsule(0.06, 0.56), accent, Vector3(0, -0.08, 0), Vector3(1.0, 1.0, 0.8), Vector3(0, 0, PI * 0.5), true, 0.4, 0.6)
	_blade_parts.append(_part(sword, _blade(Vector3(0.18, 1.2, 0.05), 0.26), metal_color, Vector3(0, -0.72, 0)))
	_part(sword, _box(Vector3(0.04, 0.95, 0.056)), metal_color.darkened(0.35), Vector3(0, -0.68, 0), Vector3.ONE, Vector3.ZERO, false)


func _build_dagger(pivot: Node3D) -> void:
	_part(pivot, _cylinder(0.03, 0.03, 0.14, 8), leather_color, Vector3(0, 0.03, 0), Vector3.ONE, Vector3.ZERO, false)
	_part(pivot, _capsule(0.035, 0.2), weapon_accent, Vector3(0, -0.05, 0), Vector3(1.0, 1.0, 0.8), Vector3(0, 0, PI * 0.5), true, 0.4, 0.6)
	_blade_parts.append(_part(pivot, _blade(Vector3(0.08, 0.34, 0.03), 0.14), metal_color, Vector3(0, -0.24, 0)))


func _build_staff() -> void:
	var wood := weapon_accent
	_part(sword, _cylinder(0.04, 0.045, 1.55, 8), wood, Vector3(0, 0.12, 0), Vector3.ONE, Vector3.ZERO, true, 0.3)
	_part(sword, _sphere(0.06, 8), wood.darkened(0.25), Vector3(0, -0.66, 0))
	# Cabezal: dos garras doradas sujetando una gema que brilla.
	for side in [-1.0, 1.0]:
		_part(sword, _capsule(0.03, 0.3), gold_color, Vector3(0.09 * side, 0.94, 0), Vector3.ONE, Vector3(0, 0, -0.45 * side), true, 0.4, 0.6)
	_blade_parts.append(_part(sword, _sphere(0.13, 14), metal_color, Vector3(0, 1.04, 0)))


## Arco en la mano derecha (la que alza el clip de disparar), procedural. En el pivote
## "Bow", +Y es arriba, +X hacia delante del héroe: las palas se curvan hacia atrás (hacia
## el arquero) y la cuerda une las puntas. BOW_ROTATION se calculó con la mano en la espera
## (Idle_A), igual que el escudo: el arco queda vertical a un lado.
const BOW_ROTATION := Vector3(0.266, 0.0, -1.5703)
const BOW_SIZE := 1.45
## Inclinación hacia fuera (radianes): con la cámara cenital un arco vertical se ve de canto
## y casi desaparece; inclinado se lee como arco.
const BOW_CANT := 0.8


func _build_bow() -> void:
	var bow := _pivot(sword, "Bow", Vector3.ZERO)
	bow.basis = (Basis.from_euler(BOW_ROTATION) * Basis(Vector3.RIGHT, BOW_CANT)).scaled(Vector3.ONE * BOW_SIZE)
	# Arco con modelo propio (el avanzado, hecho en Sculta): va en el mismo pivote, con las
	# palas a lo largo de Y y la cuerda en -X, como el de primitivas.
	var custom: PackedScene = _weapon.data.model if _weapon and _weapon.data else null
	if custom:
		_build_model(bow, custom)
		return
	var wood := weapon_accent
	_part(bow, _cylinder(0.04, 0.04, 0.16, 8), leather_color, Vector3.ZERO, Vector3.ONE, Vector3.ZERO, false)
	for side in [-1.0, 1.0]:
		# Dos tramos por pala: el primero casi recto, el segundo más curvado.
		_blade_parts.append(_part(bow, _capsule(0.034, 0.34), wood, Vector3(-0.04, 0.15 * side, 0), Vector3.ONE, Vector3(0, 0, 0.27 * side)))
		_blade_parts.append(_part(bow, _capsule(0.027, 0.32), wood.lightened(0.12), Vector3(-0.16, 0.41 * side, 0), Vector3.ONE, Vector3(0, 0, 0.62 * side)))
		_part(bow, _sphere(0.034, 8), gold_color, Vector3(-0.26, 0.53 * side, 0), Vector3.ONE, Vector3.ZERO, true, 0.4, 0.6)
	_part(bow, _cylinder(0.007, 0.007, 1.06, 4), Color(0.96, 0.93, 0.84), Vector3(-0.26, 0, 0), Vector3.ONE, Vector3.ZERO, false)


## Tramos de hoja que dejan estela: [[pivote, base_local, punta_local], ...].
func get_trail_segments() -> Array:
	match style:
		WeaponData.Style.GREATSWORD:
			return [[sword, Vector3(0, -0.3, 0), Vector3(0, -1.55, 0)]]
		WeaponData.Style.DAGGERS:
			return [[sword, Vector3(0, -0.12, 0), Vector3(0, -0.52, 0)], [offhand, Vector3(0, -0.12, 0), Vector3(0, -0.52, 0)]]
		WeaponData.Style.STAFF:
			return [[sword, Vector3(0, 0.85, 0), Vector3(0, 1.18, 0)]]
		WeaponData.Style.BOW:
			return []
	return [[sword, Vector3(0, -0.2, 0), Vector3(0, -0.98, 0)]]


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


# --- Capa (v0.70.0) -------------------------------------------------------------------

const CAPE_STIFFNESS := 70.0
const CAPE_DAMPING := 7.0
## Cuánto se levanta la capa por m/s de marcha hacia delante (rad) y su tope.
const CAPE_PER_SPEED := 0.11
const CAPE_MAX := 0.75


func _process(delta: float) -> void:
	if _cape_bone < 0 or skeleton == null or delta <= 0.0:
		return
	_cape_time += delta
	var at := global_position
	var velocity := Vector3.ZERO if _cape_last == Vector3.INF else (at - _cape_last) / delta
	_cape_last = at
	var local := global_basis.inverse() * velocity
	var forward := maxf(local.z, 0.0) + absf(local.x) * 0.4
	var flutter := sin(_cape_time * 9.0) * 0.05 * clampf(forward / 4.0, 0.0, 1.0) + sin(_cape_time * 1.7) * 0.03
	var target := Vector2(minf(0.06 + forward * CAPE_PER_SPEED, CAPE_MAX) + flutter, clampf(-local.x * 0.06, -0.35, 0.35))
	_cape_speed += (target - _cape_angle) * CAPE_STIFFNESS * delta
	_cape_speed *= exp(-CAPE_DAMPING * delta)
	_cape_angle += _cape_speed * delta
	# Los ejes del modelo (+X a un lado, +Z delante) llevados al espacio del pecho.
	var chest := skeleton.get_bone_parent(_cape_bone)
	var to_chest := skeleton.get_bone_global_pose(chest).basis.orthonormalized().inverse()
	var swing := Quaternion((to_chest * Vector3.RIGHT).normalized(), _cape_angle.x) * Quaternion((to_chest * Vector3.BACK).normalized(), _cape_angle.y)
	skeleton.set_bone_pose_rotation(_cape_bone, swing)


# --- Malla ligera del juego (v1.0) ----------------------------------------------------

## Pone (o quita) la versión ligera de una malla con piel. La entera se guarda en la meta.
func _use_lite(mesh: MeshInstance3D, lite: bool) -> void:
	if mesh.skin == null and mesh.get_parent() != skeleton:
		return
	if lite:
		if mesh.has_meta(&"full_mesh") or mesh.mesh == null:
			return
		var light := lite_mesh(mesh.mesh)
		if light != mesh.mesh:
			mesh.set_meta(&"full_mesh", mesh.mesh)
			mesh.mesh = light
	elif mesh.has_meta(&"full_mesh"):
		mesh.mesh = mesh.get_meta(&"full_mesh")
		mesh.remove_meta(&"full_mesh")


## La versión con ~GAME_DETAIL de los triángulos de `mesh` (la misma si no baja).
static func lite_mesh(mesh: Mesh) -> Mesh:
	if not mesh is ArrayMesh or mesh.get_surface_count() != 1:
		return mesh
	var held: WeakRef = _lite_cache.get(mesh.get_instance_id())
	var cached: Mesh = held.get_ref() if held else null
	if cached:
		return cached
	var arrays: Array = mesh.surface_get_arrays(0)
	var full: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if full.size() < 300:
		return mesh
	var flags: int = mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	var levels := _lod_indices(mesh, arrays, flags)
	var target := int(full.size() * GAME_DETAIL)
	var chosen := full
	for level: PackedInt32Array in levels:
		if level.size() >= target and level.size() < chosen.size():
			chosen = level
	if chosen.size() >= full.size() * 0.9:
		return mesh
	var light_arrays := arrays.duplicate()
	light_arrays[Mesh.ARRAY_INDEX] = chosen
	var light := ArrayMesh.new()
	light.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, light_arrays, [], {}, flags)
	light.surface_set_material(0, mesh.surface_get_material(0))
	ModelMerger.drop_dead(_lite_cache)
	_lite_cache[mesh.get_instance_id()] = weakref(light)
	return light


## Índices de cada nivel reducido de la malla: los suyos o, si no tiene, unos nuevos.
static func _lod_indices(mesh: Mesh, arrays: Array, flags: int) -> Array[PackedInt32Array]:
	var levels: Array[PackedInt32Array] = []
	var surface: Dictionary = RenderingServer.mesh_get_surface(mesh.get_rid(), 0)
	var wide: bool = int(surface.get("vertex_count", 0)) > 65535
	for lod: Dictionary in surface.get("lods", []):
		var bytes: PackedByteArray = lod["index_data"]
		if wide:
			levels.append(bytes.to_int32_array())
			continue
		var level := PackedInt32Array()
		level.resize(bytes.size() / 2)
		for i in level.size():
			level[i] = bytes.decode_u16(i * 2)
		levels.append(level)
	if levels.is_empty():
		var importer := ImporterMesh.new()
		importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, null, "", flags)
		importer.generate_lods(25.0, 60.0, [])
		for i in importer.get_surface_lod_count(0):
			levels.append(importer.get_surface_lod_indices(0, i))
	return levels

