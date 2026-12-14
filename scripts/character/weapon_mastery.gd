class_name WeaponMastery
extends RefCounted
## Maestría por tipo de arma (espada y escudo, mandoble, dagas, bastón).
## Sube al usar el arma y MEJORA sus habilidades: +5 % de daño y −3 % de recarga por nivel
## (CharacterProgression.skill_power / skill_cooldown). No desbloquea nada (prompt 5):
## las variantes las abre el árbol de talentos (`variant_unlock`); aquí sólo se guarda
## cuál está elegida.
## Guarda en CharacterProfile.mastery: {"greatsword": {"level": 2, "xp": 40,
## "variants": {"0": "slam_aftershock"}}}. No sabe nada de nodos.

signal xp_changed(style: WeaponData.Style)
signal leveled_up(style: WeaponData.Style, level: int)
signal variant_changed(style: WeaponData.Style, slot: int)

const STYLE_KEYS := {
	WeaponData.Style.SWORD_SHIELD: "sword_shield",
	WeaponData.Style.GREATSWORD: "greatsword",
	WeaponData.Style.DAGGERS: "daggers",
	WeaponData.Style.STAFF: "staff",
	WeaponData.Style.BOW: "bow",
}

var profile: CharacterProfile
var config: MasteryConfig
## Multiplicador de experiencia por tipo de arma (style → factor). Es el único
## punto para bonificaciones futuras (p. ej. +25 % con el arma afín del origen).
var xp_multipliers: Dictionary = {}
## (SkillVariant) -> bool: ¿está abierta esa variante? Lo pone CharacterProgression
## (nodo de talento aprendido). Sin él, ninguna variante está abierta.
var variant_unlock: Callable

## Fracciones de experiencia por golpe aún no sumadas (no se guardan).
var _fraction: Dictionary = {}


func _init(character: CharacterProfile, mastery_config: MasteryConfig) -> void:
	profile = character
	config = mastery_config


static func style_key(style: WeaponData.Style) -> String:
	return STYLE_KEYS.get(style, "sword_shield")


func level(style: WeaponData.Style) -> int:
	return int(_entry(style).get("level", 1))


func xp(style: WeaponData.Style) -> int:
	return int(_entry(style).get("xp", 0))


func xp_to_next(style: WeaponData.Style) -> int:
	return config.xp_to_next(level(style))


func is_max_level(style: WeaponData.Style) -> bool:
	return level(style) >= config.max_level


func get_progress(style: WeaponData.Style) -> float:
	if is_max_level(style):
		return 1.0
	return clampf(float(xp(style)) / float(maxi(1, xp_to_next(style))), 0.0, 1.0)


func get_xp_multiplier(style: WeaponData.Style) -> float:
	return float(xp_multipliers.get(style, 1.0))


## Suma experiencia (ya multiplicada aquí). Devuelve los niveles ganados.
func add_xp(style: WeaponData.Style, amount: float) -> int:
	if amount <= 0.0 or is_max_level(style):
		return 0
	var total := amount * get_xp_multiplier(style) + float(_fraction.get(style, 0.0))
	var whole := floori(total)
	_fraction[style] = total - whole
	if whole <= 0:
		return 0
	var entry := _entry(style, true)
	var current_level := int(entry.get("level", 1))
	var current_xp := int(entry.get("xp", 0)) + whole
	var gained := 0
	while current_level < config.max_level and current_xp >= config.xp_to_next(current_level):
		current_xp -= config.xp_to_next(current_level)
		current_level += 1
		gained += 1
	if current_level >= config.max_level:
		current_xp = 0
	entry["level"] = current_level
	entry["xp"] = current_xp
	xp_changed.emit(style)
	for i in gained:
		leveled_up.emit(style, current_level - gained + i + 1)
	return gained


## Experiencia de un golpe acertado con un arma de `attacks_per_second`.
func xp_for_hit(attacks_per_second: float) -> float:
	return config.xp_per_attack_second / maxf(0.1, attacks_per_second)


# --- Variantes -------------------------------------------------------------------

func variants_for(style: WeaponData.Style, slot: int) -> Array[SkillVariant]:
	return config.variants_for(style, slot)


func is_unlocked(variant: SkillVariant) -> bool:
	return variant != null and variant_unlock.is_valid() and bool(variant_unlock.call(variant))


## Variante elegida para esa ranura, o null (habilidad original).
func selected_variant(style: WeaponData.Style, slot: int) -> SkillVariant:
	var id := StringName(str((_entry(style).get("variants", {}) as Dictionary).get(str(slot), "")))
	if id == &"":
		return null
	var variant := config.find_variant(id)
	return variant if variant and variant.style == style and variant.slot == slot and is_unlocked(variant) else null


## Elige variante (&"" = original). "" si se aplicó; si no, el motivo.
func select_variant(style: WeaponData.Style, slot: int, id: StringName) -> String:
	if id != &"":
		var variant := config.find_variant(id)
		if variant == null or variant.style != style or variant.slot != slot:
			return "Esa variante no es de este arma"
		if not is_unlocked(variant):
			return "Se abre en la rama de talentos de %s" % TalentData.path_name(int(variant.style)).to_lower()
	var selected := selected_variant(style, slot)
	if (selected.id if selected else &"") == id:
		return ""
	var entry := _entry(style, true)
	var chosen: Dictionary = entry.get("variants", {})
	if id == &"":
		chosen.erase(str(slot))
	else:
		chosen[str(slot)] = String(id)
	entry["variants"] = chosen
	variant_changed.emit(style, slot)
	return ""


## La habilidad que se usa de verdad: la original o su variante elegida.
func resolve_skill(style: WeaponData.Style, slot: int, base: WeaponSkill) -> WeaponSkill:
	var variant := selected_variant(style, slot)
	return variant.apply(base) if variant and base else base


## Quita datos imposibles (niveles fuera de rango, variantes que ya no existen).
func sanitize() -> void:
	var clean := {}
	for style: WeaponData.Style in STYLE_KEYS:
		var key := style_key(style)
		var raw: Variant = profile.mastery.get(key, {})
		if not raw is Dictionary:
			continue
		var entry := {
			"level": clampi(int(raw.get("level", 1)), 1, config.max_level),
			"xp": maxi(0, int(raw.get("xp", 0))),
		}
		if int(entry["level"]) >= config.max_level:
			entry["xp"] = 0
		else:
			entry["xp"] = mini(int(entry["xp"]), config.xp_to_next(int(entry["level"])) - 1)
		var variants := {}
		var raw_variants: Variant = raw.get("variants", {})
		if raw_variants is Dictionary:
			for slot_key: Variant in raw_variants:
				var variant := config.find_variant(StringName(str(raw_variants[slot_key])))
				if variant and variant.style == style and str(variant.slot) == str(slot_key):
					variants[str(slot_key)] = String(variant.id)
		if not variants.is_empty():
			entry["variants"] = variants
		if int(entry["level"]) > 1 or int(entry["xp"]) > 0 or not variants.is_empty():
			clean[key] = entry
	profile.mastery = clean


func _entry(style: WeaponData.Style, create: bool = false) -> Dictionary:
	var key := style_key(style)
	if not profile.mastery.has(key):
		if not create:
			return {}
		profile.mastery[key] = {"level": 1, "xp": 0}
	return profile.mastery[key]
