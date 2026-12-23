class_name StatusFX
extends RefCounted
## Efectos de los estados de las sendas (EnemyStatus). Lo que se ve sobre el enemigo: la
## corona de hielo de un congelado. Los demás estados se leen en los puntos de color bajo
## su barra de vida (EnemyBarsOverlay) y en sus números de daño.

const ICE := Color(0.62, 0.9, 1.0)

static var _shell_mesh: ArrayMesh


## Corona de cristales de hielo alrededor del enemigo mientras está congelado: una sola
## malla (seis cristales unidos) y un material compartido, una llamada de dibujo por enemigo.
static func freeze(enemy: Enemy, time: float) -> void:
	if not is_instance_valid(enemy) or not enemy.is_inside_tree():
		return
	var old := enemy.get_node_or_null(^"FrostShell")
	if old:
		old.queue_free()
		old.name = "FrostShellOld"
	var shell := MeshInstance3D.new()
	shell.name = "FrostShell"
	shell.mesh = _shell()
	shell.material_override = ToonMaterials.toon(ICE, 0.5, false, ICE, 0.7, 0.7)
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var radius := maxf(enemy.get_radius(), 0.45)
	var full := Vector3(radius, maxf(enemy.get_bar_height() * 0.5, 0.6), radius)
	shell.scale = Vector3(full.x, 0.05, full.z)
	enemy.add_child(shell)
	var center := enemy.global_position + Vector3(0, enemy.get_bar_height() * 0.5, 0)
	CombatFX.impact_ring(center, Color(ICE, 0.8), radius * 2.6, 0.2)
	var tween := shell.create_tween()
	tween.tween_property(shell, "scale", full, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(maxf(0.05, time - 0.3))
	tween.tween_callback(func() -> void:
		if is_instance_valid(enemy) and enemy.is_inside_tree():
			CombatFX.burst(enemy.global_position + Vector3(0, enemy.get_bar_height() * 0.5, 0), ICE * 1.3, 10, 4.0, 0.12, 0.4, -9.0, 150.0))
	tween.tween_property(shell, "scale", Vector3(full.x * 1.2, 0.02, full.z * 1.2), 0.14).set_ease(Tween.EASE_IN)
	tween.tween_callback(shell.queue_free)


## Seis cristales (pirámides de cuatro caras) en corro, inclinados hacia fuera. Radio y
## alto 1: se escala al tamaño de cada enemigo.
static func _shell() -> ArrayMesh:
	if _shell_mesh:
		return _shell_mesh
	var shard := CylinderMesh.new()
	shard.top_radius = 0.0
	shard.bottom_radius = 0.3
	shard.height = 1.0
	shard.radial_segments = 4
	shard.rings = 1
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var angle := TAU * i / 6.0
		var height := 0.75 if i % 2 == 0 else 1.15
		var basis := Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, deg_to_rad(16.0))
		basis = basis.scaled_local(Vector3(1.0, height, 1.0))
		var at := Vector3(sin(angle), 0.0, cos(angle)) * 1.05 + Vector3(0, height * 0.5, 0)
		tool.append_from(shard, 0, Transform3D(basis, at))
	_shell_mesh = tool.commit()
	return _shell_mesh
