class_name ForestDressing
extends RefCounted
## v1.0: lo que da vida a la región 1 entre sus sitios grandes (la petición «enriquecer la
## primera zona»). Todo es decorado fijo del ForestBuilder (va en su lote): el sendero del
## molinero y lo alto de la cascada, la Peña del Alba con el manantial de la cascada, el
## trigal del molino, la ceniza de la Cresta, el campamento de leñadores del Bosque
## marchito, las ruinas del camino del Claro y el valle escondido del escarpe norte.
##
## Los sitios están aquí para que el decorado por trozos (ForestDecor) y el trazado
## (ForestLayout.reserved_points) los dejen libres.

## Celda de sombra tan grande que cada sitio cabe entero en ella (MeshBatcher).
const WHOLE := 400.0
## Trigal del molino: el grano que el molino vuelve a moler.
## (Al norte del canal del molino, que pasa a 3 m de su cerca.)
const WHEAT := Rect2(19.8, -85.4, 7.8, 5.4)
const SCARECROW := Vector3(23.7, 0.0, -82.6)
## Campamento abandonado de leñadores (Bosque marchito).
const WOODCUT_CAMP := Vector3(13.0, 0.0, 35.0)
## Ruinas en el camino de la Hondonada al Claro.
const RUINS := Vector3(-46.5, 0.0, 60.5)
## Valle escondido: su grieta (al sur) y su centro.
const VALE_CRACK := Vector3(-37.2, 0.0, -84.4)
const VALE := Vector3(-36.5, 0.0, -92.0)
## Manantial de la Peña del Alba (donde nace la cascada).
const SPRING := Vector3(40.4, 0.0, -95.0)
const SPRING_RADIUS := 1.3
## Cresta de ceniza: centro y radio de lo quemado.
const ASH_CENTER := Vector2(88.0, -42.0)
const ASH_RADIUS := 22.0
## Pradera de la primera higuera.
const FIG_MEADOW := Vector2(-62.0, 42.0)

const WOOD := Color(0.5, 0.38, 0.27)
const WOOD_DARK := Color(0.36, 0.27, 0.2)
const STONE := Color(0.6, 0.6, 0.57)
const MOSS := Color(0.4, 0.56, 0.3)
const WHEAT_GOLD := Color(0.86, 0.74, 0.42)
const CHAR := Color(0.2, 0.17, 0.15)
const ASH_GREY := Color(0.5, 0.49, 0.47)
const EMBER := Color(1.0, 0.45, 0.18)


## Lo que el decorado por trozos no puede tapar: [centro XZ, radio].
static func avoid() -> Array:
	return [
		[WHEAT.get_center(), WHEAT.size.length() * 0.5 + 1.2],
		[Vector2(WOODCUT_CAMP.x, WOODCUT_CAMP.z), 4.8],
		[Vector2(RUINS.x, RUINS.z), 5.0],
		[Vector2(VALE_CRACK.x, VALE_CRACK.z), 3.0],
	]


## Puntos fijos (sin árboles encima ni enemigos de los trozos).
static func reserved() -> Array[Vector3]:
	return [SCARECROW, WOODCUT_CAMP, RUINS, VALE_CRACK, SPRING]


static func build(forest: ForestBuilder) -> void:
	# Un lote por sitio (no los del mapa): allí, una malla con pocas piezas va en un único
	# lote con la caja de todas, y la ceniza, el campamento, las ruinas y lo alto de la
	# cascada se dibujarían juntos desde cualquiera de ellos. Las celdas tampoco valen: la
	# cascada caería en cuatro. Lo de la cascada (sendero, meseta, Peña y trigal) va junto.
	var holder := Node3D.new()
	holder.name = "ForestDressing"
	forest.add_child(holder)
	var groups: Array = [
		[_miller_path, _falls_top, _dawn_rock, _wheat],
		[_ash], [_fig_meadow], [_woodcut_camp], [_ruins], [_hidden_vale],
	]
	var shared := forest._batch
	for group: Array in groups:
		var own := MeshBatcher.new()
		# v1.0.1: lo quieto, fundido por celdas, y una sola malla de sombra por sitio.
		# Lo alto de la cascada, en una sola: caía en cuatro celdas y desde el molino se
		# dibujaban casi todas (12 llamadas; ahora 6, por 500 triángulos más).
		own.bake_cell = WHOLE if group.size() > 1 else ForestBuilder.BAKE_CELL
		own.shadow_cell = WHOLE
		own.material_added = shared.material_added
		forest._batch = own
		for step: Callable in group:
			step.call(forest)
		own.commit(holder)
	forest._batch = shared


