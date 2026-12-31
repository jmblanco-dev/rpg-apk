class_name BeastAI
extends EnemyBrain
## IA común de los enemigos de la región 1 añadidos en v0.48 (prompt de combate):
## Lobo de ceniza, Escarabajo acorazado, Champiñón saltarín y Espectro de raíz.
## Cada uno es un `kit`: su lista de 2–3 ataques y cómo se mueve.
##
##   IDLE ─▶ CHASE ─▶ WINDUP ─▶ ACTIVE ─▶ RECOVER ─▶ CHASE
##                       (aviso)  (golpe)   (ventana de castigo)
##
## Reglas del prompt:
##   · Sólo los ataques fuertes avisan (`telegraph`): marca roja en el suelo que se
##     rellena y destello rojo del cuerpo. Los rápidos (mordisco, cornada, cabezazo,
##     latigazo) sólo se encogen un instante.
##   · Tras cada ataque hay ventana de castigo (RECOVER = expuesto: golpes con ventaja).
##     Más larga tras los fuertes; la embestida fallada del escarabajo, la más larga.
##
## Tipos de ataque (Kind):
##   STRIKE  golpe cuerpo a cuerpo en un arco por delante, con un pequeño avance.
##   LEAP    salto a un punto marcado (abalanzarse).
##   SLAM    golpe en área alrededor de sí mismo.
##   CHARGE  embestida en línea recta marcada.
##   CLOUD   nube venenosa en el sitio del héroe (daña mientras se está dentro).
##   ERUPT   raíces que brotan bajo el héroe (la marca le sigue y se fija al final).
##   BURROW  se entierra y sale en otro sitio (sin daño; reposicionarse).
##
## Bajo tierra (v0.87.0): se hunde a la vista (WINDUP del BURROW o SINKING), mientras
## viaja un montículo de tierra avanza por el suelo y una marca ocre (sin daño, no roja)
## dice dónde saldrá; al salir el animador lo hace brotar en vez de aparecer de golpe.

enum State { IDLE, CHASE, WINDUP, ACTIVE, RECOVER, STAGGER, STUNNED, BURROWED, SINKING }
enum Kind { STRIKE, LEAP, SLAM, CHARGE, CLOUD, ERUPT, BURROW, SNUFF }
enum Kit { WOLF, BEETLE, SHROOM, WRAITH, SENTINEL }

signal state_changed(state: State)
## El Soplo de ceniza del Centinela alcanzó al héroe (BarrowPlay le apaga la llama).
signal snuffed(player: Player)

@export var kit: Kit = Kit.WOLF
@export var stagger_time: float = 0.18

const PLAYER_LAYER := 2
const TELEGRAPH_COLOR := Color(1.0, 0.28, 0.2, 0.9)
## Pausa mínima entre dos ataques cualesquiera.
const ATTACK_GAP := 0.45
## Fracción del aviso de ERUPT tras la que la marca deja de seguir al héroe.
const ERUPT_LOCK := 0.6
## El espectro tarda esto en hundirse antes de viajar bajo tierra.
const SINK_TIME := 0.4
## Fracción del BURROW de la seta tras la que fija dónde saldrá (y lo marca).
const BURROW_LOCK := 0.45
## Marca de salida: color tierra, ni roja ni dorada como la del objetivo del héroe (salir no hace daño).
const EXIT_COLOR := Color(0.62, 0.38, 0.18, 0.95)
const DIRT_COLOR := Color(0.5, 0.38, 0.26)
## Centinela de ceniza (v1.2): a media vida se enfurece y sus avisos duran esto.
const FURY_AT := 0.5
const FURY_WINDUP := 0.8
const ASH_COLOR := Color(0.72, 0.7, 0.72)

var state: State = State.IDLE
var state_time: float = 0.0
## Ataque en curso (diccionario del kit) o vacío.
var attack: Dictionary = {}
## 0..1 de la fase ACTIVE (para el animador).
var active_progress: float = 0.0
## Paso al moverse (0..1, para el animador).
var walk_phase: float = 0.0
var moving: bool = false
var recover_duration: float = 0.5
## Furia del Centinela (a media vida).
var enraged := false

