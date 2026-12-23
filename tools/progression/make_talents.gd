extends SceneTree
## Genera las habilidades desbloqueables (resources/progression/skills/) y las ramas
## de talentos por arma (resources/progression/talents/), con sus catálogos.
##   Godot --headless --path . -s res://tools/progression/make_talents.gd
##
## Sistema de personaje (v0.46.0, docs/CHARACTER.md §4) y sendas (v1.0, docs/TALENTS.md).
## Cada rama cuesta 42 puntos, justo los que hay al nivel 80 (1 por nivel par + 1 en el
## 40 y el 80): sólo se puede completar una. Cada rama se bifurca en DOS SENDAS, de las
## que se sigue una: la de arriba (fila 0) y la de abajo (fila 2); el tronco va por el
## centro. Forma de todas las ramas (umbral = puntos en la rama; filas arriba·centro·abajo):
##    0: general (3) · pasivo (5) · general (3)
##    3: REGLA de la senda A (1) · primera habilidad (1) · REGLA de la senda B (1)
##    5: FORMA de esa habilidad en A (1) · pasivo (5) · FORMA en B (1)
##   16: pasivo que pide 30 del atributo principal (5) · variante de la inicial (1) · pasivo (2)
##   22: pasivo (3) · ulti nueva (1) · general (2)
##   28: pasivo (3) · tercera habilidad (1)
##   34: pasivo cumbre que pide 60 del atributo principal (5)
## Con una senda: 11 + 2 + 6 + 8 + 6 + 4 + 5 = 42. En la región 1 (nivel 12, 6 puntos):
## tres pasivos, la habilidad y la regla (niveles 8 y 10) y la forma (nivel 12).
## Fase 2 (con la región 2): los pasivos de las filas de arriba y abajo de los umbrales
## 16–34 se sustituyen por las formas de las demás habilidades y la cumbre de cada senda.
##
## TODO(prompt 5, pendiente — no implementar sin que lo pida el usuario): nodos mixtos de talentos
## que piden puntos en DOS atributos (p. ej. Fuerza + Intelecto) para builds híbridas
## (docs/PENDING.md; required_attributes ya admite varios).

const SKILLS_DIR := "res://resources/progression/skills/"
const TALENTS_DIR := "res://resources/progression/talents/"
const SENDAS_DIR := "res://resources/progression/sendas/"
const FORMS_DIR := "res://resources/progression/forms/"
const BURN := EnemyStatus.Kind.BURN
const CHILL := EnemyStatus.Kind.CHILL
const POISON := EnemyStatus.Kind.POISON
const BREACH := EnemyStatus.Kind.BREACH
const F := StatModifier.Op.FLAT
const P := StatModifier.Op.PERCENT
const SW := WeaponData.Style.SWORD_SHIELD
const GS := WeaponData.Style.GREATSWORD
const DG := WeaponData.Style.DAGGERS
const ST := WeaponData.Style.STAFF
const BW := WeaponData.Style.BOW
const I := WeaponSkill.Icon

var _skills: Array[WeaponSkill] = []
var _talents: Array[TalentData] = []
var _sendas: Array[SendaData] = []
var _forms: Array[SkillVariant] = []


func _initialize() -> void:
	_make_skills()
	_make_branches()
	_clear(TALENTS_DIR)
	_clear(SKILLS_DIR)
	var skill_catalog := SkillCatalog.new()
	for skill in _skills:
		_save(skill, SKILLS_DIR + String(skill.id) + ".tres")
		skill_catalog.skills.append(load(SKILLS_DIR + String(skill.id) + ".tres"))
	_save(skill_catalog, SKILLS_DIR + "catalog.tres")
	_clear(SENDAS_DIR)
	_clear(FORMS_DIR)
	var catalog := TalentCatalog.new()
	for talent in _talents:
		_save(talent, TALENTS_DIR + String(talent.id) + ".tres")
		catalog.talents.append(load(TALENTS_DIR + String(talent.id) + ".tres"))
	for senda in _sendas:
		_save(senda, SENDAS_DIR + String(senda.id) + ".tres")
		catalog.sendas.append(load(SENDAS_DIR + String(senda.id) + ".tres"))
	for form in _forms:
		_save(form, FORMS_DIR + String(form.id) + ".tres")
		catalog.forms.append(load(FORMS_DIR + String(form.id) + ".tres"))
	_save(catalog, TALENTS_DIR + "catalog.tres")
	print("Habilidades: %d · talentos: %d · sendas: %d · formas: %d" % [_skills.size(), _talents.size(), _sendas.size(), _forms.size()])
	quit()


# --- Habilidades -------------------------------------------------------------------

