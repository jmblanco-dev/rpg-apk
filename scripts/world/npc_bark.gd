class_name NpcBark
extends Node3D
## Frases de los tenderos de la Plaza (v0.80.0): al acercarte, Bram o Malva te dicen algo
## en un bocadillo según cómo vas (sin abrir diálogo ni pausar), y un «+» verde flota
## sobre ellos cuando tienes con qué mejorar algo en su tienda. La «!» de misión manda
## sobre el «+».

const NEAR := 4.6
const FAR := 7.5
const SHOW_TIME := 3.6
const COOLDOWN := 18.0
const POLL := 0.4

## El modelo (BramModel o ForestNpcModel): `set_hint(bool)` y `mark_height()`.
var model: Node3D
var player: Player
## func(progression) -> String: la frase de ahora.
var line_for: Callable
## func(progression) -> bool: ¿hay algo que mejorar o comprar?
var hint_for: Callable

var _bubble: Label3D
var _poll := 0.0
var _shown_for := 0.0
var _cooldown := 0.0
var _armed := true


func _ready() -> void:
	_bubble = Label3D.new()
	_bubble.name = "Bubble"
	_bubble.font_size = 46
	_bubble.outline_size = 16
	_bubble.modulate = Color(1.0, 0.97, 0.9)
	_bubble.outline_modulate = Color(0.16, 0.1, 0.14)
	_bubble.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_bubble.no_depth_test = true
	_bubble.pixel_size = 0.006
	_bubble.width = 360.0
	_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Crece hacia arriba: no tapa la «!» ni el «+».
	_bubble.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_bubble.visible = false
	add_child(_bubble)


func _process(delta: float) -> void:
	if model == null or player == null or not is_instance_valid(player):
		return
	_cooldown = maxf(0.0, _cooldown - delta)
	if _bubble.visible:
		_shown_for += delta
		var fade := clampf((SHOW_TIME - _shown_for) / 0.4, 0.0, 1.0)
		_bubble.modulate.a = fade
		_bubble.outline_modulate.a = fade
		if _shown_for >= SHOW_TIME:
			_bubble.visible = false
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = POLL
	var progression := player.progression
	if hint_for.is_valid() and model.has_method(&"set_hint"):
		model.call(&"set_hint", bool(hint_for.call(progression)))
	var offset := player.global_position - model.global_position
	var distance := Vector2(offset.x, offset.z).length()
	if distance > FAR:
		_armed = true
	elif distance < NEAR and _armed and _cooldown <= 0.0 and line_for.is_valid():
		say(String(line_for.call(progression)))


## Enseña una frase en el bocadillo (vacía: nada).
func say(text: String) -> void:
	if text.is_empty():
		return
	_armed = false
	_cooldown = COOLDOWN
	_shown_for = 0.0
	_bubble.text = text
	_bubble.modulate.a = 1.0
	_bubble.outline_modulate.a = 1.0
	var height := float(model.call(&"mark_height")) if model.has_method(&"mark_height") else 2.0
	_bubble.global_position = model.global_position + Vector3(0, height * model.scale.y + 0.5, 0)
	_bubble.visible = true


func is_talking() -> bool:
	return _bubble.visible


## El «+» verde de «puedes mejorar algo aquí» (lo crean los modelos).
static func make_hint_label(height: float) -> Label3D:
	var hint := Label3D.new()
	hint.name = "UpgradeHint"
	hint.text = "+"
	hint.font_size = 110
	hint.outline_size = 24
	hint.modulate = Color(0.45, 1.0, 0.55)
	hint.outline_modulate = Color(0.06, 0.22, 0.1)
	hint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	hint.no_depth_test = true
	hint.pixel_size = 0.006
	hint.position = Vector3(0, height, 0)
	hint.visible = false
	return hint


# --- Qué dicen y cuándo hay algo que mejorar -----------------------------------------------

## ¿Puede Bram subir de nivel algo de lo que llevas puesto con lo que tienes?
static func forge_ready(progression: CharacterProgression) -> bool:
	for slot: int in GearSlot.Slot.values():
		var item := progression.inventory.get_equipped(slot)
		if item == null or item.level >= GearForge.level_cap(item, progression.profile.level):
			continue
		var cost := GearForge.level_cost(item)
		if cost and progression.wallet.can_afford(cost):
			return true
	return false


## ¿Puede Malva llenarte el cinturón o mejorar una poción con tu oro?
static func apothecary_ready(progression: CharacterProgression) -> bool:
	var belt := progression.potions
	var gold := progression.wallet.gold()
	for kind: StringName in PotionBelt.KINDS:
		if belt.missing(kind) > 0 and gold >= PotionBelt.PRICE:
			return true
	for upgrade: StringName in PotionBelt.UPGRADES:
		if not belt.is_maxed(upgrade) and gold >= belt.upgrade_price(upgrade):
			return true
	return false


static func bram_line(progression: CharacterProgression, story: StoryProgress) -> String:
	if story and not story.is_unlocked(StoryFeatures.FORGE):
		return "El yunque aún está frío. Vuelve cuando el portal te deje salir."
	if forge_ready(progression):
		return "¡Eh! Con ese oro te subo esa pieza un nivel. Acércate al yunque."
	if story and story.is_done(&"r1_temple"):
		return "Esa hoja ha visto el templo, se nota. Tráemela cuando quieras templarla."
	var lines := ["El fuego está listo. ¿Traes algo que templar?", "Hierro bueno, golpe firme. Así se hace.", "Si te faltan materiales, los enemigos del bosque los sueltan."]
	return lines[randi() % lines.size()]


static func malva_line(progression: CharacterProgression, _story: StoryProgress) -> String:
	var belt := progression.potions
	for kind: StringName in PotionBelt.KINDS:
		if belt.missing(kind) > 0:
			return "Te quedan frascos vacíos, cariño. ¿Te los lleno?"
	if apothecary_ready(progression):
		return "Tengo una receta nueva: más fuerte y más rápida. Pasa a verla."
	var lines := ["Despacito y con buena mano, que se hace la poción.", "Hierba de luz, un poco de savia… y paciencia.", "Vuelve con oro y te mejoro los frascos."]
	return lines[randi() % lines.size()]
