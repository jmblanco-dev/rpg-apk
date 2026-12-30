class_name EliteAffix
extends Node
## Élites con rasgo (v0.77.0). En los campamentos, a veces (CHANCE) un enemigo normal sale
## con un rasgo: más vida, aura del color del rasgo, rango de subjefe (su nombre arriba y
## botín de subjefe) y algo que cambia la pelea:
##   - Veloz: corre, prepara y repite el golpe antes.
##   - Acorazado: un escudo para un golpe entero; vuelve SHIELD_BACK s después.
##   - Venenoso: deja charcos que hacen daño al pisarlos.
##   - Divisor: al caer se parte en dos pequeños.
##   - Vampírico: se cura con el daño que te hace.
## Tu registro de la v0.71.0: 72 min sin una caída. Esto da peleas distintas sin inflar la
## vida de todos.
## El nodo lo añade Enemy cuando `data.affix` no está vacío; los datos los prepara
## `make_data` antes de añadir el enemigo a la escena (EnemySpawner).

const SWIFT := &"swift"
const ARMORED := &"armored"
const VENOM := &"venom"
const SPLITTER := &"splitter"
const VAMPIRIC := &"vampiric"
## id → [nombre, color]
const AFFIXES := {
	SWIFT: ["Veloz", Color(1.0, 0.85, 0.3)],
	ARMORED: ["Acorazado", Color(0.6, 0.85, 1.0)],
	VENOM: ["Venenoso", Color(0.55, 1.0, 0.35)],
	SPLITTER: ["Divisor", Color(1.0, 0.55, 0.9)],
	VAMPIRIC: ["Vampírico", Color(1.0, 0.3, 0.35)],
}
## Probabilidad de que un miembro normal de un campamento salga con rasgo.
## v1.0: 0,1 → 0,15 (con 0,1 casi no se veían).
const CHANCE := 0.15
## La que se usa (las pruebas la ponen a 0 para que los campamentos salgan siempre igual).
static var chance := CHANCE
const HEALTH := 1.7
## v1.0: también pegan más (antes sólo aguantaban más: 1,5–2 veces más largos, mismo daño).
const DAMAGE := 1.3
const XP := 2.2

const SHIELD_BACK := 6.0
const POOL_EVERY := 3.2
const POOL_RADIUS := 1.25
const POOL_TIME := 5.0
const POOL_TICK := 0.6
## v1.0: 0,18 → 0,28 (el charco apenas se notaba).
const POOL_DAMAGE := 0.28
## v1.0: 0,6 → 1,0 (se cura todo lo que te quita).
const LIFESTEAL := 1.0
const SPLIT_SCALE := 0.62
const SPLIT_HEALTH := 0.35

var enemy: Enemy
var id: StringName
var shield_up := true
var _shield_wait := 0.0
var _pool_wait := 1.5
var _pools: Array[Dictionary] = []
var _aura: MeshInstance3D
var _shield: MeshInstance3D
var _spin := 0.0


static func display(affix: StringName) -> String:
	return String(AFFIXES.get(affix, [""])[0])


static func color_of(affix: StringName) -> Color:
	return AFFIXES.get(affix, ["", Color.WHITE])[1]


## Un rasgo al azar (o vacío): sólo enemigos normales y en mapas con franja de niveles.
static func roll(rng: RandomNumberGenerator, data: EnemyData) -> StringName:
	if data == null or data.rank != EnemyData.Rank.NORMAL or EnemyScaling.zone_levels == Vector2i.ZERO:
		return &""
	if rng.randf() >= chance:
		return &""
	var ids := AFFIXES.keys()
	return ids[rng.randi_range(0, ids.size() - 1)]


## Copia de `data` con el rasgo: subjefe, más vida y experiencia, nombre con el rasgo.
static func make_data(data: EnemyData, affix: StringName) -> EnemyData:
	var copy := data.duplicate() as EnemyData
	copy.affix = affix
	copy.rank = EnemyData.Rank.ELITE
	# v1.0.1: «Escarabajo acorazado acorazado» no; si el nombre ya lo dice, «de élite».
	var word := display(affix).to_lower()
	copy.display_name = "%s de élite" % data.display_name if data.display_name.to_lower().ends_with(word) else "%s %s" % [data.display_name, word]
	copy.max_health = roundi(data.max_health * HEALTH)
	copy.xp_reward = roundi(data.xp_reward * XP)
	copy.attack_damage = roundi(data.attack_damage * DAMAGE)
	copy.model_scale = data.model_scale * 1.1
	copy.body_radius = data.body_radius * 1.1
	copy.bar_height = data.bar_height * 1.1
	copy.knockback_scale = 0.0
	copy.accent_color = data.accent_color.lerp(color_of(affix), 0.45)
	if affix == SWIFT:
		copy.move_speed = data.move_speed * 1.35
		copy.attack_windup = data.attack_windup * 0.8
		copy.attack_cooldown = data.attack_cooldown * 0.65
		copy.recover_time = data.recover_time * 0.7
	return copy


