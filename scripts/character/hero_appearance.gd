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

## Caras (sólo la cabeza del .glb; la ropa la ponen las prendas). id → escena, sexos
## con los que se puede elegir y nombre. La morena de pelo largo vale para los dos.
const FACES := {
	"blond": {"scene": "res://assets/characters/kaykit/Knight.glb", "sexes": [CharacterProfile.Sex.MALE], "name": "Rubio"},
	"bearded": {"scene": "res://assets/characters/kaykit/Barbarian.glb", "sexes": [CharacterProfile.Sex.MALE], "name": "Barbudo"},
	"mustache": {"scene": "res://assets/characters/kaykit/Ranger.glb", "sexes": [CharacterProfile.Sex.MALE], "name": "Bigote"},
	"redhead": {"scene": "res://assets/characters/kaykit/Rogue.glb", "sexes": [CharacterProfile.Sex.FEMALE], "name": "Pelirroja"},
	"raven": {"scene": "res://assets/characters/kaykit/Mage.glb", "sexes": [CharacterProfile.Sex.MALE, CharacterProfile.Sex.FEMALE], "name": "Pelo largo"},
}
## Cara propia de cada clase (la del personaje KayKit original).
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


## Caras que se pueden elegir con ese sexo, en orden.
static func faces_for(hero_sex: CharacterProfile.Sex) -> Array[String]:
	var list: Array[String] = []
	for id: String in FACES:
		if hero_sex in FACES[id].sexes:
			list.append(id)
	return list


static func face_allowed(face: String, hero_sex: CharacterProfile.Sex) -> bool:
	return FACES.has(face) and hero_sex in FACES[face].sexes


## Cara por defecto: la de la clase si vale para ese sexo; si no, la primera del sexo.
static func default_face(look: String, hero_sex: CharacterProfile.Sex) -> String:
	var own: String = CLASS_FACE.get(ALIASES.get(look, look), "blond")
	return own if face_allowed(own, hero_sex) else faces_for(hero_sex)[0]


## Clase con la cara y el sexo elegidos: nombre en su género y la cabeza de esa cara.
static func compose(look: String, hero_sex: CharacterProfile.Sex, face: String) -> HeroAppearance:
	var appearance := by_id(look).duplicate() as HeroAppearance
	if not face_allowed(face, hero_sex):
		face = default_face(look, hero_sex)
	appearance.model_scene = load(FACES[face].scene) as PackedScene
	appearance.display_name = appearance.name_for(hero_sex)
	appearance.sex = hero_sex
	return appearance


## Aspecto del perfil. Las partidas anteriores a los personajes KayKit no
## tienen `look` (se elige según el sexo) y las anteriores a las caras, `face`.
static func for_profile(profile: CharacterProfile) -> HeroAppearance:
	if profile == null:
		return by_id(DEFAULT_ID)
	return compose(profile.get_look(), profile.sex, profile.get_face())