# --- Lo alto de la cascada -----------------------------------------------------------------

## El sendero del molinero: unas losas gastadas desde detrás del molino hasta el pie de la
## escalera, y un poste con una cuerda y un saco (alguien subía por aquí).
static func _miller_path(forest: ForestBuilder) -> void:
	var foot := Vector2(ForestLayout.MILLER_STAIR_X, ForestLayout.FALLS_TOP.end.y + 3.8)
	var start := Vector2(32.6, -82.0)
	for k in 5:
		var at := start.lerp(foot, k / 4.0)
		forest._put(PropFactory.flagstone(), Vector3(at.x + sin(k * 2.1) * 0.2, 0.04, at.y), Vector3(0.62, 0.02, 0.48), forest._vary(Color(0.6, 0.53, 0.42), 0.04), k * 0.9, false)
	var post := Vector3(foot.x - 1.4, 0, foot.y + 0.2)
	forest._put(PropFactory.trunk(), post + Vector3(0, 0.7, 0), Vector3(0.09, 1.4, 0.09), WOOD_DARK)
	forest._put(PropFactory.box(), post + Vector3(0.2, 1.2, 0), Vector3(0.42, 0.06, 0.06), WOOD_DARK, 0.0, false)
	forest._put(PropFactory.blob_lite(1, 0.2), post + Vector3(0.36, 0.95, 0), Vector3(0.2, 0.26, 0.18), Color(0.82, 0.74, 0.56), 0.4, false)
	forest._add_obstacle(post, 0.25, 2.0)
	# Cuerda de pasamanos a lo largo de la escalera (lado oeste).
	var stair_west := ForestLayout.MILLER_STAIR_X - 1.0
	for k in 3:
		var z := foot.y - k * 1.6
		var y := ForestLayout.FALLS_TOP_HEIGHT * clampf((foot.y - z) / 3.6, 0.0, 1.0)
		forest._put(PropFactory.trunk(), Vector3(stair_west, y + 0.45, z), Vector3(0.06, 0.9, 0.06), WOOD_DARK, 0.0, false)


## Lo alto: un banco de piedra que mira al valle, un mojón de piedras y la hondonada del
## barranco del este (cantos al fondo).
static func _falls_top(forest: ForestBuilder) -> void:
	var h := ForestLayout.FALLS_TOP_HEIGHT
	var bench := Vector3(22.4, h, -91.9)
	for side: float in [-1.0, 1.0]:
		forest._put(PropFactory.box(), bench + Vector3(side * 0.6, 0.2, 0), Vector3(0.3, 0.4, 0.4), forest._vary(STONE, 0.04))
	forest._put(PropFactory.box(), bench + Vector3(0, 0.45, 0), Vector3(1.7, 0.12, 0.5), STONE.lightened(0.06))
	forest._add_obstacle(bench * Vector3(1, 0, 1), 0.7, 5.0)
	var cairn := Vector3(21.6, h, -97.0)
	for k in 5:
		var size := 0.55 - k * 0.09
		forest._put(PropFactory.blob_lite(1, 0.2), cairn + Vector3(sin(k) * 0.06, 0.12 + k * 0.2, 0), Vector3(size, 0.16, size * 0.9), forest._vary(STONE, 0.05), k * 0.7)
	forest._add_obstacle(cairn * Vector3(1, 0, 1), 0.5, 5.0)
	# Fondo del barranco entre lo alto y la Peña.
	for k in 6:
		var at := Vector3(35.2 + (k % 2) * 0.5, 0.1, -92.2 - k * 0.9)
		forest._put(PropFactory.blob_lite(1, 0.2), at, Vector3(0.6, 0.4, 0.55) * (1.0 + (k % 3) * 0.25), forest._vary(STONE.darkened(0.15), 0.05), k * 1.3)