func setup(owner_enemy: Enemy) -> void:
	enemy = owner_enemy
	id = enemy.data.affix
	name = "EliteAffix"


func _ready() -> void:
	var color := color_of(id)
	_aura = CombatFX.create_ground_marker(enemy.data.body_radius * 1.35, Color(color, 0.85), CombatFX.Marker.AURA)
	_aura.name = "EliteAura"
	_aura.set_instance_shader_parameter(&"fill", 0.0)
	enemy.add_child(_aura)
	_aura.position = Vector3(0, 0.04, 0)
	if id == ARMORED:
		_shield = MeshInstance3D.new()
		_shield.name = "EliteShield"
		var sphere := SphereMesh.new()
		sphere.radius = 1.0
		sphere.height = 2.0
		sphere.radial_segments = 14
		sphere.rings = 7
		_shield.mesh = sphere
		_shield.material_override = ToonMaterials.unshaded(Color(0.6, 0.85, 1.0, 0.22), true, true)
		_shield.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var r := enemy.data.body_radius * 1.5
		_shield.scale = Vector3(r, enemy.data.bar_height * 0.6, r)
		_shield.position = Vector3(0, enemy.data.bar_height * 0.45, 0)
		enemy.add_child(_shield)
	if id == VAMPIRIC:
		var hero := _player()
		if hero:
			hero.health.damaged.connect(_on_hero_damaged)
	enemy.died.connect(_on_died)


func _physics_process(delta: float) -> void:
	_tick_pools(delta)
	if enemy == null or not enemy.is_alive() or enemy.dormant:
		return
	_spin += delta
	if _aura:
		_aura.rotation.y = _spin * 0.8
		_aura.set_instance_shader_parameter(&"fill", 0.05 + 0.05 * sin(_spin * 4.0))
	var hero := _player()
	if hero and TargetFinder.flat_distance(hero.global_position, enemy.global_position) < 9.0:
		MechanicTips.notify(&"elite")
	match id:
		ARMORED:
			if not shield_up:
				_shield_wait -= delta
				if _shield_wait <= 0.0:
					_set_shield(true)
		VENOM:
			if hero and TargetFinder.flat_distance(hero.global_position, enemy.global_position) < 10.0:
				_pool_wait -= delta
				if _pool_wait <= 0.0:
					_pool_wait = POOL_EVERY
					drop_pool(enemy.global_position)


## Acorazado: ¿se come este golpe entero? (lo pregunta Enemy.take_hit).
func blocks_hit() -> bool:
	if id != ARMORED or not shield_up:
		return false
	_set_shield(false)
	CombatFX.floating_text(enemy.global_position + Vector3(0, enemy.data.bar_height + 0.6, 0), "¡Bloqueado!", Color(0.6, 0.85, 1.0))
	CombatFX.burst(enemy.global_position + Vector3(0, enemy.data.bar_height * 0.5, 0), Color(0.7, 0.95, 1.4), 14, 4.0, 0.1, 0.4, -6.0, 180.0)
	Sfx.play(Sfx.BLOCK, -4.0)
	return true


func _set_shield(on: bool) -> void:
	shield_up = on
	_shield_wait = SHIELD_BACK
	if _shield:
		_shield.visible = on
	if on and enemy and enemy.is_alive():
		CombatFX.shockwave(enemy.global_position, Color(0.6, 0.85, 1.0, 0.8), enemy.data.body_radius * 2.0, 0.3)


# --- Venenoso -------------------------------------------------------------------------

func drop_pool(at: Vector3) -> void:
	at.y = Ground.height_at(at)
	var marker := CombatFX.create_ground_marker(POOL_RADIUS, Color(0.45, 1.0, 0.3, 0.8))
	marker.name = "VenomPool"
	marker.set_instance_shader_parameter(&"fill", 0.85)
	enemy.get_parent().add_child(marker)
	marker.global_position = at + Vector3(0, 0.03, 0)
	CombatFX.splat(at, Color(0.4, 0.85, 0.25), POOL_RADIUS * 0.8)
	_pools.append({"marker": marker, "at": at, "time": POOL_TIME, "tick": 0.0})