var _attacks: Array[Dictionary] = []
var _cooldowns: Array[float] = []
var _gap: float = 0.0
var _stun_time: float = 0.0
var _hit_done := false
## Lo que dura el aviso en curso y las repeticiones que le quedan ("repeat" del ataque).
var _windup_time := 0.5
var _repeat_left := 0
var _from: Vector3
var _to: Vector3
var _aim := Vector3.FORWARD
var _strafe_sign := 1.0
var _strafe_timer := 0.0
var _trail_timer := 0.0
var _circle: MeshInstance3D
var _line: MeshInstance3D
var _exit: MeshInstance3D
## Montículo que avanza por el suelo mientras está enterrado.
var mound: MeshInstance3D
var _mound_scale := 1.0
## Distancia al empezar el viaje bajo tierra (para rellenar la marca de salida).
var _travel_length := 1.0

static var _line_mesh: PlaneMesh
static var _line_material: StandardMaterial3D


## Ataques de cada kit. `damage`: fracción de `attack_damage` (ya escalado por zona).
## `range`: (mínimo, máximo) desde el que lo intenta. Tiempos en segundos.
static func kit_attacks(which: Kit) -> Array[Dictionary]:
	match which:
		Kit.WOLF:
			# Rápido, en manada: muerde y araña sin aviso; se abalanza con aviso.
			return [
				{"name": "Mordisco", "kind": Kind.STRIKE, "range": Vector2(0.0, 1.9), "windup": 0.2, "active": 0.14, "recover": 0.35, "damage": 0.7, "radius": 1.35, "arc": 100.0, "lunge": 5.0, "cooldown": 1.0, "weight": 3.0},
				{"name": "Zarpazo", "kind": Kind.STRIKE, "range": Vector2(0.0, 1.7), "windup": 0.26, "active": 0.16, "recover": 0.4, "damage": 0.85, "radius": 1.4, "arc": 160.0, "lunge": 3.0, "cooldown": 1.7, "weight": 2.0},
				{"name": "Abalanzarse", "kind": Kind.LEAP, "telegraph": true, "range": Vector2(3.2, 6.5), "windup": 0.7, "active": 0.42, "recover": 0.95, "damage": 1.4, "radius": 1.25, "cooldown": 4.2, "weight": 2.5},
			]
		Kit.BEETLE:
			# Lento y duro: cornada corta; caparazonazo en área y embestida, ambos con aviso.
			return [
				{"name": "Cornada", "kind": Kind.STRIKE, "range": Vector2(0.0, 2.1), "windup": 0.3, "active": 0.16, "recover": 0.45, "damage": 0.7, "radius": 1.6, "arc": 90.0, "lunge": 3.0, "cooldown": 1.5, "weight": 3.0},
				{"name": "Caparazonazo", "kind": Kind.SLAM, "telegraph": true, "range": Vector2(0.0, 2.3), "windup": 1.0, "active": 0.3, "recover": 1.05, "damage": 1.3, "radius": 2.7, "cooldown": 5.0, "weight": 2.0},
				{"name": "Embestida", "kind": Kind.CHARGE, "telegraph": true, "range": Vector2(3.5, 9.0), "windup": 0.95, "active": 0.95, "recover": 0.8, "miss_recover": 2.0, "damage": 1.5, "radius": 1.1, "length": 9.0, "cooldown": 6.0, "weight": 2.5},
			]
		Kit.SHROOM:
			# Pequeño: cabezazo rápido; nube de esporas con aviso; se entierra un momento.
			return [
				{"name": "Cabezazo", "kind": Kind.STRIKE, "range": Vector2(0.0, 1.5), "windup": 0.18, "active": 0.14, "recover": 0.35, "damage": 0.6, "radius": 1.1, "arc": 110.0, "lunge": 4.0, "cooldown": 1.0, "weight": 3.0},
				{"name": "Nube de esporas", "kind": Kind.CLOUD, "telegraph": true, "range": Vector2(0.0, 7.0), "windup": 0.85, "active": 0.2, "recover": 0.75, "damage": 0.3, "radius": 2.0, "linger": 3.5, "cooldown": 6.5, "weight": 2.0},
				{"name": "Enterrarse", "kind": Kind.BURROW, "range": Vector2(0.0, 9.0), "windup": 0.45, "active": 1.0, "recover": 0.3, "damage": 0.0, "radius": 0.0, "cooldown": 7.5, "weight": 1.0},
			]
		Kit.WRAITH:
			# Sale del suelo: latigazo sin aviso; raíces bajo el héroe con aviso. Se mueve bajo tierra.
			return [
				{"name": "Latigazo", "kind": Kind.STRIKE, "range": Vector2(0.0, 2.6), "windup": 0.3, "active": 0.16, "recover": 0.45, "damage": 0.8, "radius": 2.6, "arc": 120.0, "lunge": 0.0, "cooldown": 1.4, "weight": 3.0},
				{"name": "Raíces", "kind": Kind.ERUPT, "telegraph": true, "range": Vector2(0.0, 8.0), "windup": 1.0, "active": 0.25, "recover": 0.85, "damage": 1.3, "radius": 1.5, "cooldown": 4.5, "weight": 2.5},
			]
		Kit.SENTINEL:
			# Guardián del Túmulo: cadenazo ancho sin aviso; molinete alrededor, tres brasas
			# seguidas bajo el héroe y un soplo de ceniza que apaga la llama, con aviso.
			return [
				{"name": "Cadenazo", "kind": Kind.STRIKE, "range": Vector2(0.0, 3.0), "windup": 0.34, "active": 0.18, "recover": 0.5, "damage": 0.85, "radius": 3.0, "arc": 180.0, "lunge": 0.0, "cooldown": 1.5, "weight": 3.0},
				{"name": "Molinete de incensarios", "kind": Kind.SLAM, "telegraph": true, "range": Vector2(0.0, 2.8), "windup": 1.0, "active": 0.3, "recover": 1.0, "damage": 1.3, "radius": 3.2, "cooldown": 5.5, "weight": 2.0},
				{"name": "Lluvia de brasas", "kind": Kind.ERUPT, "telegraph": true, "range": Vector2(2.5, 9.0), "windup": 0.9, "repeat": 3, "repeat_windup": 0.6, "active": 0.2, "recover": 0.9, "damage": 1.0, "radius": 1.4, "cooldown": 6.5, "weight": 2.5},
				{"name": "Soplo de ceniza", "kind": Kind.SNUFF, "telegraph": true, "range": Vector2(0.0, 5.0), "windup": 1.0, "active": 0.25, "recover": 0.9, "damage": 0.4, "radius": 1.0, "length": 5.5, "cooldown": 9.0, "weight": 1.6},
			]
	return []


