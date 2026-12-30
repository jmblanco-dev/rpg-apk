class_name Ladder
extends Node3D
## Escala vertical (v1.0.2): el otro acceso a un llano elevado. La escalinata se sube andando
## y por ella suben también los enemigos; la escala se sube con el botón de acción y ningún
## enemigo la usa: quien te perseguía te pierde (EnemyBrain.find_player). Un golpe mientras
## trepas te devuelve al pie, así que no sirve para huir de una pelea ya empezada.
##
## `rope`: escala de cuerda de un atajo. Nace recogida arriba y sólo se puede soltar desde
## ahí; una vez suelta, se queda (el que la monta guarda `dropped` y escucha `was_dropped`).
##
## El nodo va en el borde del llano, al nivel del suelo de abajo, con −Z hacia dentro.
## La crea TerraceBuilder a partir de `Terrace.add_ladder`.

signal was_dropped
signal climbed(up: bool)

const GROUP := &"ladders"
const CLIMB_SPEED := 3.2
const WALK_SPEED := 4.5
const WOOD := Color(0.5, 0.35, 0.23)
const WOOD_DARK := Color(0.38, 0.26, 0.18)
const ROPE := Color(0.72, 0.6, 0.38)
## Lo que el pie de la escala se separa de la pared, y lo que hay del borde a donde se
## espera abajo y a donde se queda uno arriba.
const FOOT_REACH := 0.8
const TOP_REACH := 0.9

var height := 1.3
var rope := false
var dropped := true:
	set(value):
		dropped = value
		_refresh()
## Lo que la pared de colisión sobresale del borde (el pie espera más allá).
var skirt := 0.0
## Lo que el pie se separa del borde: contra un muro, poco; sobre un talud de tierra, lo que
## el talud sale (lo calcula TerraceBuilder).
var lean := 0.38
var foot: LadderEnd
var top: LadderEnd
var climbing := false

var _rungs: Node3D
var _coil: Node3D
var _fell := false
var _foot_y := 0.0

static var _box: BoxMesh
static var _roll: CylinderMesh


static func make(rise: float, is_rope: bool = false, wall_skirt: float = 0.0, foot_lean: float = 0.38) -> Ladder:
	var ladder := Ladder.new()
	ladder.height = rise
	ladder.rope = is_rope
	ladder.skirt = wall_skirt
	ladder.lean = foot_lean
	ladder.dropped = not is_rope
	return ladder


func _ready() -> void:
	add_to_group(GROUP)
	_build_model()
	foot = _end("Foot", "Subir por la escala", foot_point())
	top = _end("Top", "Bajar por la escala", top_point())
	foot.interacted.connect(func(player: Player) -> void: climb(player, true))
	top.interacted.connect(func(player: Player) -> void: _from_top(player))
	_refresh()
	_settle.call_deferred()


## El pie puede caer sobre un rellano más alto que el suelo del que nace la loma (la escala
## del molinero sale del rellano del molino): se espera a que estén todas las alturas.
func _settle() -> void:
	if not is_inside_tree():
		return
	var reach := maxf(skirt, lean) + FOOT_REACH
	_foot_y = maxf(0.0, Ground.height_at(to_global(Vector3(0, 0, reach))) - global_position.y)
	foot.position.y = _foot_y


## Dónde se espera abajo y dónde se queda uno arriba (locales).
func foot_point() -> Vector3:
	return Vector3(0, _foot_y, maxf(skirt, lean) + FOOT_REACH)


func top_point() -> Vector3:
	return Vector3(0, height, -TOP_REACH)


func _end(node_name: String, prompt: String, at: Vector3) -> LadderEnd:
	var end := LadderEnd.new()
	end.name = node_name
	end.prompt = prompt
	end.radius = 1.3
	end.glint = true
	end.glint_radius = 0.6
	end.position = at
	add_child(end)
	return end


func _refresh() -> void:
	if foot == null:
		return
	foot.enabled = dropped
	top.prompt = "Bajar por la escala" if dropped else "Soltar la escala de cuerda"
	_rungs.visible = dropped
	if _coil:
		_coil.visible = not dropped


func _from_top(player: Player) -> void:
	if not dropped:
		dropped = true
		Sfx.play(Sfx.LEAVES)
		CombatFX.burst(global_position + Vector3(0, height * 0.5, 0), ROPE, 10, 2.0, 0.06, 0.5, -6.0, 120.0)
		was_dropped.emit()
		return
	climb(player, false)