func pools() -> int:
	return _pools.size()


func _tick_pools(delta: float) -> void:
	if _pools.is_empty():
		return
	var hero := _player()
	var still: Array[Dictionary] = []
	for pool in _pools:
		var marker := pool["marker"] as MeshInstance3D
		pool["time"] = float(pool["time"]) - delta
		pool["tick"] = float(pool["tick"]) - delta
		if not is_instance_valid(marker):
			continue
		if float(pool["time"]) <= 0.0:
			marker.queue_free()
			continue
		marker.set_instance_shader_parameter(&"fill", clampf(float(pool["time"]) / POOL_TIME, 0.1, 0.85))
		if hero and float(pool["tick"]) <= 0.0 and TargetFinder.flat_distance(pool["at"], hero.global_position) <= POOL_RADIUS:
			pool["tick"] = POOL_TICK
			hero.receive_hit(maxi(1, roundi(_damage() * POOL_DAMAGE)), pool["at"], 0.0, true)
		still.append(pool)
	_pools = still


func _damage() -> int:
	return enemy.data.attack_damage if enemy and is_instance_valid(enemy) else 10


# --- Vampírico ------------------------------------------------------------------------

func _on_hero_damaged(amount: int, source: Vector3) -> void:
	if enemy == null or not is_instance_valid(enemy) or not enemy.is_alive():
		return
	# v1.0: sólo sus propios golpes. Antes valía cualquier daño en un radio de ~7 m (el
	# lobo de al lado, un charco) y se curaba sin tocar al héroe. Sus ataques salen de su
	# cuerpo (mordisco, embestida, caída del salto): la fuente cae dentro de su radio.
	if TargetFinder.flat_distance(source, enemy.global_position) > enemy.data.body_radius + 0.35:
		return
	var heal := maxi(1, roundi(amount * LIFESTEAL))
	enemy.health.heal(heal)
	CombatFX.floating_text(enemy.global_position + Vector3(0, enemy.data.bar_height + 0.5, 0), "+%d" % heal, Color(1.0, 0.35, 0.4))
	CombatFX.burst(enemy.global_position + Vector3(0, enemy.data.bar_height * 0.5, 0), Color(1.4, 0.3, 0.35), 8, 2.5, 0.1, 0.4, 2.0, 60.0)


# --- Divisor --------------------------------------------------------------------------

func _on_died(_dead: Enemy) -> void:
	if id != SPLITTER or enemy.scene_file_path == "":
		return
	var spawner := enemy.get_parent() as EnemySpawner
	var scene := load(enemy.scene_file_path) as PackedScene
	if spawner == null or scene == null:
		return
	var base := scene.instantiate() as Enemy
	var small := (base.data if base.data else EnemyData.new()).duplicate() as EnemyData
	base.free()
	small.display_name = "%s pequeño" % small.display_name
	small.max_health = maxi(1, roundi(small.max_health * SPLIT_HEALTH))
	small.xp_reward = maxi(1, roundi(small.xp_reward * 0.3))
	small.model_scale *= SPLIT_SCALE
	small.body_radius *= SPLIT_SCALE
	small.bar_height *= SPLIT_SCALE
	small.attack_damage = maxi(1, roundi(small.attack_damage * 0.6))
	small.loot = null
	for k in 2:
		var child := scene.instantiate() as Enemy
		child.data = small
		var side := Vector3(1, 0, 0).rotated(Vector3.UP, TAU * k / 2.0 + randf()) * 1.1
		spawner.add_extra(child, enemy.global_position + side)
	CombatFX.burst(enemy.global_position + Vector3(0, 0.5, 0), Color(1.4, 0.6, 1.2), 18, 5.0, 0.12, 0.5, -8.0, 120.0)


func _player() -> Player:
	var hero := get_tree().get_first_node_in_group(&"player") as Player if is_inside_tree() else null
	return hero if hero and not hero.health.is_dead else null


func _exit_tree() -> void:
	for pool in _pools:
		if is_instance_valid(pool["marker"]):
			(pool["marker"] as Node).queue_free()
	_pools.clear()
	var hero := get_tree().get_first_node_in_group(&"player") as Player if is_inside_tree() else null
	if hero and hero.health.damaged.is_connected(_on_hero_damaged):
		hero.health.damaged.disconnect(_on_hero_damaged)