func setup(owner_enemy: Enemy) -> void:
	super.setup(owner_enemy)
	_attacks = kit_attacks(kit)
	for item in _attacks:
		_cooldowns.append(randf_range(0.2, 0.8) * float(item["cooldown"]))
	_circle = CombatFX.create_ground_marker(1.0, TELEGRAPH_COLOR, CombatFX.Marker.DANGER)
	_circle.top_level = true
	_circle.visible = false
	add_child(_circle)
	_exit = CombatFX.create_ground_marker(1.0, EXIT_COLOR)
	_exit.top_level = true
	_exit.visible = false
	add_child(_exit)
	_build_mound()
	if _line_mesh == null:
		_line_mesh = PlaneMesh.new()
		_line_mesh.size = Vector2(1, 1)
		_line_material = ToonMaterials.unshaded(Color(1.0, 0.25, 0.2, 0.42), true)
		_line_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_line = MeshInstance3D.new()
	_line.mesh = _line_mesh
	_line.material_override = _line_material
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.top_level = true
	_line.visible = false
	add_child(_line)
	_strafe_sign = 1.0 if randf() < 0.5 else -1.0
	# El espectro espera bajo tierra hasta que el héroe se acerca.
	if kit in [Kit.WRAITH, Kit.SENTINEL]:
		_to = Vector3.INF
		_hide_underground()
		_set_state(State.BURROWED)


func physics_tick(delta: float) -> Vector3:
	state_time += delta
	_gap -= delta
	for i in _cooldowns.size():
		_cooldowns[i] -= delta
	var data := enemy.data
	var player := find_player()
	moving = false
	if kit == Kit.SENTINEL and not enraged and enemy.health.current <= enemy.health.max_health * FURY_AT and enemy.is_alive():
		_enrage()
	match state:
		State.IDLE:
			if player and _distance_to(player) <= data.aggro_range:
				_set_state(State.CHASE)
			return Vector3.ZERO
		State.CHASE:
			if player == null:
				_set_state(State.IDLE)
				return Vector3.ZERO
			return _chase(player, delta)
		State.WINDUP:
			return _windup(player, delta)
		State.ACTIVE:
			return _active(player, delta)
		State.RECOVER:
			if state_time >= recover_duration:
				_set_state(State.CHASE)
			return Vector3.ZERO
		State.STAGGER:
			if state_time >= stagger_time:
				_set_state(State.CHASE)
			return Vector3.ZERO
		State.STUNNED:
			if state_time >= _stun_time:
				_set_state(State.CHASE)
			return Vector3.ZERO
		State.BURROWED:
			return _burrowed(player, delta)
		State.SINKING:
			_trail(0.1)
			if state_time >= SINK_TIME:
				_hide_underground()
				_set_state(State.BURROWED)
			return Vector3.ZERO
	return Vector3.ZERO


