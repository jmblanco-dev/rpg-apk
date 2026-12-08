class_name HeroAppearance
extends Resource
## Aspecto visual del héroe según el sexo elegido. SÓLO visual: no contiene ni
## influye en estadísticas.
##
## Hoy el modelo es procedural (KnightModel) y estas variantes cambian
## colores, silueta y peinado. Cuando haya modelos .glb, se asigna `model_scene`
## (escena que exponga la misma interfaz de pivotes que KnightModel) y el
## jugador la usará sin cambiar la lógica. Ver docs/ASSETS.md.

const PATHS := {
	CharacterProfile.Sex.MALE: "res://resources/appearance/hero_male.tres",
	CharacterProfile.Sex.FEMALE: "res://resources/appearance/hero_female.tres",
}

enum Hair { SHORT, PONYTAIL }

@export var sex: CharacterProfile.Sex = CharacterProfile.Sex.MALE
@export var display_name: String = ""
## Modelo definitivo (opcional). Vacío → modelo procedural.
@export var model_scene: PackedScene

@export_group("Modelo procedural")
@export var tunic_color := Color(0.22, 0.4, 0.82)
@export var cape_color := Color(0.85, 0.22, 0.25)
@export var skin_color := Color(1.0, 0.82, 0.68)
@export var hair_color := Color(0.42, 0.24, 0.14)
@export var hair: Hair = Hair.SHORT
## Escala del torso (anchura, alto, fondo): silueta más estilizada o robusta.
@export var torso_scale := Vector3.ONE
@export var lashes: bool = false


static func for_sex(value: CharacterProfile.Sex) -> HeroAppearance:
	var appearance := load(PATHS.get(value, PATHS[CharacterProfile.Sex.MALE])) as HeroAppearance
	return appearance if appearance else HeroAppearance.new()