func _make_skills() -> void:
	# Espada y escudo: guardia y aturdimientos.
	var wall := _burst(&"sw_shield_wall", SW, 0, "Muro de escudo", "Planta el escudo: aturde a los que tienes delante y reduces el daño que recibes unos segundos.", I.SHIELD, Color(0.55, 0.8, 1.0), 12.0)
	wall.fx_style = &"shield"
	wall.radius = 2.6
	wall.forward_offset = 1.0
	wall.damage_multiplier = 0.6
	wall.stun_time = 0.9
	wall.buff_modifiers = [StatModifier.make(Stat.DAMAGE_TAKEN, -0.35)]
	wall.buff_duration = 5.0
	wall.stamina_cost = 15.0
	_clip(wall, &"Melee_Block_Attack", 0.25, 0.7)
	var spin := _burst(&"sw_spinning_slash", SW, 0, "Tajo giratorio", "Un giro completo con la espada que golpea a todos los que te rodean.", I.STORM, Color(0.75, 0.9, 1.0), 7.0)
	spin.radius = 3.2
	spin.damage_multiplier = 1.5
	spin.knockback = 6.0
	spin.slash_ring = true
	spin.stamina_cost = 15.0
	_clip(spin, &"Melee_1H_Attack_Slice_Horizontal", 0.25, 0.55)
	var bastion := _aura(&"sw_bastion", SW, 1, "Bastión", "Te vuelves una muralla: durante 5 s recibes mucho menos daño, te curas poco a poco y golpeas a los que se acercan.", I.AURA, Color(0.45, 0.75, 1.0), 20.0)
	bastion.duration = 5.0
	bastion.tick_interval = 0.5
	bastion.radius = 3.5
	bastion.damage_multiplier = 0.45
	bastion.heal_per_tick = 0.02
	bastion.move_multiplier = 0.85
	bastion.buff_modifiers = [StatModifier.make(Stat.DAMAGE_TAKEN, -0.4)]
	_clip(bastion, &"Melee_Block_Attack", 0.0, 5.1, 1.0)

	# Mandoble: golpes lentos y demoledores.
	var rising := _line(&"gs_rising_cleave", GS, 0, "Tajo ascendente", "Un tajo de abajo arriba que abre una franja delante de ti y deja aturdidos a los que alcanza.", I.EXECUTE, Color(1.0, 0.55, 0.3), 7.0)
	rising.windup = 0.35
	rising.length = 5.0
	rising.width = 2.4
	rising.damage_multiplier = 2.0
	rising.stun_time = 0.6
	rising.stamina_cost = 20.0
	_clip(rising, &"Melee_2H_Attack_Slice", 0.35, 0.65)
	var cry := _burst(&"gs_war_cry", GS, 0, "Grito de guerra", "Un rugido que aturde a los enemigos cercanos y te da más daño y velocidad de ataque durante 6 s.", I.ROAR, Color(1.0, 0.4, 0.25), 14.0)
	cry.fx_style = &"roar"
	cry.radius = 4.5
	cry.damage_multiplier = 0.3
	cry.knockback = 4.0
	cry.stun_time = 1.0
	cry.buff_modifiers = [StatModifier.make(Stat.PHYSICAL_DAMAGE, 0.25), StatModifier.make(Stat.ATTACK_SPEED, 0.15)]
	cry.buff_duration = 6.0
	cry.cast_time = 0.3
	_clip(cry, &"Melee_2H_Attack_Chop", 0.3, 0.6)
	var titan := _line(&"gs_titan_cleave", GS, 1, "Hendidura del titán", "Alzas el mandoble y partes el suelo en una larga grieta que destroza todo lo que hay en ella.", I.QUAKE, Color(1.0, 0.45, 0.2), 18.0)
	titan.windup = 0.8
	titan.length = 10.0
	titan.width = 3.0
	titan.damage_multiplier = 4.5
	titan.knockback = 14.0
	titan.stun_time = 1.2
	titan.recover = 0.35
	_clip(titan, &"Melee_2H_Attack_Chop", 0.8, 1.15)

	# Dagas: velocidad, críticos y movilidad.
	var fan := _shot(&"dg_blade_fan", DG, 0, "Abanico de cuchillas", "Lanzas cinco cuchillas en abanico que atraviesan a los enemigos.", I.DAGGERS, Color(0.55, 1.0, 0.6), 6.0)
	fan.count = 5
	fan.spread_degrees = 50.0
	fan.damage_multiplier = 0.7
	fan.knockback = 2.0
	fan.cast_time = 0.2
	fan.projectile = _projectile(22.0, 9.0, 0.6, 0.25, Color(0.6, 1.0, 0.65), true)
	fan.stamina_cost = 12.0
	_clip(fan, &"Throw", 0.2, 0.45)
	var step := _dash(&"dg_shadow_step", DG, 0, "Paso sombrío", "Saltas hacia atrás dejando un estallido de sombra; durante 3 s tus críticos son mucho más probables.", I.DASH, Color(0.65, 0.45, 1.0), 8.0)
	step.distance = -5.0
	step.dash_time = 0.2
	step.origin_radius = 2.5
	step.damage_multiplier = 1.0
	step.buff_modifiers = [StatModifier.make(Stat.CRIT_CHANCE, 0.3)]
	step.buff_duration = 3.0
	_clip(step, &"Dodge_Backward", 0.0, 0.4)
	var storm := _aura(&"dg_blade_storm", DG, 1, "Tormenta de cuchillas", "Durante 4 s giras entre cuchillas: golpes rapidísimos a todo lo que te rodea mientras te mueves.", I.STORM, Color(0.5, 1.0, 0.55), 18.0)
	storm.duration = 4.0
	storm.tick_interval = 0.2
	storm.radius = 3.0
	storm.damage_multiplier = 0.35
	storm.knockback = 1.0
	storm.move_multiplier = 0.9
	_clip(storm, &"Melee_Dualwield_Attack_Slice", 0.0, 4.1, 0.4)

	# Bastón: magia, control y maná.
	var nova := _burst(&"st_frost_nova", ST, 0, "Nova de escarcha", "Una explosión de hielo a tu alrededor que congela a los enemigos un momento.", I.NOVA, Color(0.55, 0.85, 1.0), 9.0)
	nova.fx_style = &"frost"
	nova.radius = 4.5
	nova.elemental = true
	nova.damage_multiplier = 1.0
	nova.knockback = 3.0
	# v1.0: congela de verdad (EnemyStatus.freeze), no un aturdimiento con otro nombre.
	nova.freeze_time = 1.5
	nova.energy_cost = 25.0
	nova.cast_time = 0.35
	_clip(nova, &"Ranged_Magic_Spellcasting", 0.35, 0.65)
	var blink := _dash(&"st_blink", ST, 0, "Destello", "Te teletransportas hacia delante: dañas a los enemigos que atraviesas y liberas una onda arcana al aparecer.", I.DASH, Color(0.8, 0.6, 1.0), 6.0)
	blink.distance = 6.0
	blink.dash_time = 0.12
	blink.hit_along = true
	blink.hit_radius = 1.4
	blink.end_radius = 2.5
	blink.elemental = true
	blink.damage_multiplier = 0.7
	blink.energy_cost = 20.0
	_clip(blink, &"Ranged_Magic_Raise", 0.0, 0.4)
	var beam := _line(&"st_arcane_beam", ST, 1, "Rayo arcano", "Un rayo continuo de energía que atraviesa a todos los enemigos en línea durante más de dos segundos.", I.BEAM, Color(0.75, 0.5, 1.0), 16.0)
	beam.windup = 0.3
	beam.length = 11.0
	beam.width = 1.6
	beam.ticks = 12
	beam.tick_interval = 0.2
	beam.elemental = true
	beam.damage_multiplier = 0.5
	beam.knockback = 1.0
	beam.energy_cost = 50.0
	_clip(beam, &"Ranged_Magic_Spellcasting_Long", 0.3, 2.8)

	# Arco: distancia, precisión y movilidad. No hay clips de arco en la biblioteca
	# de animaciones: se usan los de disparar y lanzar (docs/CHARACTER.md).
	var frost := _shot(&"bw_frost_arrow", BW, 0, "Flecha helada", "Una flecha de escarcha que estalla al impactar y congela a los enemigos un momento.", I.ARROW, Color(0.6, 0.9, 1.0), 8.0)
	frost.damage_multiplier = 1.4
	frost.knockback = 3.0
	frost.elemental = true
	frost.cast_time = 0.3
	frost.projectile = _projectile(26.0, 12.0, 0.5, 0.26, Color(0.6, 0.9, 1.0), false)
	frost.projectile.arrow_model = true
	frost.projectile.explosion_radius = 2.2
	frost.projectile.freeze_time = 1.4
	frost.energy_cost = 15.0
	_clip(frost, &"Ranged_Magic_Shoot", 0.3, 0.55)
	var retreat := _dash(&"bw_retreat", BW, 0, "Retirada", "Saltas hacia atrás y dejas una trampa de espinas que daña a quien la pise.", I.DASH, Color(0.65, 0.9, 0.45), 9.0)
	retreat.distance = -5.5
	retreat.dash_time = 0.22
	retreat.damage_multiplier = 0.0
	retreat.trap_duration = 5.0
	retreat.trap_radius = 2.2
	retreat.trap_interval = 0.5
	retreat.trap_multiplier = 0.5
	retreat.buff_modifiers = [StatModifier.make(Stat.MOVE_SPEED, 0.2)]
	retreat.buff_duration = 3.0
	_clip(retreat, &"Dodge_Backward", 0.0, 0.45)
	var star := _shot(&"bw_star_arrow", BW, 1, "Flecha estelar", "Una flecha enorme de luz que cruza el campo atravesándolo todo.", I.BEAM, Color(1.0, 0.9, 0.5), 18.0)
	star.damage_multiplier = 4.5
	star.knockback = 10.0
	star.cast_time = 0.7
	star.recover = 0.3
	star.projectile = _projectile(20.0, 18.0, 1.3, 0.6, Color(1.0, 0.9, 0.5), true)
	_clip(star, &"Ranged_Magic_Spellcasting", 0.7, 1.0)