## La Peña del Alba: el manantial que alimenta la cascada (una poza redonda entre piedras y
## un regato hasta el borde) y una piedra con un sol tallado.
static func _dawn_rock(forest: ForestBuilder) -> void:
	var h := ForestLayout.FALLS_TOP_HEIGHT
	var spring := SPRING + Vector3(0, h, 0)
	for k in 11:
		var angle := TAU * k / 11.0
		if absf(wrapf(angle - PI * 0.5, -PI, PI)) < 0.35:
			continue  # la salida del regato, al sur
		var size := 0.32 + 0.1 * (k % 3)
		forest._put(PropFactory.blob_lite(1, 0.2), spring + Vector3(cos(angle), 0, sin(angle)) * (SPRING_RADIUS + 0.2) + Vector3(0, 0.1, 0), Vector3(size, size * 0.6, size), forest._vary(STONE, 0.05), angle)
	var water := MeshInstance3D.new()
	water.name = "DawnSpring"
	var disc := CylinderMesh.new()
	disc.top_radius = SPRING_RADIUS
	disc.bottom_radius = SPRING_RADIUS
	disc.height = 0.02
	disc.radial_segments = 18
	water.mesh = disc
	forest._set_water_kind(water, ForestBuilder.Water.POOL)
	water.set_instance_shader_parameter(&"origin", spring)
	water.set_instance_shader_parameter(&"radius", SPRING_RADIUS)
	water.set_instance_shader_parameter(&"source", spring)
	water.set_instance_shader_parameter(&"churn", 0.8)
	water.position = spring + Vector3(0, 0.06, 0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	forest.add_child(water)
	forest._still_water.append(water)
	# El regato hasta el borde sur (de ahí cae la cascada).
	var a := Vector3(SPRING.x, h, SPRING.z + SPRING_RADIUS - 0.2)
	var b := Vector3(SPRING.x - 0.4, h, ForestLayout.DAWN_ROCK.end.y + 0.3)
	var mid := (a + b) * 0.5
	var length := a.distance_to(b)
	var yaw := atan2(b.x - a.x, b.z - a.z)
	forest._put(PropFactory.box(), mid + Vector3(0, 0.03, 0), Vector3(0.9, 0.06, length), forest._vary(STONE.darkened(0.2), 0.03), yaw, false)
	var stream := MeshInstance3D.new()
	var strip := BoxMesh.new()
	strip.size = Vector3(length, 0.05, 0.6)
	stream.mesh = strip
	forest._set_water_kind(stream, ForestBuilder.Water.CHANNEL)
	stream.set_instance_shader_parameter(&"flow", Vector2(b.x - a.x, b.z - a.z).normalized())
	stream.set_instance_shader_parameter(&"origin", mid)
	stream.position = mid + Vector3(0, 0.08, 0)
	stream.rotation.y = yaw - PI * 0.5
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	forest.add_child(stream)
	forest._still_water.append(stream)
	# La piedra del sol.
	var stone := Vector3(37.6, h, -96.6)
	forest._put(PropFactory.prism_column(2), stone + Vector3(0, 0.8, 0), Vector3(0.55, 1.6, 0.4), forest._vary(STONE, 0.03), 0.3)
	forest._put(PropFactory.cone(8), stone + Vector3(0.08, 1.15, 0.24), Vector3(0.36, 0.04, 0.36), Color(1.0, 0.8, 0.36), 0.3, false, Vector3(PI * 0.5, 0, 0))
	forest._add_obstacle(stone * Vector3(1, 0, 1), 0.5, 5.0)
	for k in 6:
		var angle := TAU * k / 6.0 + 0.5
		forest._put(PropFactory.flower(), spring + Vector3(cos(angle), 0, sin(angle)) * 2.4, Vector3.ONE * 1.4, Color(1.0, 0.86, 0.5) if k % 2 == 0 else Color(0.95, 0.94, 1.0), angle, false)


# --- Trigal del molino ----------------------------------------------------------------------

## Espigas en hileras (se mecen como la hierba), un surco en medio con el espantapájaros y
## una cerca baja de palos con la entrada al sur.
static func _wheat(forest: ForestBuilder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4021
	var area := WHEAT
	var furrow := SCARECROW.x
	var x := area.position.x + 0.3
	while x < area.end.x - 0.2:
		var z := area.position.y + 0.3
		while z < area.end.y - 0.2:
			if absf(x - furrow) > 0.45:
				var at := Vector3(x + rng.randf_range(-0.12, 0.12), 0, z + rng.randf_range(-0.1, 0.1))
				forest._put(PropFactory.grass_tuft(), at, Vector3(1.2, rng.randf_range(2.0, 2.5), 1.2), forest._vary(WHEAT_GOLD, 0.05), rng.randf() * TAU, false)
			z += 0.62
		x += 0.66
	# Cerca: postes y dos travesaños por lado (abierta en el surco del sur).
	var corners := [area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)]
	for i in 4:
		var a: Vector2 = corners[i] + (corners[i] - area.get_center()).normalized() * 0.3
		var b: Vector2 = corners[(i + 1) % 4] + (corners[(i + 1) % 4] - area.get_center()).normalized() * 0.3
		var length := a.distance_to(b)
		var steps := ceili(length / 1.9)
		for k in steps + 1:
			var p := a.lerp(b, float(k) / steps)
			forest._put(PropFactory.box(), Vector3(p.x, 0.4, p.y), Vector3(0.1, 0.8, 0.1), forest._vary(WOOD, 0.05), k * 0.3)
		var mid := (a + b) * 0.5
		var yaw := atan2(b.x - a.x, b.y - a.y)
		for y: float in [0.35, 0.65]:
			if i == 2:
				# Lado sur: dos tramos, con el hueco del surco.
				for half: Array in [[a, Vector2(furrow + 0.6, a.y)], [Vector2(furrow - 0.6, b.y), b]]:
					var p: Vector2 = half[0]
					var q: Vector2 = half[1]
					forest._put(PropFactory.box(), Vector3((p.x + q.x) * 0.5, y, p.y), Vector3(0.05, 0.06, p.distance_to(q)), WOOD, PI * 0.5, false)
			else:
				forest._put(PropFactory.box(), Vector3(mid.x, y, mid.y), Vector3(0.05, 0.06, length), WOOD, yaw, false)
	# Espantapájaros: palo, cruceta con la camisa, cabeza de saco y sombrero.
	var s := SCARECROW
	forest._put(PropFactory.trunk(), s + Vector3(0, 0.9, 0), Vector3(0.07, 1.8, 0.07), WOOD_DARK)
	forest._put(PropFactory.box(), s + Vector3(0, 1.35, 0), Vector3(1.3, 0.08, 0.08), WOOD_DARK, 0.0, false)
	forest._put(PropFactory.box(), s + Vector3(0, 1.15, 0), Vector3(0.62, 0.62, 0.3), Color(0.55, 0.45, 0.62), 0.0, true)
	forest._put(PropFactory.blob_lite(1, 0.2), s + Vector3(0, 1.72, 0), Vector3(0.26, 0.28, 0.24), Color(0.86, 0.78, 0.58))
	forest._put(PropFactory.cone(8), s + Vector3(0, 1.98, 0), Vector3(0.55, 0.32, 0.55), Color(0.72, 0.6, 0.34))
	for side: float in [-1.0, 1.0]:
		forest._put(PropFactory.grass_tuft(), s + Vector3(side * 0.66, 1.2, 0), Vector3(0.6, 0.5, 0.6), WHEAT_GOLD, side, false, Vector3(0, 0, side * 1.6))
	forest._add_obstacle(s, 0.3, 2.2)
	# Gavillas atadas junto a la cerca del oeste.
	for k in 3:
		var at := Vector3(area.position.x - 1.0, 0, area.position.y + 1.2 + k * 0.7)
		forest._put(PropFactory.cone(6), at + Vector3(0, 0.45, 0), Vector3(0.32, 0.9, 0.32), forest._vary(WHEAT_GOLD.darkened(0.06), 0.04), k)
		forest._put(PropFactory.box(), at + Vector3(0, 0.42, 0), Vector3(0.36, 0.06, 0.36), WOOD_DARK, k, false)


# --- La Cresta de ceniza ----------------------------------------------------------------------

## Lo que dejó el fuego: suelo de ceniza gris, tocones y troncos quemados y brasas que aún
## brillan (una malla con brillo propio) con chispas que suben en tres sitios.
static func _ash(forest: ForestBuilder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9137
	var spots := _ash_spots(rng, 60)
	var embers: Array = []
	var sparks: Array[Vector3] = []
	for i in spots.size():
		var p: Vector2 = spots[i]
		var at := Vector3(p.x, 0, p.y)
		if i < 30:
			# Manchas de ceniza (planas, sin sombra).
			var size := rng.randf_range(1.6, 3.2)
			forest._put_patch(false, at + Vector3(0, 0.04, 0), Vector3(size, 1.0, size * rng.randf_range(0.6, 0.9)) * 1.1, forest._vary(Color.WHITE, 0.03), rng.randf() * TAU)
			if i % 4 == 0:
				for k in 3:
					var spot := at + Vector3(rng.randf_range(-0.6, 0.6), 0.04, rng.randf_range(-0.6, 0.6))
					embers.append([PropFactory.pebble(1), Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3(1.0, 0.7, 0.8) * rng.randf_range(0.07, 0.12)), spot), EMBER])
					# v1.0.1: la brasa asoma entre carbones (antes, discos naranjas sueltos).
					for c in 2:
						var turn := k * 2.1 + c * 2.6
						forest._put(PropFactory.pebble(c), spot + Vector3(cos(turn), 0.0, sin(turn)) * 0.15, Vector3(0.15, 0.1, 0.12), CHAR, turn, false)
				if sparks.size() < 3 and i % 8 == 0:
					sparks.append(at)
		elif i < 44:
			forest._put(PropFactory.stump(), at, Vector3.ONE * rng.randf_range(0.8, 1.2), forest._vary(CHAR, 0.04), rng.randf() * TAU)
			forest._add_obstacle(at, 0.45, 1.2)
		elif i < 52:
			var length := rng.randf_range(2.2, 3.4)
			forest._put(PropFactory.trunk(), at + Vector3(0, 0.22, 0), Vector3(0.24, length, 0.24), forest._vary(CHAR, 0.05), rng.randf() * TAU, true, Vector3(PI * 0.5, 0, 0))
		else:
			# Pino muerto de pie, negro.
			forest._put(PropFactory.dead_tree(i % 3), at, Vector3.ONE * rng.randf_range(0.9, 1.2), forest._vary(CHAR.lightened(0.06), 0.04), rng.randf() * TAU)
			forest._add_obstacle(at, 0.35, 3.0)
	if not embers.is_empty():
		var glow := MeshInstance3D.new()
		glow.name = "AshEmbers"
		glow.mesh = PropFactory.merge(embers)
		glow.material_override = ToonMaterials.toon(EMBER, 0.5, false, EMBER, 0.8)
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		forest.add_child(glow)
	for at in sparks:
		var particles := forest._make_particles(10, 2.6, Color(1.4, 0.6, 0.2), 0.04)
		particles.name = "AshSparks"
		particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		particles.emission_box_extents = Vector3(0.9, 0.05, 0.9)
		particles.gravity = Vector3(0, 0.35, 0)
		particles.position = at + Vector3(0, 0.1, 0)
		forest.add_child(particles)