## Sube o baja. Durante la subida el héroe no manda y sigue recibiendo golpes: uno lo tira.
func climb(player: Player, up: bool) -> void:
	if climbing or player == null or player.health.is_dead or player.scripted or not dropped:
		return
	climbing = true
	_fell = false
	var low := to_global(foot_point())
	var base := to_global(Vector3(0, _foot_y, lean * (1.0 - _foot_y / height) + 0.2))
	var lip := to_global(Vector3(0, height, 0.1))
	var high := to_global(top_point())
	var path: Array[Vector3] = [player.global_position, low, base, lip, high]
	if not up:
		path = [player.global_position, high, lip, base, low]
	var inward := -global_transform.basis.z
	player.scripted = true
	player.set_phasing(&"ladder", true)
	var on_hit := func(_amount: int, _from: Vector3) -> void: _fell = true
	player.health.damaged.connect(on_hit)
	for i in range(1, path.size()):
		var vertical := absf(path[i].y - path[i - 1].y) > 0.3
		var speed := CLIMB_SPEED if vertical else WALK_SPEED
		while is_instance_valid(player) and not player.health.is_dead and not _fell and player.global_position.distance_to(path[i]) > 0.02:
			if not get_tree().paused:
				player.global_position = player.global_position.move_toward(path[i], speed * get_process_delta_time())
				player.velocity = Vector3.ZERO
				if vertical:
					player.facing = Vector3(inward.x, 0, inward.z).normalized()
			await get_tree().process_frame
		if _fell or not is_instance_valid(player) or player.health.is_dead:
			break
	if is_instance_valid(player):
		player.health.damaged.disconnect(on_hit)
		if _fell and not player.health.is_dead:
			# Al suelo de donde esté más cerca: abajo, salvo que ya pisara el llano.
			var down := player.global_position.y < height * 0.85 + global_position.y
			player.global_position = low if down else high
			CombatFX.floating_text(player.global_position + Vector3(0, 1.9, 0), "¡Te tiran de la escala!", Color(1.0, 0.7, 0.4))
			CombatFX.burst(player.global_position + Vector3(0, 0.2, 0), Color(0.7, 0.62, 0.5), 8, 2.0, 0.08, 0.5, -3.0, 160.0)
		player.velocity = Vector3.ZERO
		player.scripted = false
		player.set_phasing(&"ladder", false)
		if not _fell and not player.health.is_dead:
			climbed.emit(up)
	climbing = false


func _build_model() -> void:
	if _box == null:
		_box = BoxMesh.new()
		_roll = CylinderMesh.new()
		_roll.top_radius = 0.5
		_roll.bottom_radius = 0.5
		_roll.height = 1.0
		_roll.radial_segments = 8
		_roll.rings = 1
	_rungs = Node3D.new()
	_rungs.name = "Rungs"
	add_child(_rungs)
	var parts := MergedParts.new(0.3)
	# Inclinada contra el talud: el pie a `lean` del borde, la cabeza pasa 0,45 m del llano.
	var tall := height + 0.45
	var top_z := -lean * 0.45 / height
	var tilt := atan2(lean - top_z, tall)
	var length := Vector2(lean - top_z, tall).length() + 0.1
	var rail := ROPE if rope else WOOD
	var thick := 0.07 if rope else 0.11
	for side: float in [-1.0, 1.0]:
		parts.add_part(_box, Vector3(side * 0.36, tall * 0.5 + 0.06, (lean + top_z) * 0.5 + 0.07), Vector3(thick, length, thick), rail, true, Vector3(-tilt, 0, 0))
	var count := maxi(3, roundi(height / 0.34))
	for i in count:
		var t := (i + 0.6) / count
		var y := height * t
		parts.add_part(_box, Vector3(0, y + 0.06, lean * (1.0 - y / height) + 0.07), Vector3(0.72, 0.075, 0.1), WOOD_DARK if rope else WOOD.lightened(0.12), true, Vector3(-tilt, 0, 0))
	for mesh in parts.build(_rungs):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if rope:
		# Recogida arriba, a la vista: un rollo de cuerda con dos estacas.
		_coil = Node3D.new()
		_coil.name = "Coil"
		add_child(_coil)
		var coil := MergedParts.new(0.3)
		coil.add_part(_roll, Vector3(0, height + 0.2, -0.25), Vector3(0.62, 0.34, 0.62), ROPE, true, Vector3(0, 0, PI * 0.5))
		for side: float in [-1.0, 1.0]:
			coil.add_part(_box, Vector3(side * 0.42, height + 0.25, -0.1), Vector3(0.1, 0.55, 0.1), WOOD_DARK, true)
		for mesh in coil.build(_coil):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif height > 0.1:
		# Dos estacas arriba, donde se agarra uno al llegar.
		var posts := MergedParts.new(0.3)
		for side: float in [-1.0, 1.0]:
			posts.add_part(_box, Vector3(side * 0.36, height + 0.3, -0.05), Vector3(0.12, 0.6, 0.12), WOOD_DARK, true)
		for mesh in posts.build(self):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Extremo de una escala: sólo se ofrece a quien está en su nivel (el de abajo no se
## enseña al que pasea por arriba junto al borde, ni al revés).
class LadderEnd extends Interactable:
	func can_interact(player: Player) -> bool:
		return super.can_interact(player) and absf(player.global_position.y - global_position.y) < 0.7