func _base(skill: WeaponSkill, id: StringName, style: int, slot: int, title: String, text: String, icon: int, color: Color, cooldown: float) -> void:
	skill.id = id
	skill.style = style
	skill.slot = slot
	skill.display_name = title
	skill.description = text
	skill.icon = icon
	skill.color = color
	skill.cooldown = cooldown
	if "fx_color" in skill:
		skill.set("fx_color", color)
	_skills.append(skill)


func _burst(id: StringName, style: int, slot: int, title: String, text: String, icon: int, color: Color, cooldown: float) -> BurstSkill:
	var skill := BurstSkill.new()
	_base(skill, id, style, slot, title, text, icon, color, cooldown)
	return skill


func _aura(id: StringName, style: int, slot: int, title: String, text: String, icon: int, color: Color, cooldown: float) -> AuraSkill:
	var skill := AuraSkill.new()
	_base(skill, id, style, slot, title, text, icon, color, cooldown)
	return skill


func _line(id: StringName, style: int, slot: int, title: String, text: String, icon: int, color: Color, cooldown: float) -> LineSkill:
	var skill := LineSkill.new()
	_base(skill, id, style, slot, title, text, icon, color, cooldown)
	return skill


func _dash(id: StringName, style: int, slot: int, title: String, text: String, icon: int, color: Color, cooldown: float) -> DashSkill:
	var skill := DashSkill.new()
	_base(skill, id, style, slot, title, text, icon, color, cooldown)
	return skill


