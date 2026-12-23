class_name ArmorData
extends Resource
## Una pieza de armadura o accesorio (casco, pechera, guantes, pantalones, botas,
## collar, anillo). Sus estadísticas principales están diseñadas (sin azar):
## crecen con el nivel y un poco con la calidad (docs/EQUIPMENT.md §2).

@export var id: StringName
@export var display_name: String = ""
@export var slot: GearSlot.Slot = GearSlot.Slot.HEAD
@export_multiline var description: String = ""
@export var modifiers: Array[StatModifier] = []
@export_group("Icono")
## Forma del icono (ItemIcon: &"helm", &"hood", &"plate", &"robe", &"gauntlet"…).
@export var icon_shape: StringName
## Material del icono: sus colores (ItemIcon.Fabric).
@export var icon_material: int = 0
## Imagen definitiva de la pieza. Si está, sustituye al dibujo.
@export var icon: Texture2D
@export_group("Aspecto")
## Cómo se ve puesta (Wardrobe.LOOKS): qué piezas pone en el héroe. Vacío = nada.
@export var look: StringName
## Tinte de esas piezas (alfa = intensidad; la piel no se tiñe). Collar y anillo
## usan los colores de su icono.
@export var dye: Color = Color(1, 1, 1, 0)
## Segundo tinte, para el cuero y los remates cálidos de la prenda (correas, cinturones,
## capa): con alfa 0 se tiñen como lo demás. Da prendas de dos tonos.
@export var trim: Color = Color(1, 1, 1, 0)
## Brillo de esos remates (0 = no brillan). Conjuntos avanzados: brasas, savia.
@export var glow: float = 0.0
## El tinte se ve con su color exacto: la tela principal de la prenda toma justo ese color
## (los conjuntos nuevos). Sin esto conserva la luz de la textura, y un tinte claro sobre
## una prenda oscura queda oscuro (las prendas de antes, ajustadas así a ojo).
@export var true_dye: bool = false
## Color de la capa, si la prenda trae una (alfa 0 = la del ribete, o la del tinte si no
## hay ribete). La capa es lo que más se ve desde la cámara: cada conjunto elige la suya.
@export var cape: Color = Color(1, 1, 1, 0)
## Adorno rígido que la pieza añade al héroe (assets/armor/<id>.glb, hecho en Sculta):
## cuernos en el casco, hombreras en la pechera. Vacío = ninguno. Sólo cabeza y torso.
@export var ornament: StringName
@export_group("")
## Crecimiento de las estadísticas principales por nivel (0.08 = +8 % por nivel).
@export var growth_per_level: float = 0.08
## Pieza única (región 1: los cofres legendarios): no sale en el botín ni en cofres al azar.
@export var unique: bool = false


## Modificadores con la calidad y el nivel aplicados. Las estadísticas enteras (vida,
## defensa…) se redondean para no enseñar decimales.
func modifiers_for(grade: int, level: int = 1) -> Array[StatModifier]:
	var factor := WeaponQuality.stat_multiplier(grade) * (1.0 + growth_per_level * (maxi(1, level) - 1))
	var result: Array[StatModifier] = []
	for modifier in modifiers:
		if modifier == null:
			continue
		var scaled := modifier.scaled(factor)
		if Stat.INFO.has(scaled.stat) and Stat.INFO[scaled.stat][1] == Stat.Format.INTEGER:
			scaled.value = roundf(scaled.value)
		result.append(scaled)
	return result
