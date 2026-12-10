class_name GroundFissureFX
extends Node3D
## Grietas en el suelo (Golpe sísmico): varias grietas en zigzag que avanzan en
## cono desde el golpe, con una línea de tinta y un núcleo incandescente. Al
## pasar el frente brotan picos de roca, saltan piedras y queda polvo flotando.
## Todo en una sola malla que se redibuja mientras crece y se desvanece.
## Con `linger` (variante «Tierra quebrada») las grietas y los picos se quedan ese
## tiempo latiendo: cada pulse() (un golpe de daño de LingeringField) aviva el
## brillo y hace parpadear y botar los picos.

## Segundos que tarda el frente en llegar al final del cono.
const GROW := 0.24
## El núcleo brilla hasta aquí; la tinta, hasta LIFE.
const GLOW_END := 0.7
const LIFE := 1.5
const STEP := 0.45
const ROCK := Color(0.52, 0.46, 0.42)
const DUST := Color(0.78, 0.68, 0.55)
const INK := Color(0.17, 0.1, 0.1)

static var _material: StandardMaterial3D

var color := Color(1.0, 0.62, 0.28)
var length: float = 6.0
## Segundos que las grietas siguen activas tras abrirse (0 = se apagan solas).
var linger: float = 0.0

## Cada grieta: {points: PackedVector3Array, dist: PackedFloat32Array, width: float, start: float}
var _cracks: Array[Dictionary] = []
## Sitios donde brota algo cuando llega el frente: [distancia, posición local, ¿pico?].
var _events: Array = []
var _age := 0.0
var _pulse := 0.0
var _spikes: Array[MeshInstance3D] = []
var _mesh := ImmediateMesh.new()
var _rng := RandomNumberGenerator.new()


## Lanza las grietas en la escena actual desde `origin` hacia `direction`.
static func spawn(origin: Vector3, direction: Vector3, range_: float, degrees: float, color_: Color, linger_: float = 0.0) -> GroundFissureFX:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.current_scene == null:
		return null
	var fx := GroundFissureFX.new()
	fx.name = "GroundFissure"
	fx.color = color_
	fx.length = range_
	fx.linger = maxf(linger_, 0.0)
	tree.current_scene.add_child(fx)
	fx.global_position = Vector3(origin.x, origin.y + 0.04, origin.z)
	fx.rotation.y = atan2(direction.x, direction.z)
	fx._build(deg_to_rad(degrees))
	return fx


## Material compartido (también para el precalentamiento de shaders).
static func material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_material.vertex_color_use_as_albedo = true
		_material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return _material


func _build(spread: float) -> void:
	_rng.randomize()
	var mesh_node := MeshInstance3D.new()
	mesh_node.mesh = _mesh
	mesh_node.material_override = material()
	mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh_node)
	var count := 5
	for k in count:
		var angle := lerpf(-spread * 0.5, spread * 0.5, (k + 0.5) / count) + _rng.randf_range(-0.08, 0.08)
		var reach := length * _rng.randf_range(0.78, 1.0)
		var crack := _crack(Vector3.ZERO, angle, reach, 0.3, 0.0)
		_cracks.append(crack)
		# Una rama corta desde la mitad.
		var points: PackedVector3Array = crack["points"]
		var fork := points.size() / 2
		if fork > 0:
			var side := -1.0 if _rng.randf() < 0.5 else 1.0
			_cracks.append(_crack(points[fork], angle + side * _rng.randf_range(0.4, 0.7), reach * 0.3, 0.17, crack["dist"][fork]))
		# Picos de roca al final de cada grieta y a media distancia en las impares.
		_events.append([reach * 0.92, points[points.size() - 1], true])
		if k % 2 == 1:
			_events.append([reach * 0.5, points[fork], true])
	# Piedras que saltan a lo largo del cono.
	var d := 1.0
	while d < length:
		var at := Vector3(sin(_rng.randf_range(-spread, spread) * 0.4), 0, cos(0.0)) * d
		_events.append([d, at, false])
		d += 2.2
	_events.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	# Golpe en el origen: anillo y polvo.
	CombatFX.shockwave(global_position, Color(color, 0.9), 1.8, 0.28)
	CombatFX.burst(global_position + Vector3(0, 0.1, 0), DUST, 12, 3.0, 0.2, 0.6, -8.0, 80.0)
	_draw(0.0)


## Grieta en zigzag desde `from` con rumbo `angle` (local, 0 = adelante).
func _crack(from: Vector3, angle: float, reach: float, width: float, start: float) -> Dictionary:
	var forward := Vector3(sin(angle), 0, cos(angle))
	var side := Vector3(forward.z, 0, -forward.x)
	var points := PackedVector3Array([from])
	var dist := PackedFloat32Array([start])
	var travelled := 0.0
	while travelled < reach:
		travelled = minf(travelled + STEP * _rng.randf_range(0.7, 1.2), reach)
		var wobble := _rng.randf_range(-0.22, 0.22) * (1.0 if travelled < reach else 0.0)
		points.append(from + forward * travelled + side * wobble)
		dist.append(start + travelled)
	return {"points": points, "dist": dist, "width": width}


