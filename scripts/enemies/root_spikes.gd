class_name RootSpikes
extends Node3D
## Raíces que brotan del suelo (ataque del Espectro de raíz): unos pinchos de madera
## que salen, aguantan un instante y se hunden. Sólo visual (el daño lo hace BeastAI).
## Malla y material compartidos.

static var _mesh: CylinderMesh


static func spawn(from: Node, at: Vector3, radius: float, color: Color) -> void:
	var scene := from.get_tree().current_scene
	if scene == null:
		return
	_ensure_mesh()
	var spikes := RootSpikes.new()
	scene.add_child(spikes)
	spikes.global_position = Vector3(at.x, 0.0, at.z)
	var material := ToonMaterials.toon(color.darkened(0.15), 0.3, true)
	for i in 7:
		var spike := MeshInstance3D.new()
		spike.mesh = _mesh
		spike.material_override = material
		spike.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var angle := TAU * i / 7.0 + randf() * 0.4
		var distance := 0.0 if i == 0 else radius * randf_range(0.35, 0.8)
		spike.position = Vector3(cos(angle) * distance, -0.7, sin(angle) * distance)
		spike.rotation = Vector3(randf_range(-0.35, 0.35), randf() * TAU, randf_range(-0.35, 0.35))
		spike.scale = Vector3.ONE * randf_range(0.8, 1.25)
		spikes.add_child(spike)
		var tween := spike.create_tween()
		tween.tween_property(spike, "position:y", 0.45, 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_interval(0.45)
		tween.tween_property(spike, "position:y", -0.9, 0.3).set_ease(Tween.EASE_IN)
	spikes.get_tree().create_timer(1.0, false).timeout.connect(spikes.queue_free)


## Aviso de las raíces (v1.0): durante la mecha, tres puntas asoman poco a poco por la
## tierra, tiemblan y sueltan polvo; al terminar se esconden y brotan las de verdad
## (spawn). Así se ve qué está a punto de salir y no sólo un círculo más.
static func warn(from: Node, at: Vector3, radius: float, color: Color, fuse: float) -> void:
	var scene := from.get_tree().current_scene
	if scene == null:
		return
	_ensure_mesh()
	var tips := Node3D.new()
	tips.name = "RootWarn"
	scene.add_child(tips)
	tips.global_position = Vector3(at.x, 0.0, at.z)
	# Algo más claras que las de verdad: sobre la tierra oscura del claro se leen mejor.
	var material := ToonMaterials.toon(color.lightened(0.2), 0.3, true)
	for i in 3:
		var tip := MeshInstance3D.new()
		tip.mesh = _mesh
		tip.material_override = material
		tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var angle := TAU * i / 3.0 + randf() * 0.8
		var distance := radius * randf_range(0.25, 0.55)
		tip.position = Vector3(cos(angle) * distance, -0.7, sin(angle) * distance)
		tip.rotation = Vector3(randf_range(-0.3, 0.3), randf() * TAU, randf_range(-0.3, 0.3))
		tip.scale = Vector3(1.5, 1.3, 1.5) * randf_range(0.9, 1.1)
		tips.add_child(tip)
		var rise := tip.create_tween()
		rise.tween_property(tip, "position:y", -0.3, fuse * 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		# Temblor: pequeños giros de un lado a otro.
		var shake := tip.create_tween().set_loops(maxi(1, int(fuse / 0.08)))
		shake.tween_property(tip, "rotation:z", tip.rotation.z + 0.12, 0.04)
		shake.tween_property(tip, "rotation:z", tip.rotation.z - 0.12, 0.04)
	CombatFX.burst(Vector3(at.x, 0.15, at.z), Color(0.55, 0.45, 0.32), 6, 1.6, 0.12, 0.45, -5.0, 60.0)
	from.get_tree().create_timer(fuse * 0.55, false).timeout.connect(func() -> void:
		if is_instance_valid(tips):
			CombatFX.burst(Vector3(at.x, 0.15, at.z), Color(0.55, 0.45, 0.32), 6, 2.0, 0.12, 0.45, -5.0, 60.0))
	from.get_tree().create_timer(fuse, false).timeout.connect(tips.queue_free)


static func _ensure_mesh() -> void:
	if _mesh != null:
		return
	_mesh = CylinderMesh.new()
	_mesh.top_radius = 0.0
	_mesh.bottom_radius = 0.16
	_mesh.height = 1.2
	_mesh.radial_segments = 6
	_mesh.rings = 1