func _shot(id: StringName, style: int, slot: int, title: String, text: String, icon: int, color: Color, cooldown: float) -> ShotSkill:
	var skill := ShotSkill.new()
	_base(skill, id, style, slot, title, text, icon, color, cooldown)
	return skill


func _clip(skill: WeaponSkill, clip: StringName, contact: float, total: float, period: float = 0.0) -> void:
	skill.clip = clip
	skill.clip_contact = contact
	skill.clip_total = total
	skill.clip_period = period


func _projectile(speed: float, distance: float, hit_radius: float, size: float, color: Color, pierce: bool) -> ProjectileData:
	var data := ProjectileData.new()
	data.speed = speed
	data.max_distance = distance
	data.hit_radius = hit_radius
	data.size = size
	data.color = color
	data.pierce = pierce
	data.hit_once = pierce
	data.elongated = true
	data.tick_interval = 0.05
	return data


# --- Ramas ---------------------------------------------------------------------------

func _make_branches() -> void:
	var str_ := Stat.STRENGTH
	var agi := Stat.AGILITY
	var int_ := Stat.INTELLECT
	var vit := Stat.VITALITY
	_branch(SW, "sw", str_, {
		"general": [["Piel curtida", "+vida con cualquier arma.", &"heart", [[Stat.MAX_HEALTH, 0.03, P]]],
			["Brazo firme", "+defensa con cualquier arma.", &"shield", [[Stat.DEFENSE, 2.0, F]]],
			["Aguante", "+resistencia con cualquier arma.", &"wind", [[Stat.MAX_STAMINA, 6.0, F]]]],
		"p1": ["Filo de caballero", "Tus golpes con espada pegan más.", &"sword", [[Stat.PHYSICAL_DAMAGE, 0.03, F]]],
		"p2": ["Escudo pesado", "El escudo para más daño.", &"shield", [[Stat.DAMAGE_TAKEN, -0.02, F]]],
		"p3": ["Golpe aturdidor", "Tus golpes empujan y aturden más.", &"burst", [[Stat.IMPACT, 0.06, F]]],
		"p4": ["Sangre fría", "Te curas fuera de combate más deprisa.", &"drop", [[Stat.HEALTH_REGEN, 0.5, F]]],
		"p5": ["Contraataque", "Más probabilidad de crítico.", &"crit", [[Stat.CRIT_CHANCE, 0.02, F]]],
		"p6": ["Muralla viviente", "Mucha más vida con espada y escudo.", &"heart", [[Stat.MAX_HEALTH, 0.04, P]]],
		"cap": ["Paladín", "Cumbre: más daño y menos daño recibido.", &"rune", [[Stat.PHYSICAL_DAMAGE, 0.03, F], [Stat.DAMAGE_TAKEN, -0.015, F]]],
		"skills": [&"sw_shield_wall", &"sw_bastion", &"sw_spinning_slash"],
		"sendas": [
			{"id": &"sw_baluarte", "name": "Baluarte", "motto": "Aguanta y devuelve", "color": Color(0.45, 0.78, 1.0), "icon": &"shield", "status": -1,
				"text": "Cuanto más te pegan, más daño haces. Para quedarte en medio de la pelea.",
				"rule": ["Escudo espinoso", "Bloqueas un 10 % más de golpes. Cada golpe que bloqueas te cura un 4 % de la vida y devuelve un golpe a quien te atacó."],
				"form": ["Muro de espinas", "Muro de escudo dura 7 s y, mientras dura, cada golpe que recibes cuerpo a cuerpo vuelve contra quien lo dio.",
					{"buff_duration": 7.0, "rule_charge": true}],
				"upcoming": ["Embestida → Embestida de púas", "Bastión → Bastión de espinas", "Cumbre: Inquebrantable"]},
			{"id": &"sw_juicio", "name": "Juicio", "motto": "Castiga cada error", "color": Color(1.0, 0.85, 0.4), "icon": &"judgment", "status": -1,
				"text": "Aprovechas cada bloqueo y cada aturdimiento para dar un golpe que duele.",
				"rule": ["Sentencia", "Cada golpe que bloqueas carga tu siguiente golpe básico: hace el doble de daño. Haces un 25 % más de daño a los enemigos aturdidos."],
				"form": ["Veredicto", "Muro de escudo se vuelve un golpe de escudo: pega el doble, aturde 1,8 s y deja la Sentencia cargada. La guardia dura 3 s.",
					{"damage_multiplier": 1.3, "stun_time": 1.8, "buff_duration": 3.0, "rule_charge": true}],
				"upcoming": ["Embestida → Embestida del juez", "Salto del Juicio → Martillo del juicio", "Cumbre: Última palabra"]}],
	})
	_branch(GS, "gs", str_, {
		"general": [["Músculo", "+daño físico con cualquier arma.", &"sword", [[Stat.PHYSICAL_DAMAGE, 0.015, F]]],
			["Piel curtida", "+vida con cualquier arma.", &"heart", [[Stat.MAX_HEALTH, 0.03, P]]],
			["Pulmones de hierro", "+recuperación de resistencia con cualquier arma.", &"wind", [[Stat.STAMINA_REGEN, 2.0, F]]]],
		"p1": ["Filo pesado", "El mandoble pega más.", &"sword", [[Stat.PHYSICAL_DAMAGE, 0.03, F]]],
		"p2": ["Golpe brutal", "Los críticos hacen más daño.", &"crit", [[Stat.CRIT_DAMAGE, 0.06, F]]],
		"p3": ["Demoledor", "Mucho más empuje y aturdimiento.", &"burst", [[Stat.IMPACT, 0.08, F]]],
		"p4": ["Impulso", "Atacas algo más rápido.", &"speed", [[Stat.ATTACK_SPEED, 0.03, F]]],
		"p5": ["Furia", "Más probabilidad de crítico.", &"crit", [[Stat.CRIT_CHANCE, 0.02, F]]],
		"p6": ["Gigante", "Más vida y defensa con el mandoble.", &"shield", [[Stat.MAX_HEALTH, 0.02, P], [Stat.DEFENSE, 1.5, F]]],
		"cap": ["Rompemontañas", "Cumbre: tus golpes devastan.", &"rune", [[Stat.PHYSICAL_DAMAGE, 0.04, F], [Stat.CRIT_DAMAGE, 0.05, F]]],
		"skills": [&"gs_rising_cleave", &"gs_titan_cleave", &"gs_war_cry"],
		"sendas": [
			{"id": &"gs_furia", "name": "Furia", "motto": "Cuanto peor, más fuerte", "color": Color(1.0, 0.36, 0.26), "icon": &"heart", "status": -1,
				"text": "Peleas al límite: la vida que te falta es daño, y tus golpes te la devuelven.",
				"rule": ["Sed de sangre", "Haces más daño cuanta menos vida tienes: hasta un 30 % más con la mitad de la vida. Por debajo de la mitad, tus golpes básicos te curan un 5 % del daño que hacen."],
				"form": ["Tajo sangriento", "Tajo ascendente ya no aturde: pega un 30 % más y te cura un 5 % de la vida por cada enemigo que alcanza (hasta tres).",
					{"damage_multiplier": 2.6, "stun_time": 0.0, "heal_per_hit": 0.05}],
				"upcoming": ["Golpe sísmico → Golpe sangriento", "Grito de guerra → Grito de sangre", "Cumbre: Sin dolor"]},
			{"id": &"gs_coloso", "name": "Coloso", "motto": "Rompe la armadura", "color": Color(0.98, 0.72, 0.34), "icon": &"breach", "status": BREACH,
				"text": "Abres Brecha en la armadura del enemigo: todo lo que le pegue después le hace más daño.",
				"rule": ["Rompecorazas", "Cada golpe básico del mandoble abre una Brecha (hasta tres, 5 s): el enemigo recibe un 8 % más de daño por cada una."],
				"form": ["Tajo del coloso", "Tajo ascendente abre una franja más larga y ancha y deja tres Brechas de golpe a todo lo que alcanza. Tarda un poco más en caer.",
					{"length": 6.5, "width": 3.4, "windup": 0.5, "clip_contact": 0.5, "clip_total": 0.8, "status": BREACH, "status_stacks": 3}],
				"upcoming": ["Golpe sísmico → Terremoto", "Hendidura del titán → Hendidura del mundo", "Cumbre: Demoledor"]}],
	})
	_branch(DG, "dg", agi, {
		"general": [["Pies ligeros", "+velocidad de movimiento con cualquier arma.", &"wind", [[Stat.MOVE_SPEED, 0.02, P]]],
			["Ojo atento", "+crítico con cualquier arma.", &"crit", [[Stat.CRIT_CHANCE, 0.01, F]]],
			["Reflejos", "Rodar cuesta menos con cualquier arma.", &"agility", [[Stat.DODGE_COST, -0.02, F]]]],
		"p1": ["Filo fino", "Las dagas pegan más.", &"sword", [[Stat.PHYSICAL_DAMAGE, 0.03, F]]],
		"p2": ["Puñalada certera", "Más probabilidad de crítico.", &"crit", [[Stat.CRIT_CHANCE, 0.02, F]]],
		"p3": ["Frenesí", "Atacas mucho más rápido.", &"speed", [[Stat.ATTACK_SPEED, 0.03, F]]],
		"p4": ["Sombra", "Invulnerable un poco más al rodar.", &"agility", [[Stat.DODGE_GRACE, 0.02, F]]],
		"p5": ["Veneno de hoja", "Los críticos hacen más daño.", &"crit", [[Stat.CRIT_DAMAGE, 0.06, F]]],
		"p6": ["Danzarín", "Te mueves más deprisa y ruedas más barato.", &"wind", [[Stat.MOVE_SPEED, 0.02, P], [Stat.DODGE_COST, -0.02, F]]],
		"cap": ["Asesino", "Cumbre: críticos letales.", &"rune", [[Stat.CRIT_CHANCE, 0.015, F], [Stat.CRIT_DAMAGE, 0.06, F]]],
		"skills": [&"dg_blade_fan", &"dg_blade_storm", &"dg_shadow_step"],
		"sendas": [
			{"id": &"dg_veneno", "name": "Veneno", "motto": "Acumula y detona", "color": Color(0.6, 0.95, 0.3), "icon": &"venom", "status": POISON,
				"text": "Cargas de veneno con golpes rápidos y las revientas con una habilidad.",
				"rule": ["Hoja envenenada", "Cada golpe básico de las dagas da una carga de Veneno (hasta cinco): daño cada medio segundo durante 5 s. Tus habilidades detonan las cargas en un golpe de daño."],
				"form": ["Abanico ponzoñoso", "Abanico de cuchillas detona el Veneno y deja tres cargas nuevas en cada enemigo que atraviesa.",
					{"projectile:status": POISON, "projectile:status_stacks": 3}],
				"upcoming": ["Danza de sombras → Danza ponzoñosa", "Ejecución → Golpe de gracia", "Cumbre: Epidemia"]},
			{"id": &"dg_sombra", "name": "Sombra", "motto": "Esquiva y remata", "color": Color(0.7, 0.52, 1.0), "icon": &"agility", "status": -1,
				"text": "Entras y sales: cada esquiva prepara un golpe crítico.",
				"rule": ["Golpe desde la sombra", "Después de rodar, tu siguiente golpe básico (3 s) es un crítico seguro y hace un 50 % más de daño."],
				"form": ["Abanico de sombras", "Abanico de cuchillas lanza tres cuchillas juntas que pegan más y deja listo el Golpe desde la sombra, sin rodar.",
					{"count": 3, "spread_degrees": 22.0, "damage_multiplier": 1.1, "rule_charge": true}],
				"upcoming": ["Danza de sombras → Danza del acecho", "Ejecución → Ejecución furtiva", "Cumbre: Sin rastro"]}],
	})
	_branch(ST, "st", int_, {
		"general": [["Mente clara", "+maná con cualquier arma.", &"drop", [[Stat.MAX_ENERGY, 6.0, F]]],
			["Chispa", "+daño mágico con cualquier arma.", &"orb", [[Stat.MAGIC_DAMAGE, 0.015, F]]],
			["Concentración", "Enfriamientos algo más cortos con cualquier arma.", &"rune", [[Stat.COOLDOWN, -0.015, F]]]],
		"p1": ["Afinidad arcana", "El bastón pega más.", &"orb", [[Stat.MAGIC_DAMAGE, 0.03, F]]],
		"p2": ["Pozo de maná", "Más maná.", &"drop", [[Stat.MAX_ENERGY, 10.0, F]]],
		"p3": ["Elementalista", "Más daño elemental y de efectos.", &"burst", [[Stat.EFFECT_POWER, 0.05, F]]],
		"p4": ["Ahorro", "Los hechizos cuestan menos maná.", &"drop", [[Stat.SPELL_COST, -0.03, F]]],
		"p5": ["Fluir", "Enfriamientos más cortos.", &"rune", [[Stat.COOLDOWN, -0.03, F]]],
		"p6": ["Escudo de éter", "Más vida y menos daño recibido con el bastón.", &"shield", [[Stat.MAX_HEALTH, 0.02, P], [Stat.DAMAGE_TAKEN, -0.015, F]]],
		"cap": ["Archimago", "Cumbre: magia devastadora.", &"rune", [[Stat.MAGIC_DAMAGE, 0.04, F], [Stat.CRIT_CHANCE, 0.01, F]]],
		"skills": [&"st_frost_nova", &"st_arcane_beam", &"st_blink"],
		"sendas": [
			{"id": &"st_ascua", "name": "Ascua", "motto": "Quema y arrasa", "color": Color(1.0, 0.52, 0.18), "icon": &"flame", "status": BURN,
				"text": "Todo lo que tocas arde. Daño constante que se reparte por todo el grupo de enemigos.",
				"rule": ["Ascua viva", "Tus golpes de bastón, básicos y de habilidad, dejan Quemadura: daño cada medio segundo durante 4 s."],
				"form": ["Nova ígnea", "Nova de escarcha se vuelve de fuego: ya no congela, pega un 40 % más y deja brasas en el suelo durante 4 s.",
					{"freeze_time": 0.0, "damage_multiplier": 1.4, "field_duration": 4.0, "field_interval": 0.5, "field_multiplier": 0.25, "fx_style": &"fire"}],
				"upcoming": ["Esfera de Éter → Esfera de ascuas", "Rayo arcano → Rayo solar", "Cumbre: Combustión"]},
			{"id": &"st_escarcha", "name": "Escarcha", "motto": "Frena y remata", "color": Color(0.55, 0.88, 1.0), "icon": &"frost", "status": CHILL,
				"text": "Enfrías a los enemigos hasta congelarlos y los rematas mientras no pueden moverse.",
				"rule": ["Toque gélido", "Tus golpes de bastón enfrían: cada carga de Escarcha frena al enemigo y, con la tercera, se congela 1,5 s. Haces un 10 % más de daño a los enemigos enfriados y un 30 % más a los congelados."],
				"form": ["Nova glacial", "Nova de escarcha crece (5,5 m) y congela 2,5 s en vez de 1,5.",
					{"radius": 5.5, "freeze_time": 2.5}],
				"upcoming": ["Esfera de Éter → Esfera de hielo", "Tormenta arcana → Ventisca", "Cumbre: Cero absoluto"]}],
	})
	_branch(BW, "bw", agi, {
		"general": [["Pies ligeros", "+velocidad de movimiento con cualquier arma.", &"wind", [[Stat.MOVE_SPEED, 0.02, P]]],
			["Puntería", "+daño crítico con cualquier arma.", &"crosshair", [[Stat.CRIT_DAMAGE, 0.03, F]]],
			["Mente despierta", "+maná con cualquier arma.", &"drop", [[Stat.MAX_ENERGY, 6.0, F]]]],
		"p1": ["Cuerda tensa", "El arco pega más.", &"sword", [[Stat.PHYSICAL_DAMAGE, 0.03, F]]],
		"p2": ["Ojo de halcón", "Más probabilidad de crítico.", &"crosshair", [[Stat.CRIT_CHANCE, 0.02, F]]],
		"p3": ["Disparo rápido", "Disparas mucho más rápido.", &"speed", [[Stat.ATTACK_SPEED, 0.03, F]]],
		"p4": ["Puntas de hielo", "Más daño elemental y de efectos.", &"burst", [[Stat.EFFECT_POWER, 0.05, F]]],
		"p5": ["Cazador", "Te mueves más deprisa.", &"wind", [[Stat.MOVE_SPEED, 0.02, P]]],
		"p6": ["Flecha certera", "Los críticos hacen mucho más daño.", &"crit", [[Stat.CRIT_DAMAGE, 0.06, F]]],
		"cap": ["Tirador de élite", "Cumbre: precisión letal.", &"rune", [[Stat.CRIT_CHANCE, 0.015, F], [Stat.PHYSICAL_DAMAGE, 0.03, F]]],
		"skills": [&"bw_frost_arrow", &"bw_star_arrow", &"bw_retreat"],
		"sendas": [
			{"id": &"bw_halcon", "name": "Halcón", "motto": "Un blanco, un disparo", "color": Color(1.0, 0.88, 0.45), "icon": &"crosshair", "status": -1,
				"text": "Te centras en un enemigo y cada flecha le duele más que la anterior. Para jefes y élites.",
				"rule": ["Ojo de halcón", "Cada flecha básica seguida al mismo enemigo sube un 8 % tu daño contra él (hasta un 40 % con cinco). Cambiar de enemigo, o pasar 4 s sin disparar, lo reinicia."],
				"form": ["Flecha de halcón", "Flecha helada se vuelve una flecha pesada: no estalla ni congela, atraviesa en línea, pega mucho más y pone el Ojo de halcón al máximo sobre tu objetivo.",
					{"damage_multiplier": 2.4, "elemental": false, "rule_charge": true, "projectile:explosion_radius": 0.0, "projectile:pierce": true, "projectile:hit_once": true,
						"projectile:freeze_time": 0.0, "projectile:max_distance": 16.0, "projectile:speed": 32.0, "projectile:size": 0.34}],
				"upcoming": ["Disparo perforante → Disparo certero", "Flecha estelar → Flecha del cénit", "Cumbre: Presa marcada"]},
			{"id": &"bw_zarza", "name": "Zarza", "motto": "Domina el terreno", "color": Color(0.72, 0.9, 0.38), "icon": &"leaf", "status": -1,
				"text": "Flechas que estallan en espinas y enraízan. Para grupos de enemigos.",
				"rule": ["Flechas de zarza", "Cada cuarta flecha básica estalla en espinas: daña a los enemigos de alrededor y enraíza al que alcanzó."],
				"form": ["Flecha de zarza", "Flecha helada ya no congela: enraíza 1,2 s y deja un zarzal durante 4 s que daña a quien lo pisa.",
					{"elemental": false, "projectile:freeze_time": 0.0, "projectile:stun_time": 1.2, "projectile:stun_text": "¡Enraizado!", "projectile:field_duration": 4.0,
						"projectile:field_radius": 2.6, "projectile:field_interval": 0.5, "projectile:field_multiplier": 0.3}],
				"upcoming": ["Lluvia de flechas → Lluvia de espinas", "Retirada → Trampa de zarza", "Cumbre: Bosque vivo"]}],
	})
	var _unused := vit


