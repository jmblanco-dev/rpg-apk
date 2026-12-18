class_name RegionCampfire
extends Node3D
## Fogata de viaje de la región 1 (docs/REGION1.md). Una por subzona. Fría (llama
## violeta) hasta que el héroe pasa cerca la primera vez: entonces se enciende sola
## (`discover`) y queda como punto de descanso y de viaje rápido. Interactuar la usa
## (main.gd abre el panel: descansar o viajar a otra fogata descubierta).
## `altar`: la de la aldea es el altar de portales (piedras con runas, también lleva a
## la Plaza).

const COLD_FLAME := Color(0.6, 0.52, 0.78, 0.8)
const WARM_FLAME := Color(1.6, 1.05, 0.45, 0.9)
const STONE := Color(0.6, 0.6, 0.66)
const WOOD := Color(0.44, 0.33, 0.26)
const RUNE := Color(0.55, 1.0, 0.75)

var id: StringName
var altar := false
var lit := false
var interactable: Interactable
var marker: MinimapMarker
var _flame: MeshInstance3D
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
	var material := _flame.material_override as StandardMaterial3D
	if not animated:
		material.albedo_color = WARM_FLAME
		_flame.scale = Vector3(0.5, 1.3, 0.5)
		_light.light_energy = 1.1
		for rune in _runes:
			rune.visible = true
		return
	var tween := create_tween().set_parallel(true)
	tween.tween_property(material, "albedo_color", WARM_FLAME, 0.6)
	tween.tween_property(_flame, "scale", Vector3(0.5, 1.3, 0.5), 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_light, "light_energy", 1.1, 0.8)
	for rune in _runes:
		rune.visible = true
	CombatFX.burst(global_position + Vector3(0, 1.0, 0), Color(1.6, 1.3, 0.6), 22, 4.0, 0.12, 0.8, 0.0, 180.0)
	CombatFX.shockwave(global_position, Color(1.0, 0.7, 0.35, 0.9), 3.5, 0.5)


func _build() -> void:
	var rocks := 8
	for i in rocks:
		var angle := TAU * i / rocks
		# v0.75.0: blob_lite (piedras pequeñas vistas desde arriba): deja sitio a los vecinos.
		_part(PropFactory.blob_lite(i % 4, 0.2), Vector3(cos(angle) * 0.95, 0.12, sin(angle) * 0.95), Vector3(0.28, 0.2, 0.26), STONE.darkened(0.05 * (i % 3)), angle)
	for i in 3:
		var angle := TAU * i / 3.0 + 0.4
		var log_ := _part(PropFactory.trunk(), Vector3(cos(angle) * 0.25, 0.25, sin(angle) * 0.25), Vector3(0.12, 0.9, 0.12), WOOD, angle)
		log_.rotation = Vector3(sin(angle) * 0.9, angle, -cos(angle) * 0.9)
	if altar:
		# Altar de portales: cuatro piedras altas con una runa cada una.
		for i in 4:
			var angle := TAU * i / 4.0 + PI * 0.25
			var at := Vector3(cos(angle), 0, sin(angle)) * 1.9
			_part(PropFactory.prism_column(i % 3), at + Vector3(0, 0.9, 0), Vector3(0.32, 1.8, 0.32), STONE.lightened(0.1), angle)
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
	_flame = MeshInstance3D.new()
	_flame.name = "Flame"
	_flame.mesh = PropFactory.cone(8)
	_flame.material_override = ToonMaterials.unshaded(COLD_FLAME, true, true).duplicate()
	_flame.scale = Vector3(0.4, 0.8, 0.4)
	_flame.position = Vector3(0, 0.55, 0)
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_flame)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.72, 0.38)
	_light.light_energy = 0.0
	_light.omni_range = 5.0
	_light.position = Vector3(0, 1.4, 0)
	add_child(_light)
	_embers = CPUParticles3D.new()
	_embers.amount = 12
	_embers.lifetime = 1.6
	var mesh := SphereMesh.new()
	mesh.radius = 0.05
	mesh.height = 0.1
	mesh.radial_segments = 4
	mesh.rings = 2
	_embers.mesh = mesh
	_embers.material_override = ToonMaterials.unshaded(Color(1.6, 1.1, 0.5), true, true)
	_embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_embers.emission_sphere_radius = 0.35
	_embers.position = Vector3(0, 0.9, 0)
	_embers.gravity = Vector3(0, 0.9, 0)
	_embers.initial_velocity_min = 0.2
	_embers.initial_velocity_max = 0.5
	_embers.emitting = false
	_embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_embers)


func _part(mesh: Mesh, at: Vector3, scale_: Vector3, color: Color, yaw: float = 0.0) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = ToonMaterials.toon(color, 0.25, true)
	instance.position = at
	instance.scale = scale_
	instance.rotation.y = yaw
	add_child(instance)
	return instance
