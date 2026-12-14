class_name CharacterProfile
extends RefCounted
## Datos persistentes del héroe. Sólo lo que no se puede recalcular:
## atributos y estadísticas se derivan de nivel + talentos (+ equipo).
## Sexo y aspecto (`look`) son exclusivamente visuales: no intervienen en ninguna fórmula.

enum Sex { MALE, FEMALE }

const DEFAULT_WEAPON := "knight_sword"
const SEX_KEYS := {Sex.MALE: "male", Sex.FEMALE: "female"}

var character_id: String = ""
var display_name: String = ""
var sex: Sex = Sex.MALE
## Personaje elegido (id de HeroAppearance). Vacío en partidas anteriores: ver get_look().
var look: String = ""
## Cara de las partidas anteriores a v0.48.1 (HeroAppearance.LEGACY_FACES). Sólo se
## lee para traducirla a `style`.
var face: String = ""
## Peinado, barba y colores: {"hair", "hair_color", "beard", "beard_color"} (HairKit).
## Vacío = el de su cara antigua o el de su clase: ver get_style().
var style: Dictionary = {}
## Unix time (segundos, UTC).
var created_at: int = 0
var level: int = 1
var xp: int = 0
## Puntos asignados por el jugador: "strength"/"agility"/"intellect"/"vitality" → puntos.
var attributes: Dictionary = {}
## Puntos concedidos fuera de la subida de nivel (misiones, objetos…).
var bonus_attribute_points: int = 0
var bonus_talent_points: int = 0
## id de talento (String) → rango invertido.
var talents: Dictionary = {}
## variant_id del arma equipada ("" = la predeterminada del catálogo).
var equipped_weapon: String = DEFAULT_WEAPON
## Maestría por tipo de arma: "greatsword" → {"level", "xp", "variants": {"0": id}}.
## La gestiona WeaponMastery.
var mastery: Dictionary = {}
## Mochila y equipo puesto (lo gestiona HeroInventory). Vacío = aún sin repartir.
var inventory: Dictionary = {}
## Oro, gemas y materiales (lo gestiona Wallet).
var wallet: Dictionary = {}
## Victorias contra cada jefe (id → veces). La primera entrega su arma avanzada.
var boss_kills: Dictionary = {}
## Cofres de gemas: semilla del siguiente y garantía (lo gestiona ChestOpening).
var chests: Dictionary = {}
## Gemas de logros y secretos ya cobradas: id → true (lo gestiona GemRewards).
var gem_awards: Dictionary = {}
## Venta al recoger: las piezas de esta calidad o menor se venden al caer (-1 = nunca).
## No vende piezas de conjunto. Ver CharacterProgression.collect_loot.
var auto_sell_quality: int = -1
## Título elegido (GemRewards.TITLES; vacío = ninguno). Se ve bajo el nombre.
var title: String = ""
## Historia: hitos, misiones y diálogos vistos (lo gestiona StoryProgress).
## Las partidas anteriores a la historia llegan con {"legacy": true} (todo abierto).
var story: Dictionary = {}
## Habilidades elegidas por tipo de arma: {"<estilo>": {"0": id estándar, "1": id ulti}}.
## Vacío = la inicial del arma (SkillLoadout).
var skills: Dictionary = {}
## Sets guardados (hasta 5): ver HeroSets.
var sets: Array = []


static func create(hero_name: String, hero_sex: Sex, hero_look: String = "", hero_style: Dictionary = {}) -> CharacterProfile:
	var profile := CharacterProfile.new()
	profile.character_id = IdUtil.uuid_v4()
	profile.display_name = hero_name
	profile.sex = hero_sex
	profile.look = hero_look
	if not hero_style.is_empty():
		profile.style = HeroAppearance.sanitize_style(hero_style, hero_sex)
	profile.created_at = int(Time.get_unix_time_from_system())
	return profile


## Aspecto del héroe; las partidas sin `look` usan el del sexo que guardaron.
func get_look() -> String:
	if not look.is_empty():
		return HeroAppearance.ALIASES.get(look, look)
	return "rogue" if sex == Sex.FEMALE else "knight"


## Peinado y barba del héroe: el elegido; en partidas anteriores, el de su cara; si
## no, el de su clase. Siempre válido para su sexo.
func get_style() -> Dictionary:
	if not style.is_empty():
		return HeroAppearance.sanitize_style(style, sex)
	if HeroAppearance.LEGACY_FACES.has(face):
		return HeroAppearance.sanitize_style(HeroAppearance.style_from_face(face), sex)
	return HeroAppearance.default_style(get_look(), sex)


## Para el guardado: ids como texto.
static func _plain(value: Dictionary) -> Dictionary:
	var result := {}
	for key: Variant in value:
		result[str(key)] = str(value[key])
	return result


static func sex_to_key(value: Sex) -> String:
	return SEX_KEYS.get(value, "male")