# --- Moverse y elegir ataque ------------------------------------------------------

func _chase(player: Player, delta: float) -> Vector3:
	var data := enemy.data
	var to_player := _flat(player.global_position - enemy.global_position)
	var distance := to_player.length()
	var toward := to_player / maxf(distance, 0.001)
	enemy.face(toward, delta)
	if _gap <= 0.0:
		var choice := _pick_attack(distance)
		if choice >= 0:
			_begin(choice, player)
			return Vector3.ZERO
	# El espectro se mueve bajo tierra cuando el héroe está lejos.
	if kit in [Kit.WRAITH, Kit.SENTINEL] and distance > 4.5 and _gap <= 0.0:
		_burrow_toward(player)
		return Vector3.ZERO
	var desired := toward
	# El lobo, con los ataques en enfriamiento, ronda a media distancia (manada).
	if kit == Kit.WOLF and distance < 3.4 and not _melee_ready(distance):
		_strafe_timer -= delta
		if _strafe_timer <= 0.0:
			_strafe_timer = randf_range(0.9, 1.8)
			_strafe_sign = -_strafe_sign
		var side := Vector3(toward.z, 0, -toward.x) * _strafe_sign
		desired = side + (-toward if distance < 2.4 else toward) * 0.4
	elif distance <= data.body_radius + 0.9:
		return Vector3.ZERO
	moving = true
	walk_phase = fmod(walk_phase + delta * data.move_speed * 0.55, 1.0)
	return steer(desired.normalized() * data.move_speed, player.global_position, delta)


func _melee_ready(distance: float) -> bool:
	for i in _attacks.size():
		var item := _attacks[i]
		if _cooldowns[i] <= 0.0 and item["kind"] == Kind.STRIKE and distance <= (item["range"] as Vector2).y + 0.6:
			return true
	return false


## Índice de un ataque disponible a esta distancia (al azar por peso) o -1.
func _pick_attack(distance: float) -> int:
	var total := 0.0
	var options: Array[int] = []
	for i in _attacks.size():
		var span: Vector2 = _attacks[i]["range"]
		if _cooldowns[i] <= 0.0 and distance >= span.x and distance <= span.y:
			options.append(i)
			total += float(_attacks[i]["weight"])
	var roll := randf() * total
	for i in options:
		roll -= float(_attacks[i]["weight"])
		if roll <= 0.0:
			return i
	return -1


func _begin(index: int, player: Player) -> void:
	attack = _attacks[index]
	_cooldowns[index] = float(attack["cooldown"])
	_hit_done = false
	_repeat_left = int(attack.get("repeat", 1)) - 1
	_windup_time = float(attack["windup"]) * (FURY_WINDUP if enraged else 1.0)
	_from = enemy.global_position
	_aim = _flat(player.global_position - _from).normalized()
	if _aim.length_squared() < 0.001:
		_aim = Vector3.FORWARD
	match attack["kind"]:
		Kind.LEAP:
			_to = _from + _flat(player.global_position - _from).limit_length((attack["range"] as Vector2).y)
			_show_circle(_to, attack["radius"])
		Kind.SLAM:
			_show_circle(_from, attack["radius"])
		Kind.CLOUD, Kind.ERUPT:
			_to = Vector3(player.global_position.x, 0, player.global_position.z)
			_show_circle(_to, attack["radius"])
		Kind.CHARGE, Kind.SNUFF:
			_to = _from + _aim * float(attack["length"])
			_update_line(0.0)
			_line.visible = true
		Kind.BURROW:
			_dig_burst(_from)
	_set_state(State.WINDUP)


# --- Aviso y golpe ----------------------------------------------------------------

