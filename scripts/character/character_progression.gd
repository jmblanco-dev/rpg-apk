class_name CharacterProgression
extends RefCounted
## El héroe en juego: une perfil, experiencia, talentos y estadísticas.
## Es la única puerta para modificar la progresión; la escena y la interfaz
## llaman aquí y escuchan sus señales. No sabe nada de nodos ni de guardado.

## Algo persistente ha cambiado (XP, nivel, talentos).
signal changed
## Una subida de nivel y lo que concede (puntos, desbloqueos).
signal leveled_up(new_level: int, rewards: LevelRewards)
signal talents_changed
signal attributes_changed
## El jugador ha cambiado de arma equipada.
signal weapon_changed(weapon_id: StringName)
## Un tipo de arma sube de maestría.
signal mastery_leveled_up(style: WeaponData.Style, level: int)
## Ha cambiado el equipo puesto o la mochila.
signal equipment_changed
## Se ha elegido otra variante de habilidad.
signal skill_variant_changed(style: WeaponData.Style, slot: int)
## Se ha elegido otra habilidad para una ranura (o se cargó un set).
signal skills_changed(style: int)

const DEFAULT_CONFIG := "res://resources/progression/progression_config.tres"
const DEFAULT_RULES := "res://resources/progression/attribute_rules.tres"
const DEFAULT_CATALOG := "res://resources/progression/talents/catalog.tres"
const DEFAULT_BASE_STATS := "res://resources/stats/player_base_stats.tres"
const DEFAULT_MASTERY := "res://resources/progression/mastery.tres"

const SOURCE_TALENTS := &"talents"
const SOURCE_EQUIPMENT := &"equipment"
## Mejoras permanentes ganadas en las regiones (región 1: todas las esquirlas, +10 % de
## vida máxima; decisión del prompt 4).
const SOURCE_REGIONS := &"regions"
## (v1.2: la vida de las esquirlas la dan los escalones del Espejo del Alba, DawnMirror.)
## Maestría de arma (prompt 5: MEJORA, no desbloquea): cada nivel por encima del 1 da a
## todas las habilidades de esa arma +5 % de daño y −3 % de recarga (nivel 5: +20 % y −12 %).
## Desbloquear habilidades y variantes es del árbol de talentos.
const SKILL_POWER_PER_MASTERY := 0.05
const SKILL_COOLDOWN_PER_MASTERY := 0.03

var profile: CharacterProfile
var config: ProgressionConfig
var catalog: TalentCatalog
var experience: ExperienceSystem
var talents: TalentTree
var attributes: AttributeAllocation
var stats: CharacterStats
var mastery: WeaponMastery
var inventory: HeroInventory
var wallet: Wallet
## Pociones de vida y maná y las mejoras de la botica (v0.62.0).
var potions: PotionBelt
## Habilidad elegida en cada ranura con cada arma.
var loadout: SkillLoadout
## Sets guardados (atributos, talentos, habilidades y equipo).
var sets: HeroSets
## Lo pone la escena: el héroe está en la base principal (la Plaza del Corazón).
## Reiniciar atributos o talentos y cargar un set sólo se puede aquí. Gastar puntos
## nuevos, en cualquier sitio. (Decisión v0.46.0.)
var at_base: bool = true
## Lo pone la escena: hay combate (enemigos cerca o daño reciente). El arma sólo
## se cambia fuera de combate.
var in_combat: bool = false
var story: StoryProgress


