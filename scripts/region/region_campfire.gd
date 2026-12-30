class_name RegionCampfire
extends Node3D
## Fogata de viaje de la región 1 (docs/REGION1.md). Una por subzona. Fría (llama
## violeta) hasta que el héroe pasa cerca la primera vez: entonces se enciende sola
## (`discover`) y queda como punto de descanso y de viaje rápido. Interactuar la usa
## (main.gd abre el panel: descansar o viajar a otra fogata descubierta).
## `altar`: la de la aldea es el altar de portales (piedras con runas, también lleva a
## la Plaza).

## v0.83.0: tres lenguas de fuego animadas (campfire_flame.gdshader): [núcleo, punta].
const COLD_FLAME := [Color(0.78, 0.7, 1.0, 0.85), Color(0.45, 0.32, 0.75, 0.7)]
const WARM_FLAME := [Color(1.15, 0.9, 0.35, 1.0), Color(0.98, 0.34, 0.06, 1.0)]
## Lenguas: [posición, escala, desfase]. La grande detrás, dos menores a los lados.
const TONGUES := [
	[Vector3(0.0, 0.95, 0.0), Vector3(0.78, 1.6, 0.78), 0.0],
	[Vector3(0.24, 0.72, 0.14), Vector3(0.5, 1.1, 0.5), 2.1],
	[Vector3(-0.22, 0.7, -0.12), Vector3(0.48, 1.0, 0.48), 4.0],
	[Vector3(0.02, 0.62, 0.26), Vector3(0.42, 0.85, 0.42), 5.3],
]
const LIGHT_ENERGY := 0.65
## v1.0.1: bajo techo es el foco de la sala: alcanza y alumbra más (fuera compite con el sol).
const INDOOR_ENERGY := 2.6
const INDOOR_RANGE := 7.5
const LIGHT_COLOR := Color(1.0, 0.62, 0.32)
static var _flame_shader: Shader
static var _tongue_mesh: CylinderMesh
const STONE := Color(0.6, 0.6, 0.66)
const WOOD := Color(0.44, 0.33, 0.26)
const RUNE := Color(0.55, 1.0, 0.75)

## Dentro de una cueva o del templo (lo pone InteriorBuilder antes de añadirla).
var indoors := false
var id: StringName
var altar := false
var lit := false
var interactable: Interactable
var marker: MinimapMarker
var _flames: Array[MeshInstance3D] = []
var _flame_materials: Array[ShaderMaterial] = []
var _time := 0.0
var _light: OmniLight3D
var _embers: CPUParticles3D
var _runes: Array[MeshInstance3D] = []


func setup(waypoint_id: StringName, is_altar: bool = false) -> void:
	id = waypoint_id
	altar = is_altar


func _ready() -> void:
	_build()
	interactable = Interactable.new()
	interactable.name = "Interact"
	interactable.prompt = "Fogata: %s" % RegionOne.waypoint_name(id)
	interactable.kind = Interactable.Kind.GENERIC
	interactable.radius = 2.6
	interactable.glint = true
	interactable.glint_radius = 1.3
	interactable.enabled = false
	add_child(interactable)
	marker = MinimapMarker.new()
	marker.kind = MinimapMarker.Kind.WAYPOINT
	marker.pin_to_edge = false
	add_child(marker)


## Se enciende al descubrirla (sin animar: partida que se retoma).
func light(animated: bool = true) -> void:
	if lit:
		return
	lit = true
	interactable.enabled = true
	interactable.prompt = ("Altar de portales" if altar else "Fogata") + ": descansar o viajar"
	_embers.emitting = true
	_light.visible = true
	if not animated:
		_set_warmth(1.0)
		_light.light_energy = _energy()
		for rune in _runes:
			rune.visible = true
		return
	var tween := create_tween().set_parallel(true)
	tween.tween_method(_set_warmth, 0.0, 1.0, 0.7)
	tween.tween_property(_light, "light_energy", _energy(), 0.8)
	for rune in _runes:
		rune.visible = true
	CombatFX.burst(global_position + Vector3(0, 1.0, 0), Color(1.6, 1.3, 0.6), 22, 4.0, 0.12, 0.8, 0.0, 180.0)
	CombatFX.shockwave(global_position, Color(1.0, 0.7, 0.35, 0.9), 3.5, 0.5)