func _windup(player: Player, delta: float) -> Vector3:
	var windup := _windup_time
	var progress := clampf(state_time / windup, 0.0, 1.0)
	match attack["kind"]:
		Kind.STRIKE:
			if player:
				_aim = _flat(player.global_position - enemy.global_position).normalized()
		Kind.ERUPT:
			# La marca sigue al héroe y se fija al final: hay que apartarse a tiempo.
			if player and progress < ERUPT_LOCK:
				_to = Vector3(player.global_position.x, 0, player.global_position.z)
				_circle.global_position = _to + Vector3(0, 0.05, 0)
		Kind.CHARGE, Kind.SNUFF:
			_update_line(progress)
		Kind.BURROW:
			_trail(0.1)
	if _circle.visible:
		_circle.set_instance_shader_parameter(&"fill", maxf(0.02, progress))
	enemy.face(_aim if attack["kind"] != Kind.LEAP else _to - enemy.global_position, delta, 14.0)
	if state_time >= windup:
		_start_active()
	return Vector3.ZERO


func _start_active() -> void:
	_from = enemy.global_position
	match attack["kind"]:
		Kind.SLAM:
			_circle.visible = false
			_impact_area(enemy.global_position, attack["radius"])
		Kind.CLOUD:
			_circle.visible = false
			PoisonCloud.spawn(enemy, _to, attack["radius"], attack["linger"], maxi(1, roundi(enemy.data.attack_damage * float(attack["damage"]))))
			_hit_done = true
		Kind.ERUPT:
			_circle.visible = false
			_erupt(_to)
		Kind.SNUFF:
			_line.visible = false
			_snuff()
		Kind.LEAP, Kind.CHARGE:
			enemy.set_collision_mask_value(PLAYER_LAYER, false)
		Kind.BURROW:
			_hide_underground()
	_set_state(State.ACTIVE)


func _active(player: Player, _delta: float) -> Vector3:
	var duration := float(attack["active"])
	active_progress = clampf(state_time / duration, 0.0, 1.0)
	var data := enemy.data
	match attack["kind"]:
		Kind.STRIKE:
			if not _hit_done and active_progress >= 0.35:
				_hit_done = true
				_strike(player)
			if active_progress >= 1.0:
				_end_attack(false)
				return Vector3.ZERO
			return _aim * float(attack["lunge"]) * (1.0 - active_progress)
		Kind.LEAP:
			if active_progress >= 1.0:
				_circle.visible = false
				enemy.set_collision_mask_value(PLAYER_LAYER, true)
				_impact_area(enemy.global_position, attack["radius"])
				_end_attack(false)
				return Vector3.ZERO
			return (_to - _from) / duration
		Kind.CHARGE:
			if not _hit_done and player and _distance_to(player) <= data.body_radius + float(attack["radius"]):
				_hit_done = true
				player.receive_hit(_damage(), enemy.global_position, data.attack_knockback * 1.3)
				CombatFX.shake(0.25)
			# Se para contra un obstáculo o al final del recorrido.
			var travelled := _flat(enemy.global_position - _from).length()
			if active_progress >= 1.0 or (state_time > 0.15 and enemy.get_real_velocity().length() < 1.0) or travelled >= float(attack["length"]):
				_line.visible = false
				enemy.set_collision_mask_value(PLAYER_LAYER, true)
				CombatFX.burst(enemy.global_position + Vector3(0, 0.3, 0), Color(0.7, 0.6, 0.45), 10, 3.5, 0.12, 0.4, -8.0, 80.0)
				_end_attack(not _hit_done)
				return Vector3.ZERO
			_trail(0.08)
			return _aim * float(attack["length"]) / duration
		Kind.BURROW:
			_trail(0.1)
			if active_progress >= 1.0:
				_emerge()
				_end_attack(false)
				return Vector3.ZERO
			if _exit.visible:
				# Salida ya marcada: llega a tiempo a la marca.
				var left := maxf(0.05, duration * (1.0 - active_progress))
				var offset := _flat(_to - enemy.global_position)
				_exit.set_instance_shader_parameter(&"fill", clampf((active_progress - BURROW_LOCK) / (1.0 - BURROW_LOCK), 0.02, 1.0))
				return offset.limit_length(minf(offset.length() / left, data.move_speed * 4.0))
			if player:
				# Bajo tierra hacia un costado del héroe.
				var side := Vector3(_aim.z, 0, -_aim.x) * _strafe_sign
				var goal := player.global_position + side * 2.2
				if active_progress >= BURROW_LOCK:
					_to = Vector3(goal.x, 0, goal.z)
					_show_exit(_to)
				return _flat(goal - enemy.global_position).limit_length(data.move_speed * 2.2)
			return Vector3.ZERO
	if active_progress >= 1.0:
		if attack["kind"] == Kind.ERUPT and _repeat_left > 0 and player:
			# Otra brasa: nueva marca bajo el héroe, con un aviso más corto.
			_repeat_left -= 1
			_to = Vector3(player.global_position.x, 0, player.global_position.z)
			_show_circle(_to, attack["radius"])
			_windup_time = float(attack.get("repeat_windup", attack["windup"])) * (FURY_WINDUP if enraged else 1.0)
			_set_state(State.WINDUP)
			return Vector3.ZERO
		_end_attack(false)
	return Vector3.ZERO