static func create(character: CharacterProfile, progression_config: ProgressionConfig = null, talent_catalog: TalentCatalog = null, base_stats: StatBlock = null, rules: AttributeRules = null, mastery_config: MasteryConfig = null) -> CharacterProgression:
	var progression := CharacterProgression.new()
	progression.profile = character
	progression.config = progression_config if progression_config else load(DEFAULT_CONFIG) as ProgressionConfig
	progression.catalog = talent_catalog if talent_catalog else load(DEFAULT_CATALOG) as TalentCatalog
	var block := base_stats if base_stats else load(DEFAULT_BASE_STATS) as StatBlock
	var attribute_rules := rules if rules else load(DEFAULT_RULES) as AttributeRules
	progression.experience = ExperienceSystem.new(character, progression.config)
	progression.talents = TalentTree.new(character, progression.catalog, progression.config)
	progression.talents.sanitize()
	progression.attributes = AttributeAllocation.new(character, progression.config)
	progression.attributes.sanitize()
	progression.stats = CharacterStats.new(block, attribute_rules, character.level)
	progression.stats.set_allocated(progression.attributes.allocated_all())
	progression.talents.attribute_lookup = progression.stats.get_base_attribute
	progression.mastery = WeaponMastery.new(character, mastery_config if mastery_config else load(DEFAULT_MASTERY) as MasteryConfig)
	progression.mastery.sanitize()
	var tree := progression.talents
	progression.mastery.variant_unlock = func(variant: SkillVariant) -> bool: return tree.has_variant(variant.id)
	# Afinidad de la clase: más experiencia de maestría con su arma (HeroOrigin).
	progression.mastery.xp_multipliers = HeroOrigin.xp_multipliers(character.get_look())
	progression.wallet = Wallet.new(character)
	progression.wallet.changed.connect(progression._on_wallet_changed)
	progression.potions = PotionBelt.new(character)
	progression.potions.changed.connect(func() -> void: progression.changed.emit())
	progression.inventory = HeroInventory.new(character)
	progression.stats.set_source(SOURCE_EQUIPMENT, progression.inventory.build_modifiers())
	progression.refresh_region_bonus()
	progression._sync_weapon_style()
	progression.loadout = SkillLoadout.new(character, progression.talents)
	progression.loadout.changed.connect(progression._on_loadout_changed)
	progression.sets = HeroSets.new(progression)
	progression.inventory.changed.connect(progression._on_inventory_changed)
	progression.inventory.slot_changed.connect(progression._on_slot_changed)
	progression.story = StoryProgress.new(character)
	progression.story.quest_completed.connect(progression._on_quest_completed)
	progression.story.milestone_reached.connect(progression._on_milestone_reached)
	progression.story.changed.connect(progression._on_story_changed)
	progression.experience.leveled_up.connect(progression._on_leveled_up)
	progression.mastery.xp_changed.connect(progression._on_mastery_xp_changed)
	progression.mastery.leveled_up.connect(progression._on_mastery_leveled_up)
	progression.mastery.variant_changed.connect(progression._on_skill_variant_changed)
	# Conexiones a métodos (no lambdas): una lambda que capture `progression`
	# crearía un ciclo de referencias y nunca se liberaría.
	progression.experience.xp_changed.connect(progression._on_xp_changed)
	progression.talents.changed.connect(progression._on_talents_changed)
	progression.attributes.changed.connect(progression._on_attributes_changed)
	return progression


func grant_xp(amount: int, source: StringName = ExperienceSystem.SOURCE_ENEMY) -> int:
	return experience.add_xp(amount, source)


## "" si se invirtió; si no, el motivo.
func invest_talent(id: StringName) -> String:
	var problem := talents.check_invest(id)
	if problem.is_empty():
		talents.invest(id)
	return problem


## Reiniciar es gratis, pero sólo en la base. Devuelve los puntos devueltos (-1: no se puede aquí).
func reset_talents() -> int:
	if not at_base:
		return -1
	return talents.reset()


## Reparte puntos de atributo de una vez ({&"strength": 2, &"agility": 1}).
## "" si se aplicó; si no, el motivo.
func allocate_attributes(changes: Dictionary) -> String:
	var problem := attributes.check(changes)
	if problem.is_empty():
		attributes.apply(changes)
	return problem


func reset_attributes() -> int:
	if not at_base:
		return -1
	return attributes.reset()


## Equipa un objeto de la mochila. "" si se hizo; si no, el motivo.
func equip_item(item: GearItem) -> String:
	if item and item.is_weapon() and in_combat:
		return "No puedes cambiar de arma en combate."
	return inventory.equip(item)


## Elige la habilidad de una ranura con un tipo de arma (SkillLoadout.INITIAL = la del arma).
func select_skill(style: int, slot: int, id: StringName) -> String:
	return loadout.select(style, slot, id)


## Potencia de las habilidades de un arma por su maestría: +5 % por nivel desde el 1.
## Decisión v0.46.0 (las variantes, desde el prompt 5, las abre el árbol de talentos).
func skill_power(style: int) -> float:
	return 1.0 + SKILL_POWER_PER_MASTERY * (mastery.level(style as WeaponData.Style) - 1)


## Factor de recarga de las habilidades de un arma por su maestría: −3 % por nivel desde
## el 1 (prompt 5). Se multiplica con Stat.COOLDOWN (Intelecto y talentos).
func skill_cooldown(style: int) -> float:
	return 1.0 - SKILL_COOLDOWN_PER_MASTERY * (mastery.level(style as WeaponData.Style) - 1)


## Quita lo de una ranura (a la mochila). "" si se hizo; si no, el motivo.
func unequip_slot(slot: int) -> String:
	return inventory.unequip(slot)