## Un latido de las grietas activas: más brillo, picos que parpadean y botan.
func pulse() -> void:
	_pulse = 1.0
	var flash := ToonMaterials.flash(Color(color, 0.8))
	for spike in _spikes:
		if not is_instance_valid(spike):
			continue
		spike.material_overlay = flash
		var tween := spike.create_tween()
		tween.tween_property(spike, "scale", Vector3(1.18, 1.25, 1.18), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(spike, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_callback(func() -> void: spike.material_overlay = null).set_delay(0.1)
	# Un poco de polvo y piedras en un pico al azar (un solo emisor por latido).
	var alive := _spikes.filter(func(spike: MeshInstance3D) -> bool: return is_instance_valid(spike))
	if not alive.is_empty():
		var at: Vector3 = (alive[_rng.randi() % alive.size()] as MeshInstance3D).global_position
		CombatFX.burst(Vector3(at.x, global_position.y + 0.15, at.z), ROCK, 6, 3.5, 0.16, 0.45, -16.0, 50.0)


## Edad efectiva para apagarse: mientras dura `linger` el reloj se detiene tras abrirse.
func _fade_age() -> float:
	if _age <= GROW:
		return _age
	return maxf(GROW, _age - linger)


func _process(delta: float) -> void:
	_age += delta
	_pulse = maxf(_pulse - delta * 3.5, 0.0)
	if _fade_age() >= LIFE:
		queue_free()
		return
	var front := length * clampf(_age / GROW, 0.0, 1.0)
	while not _events.is_empty() and _events[0][0] <= front:
		var event: Array = _events.pop_front()
		_pop(event[1], event[2])
	_draw(front)


## Lo que brota cuando llega el frente: un pico de roca o piedras sueltas.
func _pop(local: Vector3, spike: bool) -> void:
	# Un solo emisor por sitio (en móvil cada emisor cuenta): piedras, o polvo con el pico.
	var at := to_global(local)
	if spike:
		CombatFX.burst(at + Vector3(0, 0.2, 0), DUST, 6, 0.9, 0.32, 1.0, 0.6, 70.0)
		_spike(local)
	else:
		CombatFX.burst(at + Vector3(0, 0.1, 0), ROCK, 6, 4.5, 0.2, 0.55, -18.0, 35.0)


func _spike(local: Vector3) -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = _rng.randf_range(0.2, 0.3)
	cone.height = _rng.randf_range(0.8, 1.15)
	cone.radial_segments = 5
	cone.rings = 1
	var spike := MeshInstance3D.new()
	spike.mesh = cone
	spike.material_override = ToonMaterials.toon(ROCK, 0.3, true)
	add_child(spike)
	_spikes.append(spike)
	var height := cone.height
	spike.position = local + Vector3(0, -height * 0.5, 0)
	spike.rotation = Vector3(_rng.randf_range(0.15, 0.35), _rng.randf_range(0, TAU), _rng.randf_range(-0.2, 0.2))
	var tween := spike.create_tween()
	tween.tween_property(spike, "position:y", height * 0.38, 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.35 + linger)
	tween.tween_property(spike, "position:y", -height * 0.6, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(spike.queue_free)


func _draw(front: float) -> void:
	_mesh.clear_surfaces()
	var age := _fade_age()
	var ink_alpha := 1.0 - clampf((age - GLOW_END) / (LIFE - GLOW_END), 0.0, 1.0)
	var glow := 1.0 - clampf((age - GROW) / (GLOW_END - GROW), 0.0, 1.0)
	if linger > 0.0 and _age > GROW and _age < GROW + linger:
		# Grietas activas: brasa de fondo que se aviva en cada latido.
		glow = 0.75 + 0.25 * _pulse + 0.08 * sin(_age * 10.0)
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var wrote := false
	for crack in _cracks:
		# Tinta ancha debajo y núcleo brillante encima (un poco más alto).
		wrote = _strip(crack, front, 1.0, Color(INK, ink_alpha), 0.0) or wrote
		if glow > 0.0:
			wrote = _strip(crack, front, 0.45, Color(color, glow), 0.01) or wrote
			wrote = _strip(crack, front, 0.15, Color(1.0, 0.92, 0.6, glow), 0.02) or wrote
	if wrote:
		_mesh.surface_end()
	else:
		# Sin triángulos no se puede cerrar la superficie: un triángulo vacío.
		for i in 3:
			_mesh.surface_add_vertex(Vector3.ZERO)
		_mesh.surface_end()


func _strip(crack: Dictionary, front: float, width_scale: float, tint: Color, lift: float) -> bool:
	var points: PackedVector3Array = crack["points"]
	var dist: PackedFloat32Array = crack["dist"]
	var total: float = dist[dist.size() - 1]
	var wrote := false
	for i in points.size() - 1:
		if dist[i] >= front:
			break
		var a := points[i]
		var b := points[i + 1]
		var t := 1.0
		if dist[i + 1] > front:
			t = (front - dist[i]) / maxf(dist[i + 1] - dist[i], 0.001)
			b = a.lerp(b, t)
		var along := b - a
		if along.length_squared() < 0.0001:
			continue
		var normal := Vector3(along.z, 0, -along.x).normalized()
		# Más ancha cerca del golpe y en punta al final.
		var wa: float = crack["width"] * width_scale * (1.0 - 0.75 * (dist[i] - dist[0]) / maxf(total - dist[0], 0.01))
		var wb: float = crack["width"] * width_scale * (1.0 - 0.75 * (dist[i] + (dist[i + 1] - dist[i]) * t - dist[0]) / maxf(total - dist[0], 0.01))
		if i == points.size() - 2 or dist[i + 1] > front:
			wb *= 0.15
		var up := Vector3(0, lift, 0)
		var quad := [a + normal * wa + up, a - normal * wa + up, b + normal * wb + up, b - normal * wb + up]
		for index: int in [0, 1, 2, 2, 1, 3]:
			_mesh.surface_set_color(tint)
			_mesh.surface_add_vertex(quad[index])
		wrote = true
	return wrote
