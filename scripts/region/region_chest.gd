class_name RegionChest
extends Node3D
## Cofre fijo de la región 1 (docs/REGION1.md). Cuatro tipos, cada uno con su color
## y su contenido (`roll`, sin nodos, también lo usan los tests):
##   Común: oro y materiales (exploración).
##   Raro: una pieza de equipo de calidad común y oro (secundarias, zonas ocultas).
##   Épico: un arma Rara (Épica sólo a veces, EPIC_GRADE_CHANCE) y fragmentos comodín
##          (puzzles, subjefe, secretos). v0.51.0: antes la Épica salía el 35 %.
##   Legendario: una pieza única de calidad legendaria (el jefe final y el gran secreto).
## Algunos cofres dan una pieza única fija con su calidad (RegionOne.UNIQUE_ITEMS): las
## doce esquirlas dan su anillo en Épica dentro de un cofre épico.
## Cada cofre se abre una vez por personaje (RegionState).

signal opened(chest: RegionChest, drop: LootRoll.Drop)

const GOLD: Array[Vector2i] = [Vector2i(25, 50), Vector2i(40, 80), Vector2i(80, 140), Vector2i(150, 250)]
const MATERIALS: Array[Vector2i] = [Vector2i(2, 3), Vector2i(1, 2), Vector2i(2, 3), Vector2i(3, 4)]
## Épico: el arma es Rara; Épica con esta probabilidad. Además, fragmentos comodín.
const EPIC_GRADE_CHANCE := 0.1
const EPIC_FRAGMENTS := Vector2i(1, 2)
const TRIM := Color(1.0, 0.78, 0.3)

var id: StringName
var tier: RegionOne.Chest = RegionOne.Chest.COMMON
var interactable: Interactable
var _lid: Node3D


func setup(chest_id: StringName) -> void:
	id = chest_id
	tier = RegionOne.CHESTS[chest_id][3] if RegionOne.CHESTS.has(chest_id) else RegionOne.Chest.COMMON


func _ready() -> void:
	_build()
	interactable = Interactable.new()
	interactable.name = "Interact"
	interactable.prompt = "Abrir: %s" % RegionOne.CHEST_NAMES[tier].to_lower()
	interactable.kind = Interactable.Kind.CHEST
	interactable.radius = 2.2
	interactable.glint = true
	interactable.glint_radius = 1.0
	add_child(interactable)
	interactable.interacted.connect(_on_interacted)
	_marker = MinimapMarker.new()
	_marker.kind = MinimapMarker.Kind.CHEST
	_marker.pin_to_edge = false
	add_child(_marker)
	# Cofres escondidos (v0.54.0): no salen en el mapa hasta pasar cerca.
	_marker.visible = not RegionOne.HIDDEN_CHESTS.has(id)


var _marker: MinimapMarker


## Marca en el mapa (el templo la enciende con la brújula o al pisar la sala).
func set_marked(on: bool) -> void:
	if _marker:
		_marker.visible = on


func _process(_delta: float) -> void:
	if _marker == null or _marker.visible:
		return
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player and Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length() <= RegionOne.SHARD_REVEAL:
		_marker.visible = true


## Lo que da un cofre de este tipo. `legendary_item`: la pieza única (legendarios).
## `unique`: [id de la pieza, calidad] si el cofre tiene pieza fija (RegionOne.UNIQUE_ITEMS).
static func roll(kind: RegionOne.Chest, hero_level: int, rng: RandomNumberGenerator, unique: Array = []) -> LootRoll.Drop:
	var drop := LootRoll.Drop.new()
	drop.gold = rng.randi_range(GOLD[kind].x, GOLD[kind].y)
	for i in rng.randi_range(MATERIALS[kind].x, MATERIALS[kind].y):
		var material: StringName = ChestOpening.MATERIALS[rng.randi_range(0, ChestOpening.MATERIALS.size() - 1)]
		drop.materials[material] = int(drop.materials.get(material, 0)) + 1
	match kind:
		RegionOne.Chest.RARE:
			var armor := ArmorCatalog.get_default().items.filter(func(a: ArmorData) -> bool: return not a.unique)
			var piece := GearItem.create(armor[rng.randi_range(0, armor.size() - 1)].id, WeaponQuality.Grade.COMMON, "", hero_level)
			if piece:
				drop.gear.append(piece)
		RegionOne.Chest.EPIC:
			drop.materials[ChestOpening.FRAGMENT] = rng.randi_range(EPIC_FRAGMENTS.x, EPIC_FRAGMENTS.y)
			if unique.is_empty():
				var weapons: Array[StringName] = []
				for weapon in WeaponCatalog.get_default().weapons:
					if not weapon.advanced:
						weapons.append(weapon.variant_id)
				var grade := WeaponQuality.Grade.EPIC if rng.randf() < EPIC_GRADE_CHANCE else WeaponQuality.Grade.RARE
				var weapon_item := GearItem.create(weapons[rng.randi_range(0, weapons.size() - 1)], grade, "", hero_level)
				if weapon_item:
					drop.gear.append(weapon_item)
	if not unique.is_empty():
		var piece := GearItem.create(unique[0], int(unique[1]), "", hero_level)
		if piece:
			drop.gear.append(piece)
	return drop


## Abrir se celebra según el tipo (v0.50.7). El común se abre al momento; los demás
## tiemblan antes (más cuanto mejor es: expectación), y al abrirse sueltan luz de su
## color, monedas que saltan y el nombre de lo mejor que traen subiendo del cofre. El
## épico añade su fanfarria; el legendario, además, cámara lenta, la música bajada y
## un temblor de cámara.
const SUSPENSE: Array[float] = [0.0, 0.35, 0.6, 0.95]
var is_opening := false