## Entrega un botín: oro, materiales y piezas. La mochila no tiene límite y nada se
## vende solo (v0.51.0: se quitó la venta al recoger; la venta rápida es a mano).
## Devuelve las piezas que entraron en la mochila.
func collect_loot(drop: LootRoll.Drop) -> Array[GearItem]:
	var kept: Array[GearItem] = []
	if drop == null:
		return kept
	for item in drop.gear:
		if inventory.add(item):
			kept.append(item)
	wallet.add_gold(drop.gold)
	for id: StringName in drop.materials:
		wallet.add_material(id, int(drop.materials[id]))
	for item in kept:
		story.reach(&"first_loot")
		if GearSetCatalog.get_default().for_item(item.id) != null:
			story.reach(&"first_set_piece")
	return kept


## ¿Puede entrar en una venta rápida hasta `max_quality`, mirando sólo la pieza? Nunca
## armas avanzadas, afinadas ni con candado. Lo que depende del resto de la mochila (los
## Sets guardados y cuál es la mejor copia) lo decide quick_sell_items. -1 = ninguna.
static func is_quick_sellable(item: GearItem, max_quality: int) -> bool:
	if item == null or max_quality < 0 or item.quality > max_quality or item.locked:
		return false
	return not GearForge.is_advanced(item) and item.tuned_count() == 0


## Lo que vendería una venta rápida hasta `max_quality` (sólo de la mochila): lo que
## sobra, con la misma regla que usa la forja para gastar por su cuenta (GearSpares). No
## vende lo de un Set guardado ni la mejor copia de un arma, una pieza de conjunto o una
## pieza con pasiva; sus copias repetidas, sí (v1.0: antes no vendía ninguna pieza de
## conjunto, y se acumulaban, y sí cualquier arma aunque fuera la única).
func quick_sell_items(max_quality: int) -> Array[GearItem]:
	var items: Array[GearItem] = []
	var ctx := GearSpares.context(inventory)
	for item in inventory.bag:
		if is_quick_sellable(item, max_quality) and GearSpares.is_spare(item, ctx):
			items.append(item)
	return items


## Por qué no se vende el resto de lo que hay hasta esa calidad (GearSpares.Keep →
## cuántas piezas), para contarlo en el panel.
func quick_sell_kept(max_quality: int) -> Dictionary:
	var kept := {}
	var ctx := GearSpares.context(inventory)
	for item in inventory.bag:
		if max_quality < 0 or item.quality > max_quality or GearForge.is_advanced(item):
			continue
		var reason := GearSpares.keep_reason(item, ctx)
		if reason != GearSpares.Keep.NONE:
			kept[reason] = int(kept.get(reason, 0)) + 1
	return kept


## Vende de golpe todo lo de quick_sell_items. Devuelve el oro recibido.
func quick_sell(max_quality: int) -> int:
	var items := quick_sell_items(max_quality)
	var gold := 0
	for item in items:
		inventory.bag.erase(item)
		gold += item.sell_value()
	if not items.is_empty():
		inventory.item_changed(null)
		wallet.add_gold(gold)
	return gold


## Vende una pieza de la mochila. Devuelve el oro recibido (0 si no se pudo: no está
## en la mochila o tiene candado).
func sell_item(item: GearItem) -> int:
	if item == null or item.locked or not inventory.remove_from_bag(item):
		return 0
	var value := item.sell_value()
	wallet.add_gold(value)
	return value


## Equipa el arma de ese tipo que haya en la mochila (la de mejor calidad).
## false si ya la llevaba o no la tiene.
func equip_weapon(weapon_id: StringName) -> bool:
	if weapon_id == &"" or String(weapon_id) == profile.equipped_weapon:
		return false
	if in_combat:
		return false
	var item := inventory.find_in_bag(weapon_id)
	return item != null and inventory.equip(item).is_empty()


## Experiencia de maestría para el tipo de arma. Devuelve los niveles ganados.
func grant_mastery_xp(style: WeaponData.Style, amount: float) -> int:
	return mastery.add_xp(style, amount)


## Elige la variante de una habilidad (&"" = la original). "" si se aplicó; si no, el motivo.
func select_skill_variant(style: WeaponData.Style, slot: int, variant_id: StringName) -> String:
	return mastery.select_variant(style, slot, variant_id)


## Puntos sin gastar (atributos + talentos ya desbloqueados): para avisos en el HUD.
func has_unspent_points() -> bool:
	return (is_feature_unlocked(StoryFeatures.ATTRIBUTES) and attributes.points_available() > 0) or (is_feature_unlocked(StoryFeatures.TALENTS) and talents.points_available() > 0)


## Abierta por nivel (ProgressionConfig) y por la historia (StoryFeatures).
func is_feature_unlocked(feature: StringName) -> bool:
	return config.is_unlocked(feature, profile.level) and story.is_unlocked(feature)


func _on_xp_changed(_xp: int, _next: int) -> void:
	changed.emit()


