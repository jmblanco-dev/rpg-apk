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
	if _mesh == null:
		_mesh = CylinderMesh.new()
		_mesh.top_radius = 0.0
		_mesh.bottom_radius = 0.16
		_mesh.height = 1.2
		_mesh.radial_segments = 6
		_mesh.rings = 1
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
