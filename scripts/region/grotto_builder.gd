class_name GrottoBuilder
extends InteriorBuilder
## La gruta tras la cascada por dentro (v1.0, RegionOne.GROTTO). Antes era un hueco de
## 9 × 5 m en el exterior, abierto por detrás hasta el río; ahora se entra cruzando la
## cortina de agua y se carga como la cueva o la Hondonada.
##
## Una sala redonda de roca húmeda y azulada: una poza en el centro donde caen gotas del
## techo, cristales que brillan en las paredes del fondo, dos haces de luz que entran por
## las grietas y, al noroeste, el altar de Ondra (la llama del guardián del agua) con una
## inscripción que se examina. Dentro esperan el cofre del canal y una esquirla.
##
## La salida está al sureste (cerca de la cámara): por ella entra la luz de la cascada.
## No hay enemigos ni fogata.

const STONE_FLOOR := [Color(0.3, 0.33, 0.38), Color(0.36, 0.4, 0.45), Color(0.24, 0.27, 0.32), Color(0.14, 0.16, 0.2), Color(0.42, 0.45, 0.48), Color(0.48, 0.5, 0.53), Color(0.33, 0.36, 0.4)]
const WALL := Color(0.38, 0.41, 0.5)
const WET_STONE := Color(0.28, 0.31, 0.38)
const CRYSTAL := Color(0.45, 0.85, 1.0)
const SHRINE_STONE := Color(0.62, 0.68, 0.72)
const CARVE := Color(0.72, 0.9, 0.98)
const WATER_TINT := Color(0.42, 0.74, 0.98, 0.85)
## Cada cuánto cae una gota en la poza (s, al azar entre los dos).
const DRIP_EVERY := Vector2(0.7, 1.6)

## Se examina (la voz de Ondra contada por Lumo, opcional).
var inscription: Interactable
var _pool: MeshInstance3D
var _drip_wait := 1.0


func build() -> void:
	# Sala pequeña: una sombra por pieza y no por celda (MeshBatcher.shadow_whole).
	_batch.shadow_whole = true
	half_size = RegionOne.GROTTO_HALF
	_place = RegionOne.GROTTO
	_floor = 0
	floor_colors.assign(STONE_FLOOR)
	moss_color = Color(0.26, 0.46, 0.4)
	wall_color = WALL
	shaped = true
	_begin(91)
	_build_exit(RegionOne.GROTTO_ENTRY, "Salir a la cascada", Color(0.6, 0.88, 1.0), PI * 0.25, &"exit_cave")
	_build_falls_light()
	_build_pool()
	_build_shrine()
	_build_stalagmites()
	_build_floor_detail()
	_shape_outline()
	_batch.commit(self)
	_build_crystals()
	_build_light_shafts()
	_add_light(Vector3(0, 3.6, 0), Color(0.6, 0.78, 1.0), 0.75, 13.0)
	_add_light(RegionOne.GROTTO_SHRINE + Vector3(1.2, 2.4, 1.2), Color(0.55, 0.95, 1.0), 0.7, 7.5)
	_add_light(RegionOne.GROTTO_ENTRY + Vector3(-1.0, 2.2, -1.0), Color(0.85, 0.95, 1.0), 0.8, 8.0)
	var motes := _make_particles(int(18 * decor_density), 6.0, Color(0.7, 1.1, 1.4), 0.04)
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	motes.emission_sphere_radius = RegionOne.GROTTO_RADIUS - 2.5
	motes.position = Vector3(0, 1.6, 0)
	motes.gravity = Vector3(0, 0.04, 0)
	add_child(motes)


func arrival_point() -> Vector3:
	return RegionOne.GROTTO_ENTRY + Vector3(-2.2, 0, -2.2)


## Planta redonda con el borde ondulado (lo cierra `_shape_outline`).
func outline_distance(point: Vector2) -> float:
	return point.length() - RegionOne.GROTTO_RADIUS + _wobble(point)