func _on_interacted(player: Player) -> void:
	interactable.enabled = false
	is_opening = true
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var drop := roll(tier, player.progression.profile.level, rng, RegionOne.UNIQUE_ITEMS.get(id, []))
	var color := RegionOne.CHEST_COLORS[tier]
	var bright := Color(color.r * 1.5, color.g * 1.5, color.b * 1.5)
	var wait := SUSPENSE[tier]
	if wait > 0.0:
		Sfx.play(Sfx.LEAVES, -4.0)
		var shake := create_tween()
		var steps := int(wait / 0.07)
		for i in steps:
			var side := 0.07 * (1.0 + float(i) / steps) * (1.0 if i % 2 == 0 else -1.0)
			shake.tween_property(self, "rotation:z", side, 0.035)
			shake.tween_property(_lid, "rotation:x", -0.12 * float(i) / steps, 0.035)
		shake.tween_property(self, "rotation:z", 0.0, 0.035)
		CombatFX.burst(global_position + Vector3(0, 0.7, 0), bright, 6 + 4 * tier, 1.2, 0.08, wait, 1.5, 60.0)
		await shake.finished
	Sfx.play(Sfx.CHEST_OPEN)
	CombatFX.burst(global_position + Vector3(0, 0.8, 0), bright, 18 + 6 * tier, 4.0, 0.12, 0.6, -6.0, 80.0)
	if tier >= RegionOne.Chest.RARE:
		CombatFX.light_pillar(global_position, color)
		CombatFX.shockwave(global_position, Color(color, 0.85), 2.5 + tier, 0.5)
		# Monedas que saltan del cofre.
		CombatFX.burst(global_position + Vector3(0, 0.9, 0), Color(1.6, 1.25, 0.4), 10 + 8 * tier, 5.5, 0.09, 1.0, -12.0, 28.0)
	if tier == RegionOne.Chest.EPIC:
		Sfx.play(Sfx.FANFARE_EPIC)
		CombatFX.shake(0.15)
	elif tier == RegionOne.Chest.LEGENDARY:
		Sfx.play(Sfx.FANFARE_LEGENDARY)
		Sfx.duck_music(-10.0, 1.8)
		CombatFX.hitstop(0.5, 0.35)
		CombatFX.shake(0.3)
		GameSettings.vibrate(GameSettings.Haptic.BIG_KILL)
	var best := best_item(drop)
	if best and tier >= RegionOne.Chest.RARE:
		_reveal(best)
	opened.emit(self, drop)
	is_opening = false
	var tween := create_tween()
	tween.tween_property(_lid, "rotation:x", -1.9, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.9 + 0.3 * tier)
	tween.tween_property(self, "scale", Vector3.ONE * 0.01, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)


## El nombre de la pieza sube del cofre y se queda un momento para poder leerlo.
func _reveal(item: GearItem) -> void:
	var label := Label3D.new()
	label.name = "ChestReveal"
	label.text = "%s\n%s" % [item.display_name(), item.quality_name()]
	label.font = UiStyle.font()
	label.font_size = 64 if tier >= RegionOne.Chest.EPIC else 52
	label.outline_size = 20
	label.modulate = item.color()
	label.outline_modulate = UiStyle.INK
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.pixel_size = 0.0065
	label.render_priority = 20
	label.outline_render_priority = 19
	get_parent().add_child(label)
	label.global_position = global_position + Vector3(0, 0.9, 0)
	label.scale = Vector3.ONE * 0.3
	var tween := label.create_tween()
	tween.tween_property(label, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "global_position:y", global_position.y + 1.25, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_interval(1.4)
	tween.tween_property(label, "modulate:a", 0.0, 0.4)
	tween.parallel().tween_property(label, "outline_modulate:a", 0.0, 0.4)
	tween.tween_callback(label.queue_free)


## La pieza de mejor calidad del botín (o null si sólo trae oro y materiales).
static func best_item(drop: LootRoll.Drop) -> GearItem:
	var best: GearItem = null
	for item in drop.gear:
		if best == null or item.quality > best.quality:
			best = item
	return best


func _build() -> void:
	var size := 1.0 + 0.12 * tier
	var wood := RegionOne.CHEST_COLORS[tier] if tier != RegionOne.Chest.COMMON else Color(0.62, 0.38, 0.2)
	var body := _box(Vector3(1.0, 0.55, 0.7) * size, wood.darkened(0.15))
	body.position = Vector3(0, 0.3 * size, 0)
	add_child(body)
	var band := _box(Vector3(1.04, 0.1, 0.74) * size, TRIM)
	band.position = Vector3(0, 0.5 * size, 0)
	add_child(band)
	_lid = Node3D.new()
	_lid.position = Vector3(0, 0.58, -0.35) * size
	add_child(_lid)
	var lid := _box(Vector3(1.0, 0.25, 0.7) * size, wood.lightened(0.05))
	lid.position = Vector3(0, 0.12, 0.35) * size
	_lid.add_child(lid)
	var clasp := _box(Vector3(0.18, 0.2, 0.06) * size, TRIM)
	clasp.position = Vector3(0, 0.02, 0.72) * size
	_lid.add_child(clasp)
	add_child(ToonMaterials.make_blob_shadow(0.7 * size))
	if tier >= RegionOne.Chest.EPIC:
		var light := OmniLight3D.new()
		light.light_color = RegionOne.CHEST_COLORS[tier]
		light.light_energy = 0.9
		light.omni_range = 3.0
		light.position = Vector3(0, 1.0, 0.4)
		add_child(light)


func _box(size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = ToonMaterials.toon(color, 0.25, true)
	return mesh