## Sitios libres de lo quemado (fuera de caminos, rocas, lomas y lo reservado).
static func _ash_spots(rng: RandomNumberGenerator, count: int) -> Array:
	var list: Array = []
	var reserved: Array[Vector3] = ForestLayout.reserved_points()
	var tries := 0
	while list.size() < count and tries < count * 40:
		tries += 1
		var angle := rng.randf() * TAU
		var p := ASH_CENTER + Vector2(cos(angle), sin(angle)) * sqrt(rng.randf()) * ASH_RADIUS
		if ForestLayout.path_amount(p.x, p.y) > 0.02 or ForestLayout.blocked(p, 1.2):
			continue
		var clear := true
		for r in reserved:
			if p.distance_to(Vector2(r.x, r.z)) < 3.0:
				clear = false
				break
		for hill in ForestLayout.hills():
			if hill.covers(p, 2.0):
				clear = false
		for other: Vector2 in list:
			if p.distance_to(other) < 2.2:
				clear = false
				break
		if clear:
			list.append(p)
	return list


# --- Claro de la higuera (v1.0.1) ------------------------------------------------------------

## Alrededor de la primera higuera la pradera estaba vacía: macizos de flores que rodean la
## arena, piedras viejas de un corro medio hundido y raíces que asoman. Sin colisión: todo
## bajo y fuera del camino.
static func _fig_meadow(forest: ForestBuilder) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4410
	var petals := [Color(1.0, 0.86, 0.4), Color(1.0, 0.97, 0.9), Color(0.98, 0.66, 0.5)]
	for spot: Vector2 in _free_spots(rng, FIG_MEADOW, 15.0, 15, 3.2):
		var turn := rng.randf() * TAU
		# Una piedra del corro cada tres macizos.
		if rng.randi() % 3 == 0:
			forest._put(PropFactory.boulder(rng.randi() % 4), Vector3(spot.x, 0.16, spot.y), Vector3(0.5, 0.42, 0.42) * rng.randf_range(0.9, 1.3), forest._vary(STONE.lerp(MOSS, 0.25), 0.05), turn)
		else:
			forest._put(PropFactory.root_arc(), Vector3(spot.x, 0.02, spot.y), Vector3.ONE * rng.randf_range(1.3, 1.9), forest._vary(WOOD, 0.05), turn, true)
		var petal: Color = petals[rng.randi() % petals.size()]
		for k in 7:
			var angle := turn + k * 2.4
			var reach := 0.5 + 0.16 * k
			var at := Vector3(spot.x + cos(angle) * reach, 0.0, spot.y + sin(angle) * reach)
			if ForestLayout.path_amount(at.x, at.z) > 0.1:
				continue
			if k % 3 == 2:
				forest._put(PropFactory.grass_tuft(), at, Vector3.ONE * rng.randf_range(1.0, 1.4), forest._vary(Color(0.5, 0.72, 0.3), 0.04), angle, false)
			else:
				forest._put(PropFactory.flower(), at, Vector3.ONE * rng.randf_range(1.5, 2.1), petal, angle, false)