func _process(delta: float) -> void:
	WaterFX.tick(delta)
	# Gotas del techo que caen en la poza: abren un anillo en el agua.
	_drip_wait -= delta
	if _drip_wait <= 0.0:
		_drip_wait = _rng.randf_range(DRIP_EVERY.x, DRIP_EVERY.y)
		var angle := _rng.randf() * TAU
		var spot := RegionOne.GROTTO_POOL + Vector3(cos(angle), 0, sin(angle)) * _rng.randf_range(0.0, RegionOne.GROTTO_POOL_RADIUS - 0.6)
		WaterFX.ripple(spot, 0.55)


# --- Piezas -----------------------------------------------------------------------------------

## La luz de la cascada en la salida: bruma y el suelo mojado que brilla (la luz la pone
## `build`). Sin lámina de agua: del lado de la cámara se veía como un bloque.
func _build_falls_light() -> void:
	var out := Vector3(1, 0, 1).normalized()
	var at := RegionOne.GROTTO_ENTRY + out * 2.4
	var mist := _make_particles(int(14 * decor_density), 1.6, Color(0.85, 0.92, 1.0), 0.1)
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(2.0, 0.2, 0.4)
	mist.position = at + Vector3(0, 0.3, 0) - out * 0.6
	mist.rotation.y = PI * 0.25
	mist.gravity = Vector3(0, 0.5, 0)
	add_child(mist)
	for k in 5:
		var spot := RegionOne.GROTTO_ENTRY - out * (0.6 + k * 0.7) + Vector3(_rng.randf_range(-0.8, 0.8), 0.03, _rng.randf_range(-0.8, 0.8))
		_put(PropFactory.blob_lite(k % 4, 0.3), spot, Vector3(0.7, 0.03, 0.5), Color(0.32, 0.42, 0.52), k * 1.3, false)


## La poza: agua honda y oscura con anillo de piedras mojadas. No se pisa.
func _build_pool() -> void:
	var center := RegionOne.GROTTO_POOL
	var radius := RegionOne.GROTTO_POOL_RADIUS
	_pool = MeshInstance3D.new()
	_pool.name = "Pool"
	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.02
	disc.radial_segments = 24
	_pool.mesh = disc
	_pool.material_override = WaterFX.material()
	_pool.set_instance_shader_parameter(&"kind", 0)
	_pool.set_instance_shader_parameter(&"tint", WATER_TINT)
	_pool.set_instance_shader_parameter(&"origin", center)
	_pool.set_instance_shader_parameter(&"radius", radius)
	_pool.position = center + Vector3(0, 0.05, 0)
	_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pool)
	# Lecho oscuro bajo el agua (se ve a través en la orilla).
	_put(PropFactory.blob_lite(0, 0.2), center + Vector3(0, 0.0, 0), Vector3(radius * 1.02, 0.03, radius * 1.02), Color(0.1, 0.14, 0.2), 0.0, false)
	for i in 14:
		var angle := TAU * i / 14.0 + _rng.randf_range(-0.1, 0.1)
		var size := _rng.randf_range(0.35, 0.6)
		_put(PropFactory.blob_lite(i % 4, 0.22), center + Vector3(cos(angle), 0, sin(angle)) * (radius + 0.25) + Vector3(0, 0.1, 0), Vector3(size, size * 0.55, size * 0.9), _vary(WET_STONE, 0.05), angle)
	_add_obstacle(center, radius + 0.2)


