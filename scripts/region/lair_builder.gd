class_name LairBuilder
extends InteriorBuilder
## La Hondonada del Draco (v0.82.0): la guarida de Sylvaryn, el Draco de Musgo, jefe
## semanal del Bosque (WeeklyBoss). Un círculo de tierra cerrado por raíces gigantes que
## se arquean hacia dentro, con un nido de musgo en el centro y un mural lumenari al
## noroeste. El musgo del suelo está gris mientras la Marea gris tiene al Draco; al
## calmarlo se enciende de verde (`set_calm`).
##
## La entrada está al sureste (cerca de la cámara). No hay fogata: es una sala de jefe.

const EARTH := [Color(0.42, 0.38, 0.3), Color(0.48, 0.44, 0.35), Color(0.36, 0.34, 0.27), Color(0.2, 0.2, 0.18), Color(0.55, 0.5, 0.4), Color(0.6, 0.55, 0.44), Color(0.45, 0.41, 0.33)]
const ROOT_WOOD := Color(0.44, 0.34, 0.27)
const ROOT_DARK := Color(0.32, 0.25, 0.22)
const MOSS_GREY := Color(0.46, 0.5, 0.46)
const MOSS_LIVE := Color(0.42, 0.95, 0.45)
const MURAL_STONE := Color(0.62, 0.62, 0.6)
const MURAL_CARVE := Color(0.82, 0.8, 0.72)

## Se examina (eco lumenari, opcional).
var mural: Interactable
## Parches de musgo del suelo (un material: se encienden juntos).
var _moss_material: ShaderMaterial
var _moss_light: OmniLight3D
var calm := false


func build() -> void:
	# Sala pequeña (v1.0): una sombra por pieza y no por celda (MeshBatcher.shadow_whole).
	_batch.shadow_whole = true
	half_size = RegionOne.LAIR_HALF
	_place = RegionOne.LAIR
	_floor = 0
	floor_colors.assign(EARTH)
	moss_color = Color(0.36, 0.46, 0.26)
	wall_color = ROOT_DARK
	shaped = true
	_begin(82)
	_build_exit(RegionOne.LAIR_ENTRY, "Salir al bosque", Color(0.55, 1.0, 0.6), PI * 0.25, &"exit_cave")
	_build_mural()
	_build_roots()
	_build_nest()
	_build_moss()
	_shape_outline()
	_batch.commit(self)
	_add_light(Vector3(6, 3.5, 6), Color(0.85, 0.95, 0.75), 0.8, 13.0)
	_add_light(RegionOne.LAIR_MURAL + Vector3(2.0, 2.6, 2.0), Color(1.0, 0.85, 0.6), 0.6, 7.0)
	_moss_light = _add_light(RegionOne.LAIR_NEST + Vector3(0, 3.0, 0), MOSS_GREY, 0.5, 14.0)
	var spores := _make_particles(int(22 * decor_density), 7.0, Color(0.75, 1.2, 0.7), 0.045)
	spores.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	spores.emission_sphere_radius = RegionOne.LAIR_RADIUS - 2.0
	spores.position = Vector3(0, 1.8, 0)
	spores.gravity = Vector3(0, 0.05, 0)
	add_child(spores)


func arrival_point() -> Vector3:
	return RegionOne.LAIR_ENTRY + Vector3(-2.4, 0, -2.4)


func boss_point(boss_id: StringName) -> Vector3:
	return RegionOne.LAIR_NEST if WeeklyBoss.is_dragon(boss_id) else Vector3.INF


## Planta redonda: un círculo con el borde ondulado (lo cierra `_shape_outline`).
func outline_distance(point: Vector2) -> float:
	return point.length() - RegionOne.LAIR_RADIUS + _wobble(point)


