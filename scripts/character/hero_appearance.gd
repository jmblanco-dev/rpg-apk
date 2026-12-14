class_name HeroAppearance
extends Resource
## Aspecto visual del héroe: uno de los personajes KayKit (CC0). SÓLO visual: no
## contiene ni influye en estadísticas. Todos comparten esqueleto (Rig_Medium),
## así que las mismas animaciones y armas sirven para cualquiera.

## id (CharacterProfile.look) → recurso. El orden es el de la pantalla de creación.
const PATHS := {
	"knight": "res://resources/appearance/knight.tres",
	"rogue": "res://resources/appearance/rogue.tres",
	"barbarian": "res://resources/appearance/barbarian.tres",
	"ranger": "res://resources/appearance/ranger.tres",
	"mage": "res://resources/appearance/mage.tres",
}
## Aspectos que ya no existen → el que los sustituye (la Sombra se unió a la Pícara:
## su capucha y su máscara son ahora la ropa inicial de la Pícara).
const ALIASES := {"rogue_hooded": "rogue"}
const DEFAULT_ID := "knight"

## Peinado, barba y sus colores (HairKit) desde v0.48.1. Antes se elegía una «cara»
## que traía todo junto; las partidas guardadas con cara se traducen con LEGACY_FACES.
const LEGACY_FACES := {
	"blond": {"hair": &"short", "hair_color": &"blond", "beard": &"none", "beard_color": &"blond"},
	"bearded": {"hair": &"shaved", "hair_color": &"grey", "beard": &"full", "beard_color": &"grey"},
	"mustache": {"hair": &"tousled", "hair_color": &"brown", "beard": &"goatee", "beard_color": &"brown"},
	"redhead": {"hair": &"ponytail", "hair_color": &"auburn", "beard": &"none", "beard_color": &"auburn"},
	"raven": {"hair": &"long", "hair_color": &"black", "beard": &"none", "beard_color": &"black"},
}
## Aspecto con el que se propone cada clase (el del personaje KayKit original).
const CLASS_FACE := {"knight": "blond", "barbarian": "bearded", "ranger": "mustache", "rogue": "redhead", "mage": "raven"}

@export var id: String = DEFAULT_ID
## Nombre de la clase en masculino; `female_name` en femenino (vacío = el mismo).
@export var display_name: String = ""
@export var female_name: String = ""
@export_multiline var description: String = ""
## Sexo con el que se propone la clase en la creación (sólo visual).
@export var sex: CharacterProfile.Sex = CharacterProfile.Sex.MALE
## Personaje .glb con el esqueleto Rig_Medium.
@export var model_scene: PackedScene
## Color de acento en la interfaz (tarjeta de selección).
@export var accent := Color(0.45, 0.7, 1.0)
## Peinado, barba y colores (ids de HairKit). Los pone compose().
@export var hair: StringName = &"short"
@export var hair_color: StringName = &"brown"
@export var beard: StringName = &"none"
@export var beard_color: StringName = &"brown"


static func ids() -> Array[String]:
	var list: Array[String] = []
	for key: String in PATHS:
		list.append(key)
	return list


static func by_id(look: String) -> HeroAppearance:
	look = ALIASES.get(look, look)
	var appearance := load(PATHS.get(look, PATHS[DEFAULT_ID])) as HeroAppearance
	return appearance if appearance else HeroAppearance.new()


## Nombre de la clase según el sexo (Pícaro / Pícara…).
func name_for(hero_sex: CharacterProfile.Sex) -> String:
	if hero_sex == CharacterProfile.Sex.FEMALE and not female_name.is_empty():
		return female_name
	return display_name


## Peinado y barba de una cara antigua (partidas anteriores a v0.48.1).
static func style_from_face(face: String) -> Dictionary:
	return (LEGACY_FACES.get(face, LEGACY_FACES["blond"]) as Dictionary).duplicate()


## Peinado y barba con los que se propone una clase.
static func default_style(look: String, hero_sex: CharacterProfile.Sex) -> Dictionary:
	return sanitize_style(style_from_face(CLASS_FACE.get(ALIASES.get(look, look), "blond")), hero_sex)


## Completa y corrige un estilo: ids conocidos y, para la heroína, sin barba.
static func sanitize_style(style: Dictionary, hero_sex: CharacterProfile.Sex) -> Dictionary:
	var hair_id := StringName(str(style.get("hair", "short")))
	var beard_id := StringName(str(style.get("beard", "none")))
	var hair_tone := StringName(str(style.get("hair_color", "brown")))
	var beard_tone := StringName(str(style.get("beard_color", hair_tone)))
	return {
		"hair": hair_id if HairKit.HAIRSTYLES.has(hair_id) else &"short",
		"hair_color": hair_tone if HairKit.HAIR_COLORS.has(hair_tone) else &"brown",
		"beard": beard_id if HairKit.BEARDS.has(beard_id) and hero_sex == CharacterProfile.Sex.MALE else &"none",
		"beard_color": beard_tone if HairKit.HAIR_COLORS.has(beard_tone) else &"brown",
	}


## Clase con el sexo y el estilo elegidos: nombre en su género, rostro del sexo y pelo.
static func compose(look: String, hero_sex: CharacterProfile.Sex, style: Dictionary = {}) -> HeroAppearance:
	var appearance := by_id(look).duplicate() as HeroAppearance
	var clean := sanitize_style(style if not style.is_empty() else default_style(look, hero_sex), hero_sex)
	appearance.model_scene = HairKit.face_scene(hero_sex)
	appearance.display_name = appearance.name_for(hero_sex)
	appearance.sex = hero_sex
	appearance.hair = clean.hair
	appearance.hair_color = clean.hair_color
	appearance.beard = clean.beard
	appearance.beard_color = clean.beard_color
	return appearance


## Aspecto del perfil. Las partidas anteriores a los personajes KayKit no
## tienen `look` (se elige según el sexo) y las anteriores a v0.48.1, estilo (ver
## CharacterProfile.get_style()).
static func for_profile(profile: CharacterProfile) -> HeroAppearance:
	if profile == null:
		return by_id(DEFAULT_ID)
	return compose(profile.get_look(), profile.sex, profile.get_style())
