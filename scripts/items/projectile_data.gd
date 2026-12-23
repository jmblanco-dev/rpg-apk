class_name ProjectileData
extends Resource
## Proyectil mágico (ataque básico del bastón, orbes de habilidades).

@export var speed: float = 14.0
## Distancia máxima antes de explotar o desvanecerse.
@export var max_distance: float = 7.5
## Radio en el que toca a un enemigo.
@export var hit_radius: float = 0.45
## Radio de la explosión al impactar (0: sólo al enemigo tocado).
@export var explosion_radius: float = 1.2
## Atraviesa enemigos y daña periódicamente a todo lo que toca.
@export var pierce: bool = false
## Segundos entre daños cuando atraviesa.
@export var tick_interval: float = 0.3
@export var size: float = 0.22
@export var color: Color = Color(0.6, 0.75, 1.0)
## Forma alargada (flechas, cuchillos) en lugar de un orbe.
@export var elongated: bool = false
## Se dibuja una flecha de verdad (astil, punta y plumas) con un halo tenue del color.
@export var arrow_model: bool = false
## Al atravesar, golpea una sola vez a cada enemigo (flechas) en lugar de cada `tick_interval`.
@export var hit_once: bool = false
## Aturde a los enemigos que daña.
@export var stun_time: float = 0.0
## Texto de ese aturdimiento («¡Enraizado!»); vacío: «¡Aturdido!».
@export var stun_text: String = ""

@export_group("Estados y zona")
## v1.0 (docs/TALENTS.md). Estado que deja en los enemigos que daña (EnemyStatus.Kind; -1:
## ninguno) y cuántas cargas.
@export var status: int = -1
@export var status_stacks: int = 1
## Congela de verdad a los que daña estos segundos (flecha helada).
@export var freeze_time: float = 0.0
## Al estallar deja una zona en el suelo que daña a intervalos (LingeringField). 0: no.
@export var field_duration: float = 0.0
@export var field_radius: float = 2.0
@export var field_interval: float = 0.5
@export var field_multiplier: float = 0.3
