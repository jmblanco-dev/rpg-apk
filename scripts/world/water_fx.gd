class_name WaterFX
extends RefCounted
## Agua compartida de todo el juego (v0.63.0): un solo material para río, canal,
## estanque y cascada, y lo que lo anima desde fuera.
##
## - **Obstáculos**: piedras y postes metidos en el agua. El río dibuja a su alrededor
##   un anillo de espuma y una estela río abajo. Cada tramo de río recibe sólo los suyos
##   (`obs_from`, `obs_count` por instancia), así el sombreador recorre pocos.
## - **Ondas**: círculos que se abren donde algo toca el agua (`ripple`). El héroe las hace
##   al pisar un vado; enemigos u objetos pueden llamar a lo mismo. Hay sitio para
##   RIPPLES a la vez: la más vieja se reemplaza.
## - **Calidad**: con la calidad gráfica Baja el agua quita brillos, espuma de obstáculos y
##   ondas (`apply_quality`), y se queda con color y corriente.

const SHADER := preload("res://shaders/water.gdshader")
const FOAM := preload("res://assets/shaders/water_foam.png")
const MAX_OBSTACLES := 40
const RIPPLES := 6
## Cuánto dura una onda (s); coincide con el sombreador.
const RIPPLE_LIFE := 1.4

static var _material: ShaderMaterial
static var _ripples: PackedVector4Array = PackedVector4Array()
static var _next := 0
static var _clock := 0.0


## El material del agua (el mismo para todos).
static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		_material.set_shader_parameter(&"foam_tex", FOAM)
		_ripples.resize(RIPPLES)
		for i in RIPPLES:
			_ripples[i] = Vector4(0, 0, -100.0, 0)
		_material.set_shader_parameter(&"ripples", _ripples)
		_material.set_shader_parameter(&"obstacles", PackedVector4Array([Vector4.ZERO]))
		apply_quality()
	return _material


## Lee la calidad gráfica de los Ajustes.
static func apply_quality() -> void:
	if _material == null:
		return
	GameSettings.ensure_loaded()
	_material.set_shader_parameter(&"detail", 0.0 if is_low() else 1.0)


static func is_low() -> bool:
	return GameSettings.quality == GameSettings.Quality.LOW


## Obstáculos del agua: [x, z, radio] cada uno. Devuelve, para cada tramo de río de
## `segments` ([desde, hasta] en xz), [desde, cuántos] dentro de la lista ordenada.
static func set_obstacles(obstacles: Array, segments: Array) -> Array:
	var groups: Array = []
	for i in segments.size():
		groups.append([])
	for obstacle: Vector3 in obstacles:
		var point := Vector2(obstacle.x, obstacle.y)
		var best := -1
		var best_distance := INF
		for i in segments.size():
			var near := Geometry2D.get_closest_point_to_segment(point, segments[i][0], segments[i][1])
			var d := point.distance_to(near)
			if d < best_distance:
				best_distance = d
				best = i
		if best >= 0:
			groups[best].append(obstacle)
	var packed := PackedVector4Array()
	var ranges: Array = []
	for group: Array in groups:
		var start := packed.size()
		for obstacle: Vector3 in group:
			if packed.size() < MAX_OBSTACLES:
				packed.append(Vector4(obstacle.x, obstacle.y, obstacle.z, 0.0))
		ranges.append([start, packed.size() - start])
	if packed.is_empty():
		packed.append(Vector4.ZERO)
	material().set_shader_parameter(&"obstacles", packed)
	return ranges


## Una onda en el agua en `at` (xz del mundo). `strength` 0–1.
static func ripple(at: Vector3, strength: float = 1.0) -> void:
	if _material == null or is_low():
		return
	_ripples[_next] = Vector4(at.x, at.z, _clock, clampf(strength, 0.0, 1.0))
	_next = (_next + 1) % RIPPLES
	_material.set_shader_parameter(&"ripples", _ripples)


## Avanza el reloj de las ondas (lo llama quien tenga agua, una vez por fotograma).
static func tick(delta: float) -> void:
	if _material == null:
		return
	_clock += delta
	# Se reinicia sin saltos cuando no queda ninguna viva (los números no crecen sin fin).
	if _clock > 600.0:
		var alive := false
		for r in _ripples:
			if _clock - r.z < RIPPLE_LIFE:
				alive = true
		if not alive:
			_clock = 0.0
			for i in RIPPLES:
				_ripples[i] = Vector4(0, 0, -100.0, 0)
			_material.set_shader_parameter(&"ripples", _ripples)
	_material.set_shader_parameter(&"clock", _clock)


## Las ondas vivas (para los tests).
static func live_ripples() -> int:
	var count := 0
	for r in _ripples:
		if _clock - r.z < RIPPLE_LIFE:
			count += 1
	return count