func _on_leveled_up(new_level: int) -> void:
	stats.set_level(new_level)
	var rewards := LevelRewards.new()
	rewards.level = new_level
	rewards.attribute_points = config.attribute_points_at(new_level) - config.attribute_points_at(new_level - 1)
	rewards.talent_points = config.talent_points_at(new_level) - config.talent_points_at(new_level - 1)
	rewards.unlocked = config.features_unlocked_between(new_level - 1, new_level)
	changed.emit()
	leveled_up.emit(new_level, rewards)


func _on_attributes_changed() -> void:
	stats.set_allocated(attributes.allocated_all())
	# Los nodos que piden atributos pueden activarse o apagarse.
	_refresh_talent_modifiers()
	changed.emit()
	attributes_changed.emit()


func _on_talents_changed() -> void:
	_refresh_talent_modifiers()
	changed.emit()
	talents_changed.emit()


func _on_mastery_xp_changed(_style: WeaponData.Style) -> void:
	changed.emit()


func _on_mastery_leveled_up(style: WeaponData.Style, new_level: int) -> void:
	if new_level >= 3:
		story.reach(&"mastery_3")
	mastery_leveled_up.emit(style, new_level)


func _on_skill_variant_changed(style: WeaponData.Style, slot: int) -> void:
	changed.emit()
	skill_variant_changed.emit(style, slot)


func _on_inventory_changed() -> void:
	stats.set_source(SOURCE_EQUIPMENT, inventory.build_modifiers())
	check_inventory_milestones()
	changed.emit()
	equipment_changed.emit()


## Hitos que dependen de lo que lleva el héroe. Afinar y fusionar se hacen en la
## forja, así que sólo se anuncian cuando la forja ya está abierta.
func check_inventory_milestones() -> void:
	if inventory.bag.size() >= 20:
		story.reach(&"bag_many")
	if not story.is_unlocked(StoryFeatures.FORGE):
		return
	var groups := {}
	for item in inventory.bag:
		if item.quality >= WeaponQuality.Grade.RARE:
			story.reach(&"first_rare")
		if not WeaponQuality.is_max(item.quality):
			var key := "%d:%d" % [item.slot(), item.quality]
			groups[key] = int(groups.get(key, 0)) + 1
			if int(groups[key]) >= WeaponQuality.FUSION_COST:
				story.reach(&"fusion_ready")
	for slot: Variant in inventory.equipped:
		var worn := inventory.equipped[slot] as GearItem
		if worn and worn.quality >= WeaponQuality.Grade.RARE:
			story.reach(&"first_rare")


## +10 % de vida máxima si ya se reunieron todas las esquirlas de la región 1.
func refresh_region_bonus() -> void:
	var bonus := DawnMirror.health_bonus(self)
	if bonus > 0.0:
		stats.set_source(SOURCE_REGIONS, [StatModifier.make(Stat.MAX_HEALTH, bonus, StatModifier.Op.PERCENT)])
	else:
		stats.clear_source(SOURCE_REGIONS)


## Elige el título que se ve bajo el nombre (sólo uno ganado; "" lo quita).
func set_title(value: String) -> bool:
	if value != "" and not value in GemRewards.earned_titles(self):
		return false
	profile.title = value
	changed.emit()
	return true


func _on_quest_completed(quest: QuestData) -> void:
	if quest.reward_xp > 0:
		grant_xp(quest.reward_xp, ExperienceSystem.SOURCE_QUEST)
	if quest.reward_gold > 0:
		wallet.add_gold(quest.reward_gold)
	changed.emit()


func _on_story_changed() -> void:
	changed.emit()


func _on_milestone_reached(_milestone: StringName, features: Array[StringName]) -> void:
	if StoryFeatures.FORGE in features:
		check_inventory_milestones()
	changed.emit()


func _on_slot_changed(slot: int) -> void:
	if slot == GearSlot.Slot.WEAPON:
		_sync_weapon_style()
		weapon_changed.emit(StringName(profile.equipped_weapon))


## El escalado 80/20 depende del tipo de arma puesta (WeaponScaling).
func _sync_weapon_style() -> void:
	var item := inventory.get_weapon()
	if item and item.weapon:
		stats.set_weapon_style(item.weapon.style)
	_refresh_talent_modifiers()


## Sólo los talentos de la rama del arma puesta (y los generales) dan sus bonificaciones.
func _refresh_talent_modifiers() -> void:
	stats.set_source(SOURCE_TALENTS, talents.build_modifiers(stats.weapon_style))


func _on_loadout_changed(style: int) -> void:
	changed.emit()
	skills_changed.emit(style)


func _on_wallet_changed() -> void:
	if wallet.gems() > 0:
		story.reach(&"first_gems")
	changed.emit()
