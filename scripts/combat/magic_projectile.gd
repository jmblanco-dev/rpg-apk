class_name MagicProjectile
extends Node3D
## Proyectil mágico sin física: avanza en línea recta y busca enemigos por
## distancia (barato en móvil). Se detiene contra el decorado sólido
## (WorldQuery): esconderse tras una roca protege. Dos modos según ProjectileData:
##   - normal: al tocar a un enemigo (o al llegar al final) explota en área;
##   - `pierce`: atraviesa y daña cada `tick_interval` a todo lo que toca.
## El daño lo calcula siempre PlayerCombat.deal_damage (una sola fórmula).

const HEIGHT := WorldQuery.SHOT_HEIGHT

## Ha terminado (explotó, chocó o llegó al final): dónde y hacia dónde iba.
signal ended(at: Vector3, heading: Vector3)

var spec: ProjectileData
var direction: Vector3 = Vector3.FORWARD
var damage_multiplier: float = 1.0
var knockback: float = 3.0
var kind: CharacterStats.DamageKind = CharacterStats.DamageKind.MAGIC
## Lo lanzó una habilidad (Esfera de Éter): sus golpes cuentan como de habilidad.
var from_skill := false
## Chispas de estela mientras vuela (EtherOrbFX las quita: lleva su propia estela).
var trail_sparks := true

var _combat: PlayerCombat
var _traveled: float = 0.0
var _tick_left: float = 0.0
var _trail: float = 0.0
var _core: MeshInstance3D
var _shell: MeshInstance3D
var _done: bool = false
## Primer frame: comprueba también el tramo desde el lanzador (por si nace dentro de una roca).
var _launcher_position: Variant = null
## Enemigos ya atravesados (ProjectileData.hit_once).
var _pierced: Array[Enemy] = []
## Estela en cinta (v0.67.0); se crea en el primer paso (EtherOrbFX puede quitarla antes).
var _ribbon: RibbonTrail
var _ribbon_checked := false

static var _core_mesh: SphereMesh
static var _materials: Dictionary = {}


## Crea el proyectil y lo añade a la escena actual. null si no hay escena.
## `check_launcher`: si el disparo nace detrás de un muro respecto al jugador, se frena
## allí. Los fragmentos que nacen en mitad del mundo no lo necesitan.
static func launch(combat: PlayerCombat, data: ProjectileData, origin: Vector3, aim: Vector3, multiplier: float, push: float, damage_kind: CharacterStats.DamageKind, check_launcher: bool = true) -> MagicProjectile:
	var scene := combat.get_tree().current_scene
	if scene == null or data == null:
		return null
	var projectile := MagicProjectile.new()
	projectile._combat = combat
	projectile.spec = data
	projectile.direction = Vector3(aim.x, 0, aim.z).normalized()
	projectile.damage_multiplier = multiplier
	projectile.knockback = push
	projectile.kind = damage_kind
	scene.add_child(projectile)
	projectile.global_position = Ground.on(origin, HEIGHT)
	if check_launcher:
		var launcher := combat.get_player().global_position
		projectile._launcher_position = Ground.on(launcher, HEIGHT)
	return projectile


func _ready() -> void:
	if _core_mesh == null:
		_core_mesh = SphereMesh.new()
		_core_mesh.radius = 1.0
		_core_mesh.height = 2.0
		_core_mesh.radial_segments = 14
		_core_mesh.rings = 7
	_core = _make_sphere(Color(1, 1, 1), spec.size * 0.4)
	_shell = _make_sphere(spec.color, spec.size)
	_shell.transparency = 0.15
	if spec.elongated:
		# Flecha o cuchillo: un trazo estirado en la dirección del vuelo.
		_core.scale = Vector3(spec.size * 0.22, spec.size * 0.22, spec.size * 2.4)
		_shell.scale = Vector3(spec.size * 0.5, spec.size * 0.5, spec.size * 2.8)
		look_at(global_position + direction, Vector3.UP)
	if spec.arrow_model:
		_core.visible = false
		# El halo queda como una estela fina detrás de la flecha (el material es aditivo:
		# bajar la opacidad apenas se nota, así que se encoge).
		_shell.scale = Vector3(spec.size * 0.18, spec.size * 0.18, spec.size * 2.6)
		_shell.position = Vector3(0, 0, spec.size * 2.2)
		_shell.transparency = 0.45
		MagicProjectile.add_arrow(self, spec.size / 0.2)