## Fin del ataque: ventana de castigo. `missed`: la embestida no tocó a nadie.
func _end_attack(missed: bool) -> void:
	recover_duration = float(attack.get("miss_recover", attack["recover"])) if missed else float(attack["recover"])
	_gap = ATTACK_GAP
	_set_state(State.RECOVER)


func _damage() -> int:
	return maxi(1, roundi(enemy.data.attack_damage * float(attack["damage"])))


func _strike(player: Player) -> void:
	if player == null:
		return
	var offset := _flat(player.global_position - enemy.global_position)
	if offset.length() > enemy.data.body_radius + float(attack["radius"]):
		return
	if offset.length() > 0.3 and _aim.angle_to(offset) > deg_to_rad(float(attack["arc"])) * 0.5:
		return
	player.receive_hit(_damage(), enemy.global_position, enemy.data.attack_knockback * 0.6)


func _impact_area(center: Vector3, radius: float) -> void:
	var data := enemy.data
	CombatFX.shockwave(center, Color(1.0, 0.92, 0.8, 0.9), radius * 1.15, 0.32)
	CombatFX.burst(center + Vector3(0, 0.1, 0), data.body_color.lightened(0.2), 12, 4.0, 0.14, 0.4, -12.0, 85.0)
	CombatFX.shake(0.2)
	var player := find_player()
	if player and TargetFinder.flat_distance(center, player.global_position) <= radius + 0.3:
		player.receive_hit(_damage(), center, data.attack_knockback)


## Raíces que brotan: daño en el círculo y espinas de madera saliendo del suelo.
func _erupt(center: Vector3) -> void:
	var data := enemy.data
	var radius := float(attack["radius"])
	CombatFX.burst(center + Vector3(0, 0.2, 0), data.accent_color, 14, 6.0, 0.16, 0.45, -14.0, 25.0)
	CombatFX.burst(center + Vector3(0, 0.1, 0), Color(0.5, 0.38, 0.25), 10, 3.0, 0.12, 0.5, -8.0, 90.0)
	CombatFX.shockwave(center, Color(0.75, 1.0, 0.55, 0.8), radius * 1.1, 0.3)
	CombatFX.shake(0.15)
	RootSpikes.spawn(enemy, center, radius, data.body_color)
	var player := find_player()
	if player and TargetFinder.flat_distance(center, player.global_position) <= radius + 0.25:
		player.receive_hit(_damage(), center, data.attack_knockback * 0.8)


## Soplo de ceniza: una franja por delante. Hace poco daño; a quien alcanza le apaga la
## llama (señal `snuffed`).
func _snuff() -> void:
	var length := float(attack["length"])
	var half := _strip_width() * 0.5
	for i in 4:
		var at := _from + _aim * length * (i + 0.6) / 4.0
		CombatFX.burst(at + Vector3(0, 0.7, 0), ASH_COLOR, 12, 3.0, 0.2, 0.7, 0.6, 70.0)
	CombatFX.shake(0.15)
	var player := find_player()
	if player == null:
		return
	var offset := _flat(player.global_position - _from)
	var along := offset.dot(_aim)
	var across := absf(offset.cross(_aim).y)
	if along >= -0.3 and along <= length and across <= half:
		if player.receive_hit(_damage(), enemy.global_position, enemy.data.attack_knockback * 0.5):
			snuffed.emit(player)