## Puntos sueltos alrededor de `center`, fuera de caminos, rocas, lomas y lo reservado.
static func _free_spots(rng: RandomNumberGenerator, center: Vector2, radius: float, count: int, apart: float) -> Array[Vector2]:
	var list: Array[Vector2] = []
	var reserved: Array[Vector3] = ForestLayout.reserved_points()
	var hills := ForestLayout.hills()
	for tries in count * 30:
		if list.size() >= count:
			break
		var angle := rng.randf() * TAU
		var p := center + Vector2(cos(angle), sin(angle)) * sqrt(rng.randf()) * radius
		if ForestLayout.path_amount(p.x, p.y) > 0.02 or ForestLayout.blocked(p, 1.4):
			continue
		if reserved.any(func(r: Vector3) -> bool: return p.distance_to(Vector2(r.x, r.z)) < 2.6) \
				or hills.any(func(hill: Terrace) -> bool: return hill.covers(p, 2.0)) \
				or list.any(func(other: Vector2) -> bool: return p.distance_to(other) < apart):
			continue
		list.append(p)
	return list


# --- Campamento de leñadores ---------------------------------------------------------------

## Abandonado cuando llegó la Penumbra: un cobertizo de tablas, el tajo con el hacha clavada,
## la pila de troncos, un caballete con un tronco a medio serrar y la hoguera fría.
static func _woodcut_camp(forest: ForestBuilder) -> void:
	var c := WOODCUT_CAMP
	# Cobertizo: dos postes delante, dos detrás más bajos y un tejado de tablas en pendiente.
	for side: float in [-1.0, 1.0]:
		forest._put(PropFactory.trunk(), c + Vector3(side * 1.3, 0.95, -0.6), Vector3(0.09, 1.9, 0.09), WOOD_DARK)
		forest._put(PropFactory.trunk(), c + Vector3(side * 1.3, 0.45, -2.2), Vector3(0.08, 0.9, 0.08), WOOD_DARK)
	for k in 5:
		forest._put(PropFactory.box(), c + Vector3(-1.2 + k * 0.6, 1.35, -1.4), Vector3(0.58, 0.07, 2.1), forest._vary(WOOD, 0.06), 0.0, true, Vector3(-0.95, 0, 0))
		forest._put(PropFactory.box(), c + Vector3(-1.2 + k * 0.6, 0.45, -2.25), Vector3(0.56, 0.9, 0.06), forest._vary(WOOD_DARK, 0.06), 0.0, false)
	forest._put(PropFactory.box(), c + Vector3(0, 0.08, -1.5), Vector3(1.6, 0.1, 0.9), Color(0.55, 0.36, 0.3), 0.0, false)
	forest._add_obstacle(c + Vector3(0, 0, -1.5), 1.2, 2.2)
	# Tajo, hacha y astillas.
	var block := c + Vector3(2.0, 0, 0.8)
	forest._put(PropFactory.stump(), block, Vector3(0.9, 0.8, 0.9), WOOD.lightened(0.05))
	forest._put(PropFactory.box(), block + Vector3(0.05, 0.75, 0.1), Vector3(0.06, 0.7, 0.06), WOOD_DARK, 0.0, false, Vector3(0.5, 0, 0.3))
	forest._put(PropFactory.box(), block + Vector3(0.05, 0.5, -0.05), Vector3(0.05, 0.22, 0.3), Color(0.66, 0.68, 0.7), 0.0, false, Vector3(0.5, 0, 0.3))
	for k in 7:
		var angle := k * 0.9
		forest._put(PropFactory.box(), block + Vector3(cos(angle), 0.02, sin(angle)) * (0.7 + (k % 3) * 0.25), Vector3(0.18, 0.03, 0.08), Color(0.8, 0.68, 0.5), angle, false)
	forest._add_obstacle(block, 0.45, 1.0)
	# Pila de troncos (tres, dos, uno).
	var pile := c + Vector3(-2.6, 0, 1.0)
	var row := 0
	for count: int in [3, 2, 1]:
		for k in count:
			var z := (k - (count - 1) * 0.5) * 0.44
			forest._put(PropFactory.trunk(), pile + Vector3(0, 0.22 + row * 0.38, z), Vector3(0.22, 2.0, 0.22), forest._vary(WOOD, 0.05), PI * 0.5, true, Vector3(PI * 0.5, 0, 0))
		row += 1
	forest._add_obstacle(pile, 1.1, 1.4)
	# Caballete con un tronco a medio serrar.
	var horse := c + Vector3(0.4, 0, 2.6)
	for side: float in [-1.0, 1.0]:
		for lean: float in [-1.0, 1.0]:
			forest._put(PropFactory.box(), horse + Vector3(side * 0.6, 0.35, lean * 0.15), Vector3(0.06, 0.8, 0.06), WOOD_DARK, 0.0, false, Vector3(lean * 0.4, 0, 0))
	forest._put(PropFactory.trunk(), horse + Vector3(0, 0.72, 0), Vector3(0.2, 1.8, 0.2), WOOD, PI * 0.5, true, Vector3(PI * 0.5, 0, 0))
	forest._put(PropFactory.box(), horse + Vector3(0.3, 0.95, 0), Vector3(0.04, 0.3, 0.9), Color(0.66, 0.68, 0.7), 0.0, false, Vector3(0, 0, 0.3))
	forest._add_obstacle(horse, 0.7, 1.0)
	# Hoguera fría: piedras en corro, troncos quemados y ceniza.
	var fire := c + Vector3(-0.4, 0, 1.0)
	for k in 7:
		var angle := TAU * k / 7.0
		forest._put(PropFactory.blob_lite(1, 0.2), fire + Vector3(cos(angle), 0.08, sin(angle)) * 0.55, Vector3(0.18, 0.13, 0.16), forest._vary(STONE, 0.05), angle)
	forest._put(PropFactory.blob_lite(1, 0.2), fire + Vector3(0, -0.01, 0), Vector3(0.5, 0.04, 0.5), ASH_GREY, 0.0, false)
	for k in 2:
		forest._put(PropFactory.trunk(), fire + Vector3(0, 0.08, 0), Vector3(0.07, 0.8, 0.07), CHAR, k * 1.2, false, Vector3(PI * 0.5, 0, 0))