func _build() -> void:
	# v1.0: piedras, troncos y columnas en una sola malla (antes 11–15 piezas sueltas, cada
	# una con su contorno y su sombra: unas 33–45 llamadas de dibujo por fogata).
	var parts := MergedParts.new(0.25)
	parts.piece_outline = true
	var rocks := 8
	for i in rocks:
		var angle := TAU * i / rocks
		# v0.75.0: blob_lite (piedras pequeñas vistas desde arriba): deja sitio a los vecinos.
		parts.add_part(PropFactory.boulder(i % 2), Vector3(cos(angle) * 0.95, 0.12, sin(angle) * 0.95), Vector3(0.28, 0.2, 0.26), STONE.darkened(0.05 * (i % 3)), true, Vector3(0, angle, 0))
	for i in 3:
		var angle := TAU * i / 3.0 + 0.4
		parts.add_part(PropFactory.trunk(), Vector3(cos(angle) * 0.25, 0.25, sin(angle) * 0.25), Vector3(0.12, 0.9, 0.12), WOOD, true, Vector3(sin(angle) * 0.9, angle, -cos(angle) * 0.9))
	if altar:
		# Altar de portales: cuatro piedras altas con una runa cada una.
		for i in 4:
			# v1.0.1: a los lados de la vista (la cámara mira desde +X+Z): una tapaba el fuego.
			var angle := TAU * i / 4.0
			var at := Vector3(cos(angle), 0, sin(angle)) * 1.9
			parts.add_part(PropFactory.prism_column(i % 3), at + Vector3(0, 0.9, 0), Vector3(0.32, 1.8, 0.32), STONE.lightened(0.1), true, Vector3(0, angle, 0))
			var rune := MeshInstance3D.new()
			var quad := BoxMesh.new()
			quad.size = Vector3(0.18, 0.32, 0.04)
			rune.mesh = quad
			rune.material_override = ToonMaterials.unshaded(Color(RUNE.r * 1.4, RUNE.g * 1.4, RUNE.b * 1.4), false, true)
			rune.position = at * 0.86 + Vector3(0, 1.25, 0)
			rune.rotation.y = -angle + PI * 0.5
			rune.visible = false
			rune.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(rune)
			_runes.append(rune)
	for part in parts.build(self):
		part.name = "Stones"
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if _flame_shader == null:
		_flame_shader = load("res://shaders/campfire_flame.gdshader")
		_tongue_mesh = CylinderMesh.new()
		_tongue_mesh.top_radius = 0.0
		_tongue_mesh.bottom_radius = 0.5
		_tongue_mesh.height = 1.0
		_tongue_mesh.radial_segments = 7
		_tongue_mesh.rings = 3
		_tongue_mesh.cap_bottom = false
		_tongue_mesh.cap_top = false
	for tongue: Array in TONGUES:
		var material := ShaderMaterial.new()
		material.shader = _flame_shader
		material.set_shader_parameter(&"phase", tongue[2])
		material.render_priority = _flames.size()
		var flame := MeshInstance3D.new()
		flame.name = "Flame"
		flame.mesh = _tongue_mesh
		flame.material_override = material
		flame.position = tongue[0]
		flame.scale = tongue[1]
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(flame)
		_flames.append(flame)
		_flame_materials.append(material)
	_set_warmth(0.0)
	_light = OmniLight3D.new()
	# v0.83.0: más pequeña y menos intensa (antes 5 m y 1,1: una mancha amarilla ancha en
	# el suelo) y anaranjada; parpadea con el fuego.
	_light.light_color = LIGHT_COLOR
	_light.light_energy = 0.0
	_light.omni_range = INDOOR_RANGE if indoors else 3.4
	_light.position = Vector3(0, 1.4, 0)
	# v1.0.1: apagada del todo hasta encenderla. Con energía 0 no alumbraba, pero contaba
	# igual entre las luces que cada píxel cercano repasa.
	_light.visible = false
	add_child(_light)
	_embers = CPUParticles3D.new()
	_embers.amount = 12
	_embers.lifetime = 1.6
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE * 0.17
	_embers.mesh = mesh
	_embers.material_override = ToonMaterials.soft_particle(true)
	_embers.color = Color(1.6, 1.1, 0.5)
	_embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_embers.emission_sphere_radius = 0.35
	_embers.position = Vector3(0, 0.9, 0)
	_embers.gravity = Vector3(0, 0.9, 0)
	_embers.initial_velocity_min = 0.2
	_embers.initial_velocity_max = 0.5
	_embers.emitting = false
	_embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_embers)


## 0 = llama fría (violeta, más baja); 1 = encendida.
func _set_warmth(amount: float) -> void:
	for i in _flame_materials.size():
		var material := _flame_materials[i]
		material.set_shader_parameter(&"core", (COLD_FLAME[0] as Color).lerp(WARM_FLAME[0], amount))
		material.set_shader_parameter(&"tip", (COLD_FLAME[1] as Color).lerp(WARM_FLAME[1], amount))
		material.set_shader_parameter(&"energy", lerpf(0.75, 1.0, amount))
		_flames[i].scale = (TONGUES[i][1] as Vector3) * lerpf(0.7, 1.0, amount)


func _energy() -> float:
	return INDOOR_ENERGY if indoors else LIGHT_ENERGY


func _process(delta: float) -> void:
	if not lit or _light == null:
		return
	_time += delta
	# Parpadeo: dos ondas que no se repiten a la par.
	_light.light_energy = _energy() * (0.86 + 0.09 * sin(_time * 11.0) + 0.05 * sin(_time * 23.0 + 1.3))
