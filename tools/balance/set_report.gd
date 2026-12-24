extends SceneTree
## Cuánto vale cada conjunto para cada clase (sin escena: sólo fórmulas).
##   Godot --headless --path . -s res://tools/balance/set_report.gd -- [--level 10] [--grade 3]
##
## Para cada clase monta un héroe de ese nivel con su arma afín (60 % de los puntos al
## atributo principal del arma, 20 % al secundario y 20 % a Vitalidad), le pone el conjunto
## entero (6 piezas de esa calidad y ese nivel, sin nada más) y lo compara con el héroe sin
## armadura, con la cuenta de GearAdvisor y dos añadidos que aquí importan:
##   ataque  = daño × (1 + crítico × (precisión − 1)) × vel. de ataque ÷ √enfriamiento
##             × lo que la pasiva del arma saca de las estadísticas (la Guardia, de la defensa)
##             (con bastón, el 40 % del daño son habilidades elementales: × potencia de efectos)
##   aguante = (vida + regeneración × 30 s) ÷ (1 − mitigación) ÷ daño recibido
##   valor   = 0,6 · ln(ataque) + 0,4 · ln(aguante)        (×100 en la tabla)
## Sirve para que ningún conjunto quede por encima o por debajo de los demás en su clase.
## El efecto de 6 piezas de los conjuntos avanzados (GearSet.effect) va aparte, en su
## columna: lo que cura por segundo como mucho (si se dispara cada vez que puede), en % de
## la vida. El maná, el aguante y el movimiento no entran en la cuenta.

const CLASSES := ["knight", "barbarian", "rogue", "mage", "ranger"]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var level := _arg(args, "--level", 10)
	var grade := _arg(args, "--grade", WeaponQuality.Grade.EPIC)
	print("Nivel %d · calidad %s · valor ×100 (ataque %% / aguante %%)" % [level, WeaponQuality.display_name(grade)])
	var header := "Conjunto"
	for look: String in CLASSES:
		header += " | " + look
	print(header)
	for gear_set in GearSetCatalog.get_default().sets:
		var line := "%s%s" % [gear_set.display_name, " (avanzado)" if gear_set.advanced else ""]
		for look: String in CLASSES:
			var result := measure(look, gear_set, level, grade)
			line += " | %5.1f (%+.0f / %+.0f)%s" % [result.value * 100.0, (result.offense - 1.0) * 100.0, (result.toughness - 1.0) * 100.0, " *" if _is_own(gear_set, look) else ""]
		if gear_set.effect:
			var t := maxi(0, GearPassive.tier(grade))
			line += " | efecto: %.2f %%/s%s" % [gear_set.effect.value(t) / gear_set.effect.cooldown(t) * 100.0, " (con menos del %d %% de vida)" % roundi(gear_set.effect.below_health * 100.0) if gear_set.effect.below_health > 0.0 else ""]
		print(line)
	print("* conjunto pensado para esa clase (por su aspecto o por su arma).")
	quit()


static func _arg(args: PackedStringArray, flag: String, fallback: int) -> int:
	var at := args.find(flag)
	return int(args[at + 1]) if at >= 0 and at + 1 < args.size() else fallback


static func _is_own(gear_set: GearSet, look: String) -> bool:
	if gear_set.advanced:
		return gear_set.style == HeroOrigin.affinity(look)
	var body := ArmorCatalog.get_default().find(gear_set.pieces[1])
	return body != null and String(body.look).begins_with(look)


## {value, offense, toughness}: lo que da el conjunto entero frente a ir sin armadura.
static func measure(look: String, gear_set: GearSet, level: int, grade: int) -> Dictionary:
	var bare := hero(look, level)
	var dressed := hero(look, level)
	for piece_id in gear_set.pieces:
		var item := GearItem.create(piece_id, grade, "", level)
		dressed.inventory.add(item)
		dressed.equip_item(item)
	var weapon := dressed.inventory.get_weapon().weapon
	var magic := weapon.is_magic()
	var offense := _offense(dressed.stats, magic, weapon.passive) / _offense(bare.stats, magic, weapon.passive)
	var toughness := _toughness(dressed.stats) / _toughness(bare.stats)
	return {
		"offense": offense, "toughness": toughness,
		"value": GearAdvisor.OFFENSE_SHARE * log(offense) + GearAdvisor.TOUGHNESS_SHARE * log(toughness),
	}


const SKILL_SHARE := 0.4
const REGEN_WINDOW := 30.0


static func _offense(stats: CharacterStats, magic: bool, passive: WeaponPassive = null) -> float:
	var base := GearAdvisor.offense(stats, magic, passive)
	return base * (1.0 + SKILL_SHARE * (stats.get_value(Stat.EFFECT_POWER) - 1.0)) if magic else base


static func _toughness(stats: CharacterStats) -> float:
	var health := maxf(1.0, stats.get_value(Stat.MAX_HEALTH))
	return GearAdvisor.toughness(stats) * (health + stats.get_value(Stat.HEALTH_REGEN) * REGEN_WINDOW) / health


## Héroe de esa clase y nivel, con su arma afín y sin armadura.
static func hero(look: String, level: int) -> CharacterProgression:
	var progression := CharacterProgression.create(CharacterProfile.create("Prueba", CharacterProfile.Sex.MALE, look))
	while progression.profile.level < level:
		progression.grant_xp(500)
	for slot in GearSlot.all():
		if slot != GearSlot.Slot.WEAPON and progression.inventory.get_equipped(slot):
			progression.unequip_slot(slot)
	var style := HeroOrigin.affinity(look)
	var points := progression.attributes.points_available()
	var main := int(points * 0.6)
	var second := int(points * 0.2)
	var changes := {WeaponScaling.primary(style): main}
	changes[WeaponScaling.secondary(style)] = int(changes.get(WeaponScaling.secondary(style), 0)) + second
	changes[Stat.VITALITY] = int(changes.get(Stat.VITALITY, 0)) + points - main - second
	progression.attributes.apply(changes)
	return progression