## Flecha low-poly orientada a -Z (look_at): astil de madera, punta de metal y dos plumas.
## Mallas y materiales compartidos entre todas las flechas (móvil).
static var _arrow_parts: Array = []


static func add_arrow(parent: Node3D, length: float) -> void:
	if _arrow_parts.is_empty():
		var shaft := CylinderMesh.new()
		shaft.top_radius = 0.028
		shaft.bottom_radius = 0.028
		shaft.height = 0.9
		shaft.radial_segments = 5
		shaft.rings = 1
		var tip := CylinderMesh.new()
		tip.top_radius = 0.0
		tip.bottom_radius = 0.06
		tip.height = 0.16
		tip.radial_segments = 5
		tip.rings = 1
		var feather := BoxMesh.new()
		feather.size = Vector3(0.012, 0.11, 0.2)
		_arrow_parts = [
			[shaft, ToonMaterials.toon(Color(0.55, 0.38, 0.22)), Vector3(0, 0, 0.05), Vector3(-PI * 0.5, 0, 0)],
			[tip, ToonMaterials.toon(Color(0.82, 0.85, 0.9), 0.6), Vector3(0, 0, -0.48), Vector3(-PI * 0.5, 0, 0)],
			[feather, ToonMaterials.toon(Color(0.96, 0.95, 0.9)), Vector3(0, 0, 0.42), Vector3.ZERO],
			[feather, ToonMaterials.toon(Color(0.96, 0.95, 0.9)), Vector3(0, 0, 0.42), Vector3(0, 0, PI * 0.5)],
		]
	for part: Array in _arrow_parts:
		var mesh := MeshInstance3D.new()
		mesh.mesh = part[0]
		mesh.material_override = part[1]
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.position = (part[2] as Vector3) * length
		mesh.rotation = part[3]
		mesh.scale = Vector3.ONE * length
		parent.add_child(mesh)


## Atenúa el halo aditivo (0 = como siempre, 1 = invisible): para vestir el
## proyectil con otro cuerpo (EtherOrbFX) sin que el halo lo blanquee.
func dim_glow(amount: float) -> void:
	if _shell:
		_shell.transparency = lerpf(0.15, 1.0, amount)


func _make_sphere(color: Color, radius: float) -> MeshInstance3D:
	var key := color.to_html()
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.albedo_color = Color(color.r * 1.5, color.g * 1.5, color.b * 1.5)
		_materials[key] = material
	var mesh := MeshInstance3D.new()
	mesh.mesh = _core_mesh
	mesh.material_override = _materials[key]
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.scale = Vector3.ONE * radius
	add_child(mesh)
	return mesh


func _physics_process(delta: float) -> void:
	if _done:
		return
	if not is_instance_valid(_combat):
		queue_free()
		return
	var step := spec.speed * delta
	if _launcher_position != null:
		var at_spawn: Variant = WorldQuery.hit_point(self, _launcher_position, global_position)
		_launcher_position = null
		if at_spawn != null:
			global_position = at_spawn
			if spec.pierce:
				_fade()
			else:
				_explode()
			return
	var blocked: Variant = WorldQuery.hit_point(self, global_position, global_position + direction * (step + spec.size))
	if blocked != null:
		global_position = (blocked as Vector3) - direction * spec.size
		if spec.pierce:
			_fade()
		else:
			_explode()
		return
	global_position += direction * step
	_traveled += step
	_animate(delta)
	# v1.0.2: al salir de su nivel (el borde de un llano, o contra él) se deshace: no se
	# pelea de un nivel a otro.
	if absf(Ground.height_at(global_position) + HEIGHT - global_position.y) > Ground.LEVEL_GAP:
		_fade()
		return
	if spec.pierce:
		_tick_left -= delta
		# Las de un solo golpe por enemigo (flechas) miran en cada fotograma, no cada
		# `tick_interval`: con el intervalo por defecto (0,3 s) el remate del arco, a 30 m/s,
		# sólo miraba cada 9 m y atravesaba al enemigo sin tocarlo (v1.0).
		if spec.hit_once or _tick_left <= 0.0:
			_tick_left = spec.tick_interval
			for enemy in _combat.enemies_in_radius(_ground(), spec.hit_radius):
				if spec.hit_once:
					if enemy in _pierced:
						continue
					_pierced.append(enemy)
				if _combat.deal_damage(enemy, damage_multiplier, knockback, _ground() - direction, kind, from_skill) > 0:
					_stun(enemy)
		if _traveled >= spec.max_distance:
			_fade()
		return
	if not _combat.enemies_in_radius(_ground(), spec.hit_radius).is_empty() or _traveled >= spec.max_distance:
		_explode()


