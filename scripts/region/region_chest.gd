class_name RegionChest
extends Node3D
## Cofre fijo de la región 1 (docs/REGION1.md). Cuatro tipos, cada uno con su color
## y su contenido (`roll`, sin nodos, también lo usan los tests):
##   Común: oro y materiales (exploración).
##   Raro: una pieza de equipo de calidad común y oro (secundarias, zonas ocultas).
##   Épico: un arma de calidad rara o épica, o fragmentos comodín de mejora (puzzles,
##          subjefe, secretos).
##   Legendario: una pieza única de calidad legendaria (jefe, todas las esquirlas, el
##               gran secreto). Sólo sale de ese cofre (RegionOne.LEGENDARY_ITEMS).
## Cada cofre se abre una vez por personaje (RegionState).

signal opened(chest: RegionChest, drop: LootRoll.Drop)

const GOLD: Array[Vector2i] = [Vector2i(25, 50), Vector2i(40, 80), Vector2i(80, 140), Vector2i(150, 250)]
const MATERIALS: Array[Vector2i] = [Vector2i(2, 3), Vector2i(1, 2), Vector2i(2, 3), Vector2i(3, 4)]
## Épico: probabilidad de arma (si no, fragmentos comodín de mejora).
const EPIC_WEAPON_CHANCE := 0.65
const EPIC_FRAGMENTS := Vector2i(2, 3)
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
	var marker := MinimapMarker.new()
	marker.kind = MinimapMarker.Kind.CHEST
	marker.pin_to_edge = false
	add_child(marker)


## Lo que da un cofre de este tipo. `legendary_item`: la pieza única (legendarios).
static func roll(kind: RegionOne.Chest, hero_level: int, rng: RandomNumberGenerator, legendary_item: StringName = &"") -> LootRoll.Drop:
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
			if rng.randf() < EPIC_WEAPON_CHANCE:
				var weapons: Array[StringName] = []
				for weapon in WeaponCatalog.get_default().weapons:
					if not weapon.advanced:
						weapons.append(weapon.variant_id)
				var grade := WeaponQuality.Grade.EPIC if rng.randf() < 0.35 else WeaponQuality.Grade.RARE
				var weapon_item := GearItem.create(weapons[rng.randi_range(0, weapons.size() - 1)], grade, "", hero_level)
				if weapon_item:
					drop.gear.append(weapon_item)
			else:
				drop.materials[ChestOpening.FRAGMENT] = rng.randi_range(EPIC_FRAGMENTS.x, EPIC_FRAGMENTS.y)
		RegionOne.Chest.LEGENDARY:
			var unique := GearItem.create(legendary_item, WeaponQuality.Grade.LEGENDARY, "", hero_level)
			if unique:
				drop.gear.append(unique)
	return drop


func _on_interacted(player: Player) -> void:
	interactable.enabled = false
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var drop := roll(tier, player.progression.profile.level, rng, RegionOne.LEGENDARY_ITEMS.get(id, &""))
	Sfx.play(Sfx.CHEST_OPEN)
	var color := RegionOne.CHEST_COLORS[tier]
	CombatFX.burst(global_position + Vector3(0, 0.8, 0), Color(color.r * 1.5, color.g * 1.5, color.b * 1.5), 18 + 6 * tier, 4.0, 0.12, 0.6, -6.0, 80.0)
	opened.emit(self, drop)
	var tween := create_tween()
	tween.tween_property(_lid, "rotation:x", -1.9, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.9)
	tween.tween_property(self, "scale", Vector3.ONE * 0.01, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)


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