## spec.skills: [estándar del umbral 3, ulti del 22, estándar del 28]. spec.sendas: las dos
## sendas de la rama (la primera va por la fila de arriba; la segunda, por la de abajo).
## v1.0: el primer umbral baja de 5 a 3 (antes de 8 a 5): en la región 1 (nivel 12) hay
## 6 puntos, y tienen que dar para la habilidad, la regla de la senda y la forma.
func _branch(style: int, prefix: String, primary: StringName, spec: Dictionary) -> void:
	var general: Array = spec["general"]
	var skills: Array = spec["skills"]
	var sendas: Array = spec["sendas"]
	_node(style, prefix, "g1", general[0], 0, 0, 3, true)
	_node(style, prefix, "p1", spec["p1"], 0, 1, 5)
	_node(style, prefix, "g2", general[1], 0, 2, 3, true)
	var skill_node := _skill_node(style, prefix, skills[0], 3, 1)
	_node(style, prefix, "p2", spec["p2"], 5, 1, 5)
	for i in sendas.size():
		_senda(style, sendas[i], i * 2, skills[0], skill_node, 3, 5)
	_node(style, prefix, "p3", spec["p3"], 16, 0, 5, false, {primary: 30})
	_variant_node(style, prefix, 16, 1)
	_node(style, prefix, "p4", spec["p4"], 16, 2, 2)
	_node(style, prefix, "p5", spec["p5"], 22, 0, 3)
	_skill_node(style, prefix, skills[1], 22, 1)
	_node(style, prefix, "g3", general[2], 22, 2, 2, true)
	_node(style, prefix, "p6", spec["p6"], 28, 0, 3)
	_skill_node(style, prefix, skills[2], 28, 1)
	_node(style, prefix, "cap", spec["cap"], 34, 1, 5, false, {primary: 60})