func _stun(enemy: Enemy) -> void:
	if not is_instance_valid(enemy) or not enemy.is_alive():
		return
	if spec.stun_time > 0.0:
		var time := spec.stun_time * _combat.get_player().stats.get_value(Stat.IMPACT)
		if spec.stun_text != "":
			enemy.stun(time, spec.stun_text)
		else:
			enemy.stun(time)
	# v1.0: estados de las sendas y congelación de verdad.
	_combat.afflict(enemy, spec.status, spec.status_stacks, spec.freeze_time)


func _ground() -> Vector3:
	return Ground.on(global_position, 0.0)


func _start_ribbon() -> void:
	_ribbon_checked = true
	if not trail_sparks:
		return
	if spec.arrow_model or spec.elongated:
		# Flechas y cuchillos: una estela de viento fina y larga.
		_ribbon = RibbonTrail.follow(self, Color(0.95, 0.95, 0.85), spec.size * 0.7, 0.14, 0.3)
	else:
		_ribbon = RibbonTrail.follow(self, spec.color, spec.size * 1.7, 0.2, 0.55)


func _exit_tree() -> void:
	if _ribbon and is_instance_valid(_ribbon):
		_ribbon.release()


func _animate(delta: float) -> void:
	if not _ribbon_checked:
		_start_ribbon()
	if not spec.elongated:
		var pulse := 1.0 + 0.12 * sin(_traveled * 6.0)
		_shell.scale = Vector3.ONE * spec.size * pulse
	_trail -= delta
	if trail_sparks and _trail <= 0.0:
		_trail = 0.05 if spec.pierce else 0.035
		CombatFX.burst(global_position, spec.color * 1.3, 2, 0.6, spec.size * 0.45, 0.3, 0.0, 180.0)


func _explode() -> void:
	_done = true
	var center := _ground()
	var radius := maxf(spec.explosion_radius, spec.hit_radius)
	for enemy in _combat.enemies_in_radius(center, radius):
		# La explosión no atraviesa el obstáculo contra el que choca.
		if WorldQuery.has_line_of_sight(self, center - direction * 0.3, enemy.global_position):
			if _combat.deal_damage(enemy, damage_multiplier, knockback, center - direction, kind, from_skill) > 0:
				_stun(enemy)
	CombatFX.burst(global_position, spec.color * 1.6, 12, 4.5, 0.12, 0.35, 0.0, 180.0)
	CombatFX.shockwave(center, Color(spec.color, 0.85), radius, 0.25)
	# v0.67.0: destello en el punto del choque y motas que caen.
	CombatFX.impact_flash(global_position, clampf(spec.size * 3.0, 0.6, 1.3))
	if not spec.elongated:
		CombatFX.burst(global_position, spec.color.lightened(0.4) * 1.3, 8, 2.0, 0.08, 0.55, -3.0, 180.0)
	if spec.field_duration > 0.0:
		LingeringField.spawn(_combat, center, spec.field_radius, spec.field_duration, spec.field_interval, spec.field_multiplier, spec.color)
	ended.emit(center, direction)
	queue_free()


func _fade() -> void:
	_done = true
	ended.emit(_ground(), direction)
	CombatFX.burst(global_position, spec.color * 1.4, 16, 3.0, 0.14, 0.45, 0.0, 180.0)
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector3.ONE * 0.05, 0.2).set_ease(Tween.EASE_IN)
	tween.tween_callback(queue_free)
