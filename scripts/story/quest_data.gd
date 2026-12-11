class_name QuestData
extends Resource
## Una misión en datos (docs/STORY.md §8.3). Sin código por misión: pasos,
## diálogos, recompensa e hitos que se alcanzan al completarla.

enum Kind { MAIN, REGION, LUMO, ECHO }

const KIND_NAMES := {Kind.MAIN: "Principal", Kind.REGION: "Región", Kind.LUMO: "Reto de Lumo", Kind.ECHO: "Eco Lumenari"}

@export var id: StringName = &""
## 0 = prólogo. Las de la arena de pruebas usan -1.
@export var chapter: int = 0
@export var kind: Kind = Kind.MAIN
@export var title: String = ""
@export_multiline var summary: String = ""
## Quien la da (StorySpeakers).
@export var giver: StringName = &"lumo"
@export var objectives: Array[QuestObjective] = []
## Misiones que tienen que estar completadas antes.
@export var prerequisites: Array[StringName] = []
## Empieza sola en cuanto se cumplen los requisitos.
@export var auto_start: bool = true
@export var intro: Array[DialogueLine] = []
@export var outro: Array[DialogueLine] = []
@export var reward_xp: int = 0
@export var reward_gold: int = 0
## Experiencia de maestría para el arma que lleves al completarla (retos de Lumo).
@export var reward_mastery: int = 0
## Hitos de la historia que se alcanzan al completarla (StoryFeatures.MILESTONES).
@export var milestones: Array[StringName] = []


func kind_name() -> String:
	return KIND_NAMES.get(kind, "")


func objective(step: int) -> QuestObjective:
	return objectives[step] if step >= 0 and step < objectives.size() else null