## A media vida: la llama crece y los avisos se acortan.
func _enrage() -> void:
	enraged = true
	var at := enemy.global_position
	CombatFX.floating_text(at + Vector3(0, enemy.data.bar_height, 0), "¡Furia!", enemy.data.accent_color, true)
	CombatFX.shockwave(at, Color(enemy.data.accent_color, 0.8), 2.6, 0.4)
	CombatFX.burst(at + Vector3(0, 2.2, 0), enemy.data.accent_color, 18, 4.0, 0.14, 0.7, 2.0, 120.0)
	if enemy.model and enemy.model.has_method(&"set_fury"):
		enemy.model.call(&"set_fury")


# --- Bajo tierra ------------------------------------------------------------------

## El espectro viaja bajo tierra hasta cerca del héroe (su forma de moverse): primero
## se hunde a la vista y marca dónde saldrá.
func _burrow_toward(player: Player) -> void:
	var side := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	_to = player.global_position + side * randf_range(1.6, 2.4)
	_to.y = 0.0
	_travel_length = maxf(0.5, _flat(_to - enemy.global_position).length())
	_show_exit(_to)
	_dig_burst(enemy.global_position)
	_set_state(State.SINKING)


func _burrowed(player: Player, _delta: float) -> Vector3:
	# Esperando en su sitio hasta que el héroe se acerca.
	if _to == Vector3.INF:
		_place_mound(0.0)
		if player and _distance_to(player) <= enemy.data.aggro_range * 0.6:
			_emerge()
			_gap = 0.6
			_set_state(State.CHASE)
		return Vector3.ZERO
	_trail(0.1)
	var offset := _flat(_to - enemy.global_position)
	_exit.set_instance_shader_parameter(&"fill", clampf(maxf(1.0 - offset.length() / _travel_length, state_time / 2.5), 0.02, 1.0))
	if offset.length() < 0.3 or state_time > 2.5:
		_emerge()
		_gap = 0.5
		_set_state(State.CHASE)
		return Vector3.ZERO
	return offset.limit_length(enemy.data.move_speed * 2.4 * minf(1.0, offset.length() * 2.0))


## Sale ya de su escondite (la presentación del Centinela).
func surface() -> void:
	if state == State.BURROWED:
		_emerge()
		_gap = 0.6
		_set_state(State.CHASE)


func _hide_underground() -> void:
	enemy.model.visible = false
	# Esperando emboscado, el montículo es más bajo: una pista, no un aviso.
	_mound_scale = 0.6 if _to == Vector3.INF else 1.0
	mound.visible = true
	_place_mound(0.0)
	enemy.health.invulnerable = true
	enemy.collision_layer = 0
	enemy.remove_from_group(&"enemies")
	CombatFX.burst(enemy.global_position + Vector3(0, 0.2, 0), Color(0.5, 0.4, 0.28), 10, 3.0, 0.12, 0.45, -9.0, 70.0)


func _emerge() -> void:
	enemy.model.visible = true
	mound.visible = false
	_exit.visible = false
	enemy.health.invulnerable = false
	enemy.collision_layer = 4
	enemy.add_to_group(&"enemies")
	CombatFX.burst(enemy.global_position + Vector3(0, 0.3, 0), Color(0.55, 0.42, 0.28), 14, 4.0, 0.14, 0.5, -10.0, 70.0)
	CombatFX.shockwave(enemy.global_position, Color(0.8, 0.7, 0.5, 0.7), 1.4, 0.3)


func _trail(every: float) -> void:
	var delta := get_physics_process_delta_time()
	if mound.visible:
		_place_mound(delta)
	_trail_timer -= delta
	if _trail_timer <= 0.0:
		_trail_timer = every
		CombatFX.burst(enemy.global_position + Vector3(0, 0.12, 0), DIRT_COLOR, 6, 2.2, 0.13, 0.45, -8.0, 65.0)


## Terrones al empezar a cavar.
func _dig_burst(at: Vector3) -> void:
	CombatFX.burst(at + Vector3(0, 0.2, 0), DIRT_COLOR, 12, 3.2, 0.14, 0.5, -10.0, 70.0)


func _show_exit(at: Vector3) -> void:
	var radius := enemy.data.body_radius + 0.5
	_exit.global_position = Vector3(at.x, Ground.height_at(at) + 0.05, at.z)
	_exit.scale = Vector3(radius, 1, radius)
	_exit.set_instance_shader_parameter(&"fill", 0.02)
	_exit.visible = true