# --- Ruinas del camino del Claro -------------------------------------------------------------

## Un templete viejo: losas, cuatro columnas rotas a distintas alturas, una caída en tres
## trozos y un arco con su dintel ladeado, todo con musgo.
static func _ruins(forest: ForestBuilder) -> void:
	var r := RUINS
	var yaw := 0.45
	var basis := Basis(Vector3.UP, yaw)
	for i in 9:
		var local := Vector3(-1.8 + (i % 3) * 1.8, 0.04, -1.4 + (i / 3) * 1.4)
		if i == 5:
			continue  # una losa que falta
		forest._put(PropFactory.flagstone(), r + basis * local, Vector3(0.8, 0.03, 0.6), forest._vary(STONE.darkened(0.05), 0.05), yaw + i * 0.2, false)
	var columns := [[Vector3(-2.2, 0, -1.8), 2.2], [Vector3(2.2, 0, -1.8), 1.1], [Vector3(-2.2, 0, 1.8), 0.6], [Vector3(2.2, 0, 1.8), 1.7]]
	for i in columns.size():
		var at: Vector3 = r + basis * (columns[i][0] as Vector3)
		var tall: float = columns[i][1]
		forest._put(PropFactory.prism_column(i % 3), at + Vector3(0, tall * 0.5, 0), Vector3(0.42, tall, 0.42), forest._vary(STONE, 0.04), yaw)
		forest._put(PropFactory.box(), at + Vector3(0, 0.08, 0), Vector3(0.7, 0.16, 0.7), STONE.darkened(0.1), yaw)
		forest._put(PropFactory.blob_lite(1, 0.2), at + Vector3(0.1, tall, 0), Vector3(0.3, 0.12, 0.28), MOSS, i, false)
		forest._add_obstacle(at, 0.45, 2.5)
	# La columna caída, en tres trozos.
	for k in 3:
		var at := r + basis * Vector3(0.6 + k * 0.85, 0.24, 3.0 + k * 0.12)
		forest._put(PropFactory.prism_column(k % 3), at, Vector3(0.38, 0.78, 0.38), forest._vary(STONE, 0.05), yaw + PI * 0.5 + k * 0.08, true, Vector3(PI * 0.5, 0, 0))
	# Arco: dos pilares y el dintel ladeado, apoyado en uno.
	for side: float in [-1.0, 1.0]:
		var at := r + basis * Vector3(side * 1.0, 0, -3.2)
		forest._put(PropFactory.box(), at + Vector3(0, 1.3 - (0.4 if side > 0 else 0.0), 0), Vector3(0.5, 2.6 - (0.8 if side > 0 else 0.0), 0.5), forest._vary(STONE, 0.03), yaw)
		forest._add_obstacle(at, 0.4, 2.6)
	forest._put(PropFactory.box(), r + basis * Vector3(0.1, 2.35, -3.2), Vector3(2.6, 0.36, 0.55), STONE.lightened(0.04), yaw, true, Vector3(0, 0, -0.32))
	for k in 5:
		var at := r + basis * Vector3(-2.8 + k * 1.3, 0.12, 2.6 - (k % 2) * 4.6)
		forest._put(PropFactory.blob_lite(1, 0.2), at, Vector3(0.45, 0.22, 0.4), MOSS.darkened(0.08 * (k % 2)), k, false)