## El musgo se enciende (Sylvaryn calmado) o vuelve al gris (la Marea).
func set_calm(on: bool, animated: bool = true) -> void:
	calm = on
	var color := MOSS_LIVE if on else MOSS_GREY
	var energy := 1.4 if on else 0.15
	if not animated:
		_moss_material.set_shader_parameter(&"emission_energy", energy)
		_moss_material.set_shader_parameter(&"emission", color)
		_moss_light.light_color = color
		return
	var tween := create_tween().set_parallel(true)
	tween.tween_method(func(value: float) -> void: _moss_material.set_shader_parameter(&"emission_energy", value), 0.15 if on else 1.4, energy, 2.4)
	tween.tween_method(func(value: Color) -> void:
		_moss_material.set_shader_parameter(&"emission", value)
		_moss_light.light_color = value, MOSS_GREY if on else MOSS_LIVE, color, 2.4)
	if on:
		for k in 6:
			var angle := TAU * k / 6.0
			CombatFX.burst(Vector3(cos(angle), 0.4, sin(angle)) * 8.0, Color(0.8, 1.7, 0.7), 10, 2.0, 0.12, 1.0, 1.5, 120.0)


# --- Piezas -----------------------------------------------------------------------------------

## Raíces gigantes: salen del borde y se arquean hacia el centro (más altas lejos de la
## cámara; las cercanas, bajas para no tapar al héroe).
func _build_roots() -> void:
	var count := 11
	for i in count:
		var angle := TAU * (i + 0.5) / count + 0.15
		var out := Vector3(cos(angle), 0, sin(angle))
		var far := (out.x + out.z) < 0.3
		# Sin raíces sobre la entrada ni delante del mural.
		var base := out * (RegionOne.LAIR_RADIUS + 1.2)
		if Vector2(base.x - RegionOne.LAIR_ENTRY.x, base.z - RegionOne.LAIR_ENTRY.z).length() < 6.0:
			continue
		var rise := _rng.randf_range(4.5, 6.0) if far else _rng.randf_range(1.0, 1.6)
		var reach := _rng.randf_range(4.0, 5.5) if far else 2.0
		var steps := 4 if far else 2
		var yaw := atan2(out.x, out.z)
		var arc := func(t: float) -> Vector3: return base - out * reach * t + Vector3(0, sin(t * PI * 0.75) * rise, 0)
		for k in steps:
			var p0: Vector3 = arc.call(float(k) / steps)
			var p1: Vector3 = arc.call(float(k + 1) / steps)
			var along := p1 - p0
			var inward := Vector2(along.x, along.z).length()
			var thick := lerpf(0.85, 0.5, float(k) / steps) if far else 0.6
			# El tronco (alto 1, centrado) se inclina hacia dentro: −X local tras el giro.
			_put(PropFactory.trunk(), (p0 + p1) * 0.5, Vector3(thick, along.length() * 1.2, thick), _vary(ROOT_WOOD, 0.04), yaw, true, Vector3(-atan2(inward, along.y), 0, 0))
		# Raíces finas que cuelgan de las altas.
		if far:
			for k in 2:
				var hang := base - out * reach * (0.55 + k * 0.25) + Vector3(_rng.randf_range(-0.6, 0.6), 0, _rng.randf_range(-0.6, 0.6))
				var length := _rng.randf_range(1.2, 2.2)
				_put(PropFactory.trunk(), hang + Vector3(0, rise * 0.8 - length * 0.5, 0), Vector3(0.08, length, 0.08), ROOT_DARK, 0.0, false)


## El nido: un anillo bajo de raíces y musgo donde duerme el Draco, con escamas sueltas.
func _build_nest() -> void:
	var nest := RegionOne.LAIR_NEST
	for k in 9:
		var angle := TAU * k / 9.0
		var at := nest + Vector3(cos(angle), 0, sin(angle)) * 4.6
		_put(PropFactory.trunk(), at + Vector3(0, 0.25, 0), Vector3(0.38, 1.9, 0.38), _vary(ROOT_WOOD, 0.05), angle, false, Vector3(PI * 0.5, 0, 0))
	for k in 5:
		var angle := TAU * k / 5.0 + 0.4
		var at := nest + Vector3(cos(angle), 0, sin(angle)) * _rng.randf_range(1.5, 3.6)
		_put(PropFactory.cone(4), at + Vector3(0, 0.04, 0), Vector3(0.3, 0.06, 0.4), Color(0.5, 0.82, 0.48), angle, false, Vector3(PI * 0.5, 0, 0))
	for k in 6:
		var at := Vector3(_rng.randf_range(-12, 12), 0, _rng.randf_range(-12, 12))
		if at.length() > 12.0 or at.distance_to(RegionOne.LAIR_ENTRY) < 4.0:
			continue
		_put(PropFactory.blob_lite(k % 4, 0.24), at + Vector3(0, 0.15, 0), Vector3(0.6, 0.35, 0.5), _vary(Color(0.5, 0.48, 0.46), 0.05), k * 1.1, false)