## Montículo de tierra: media esfera chata de pocas caras que tiembla al avanzar.
func _build_mound() -> void:
	mound = MeshInstance3D.new()
	mound.name = "Mound"
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 0.5
	sphere.radial_segments = 8
	sphere.rings = 3
	sphere.is_hemisphere = true
	mound.mesh = sphere
	mound.material_override = ToonMaterials.toon(DIRT_COLOR, 0.2, true)
	mound.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mound.top_level = true
	mound.visible = false
	add_child(mound)


func _place_mound(delta: float) -> void:
	var at := enemy.global_position
	var size := (enemy.data.body_radius + 0.5) * _mound_scale
	var wobble := 0.0 if _to == Vector3.INF else sin(Time.get_ticks_msec() * 0.025) * 0.12
	mound.global_position = Vector3(at.x, Ground.height_at(at) - 0.02, at.z)
	mound.scale = Vector3(size * (1.0 + wobble), size * (0.55 - wobble), size * (1.0 - wobble * 0.5))
	if delta > 0.0:
		mound.rotate_y(delta * 3.0)


# --- Reacciones -------------------------------------------------------------------

func on_hit() -> void:
	if state == State.CHASE or state == State.IDLE:
		_set_state(State.STAGGER)


func stun(duration: float) -> bool:
	if state == State.BURROWED:
		return false
	if state == State.ACTIVE and attack.get("kind", Kind.STRIKE) in [Kind.LEAP, Kind.CHARGE, Kind.BURROW]:
		return false
	_stun_time = maxf(duration, _stun_time - state_time if state == State.STUNNED else 0.0)
	_set_state(State.STUNNED)
	return true


func is_exposed() -> bool:
	return state == State.RECOVER or state == State.STUNNED


func accepts_knockback() -> bool:
	if state == State.BURROWED:
		return false
	if (state == State.WINDUP or state == State.ACTIVE) and attack.get("telegraph", false):
		return false
	return state != State.ACTIVE or attack.get("kind") != Kind.CHARGE


func on_death() -> void:
	_circle.visible = false
	_line.visible = false
	_exit.visible = false
	mound.visible = false
	set_physics_process(false)


func _set_state(new_state: State) -> void:
	if (state == State.WINDUP and new_state != State.ACTIVE) or (state == State.SINKING and new_state != State.BURROWED):
		# Interrumpido (aturdido): fuera los avisos.
		_circle.visible = false
		_line.visible = false
		_exit.visible = false
		enemy.set_collision_mask_value(PLAYER_LAYER, true)
	if new_state == State.STUNNED or new_state == State.STAGGER:
		_circle.visible = false
		_line.visible = false
	state = new_state
	state_time = 0.0
	if new_state != State.ACTIVE:
		active_progress = 0.0
	state_changed.emit(state)


# --- Avisos en el suelo -----------------------------------------------------------

func _show_circle(at: Vector3, radius: float) -> void:
	_circle.global_position = Ground.on(at, 0.05)
	_circle.scale = Vector3(radius, 1, radius)
	_circle.set_instance_shader_parameter(&"fill", 0.02)
	_circle.visible = true


func _update_line(progress: float) -> void:
	var length := float(attack["length"])
	# v1.0: la línea mide lo que golpea la carga (body_radius + radius del centro, menos el
	# cuerpo del héroe): el escarabajo la dibujaba de 2,2 m y golpeaba a 3,9 m de ancho.
	var width := _strip_width() * lerpf(1.5, 1.0, progress)
	_line.global_transform = Transform3D(Basis.looking_at(-_aim, Vector3.UP) * Basis.from_scale(Vector3(width, 1.0, length)), _from + _aim * length * 0.5 + Vector3(0, 0.04, 0))


## Ancho de la franja del ataque en curso (lo que golpea).
func _strip_width() -> float:
	var hit_width := 2.0 * (enemy.data.body_radius + float(attack["radius"])) - 0.6
	return maxf(float(attack["radius"]) * 2.0, hit_width)


func _distance_to(player: Player) -> float:
	return TargetFinder.flat_distance(enemy.global_position, player.global_position)


static func _flat(vector: Vector3) -> Vector3:
	return Vector3(vector.x, 0.0, vector.z)