# --- Valle escondido ---------------------------------------------------------------------

## La grieta se tapa con dos matas (sin colisión: se pasa entre las hojas) y dentro hay una
## charca, setas que brillan, flores y un corro de piedras con musgo.
static func _hidden_vale(forest: ForestBuilder) -> void:
	var crack := VALE_CRACK
	for side: float in [-1.0, 1.0]:
		forest._put(PropFactory.blob_lite(1, 0.2), crack + Vector3(side * 0.9, 0.45, 1.6), Vector3(1.1, 0.9, 0.9), Color(0.3, 0.5, 0.28), side, true)
	forest._put(PropFactory.blob_lite(1, 0.2), crack + Vector3(0.1, 0.55, 2.2), Vector3(1.0, 1.0, 0.8), Color(0.34, 0.54, 0.3), 0.0, true)
	var v := VALE
	forest._put_patch(true, v + Vector3(3.2, 0.04, -0.6), Vector3(2.0, 1.0, 1.6), Color.WHITE, 0.6)
	for k in 4:
		var angle := TAU * k / 4.0 + 0.3
		forest._put(PropFactory.reeds(), v + Vector3(3.2, 0, -0.6) + Vector3(cos(angle), 0, sin(angle)) * 2.0, Vector3.ONE, Color.WHITE, angle, false)
	for k in 7:
		var angle := TAU * k / 7.0
		var at := v + Vector3(cos(angle), 0, sin(angle)) * 1.9 + Vector3(-1.6, 0, 0.6)
		forest._put(PropFactory.blob_lite(1, 0.2), at + Vector3(0, 0.25, 0), Vector3(0.32, 0.5, 0.3), forest._vary(STONE, 0.05), angle)
		forest._put(PropFactory.blob_lite(1, 0.2), at + Vector3(0, 0.6, 0), Vector3(0.28, 0.08, 0.26), MOSS, angle, false)
	for k in 5:
		var at := v + Vector3(-4.0 + k * 1.9, 0, -3.4 + (k % 2) * 1.2)
		forest._put(PropFactory.toadstool(Color(0.5, 0.8, 1.0) if k % 2 == 0 else Color(0.75, 0.6, 1.0)), at, Vector3.ONE * (0.6 + (k % 3) * 0.2), Color.WHITE, k, false)
	for k in 10:
		var angle := k * 2.4
		forest._put(PropFactory.flower(), v + Vector3(cos(angle), 0, sin(angle)) * (2.6 + (k % 3)), Vector3.ONE * 1.3, Color(0.95, 0.6, 0.75) if k % 2 == 0 else Color(1.0, 0.9, 0.5), angle, false)