static func sex_from_key(key: String) -> Sex:
	return Sex.FEMALE if key == "female" else Sex.MALE


func to_dict() -> Dictionary:
	return {
		"character_id": character_id,
		"name": display_name,
		"sex": sex_to_key(sex),
		"look": look,
		"face": face,
		"style": _plain(style),
		"created_at": created_at,
		"level": level,
		"xp": xp,
		"attributes": attributes.duplicate(),
		"bonus_attribute_points": bonus_attribute_points,
		"bonus_talent_points": bonus_talent_points,
		"talents": talents.duplicate(),
		"equipped_weapon": equipped_weapon,
		"mastery": mastery.duplicate(true),
		"inventory": inventory.duplicate(true),
		"wallet": wallet.duplicate(true),
		"boss_kills": boss_kills.duplicate(true),
		"chests": chests.duplicate(true),
		"gem_awards": gem_awards.duplicate(),
		"auto_sell_quality": auto_sell_quality,
		"title": title,
		"story": story.duplicate(true),
		"skills": skills.duplicate(true),
		"sets": sets.duplicate(true),
	}


## Tolerante: los campos ausentes toman su valor por defecto, así una
## partida de una versión anterior sigue cargando.
static func from_dict(data: Dictionary) -> CharacterProfile:
	var profile := CharacterProfile.new()
	profile.character_id = str(data.get("character_id", ""))
	if profile.character_id.is_empty():
		profile.character_id = IdUtil.uuid_v4()
	profile.display_name = str(data.get("name", ""))
	profile.sex = sex_from_key(str(data.get("sex", "male")))
	profile.look = str(data.get("look", ""))
	profile.face = str(data.get("face", ""))
	var raw_style: Variant = data.get("style", {})
	if raw_style is Dictionary and not (raw_style as Dictionary).is_empty():
		profile.style = HeroAppearance.sanitize_style(raw_style, profile.sex)
	profile.created_at = int(data.get("created_at", 0))
	profile.level = maxi(1, int(data.get("level", 1)))
	profile.xp = maxi(0, int(data.get("xp", 0)))
	profile.bonus_attribute_points = maxi(0, int(data.get("bonus_attribute_points", 0)))
	profile.bonus_talent_points = maxi(0, int(data.get("bonus_talent_points", 0)))
	var raw_attributes: Variant = data.get("attributes", {})
	if raw_attributes is Dictionary:
		for key: Variant in raw_attributes:
			var points := int(raw_attributes[key])
			if points > 0:
				profile.attributes[str(key)] = points
	profile.equipped_weapon = str(data.get("equipped_weapon", DEFAULT_WEAPON))
	var raw_mastery: Variant = data.get("mastery", {})
	if raw_mastery is Dictionary:
		profile.mastery = (raw_mastery as Dictionary).duplicate(true)
	var raw_inventory: Variant = data.get("inventory", {})
	if raw_inventory is Dictionary:
		profile.inventory = (raw_inventory as Dictionary).duplicate(true)
	var raw_chests: Variant = data.get("chests", {})
	if raw_chests is Dictionary:
		profile.chests = (raw_chests as Dictionary).duplicate(true)
		if profile.chests.has("seed"):
			profile.chests["seed"] = int(profile.chests["seed"])
	profile.auto_sell_quality = clampi(int(data.get("auto_sell_quality", -1)), -1, WeaponQuality.Grade.RARE)
	profile.title = str(data.get("title", ""))
	var raw_story: Variant = data.get("story", {})
	if raw_story is Dictionary:
		profile.story = (raw_story as Dictionary).duplicate(true)
	var raw_awards: Variant = data.get("gem_awards", {})
	if raw_awards is Dictionary:
		profile.gem_awards = (raw_awards as Dictionary).duplicate()
	var raw_bosses: Variant = data.get("boss_kills", {})
	if raw_bosses is Dictionary:
		for id: Variant in raw_bosses:
			profile.boss_kills[str(id)] = maxi(0, int(raw_bosses[id]))
	var raw_wallet: Variant = data.get("wallet", {})
	if raw_wallet is Dictionary:
		profile.wallet = (raw_wallet as Dictionary).duplicate(true)
	var raw_skills: Variant = data.get("skills", {})
	if raw_skills is Dictionary:
		profile.skills = (raw_skills as Dictionary).duplicate(true)
	var raw_sets: Variant = data.get("sets", [])
	if raw_sets is Array:
		for entry: Variant in raw_sets:
			if entry is Dictionary:
				profile.sets.append((entry as Dictionary).duplicate(true))
	var raw_talents: Variant = data.get("talents", {})
	if raw_talents is Dictionary:
		for key: Variant in raw_talents:
			var rank := int(raw_talents[key])
			if rank > 0:
				profile.talents[str(key)] = rank
	return profile
