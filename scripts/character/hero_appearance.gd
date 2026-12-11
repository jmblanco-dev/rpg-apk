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

@export var id: String = DEFAULT_ID
@export var display_name: String = ""
@export_multiline var description: String = ""
## Sexo que se guarda en el perfil al elegir este aspecto (sólo informativo).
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


## Aspecto del perfil. Las partidas anteriores a los personajes KayKit no
## tienen `look`: se elige según el sexo que guardaron.
static func for_profile(profile: CharacterProfile) -> HeroAppearance:
	if profile == null:
		return by_id(DEFAULT_ID)
	return by_id(profile.get_look())
