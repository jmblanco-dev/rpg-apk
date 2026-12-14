class_name WeaponScaling
extends RefCounted
## Cómo escala cada tipo de arma con los cuatro atributos. Es el ÚNICO sitio con
## esta tabla; las fórmulas que la usan están en AttributeRules.derive.
##
## Reglas cerradas (sistema de personaje, v0.46.0):
##   - Daño del arma = 80 % atributo principal + 20 % secundario. Nunca un solo atributo.
##   - Vida → Vitalidad (y un poco la Fuerza); velocidad de ataque y evasión → Agilidad,
##     en todas las armas.
##   - Crítico y precisión → el atributo de crítico del arma.
##
## Decisiones tomadas (no venían especificadas; se afinan al probar):
##   - «Evasión» no es una probabilidad de que el golpe falle: rodar cuesta menos y la
##     invulnerabilidad al rodar dura un poco más (el juego es de esquiva manual).
##   - «Precisión» = daño crítico (los enemigos no tienen esquiva que superar).
##   - Los efectos «según arma» se activan con un peso 0..1 por arma (WEIGHTS):
##       impact     (Fuerza)    más empuje y aturdimientos más largos
##       defense    (Fuerza)    defensa extra
##       move       (Agilidad)  velocidad de movimiento
##       effects    (Intelecto) potencia de efectos: novas, orbes, zonas
##       utility    (Intelecto) habilidades más baratas de maná
##       regen      (Vitalidad) regeneración de vida fuera de combate
##       endurance  (Vitalidad) regeneración de resistencia (aguante)
##   - El arco (quinta arma) aún no existe: su fila está abajo, comentada, con
##     Agilidad 80 % / Intelecto 20 % y crítico por Agilidad.

const PRIMARY_SHARE := 0.8
const SECONDARY_SHARE := 0.2

const S := WeaponData.Style
## estilo → [principal, secundario, atributo de crítico y precisión]
const ATTRIBUTES := {
	S.SWORD_SHIELD: [Stat.STRENGTH, Stat.VITALITY, Stat.STRENGTH],
	S.GREATSWORD: [Stat.STRENGTH, Stat.AGILITY, Stat.STRENGTH],
	S.DAGGERS: [Stat.AGILITY, Stat.STRENGTH, Stat.AGILITY],
	S.STAFF: [Stat.INTELLECT, Stat.VITALITY, Stat.INTELLECT],
	# S.BOW: [Stat.AGILITY, Stat.INTELLECT, Stat.AGILITY],
}
## estilo → pesos de los efectos «según arma» (los que faltan valen 0).
const WEIGHTS := {
	# Tanque equilibrado: impacto, defensa y regeneración.
	S.SWORD_SHIELD: {&"impact": 1.0, &"defense": 1.0, &"regen": 1.0, &"endurance": 0.5},
	# Daño lento y alto: impacto y aguante para plantarse.
	S.GREATSWORD: {&"impact": 1.0, &"defense": 0.5, &"endurance": 1.0},
	# Rápido y crítico: movimiento.
	S.DAGGERS: {&"move": 1.0, &"endurance": 0.5},
	# Mágico y control: efectos y utilidad.
	S.STAFF: {&"effects": 1.0, &"utility": 1.0, &"regen": 0.5},
	# S.BOW: {&"move": 0.5, &"effects": 0.5},
}


static func primary(style: int) -> StringName:
	return ATTRIBUTES.get(style, ATTRIBUTES[S.SWORD_SHIELD])[0]


static func secondary(style: int) -> StringName:
	return ATTRIBUTES.get(style, ATTRIBUTES[S.SWORD_SHIELD])[1]


static func crit_attribute(style: int) -> StringName:
	return ATTRIBUTES.get(style, ATTRIBUTES[S.SWORD_SHIELD])[2]


static func weight(style: int, effect: StringName) -> float:
	return float(WEIGHTS.get(style, {}).get(effect, 0.0))


## «Fuerza 80 % · Vitalidad 20 %»
static func describe(style: int) -> String:
	return "%s %d %% · %s %d %%" % [
		Stat.display_name(primary(style)), roundi(PRIMARY_SHARE * 100.0),
		Stat.display_name(secondary(style)), roundi(SECONDARY_SHARE * 100.0),
	]
