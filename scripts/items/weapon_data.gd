class_name WeaponData
extends Resource
## Definición estática de una VARIANTE de arma (p. ej. "Espada del Caballero").
## Es un dato de diseño: no cambia durante la partida. Cada ejemplar que posee
## el jugador es un WeaponInstance que apunta a uno de estos recursos.
##
## Lo que diferencia a un arma (docs/WEAPONS.md): forma del ataque y remate
## del combo, movilidad al atacar, pasiva, habilidad y atributo que la potencia.

enum Style { SWORD_SHIELD, GREATSWORD, DAGGERS, STAFF, BOW }
enum DamageType { PHYSICAL, MAGIC }

## Identificador único de la variante. Es la clave que usa la fusión:
## sólo se fusionan armas con el mismo variant_id y el mismo grado.
@export var variant_id: StringName
## Familia (espadas, hachas…). Sirve para agrupar y filtrar, NUNCA para fusionar.
@export var family_id: StringName
@export var display_name: String = ""
@export_multiline var description: String = ""
## Estilo de combate: decide el modelo y las animaciones.
@export var style: Style = Style.SWORD_SHIELD
## Obsoleto: la interfaz usa WeaponScaling.describe(style) (80 % / 20 %).
@export var scaling_text: String = "Fuerza"

@export_group("Combate")
@export var base_damage: int = 10
@export var damage_per_level: int = 2
@export var attacks_per_second: float = 1.5
## Alcance del golpe en metros, medido desde el centro del portador.
@export var attack_range: float = 2.2
## Apertura del arco de golpe, en grados.
@export_range(10.0, 360.0) var arc_degrees: float = 140.0
@export var knockback: float = 5.0
@export var damage_type: DamageType = DamageType.PHYSICAL
## Velocidad de movimiento mientras ataca (1 = sin penalización).
@export_range(0.0, 1.0) var attack_move_multiplier: float = 0.5
## Golpes del combo; el último usa `finisher`. 0 o sin remate = sin combo.
@export var combo_length: int = 3
@export var finisher: AttackPattern
## Si existe, el ataque básico dispara este proyectil en lugar de un tajo.
@export var projectile: ProjectileData

@export_group("Pasiva y habilidades")
@export var passive: WeaponPassive
## Habilidad secundaria: enfriamiento corto, de uso frecuente.
@export var skill: WeaponSkill
## Habilidad principal: la fuerte, con enfriamiento largo.
@export var ultimate: WeaponSkill

@export_group("Progresión")
@export var max_level: int = 30
@export var base_upgrade_gold: int = 50
## Crecimiento geométrico del coste en oro por nivel.
@export var gold_growth: float = 1.25
@export var upgrade_material_id: StringName = &"iron_ore"
@export var base_upgrade_materials: int = 2
@export var materials_per_level: int = 1

@export_group("Avanzada")
## Arma avanzada (docs/EQUIPMENT.md §6): siempre Épica o mejor, no sale como botín
## ni se fusiona; sube de calidad con la esencia de su jefe.
@export var advanced: bool = false
## Región a la que pertenece (fabricar otra de la misma región).
@export var region: StringName
## Material del jefe que la mejora.
@export var essence_id: StringName

@export_group("Visual")
## Imagen definitiva del arma para las casillas. Si no está, se dibuja según su estilo.
@export var icon: Texture2D
@export var blade_color: Color = Color(0.85, 0.9, 1.0)
@export var accent_color: Color = Color(1.0, 0.78, 0.3)
## Color del tajo (efecto visual) al atacar.
@export var slash_color: Color = Color(0.75, 0.92, 1.0)
## Modelo propio (.glb hecho en tools/blender/) que sustituye a las piezas procedurales
## de la mano. Empuñadura en el origen y hoja hacia −Y; el material de cada pieza sale
## de su nombre (HeroModel.MODEL_ROLES). Espada, mandoble, dagas y (v0.64.1) bastón, que
## sube por +Y con el cabezal arriba. El arco sigue siendo procedural.
@export var model: PackedScene
## Escudo propio de la espada (tools/blender/<id>.py → <id>_shield.glb): cara hacia −X,
## centrado en el origen. Sin él, el escudo redondo procedural.
@export var offhand_model: PackedScene
## Peso del golpe: escala la pausa al impacto (hit stop), la sacudida de cámara
## y el aplastamiento del cuerpo. 1 = espada; mandoble > 1; dagas < 1.
@export_range(0.3, 2.5) var hit_weight: float = 1.0


func is_valid() -> bool:
	return variant_id != &"" and base_damage > 0 and attacks_per_second > 0.0


## Habilidad de una ranura (PlayerSkill.Slot).
func get_skill(slot: int) -> WeaponSkill:
	return ultimate if slot == 1 else skill


func is_magic() -> bool:
	return damage_type == DamageType.MAGIC


func is_ranged() -> bool:
	return projectile != null


## ¿El golpe número `index` (0, 1, 2…) del combo es el remate?
func is_finisher_step(index: int) -> bool:
	return finisher != null and combo_length > 0 and index % combo_length == combo_length - 1
