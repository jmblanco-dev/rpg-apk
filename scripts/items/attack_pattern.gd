class_name AttackPattern
extends Resource
## Forma de un golpe cuerpo a cuerpo especial (el remate del combo).
## Los golpes normales usan el alcance y el arco del propio WeaponData;
## el remate los modifica con estos valores.

## Animación del golpe (la interpreta PlayerAnimator según el estilo del arma).
enum Motion { SWING, THRUST, SPIN, CROSS }

@export var display_name: String = ""
@export var motion: Motion = Motion.SWING
## Metros que se suman al alcance del arma.
@export var range_bonus: float = 0.0
@export_range(10.0, 360.0) var arc_degrees: float = 150.0
@export var damage_multiplier: float = 1.0
@export var knockback_multiplier: float = 1.0
## El remate dura más que un golpe normal (ciclo × este valor).
@export var duration_multiplier: float = 1.0
## Empuja al portador hacia delante (metros) al golpear.
@export var lunge: float = 0.0

@export_group("A distancia")
## Armas a distancia (v0.64.0): disparos del remate, abiertos en abanico.
@export_range(1, 7) var projectiles: int = 1
## Grados entre el primer y el último disparo del abanico.
@export var spread_degrees: float = 0.0
## Proyectil propio del remate (null: el del arma).
@export var projectile: ProjectileData