## Parches de musgo que brillan (un solo material compartido).
func _build_moss() -> void:
	_moss_material = ToonMaterials.toon(Color(0.34, 0.4, 0.33), 0.2, false, MOSS_GREY, 0.15).duplicate() as ShaderMaterial
	var pieces: Array = []
	for k in 16:
		var angle := TAU * k / 16.0 + _rng.randf_range(-0.15, 0.15)
		var radius := _rng.randf_range(6.0, RegionOne.LAIR_RADIUS - 1.6)
		var at := Vector3(cos(angle), 0, sin(angle)) * radius
		if at.distance_to(RegionOne.LAIR_ENTRY) < 3.5 or at.distance_to(RegionOne.LAIR_MURAL) < 2.5:
			continue
		var size := _rng.randf_range(0.6, 1.1)
		pieces.append([PropFactory.blob_lite(k % 4, 0.3), Transform3D(Basis.from_euler(Vector3(0, angle, 0)) * Basis.from_scale(Vector3(size, 0.06, size * 0.8)), at + Vector3(0, 0.03, 0))])
	var moss := MeshInstance3D.new()
	moss.name = "Moss"
	moss.mesh = PropFactory.merge(pieces)
	moss.material_override = _moss_material
	moss.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(moss)


## Mural lumenari: una losa con un Draco enroscado alrededor de un cristal y seis marcas
## (uno por región). Se examina.
func _build_mural() -> void:
	var at := RegionOne.LAIR_MURAL
	var facing := atan2(-at.x, -at.z)
	var turn := Basis(Vector3.UP, facing)
	var local := func(offset: Vector3) -> Vector3: return at + turn * offset
	_put(PropFactory.box(), local.call(Vector3(0, 1.6, -0.2)), Vector3(3.6, 3.2, 0.5), _vary(MURAL_STONE, 0.02), facing)
	_put(PropFactory.box(), local.call(Vector3(0, 3.3, -0.2)), Vector3(4.0, 0.3, 0.7), _vary(MURAL_STONE.darkened(0.1), 0.02), facing)
	_put(PropFactory.box(), local.call(Vector3(0, 0.1, 0.1)), Vector3(4.0, 0.2, 1.2), _vary(MURAL_STONE.darkened(0.15), 0.02), facing, false)
	# Relieve: el cristal en medio y el Draco a su alrededor (anillo de piezas).
	_put(PropFactory.crystal(), local.call(Vector3(0, 1.7, 0.1)), Vector3(0.32, 0.6, 0.12), Color(0.5, 1.0, 0.62), facing, false)
	for k in 10:
		var angle := PI * 0.15 + TAU * 0.85 * k / 9.0
		var spot := Vector3(cos(angle) * 0.95, 1.7 + sin(angle) * 0.95, 0.08)
		_put(PropFactory.box(), local.call(spot), Vector3(0.36 - k * 0.02, 0.2, 0.1), MURAL_CARVE, facing, false, Vector3(0, 0, angle + PI * 0.5))
	_put(PropFactory.cone(4), local.call(Vector3(0.95 * cos(PI * 0.15), 1.7 + 0.95 * sin(PI * 0.15) + 0.2, 0.08)), Vector3(0.22, 0.32, 0.1), MURAL_CARVE, facing, false)
	for k in 6:
		_put(PropFactory.blob_lite(k % 4, 0.1), local.call(Vector3(-1.25 + k * 0.5, 0.45, 0.05)), Vector3(0.14, 0.14, 0.06), MURAL_CARVE.darkened(0.15) if k > 0 else MOSS_LIVE, facing, false)
	_box_collider(at + turn * Vector3(0, 0, -0.2), Vector3(3.8, 3.4, 0.7))
	obstacles.append({"position": at, "radius": 1.6})
	mural = Interactable.new()
	mural.name = "Mural"
	mural.prompt = "Examinar el mural"
	mural.radius = 2.8
	mural.glint = true
	mural.glint_radius = 1.0
	mural.position = at + turn * Vector3(0, 0, 1.4)
	add_child(mural)