## Una senda: su ficha (SendaData), el nodo de su regla (umbral `rule_tier`) y el nodo de
## la forma de la primera habilidad (umbral `form_tier`; pide la regla y la habilidad).
func _senda(style: int, spec: Dictionary, lane: int, skill_id: StringName, skill_node: TalentData, rule_tier: int, form_tier: int) -> void:
	var id: StringName = spec["id"]
	var color: Color = spec["color"]
	var senda := SendaData.new()
	senda.id = id
	senda.path = style as TalentData.Path
	senda.display_name = spec["name"]
	senda.motto = spec["motto"]
	senda.description = spec["text"]
	senda.color = color
	senda.icon = spec["icon"]
	senda.status = spec["status"]
	senda.lane = lane
	senda.rule_talent = StringName("%s_rule" % id)
	senda.upcoming = PackedStringArray(spec["upcoming"])
	_sendas.append(senda)

	var rule := TalentData.new()
	rule.id = senda.rule_talent
	rule.display_name = spec["rule"][0]
	rule.description = spec["rule"][1]
	rule.icon = senda.icon
	rule.path = style as TalentData.Path
	rule.max_rank = 1
	rule.tree_column = lane
	rule.required_path_points = rule_tier
	rule.senda = id
	_talents.append(rule)

	var base: WeaponSkill = null
	for candidate in _skills:
		if candidate.id == skill_id:
			base = candidate
	var form := SkillVariant.new()
	form.id = StringName("%s_form1" % id)
	form.style = style as WeaponData.Style
	form.slot = base.slot
	form.display_name = spec["form"][0]
	form.description = spec["form"][1]
	form.senda = id
	form.base_skill = skill_id
	# Toda forma se viste del color de su senda: botón, efecto y proyectil.
	var overrides: Dictionary = (spec["form"][2] as Dictionary).duplicate()
	overrides["color"] = color
	if &"fx_color" in base:
		overrides["fx_color"] = color
	if base is ShotSkill:
		overrides["projectile:color"] = color
	form.overrides = overrides
	_forms.append(form)

	var node := TalentData.new()
	node.id = StringName("%s_form1" % id)
	node.display_name = form.display_name
	node.description = form.description
	node.icon = &"burst"
	node.path = style as TalentData.Path
	node.max_rank = 1
	node.tree_column = lane
	node.required_path_points = form_tier
	node.required_talents = [rule.id, skill_node.id]
	node.senda = id
	node.unlocks_form = form.id
	_talents.append(node)