## El altar de Ondra: una estela con olas talladas alrededor de una gota, sobre dos gradas.
## La llama del guardián (GuardianFlame, la pone RegionDirector) arde delante.
func _build_shrine() -> void:
	var at := RegionOne.GROTTO_SHRINE
	var facing := atan2(-at.x, -at.z)
	var turn := Basis(Vector3.UP, facing)
	var local := func(offset: Vector3) -> Vector3: return at + turn * offset
	_put(PropFactory.box(), local.call(Vector3(0, 0.1, 0)), Vector3(3.4, 0.2, 2.6), _vary(SHRINE_STONE.darkened(0.15), 0.02), facing, false)
	_put(PropFactory.box(), local.call(Vector3(0, 0.3, -0.4)), Vector3(2.6, 0.2, 1.6), _vary(SHRINE_STONE.darkened(0.08), 0.02), facing, false)
	_put(PropFactory.box(), local.call(Vector3(0, 1.5, -0.9)), Vector3(1.8, 2.6, 0.45), _vary(SHRINE_STONE, 0.02), facing)
	_put(PropFactory.box(), local.call(Vector3(0, 2.9, -0.9)), Vector3(2.1, 0.25, 0.6), _vary(SHRINE_STONE.darkened(0.1), 0.02), facing)
	# Relieve: una gota en medio y tres olas debajo.
	_put(PropFactory.crystal(), local.call(Vector3(0, 1.9, -0.64)), Vector3(0.26, 0.42, 0.1), CARVE, facing, false)
	for k in 3:
		for w in 3:
			var spot := Vector3(-0.5 + w * 0.5, 1.0 + k * 0.22, -0.66)
			_put(PropFactory.box(), local.call(spot), Vector3(0.36, 0.06, 0.05), CARVE.darkened(0.1 + k * 0.08), facing, false, Vector3(0, 0, 0.35 if w % 2 == 0 else -0.35))
	_box_collider(at + turn * Vector3(0, 0, -0.9), Vector3(2.0, 3.0, 0.6))
	obstacles.append({"position": at + turn * Vector3(0, 0, -0.9), "radius": 1.1})
	inscription = Interactable.new()
	inscription.name = "Inscription"
	inscription.prompt = "Examinar la estela"
	inscription.radius = 2.2
	inscription.glint = true
	inscription.glint_radius = 0.8
	inscription.position = at + turn * Vector3(-1.5, 0, 0.6)
	add_child(inscription)


## Estalagmitas al pie de las paredes del fondo (con colisión) y alguna suelta.
func _build_stalagmites() -> void:
	for k in 11:
		var angle := _rng.randf_range(PI * 0.7, PI * 1.85)
		var out := Vector3(cos(angle), 0, sin(angle))
		var at := out * _rng.randf_range(RegionOne.GROTTO_RADIUS - 2.6, RegionOne.GROTTO_RADIUS - 1.4)
		if at.distance_to(RegionOne.GROTTO_SHRINE) < 2.6 or _near_things(at, 1.8):
			continue
		var height := _rng.randf_range(0.9, 2.0)
		_put(PropFactory.cone(6), at + Vector3(0, height * 0.5, 0), Vector3(0.35, height, 0.35), _vary(WALL.lightened(0.05), 0.05), _rng.randf() * TAU)
		_put(PropFactory.blob_lite(k % 4, 0.24), at + Vector3(0, 0.1, 0), Vector3(0.6, 0.25, 0.55), _vary(WET_STONE, 0.04), k * 0.8, false)
		_add_obstacle(at, 0.45)


## Musgo, charcos y helechos.
func _build_floor_detail() -> void:
	for k in 12:
		var angle := TAU * k / 12.0 + _rng.randf_range(-0.2, 0.2)
		var at := Vector3(cos(angle), 0, sin(angle)) * _rng.randf_range(3.8, RegionOne.GROTTO_RADIUS - 1.2)
		if _near_things(at, 1.5):
			continue
		if k % 3 == 0:
			_put(PropFactory.blob_lite(k % 4, 0.3), at + Vector3(0, 0.03, 0), Vector3(0.8, 0.03, 0.6), Color(0.24, 0.3, 0.38), angle, false)
		else:
			_put(PropFactory.blob_lite(k % 4, 0.3), at + Vector3(0, 0.03, 0), Vector3(0.9, 0.05, 0.7), _vary(Color(0.22, 0.32, 0.3), 0.04), angle, false)
		if k % 4 == 1:
			_put(PropFactory.grass_tuft(), at + Vector3(0.3, 0, 0.2), Vector3(0.9, 0.7, 0.9), _vary(Color(0.3, 0.58, 0.46), 0.05), angle, false)