func _node(style: int, prefix: String, key: String, info: Array, tier: int, column: int, ranks: int, general: bool = false, attributes: Dictionary = {}) -> TalentData:
	var talent := TalentData.new()
	talent.id = StringName("%s_%s" % [prefix, key])
	talent.display_name = info[0]
	talent.description = info[1] + ("" if general else " Sólo con %s." % TalentData.path_name(style).to_lower())
	talent.icon = info[2]
	talent.path = style
	talent.max_rank = ranks
	talent.tree_column = column
	talent.general = general
	talent.required_path_points = tier
	talent.required_attributes = attributes
	var modifiers: Array[StatModifier] = []
	for entry: Array in info[3]:
		modifiers.append(StatModifier.make(entry[0], entry[1], entry[2]))
	talent.modifiers_per_rank = modifiers
	_talents.append(talent)
	return talent


func _skill_node(style: int, prefix: String, skill_id: StringName, tier: int, column: int) -> TalentData:
	var skill: WeaponSkill = null
	for candidate in _skills:
		if candidate.id == skill_id:
			skill = candidate
	var talent := TalentData.new()
	talent.id = StringName("%s_skill_%s" % [prefix, String(skill_id).trim_prefix(prefix + "_")])
	talent.display_name = skill.display_name
	talent.description = ("Ulti: " if skill.slot == 1 else "Habilidad estándar: ") + skill.description
	talent.icon = &"rune" if skill.slot == 1 else &"burst"
	talent.path = style
	talent.max_rank = 1
	talent.tree_column = column
	talent.required_path_points = tier
	talent.unlocks_skill = skill_id
	_talents.append(talent)
	return talent


## La variante de la habilidad inicial del arma (MasteryConfig), como nodo de 1 punto.
func _variant_node(style: int, prefix: String, tier: int, column: int) -> void:
	var mastery := load(CharacterProgression.DEFAULT_MASTERY) as MasteryConfig
	var variants := mastery.variants_for(style as WeaponData.Style, 0)
	if variants.is_empty():
		push_error("La rama %s no tiene variante" % prefix)
		return
	var variant := variants[0]
	var talent := TalentData.new()
	talent.id = StringName("%s_variant" % prefix)
	talent.display_name = variant.display_name
	talent.description = "Variante: " + variant.description
	talent.icon = &"rune"
	talent.path = style
	talent.max_rank = 1
	talent.tree_column = column
	talent.required_path_points = tier
	talent.unlocks_variant = variant.id
	_talents.append(talent)


func _save(resource: Resource, path: String) -> void:
	var error := ResourceSaver.save(resource, path)
	if error != OK:
		push_error("No se pudo guardar %s (%d)" % [path, error])


func _clear(dir_path: String) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		DirAccess.make_dir_recursive_absolute(dir_path)
		return
	for file in dir.get_files():
		if file.ends_with(".tres"):
			dir.remove(file)