## Cristales que brillan en el fondo (una malla, un material con brillo).
func _build_crystals() -> void:
	var pieces: Array = []
	for k in 7:
		var angle := PI * 0.85 + k * 0.17 + _rng.randf_range(-0.05, 0.05)
		var base := Vector3(cos(angle), 0, sin(angle)) * (RegionOne.GROTTO_RADIUS - 0.6)
		if base.distance_to(RegionOne.GROTTO_SHRINE) < 2.0:
			continue
		for c in 3:
			var height := _rng.randf_range(0.6, 1.3) * (1.0 - c * 0.25)
			var lean := Vector3(_rng.randf_range(-0.4, 0.4), 0, _rng.randf_range(-0.4, 0.4))
			var spot := base + Vector3(_rng.randf_range(-0.4, 0.4), height * 0.4 + _rng.randf_range(0.0, 0.8), _rng.randf_range(-0.4, 0.4))
			var basis := Basis.from_euler(lean) * Basis.from_scale(Vector3(0.22, height, 0.22))
			pieces.append([PropFactory.crystal(), Transform3D(basis, spot)])
	if pieces.is_empty():
		return
	var crystals := MeshInstance3D.new()
	crystals.name = "Crystals"
	crystals.mesh = PropFactory.merge(pieces)
	crystals.material_override = ToonMaterials.toon(CRYSTAL, 0.5, true, CRYSTAL, 0.9, 0.7)
	crystals.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(crystals)
	_add_light(Vector3(cos(PI * 1.25), 0, sin(PI * 1.25)) * (RegionOne.GROTTO_RADIUS - 2.0) + Vector3(0, 1.6, 0), CRYSTAL, 0.6, 6.0)


## Dos haces de luz que entran por grietas del techo (del lado lejano: no tapan al
## héroe). Tenues: un claro pintado en el suelo se leía como un disco gris.
func _build_light_shafts() -> void:
	var beam := ToonMaterials.unshaded(Color(0.78, 0.92, 1.0, 0.06), true, true)
	for at: Vector3 in [Vector3(-3.4, 0, -1.2), Vector3(1.6, 0, -4.6)]:
		var shaft := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.3
		cone.bottom_radius = 0.75
		cone.height = 8.0
		cone.radial_segments = 10
		cone.rings = 1
		cone.cap_top = false
		cone.cap_bottom = false
		shaft.mesh = cone
		shaft.material_override = beam
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Inclinado hacia el fondo: la grieta queda fuera de la vista, arriba y lejos.
		shaft.position = at + Vector3(-1.2, 3.9, -1.2)
		shaft.rotation = Vector3(0.22, 0.0, -0.22)
		add_child(shaft)


## ¿Cerca de algo que no se puede tapar (salida, poza, altar, cofres, esquirlas)?
func _near_things(at: Vector3, clearance: float) -> bool:
	var keep: Array[Vector3] = [RegionOne.GROTTO_ENTRY, RegionOne.GROTTO_SHRINE]
	if at.distance_to(RegionOne.GROTTO_POOL) < RegionOne.GROTTO_POOL_RADIUS + clearance:
		return true
	for table: Dictionary in [RegionOne.CHESTS, RegionOne.SHARDS, RegionOne.GUARDIAN_FLAMES]:
		for id: StringName in RegionOne.here(table, RegionOne.GROTTO, 0):
			keep.append(table[id][2])
	for point in keep:
		if Vector2(at.x - point.x, at.z - point.z).length() < clearance:
			return true
	return false
