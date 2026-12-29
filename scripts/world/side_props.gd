class_name SideProps
extends RefCounted
## Piezas del bosque de las secundarias de la v0.60.0 (SideQuests), aparte del
## ForestBuilder (que ya es grande). Lo estático va al lote del bosque (`_put`, un
## material compartido que se tiñe con el color que vuelve); lo que se mueve o se usa son
## nodos propios que el ForestBuilder guarda:
##   - El canal del molino: lecho de piedra de la rueda del molino a la alberca, tres
##     compuertas con palanca y el agua que avanza al abrirlas. La reja de la alberca es un
##     paso de SapSpots (sd_canal) que sube el agua; dentro, la poza se llena.
##   - Los miradores de Sefi: un montículo de piedras con un poste y su cinta azul.
##   - El círculo de la Penumbra: suelo oscuro, seis piedras con runas moradas, la piedra
##     de la Prueba en el centro y la entrada con barrotes (TempleDoor &"open").

const CANAL_STONE := Color(0.5, 0.49, 0.5)
const CANAL_BED := Color(0.38, 0.36, 0.36)
const LOOKOUT_RIBBON := Color(0.3, 0.62, 1.0)
const LOOKOUT_POST := Color(0.5, 0.38, 0.28)
const DUSK_GROUND := Color(0.18, 0.15, 0.22)
const DUSK_STONE := Color(0.3, 0.27, 0.34)
const DUSK_RUNE := Color(0.72, 0.42, 1.0)


## Lo que se mueve o se usa (lo guarda el ForestBuilder).
class Built:
	var canal_gates: Array[Node3D] = []
	var canal_levers: Array[Interactable] = []
	var canal_arms: Array[Node3D] = []
	## Tramos de agua del canal: el 0 sale del molino; el i+1, tras la compuerta i.
	var canal_water: Array[MeshInstance3D] = []
	var pool_water: MeshInstance3D
	## v1.0: el tramo de la reja al pilón (se llena con la poza).
	var inlet_water: MeshInstance3D
	var wheel: Node3D
	var lookouts: Dictionary = {}
	var dusk_stone: Interactable
	var dusk_door: TempleDoor
	var dusk_glow: MeshInstance3D


static func build(forest: ForestBuilder) -> Built:
	var built := Built.new()
	_canal(forest, built)
	for id: StringName in SideQuests.LOOKOUTS:
		_lookout(forest, built, id)
	_dusk_circle(forest, built)
	return built


# --- Canal del molino ------------------------------------------------------------------

static func _canal(forest: ForestBuilder, built: Built) -> void:
	var course := SideQuests.canal_course()
	for i in course.size() - 1:
		var a := course[i]
		var b := course[i + 1]
		var mid := (a + b) * 0.5
		var length := a.distance_to(b)
		var yaw := atan2(b.x - a.x, b.z - a.z)
		# Lecho y dos bordes bajos de piedra.
		forest._put(PropFactory.box(), mid + Vector3(0, 0.03, 0), Vector3(1.2, 0.06, length), CANAL_BED, yaw, false)
		var side := Vector3(cos(yaw), 0, -sin(yaw)) * 0.68
		for s: float in [-1.0, 1.0]:
			forest._put(PropFactory.box(), mid + side * s + Vector3(0, 0.1, 0), Vector3(0.22, 0.2, length), CANAL_STONE, yaw, false)
		var water := MeshInstance3D.new()
		var strip := BoxMesh.new()
		strip.size = Vector3(length, 0.05, 0.8)
		water.mesh = strip
		forest._set_water_kind(water, ForestBuilder.Water.CHANNEL)
		water.set_instance_shader_parameter(&"flow", Vector2(b.x - a.x, b.z - a.z).normalized())
		# v1.0.1: sin su eje, el sombreador lo daba todo por orilla y salía una cinta blanca.
		water.set_instance_shader_parameter(&"origin", mid)
		water.position = mid + Vector3(0, 0.09, 0)
		water.rotation.y = yaw - PI * 0.5
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		water.visible = false
		forest.add_child(water)
		built.canal_water.append(water)
		# Se tiñe con el resto del agua del bosque (gris o viva).
		forest._river_water.append(water)
	for i in SideQuests.CANAL_GATES.size():
		_canal_gate(forest, built, i)
	# v1.0.1: las cuatro compuertas en un lote y las cuatro palancas en otro (MovingLot): eran
	# 24 llamadas, contando contornos y sombras, y son 6.
	var slab := BoxMesh.new()
	slab.size = Vector3(1.4, 0.9, 0.22)
	forest.add_child(MovingLot.create(slab, ToonMaterials.toon(CANAL_STONE.darkened(0.15), 0.25, true), built.canal_gates, Transform3D(Basis.IDENTITY, Vector3(0, 0.45, 0))))
	forest.add_child(MovingLot.create(PropFactory.trunk(), ToonMaterials.toon(ClearingBuilder.DEAD_WOOD, 0.25, true), built.canal_arms, Transform3D(Basis.from_scale(Vector3(0.08, 1.0, 0.08)), Vector3(0, 0.45, 0))))
	# Rueda pequeña junto a la reja de la alberca (la mueve el agua y sube la reja).
	var wheel_at: Vector3 = SideQuests.POOL_WHEEL
	built.wheel = Node3D.new()
	built.wheel.name = "CanalWheel"
	built.wheel.position = wheel_at + Vector3(0, 0.9, 0)
	forest.add_child(built.wheel)
	var wood := ToonMaterials.toon(ClearingBuilder.DEAD_WOOD, 0.25, true)
	var parts: Array = []
	parts.append([PropFactory.trunk(), Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5).scaled(Vector3(0.18, 0.5, 0.18)), Vector3.ZERO), Color.WHITE])
	for k in 6:
		var angle := TAU * k / 6.0
		var box := Basis(Vector3(1, 0, 0), -angle).scaled(Vector3(0.36, 0.7, 0.1))
		parts.append([PropFactory.box(), Transform3D(box, Vector3(0, sin(angle) * 0.55, cos(angle) * 0.55)), Color.WHITE])
	var wheel_mesh := MeshInstance3D.new()
	wheel_mesh.mesh = PropFactory.painted(parts)
	wheel_mesh.material_override = wood
	built.wheel.add_child(wheel_mesh)
	forest._dim_tree(built.wheel)
	forest._add_obstacle(wheel_at, 0.9)
	# La alberca (v1.0): un pilón redondo de piedra labrada al que llega el canal por debajo
	# de la reja. Antes era un corro de piedras suelto, sin nada que lo uniera al canal.
	var pool: Vector3 = SideQuests.POOL_BASIN
	for k in 14:
		var angle := TAU * (k + 0.5) / 14.0
		var rim := pool + Vector3(cos(angle), 0, sin(angle)) * 2.35
		forest._put(PropFactory.box(), rim + Vector3(0, 0.2, 0), Vector3(1.12, 0.4, 0.34), forest._vary(CANAL_STONE, 0.03), PI * 0.5 - angle)
	forest._put(PropFactory.box(), pool + Vector3(0, 0.02, 0), Vector3(4.4, 0.04, 4.4), CANAL_BED, PI * 0.25, false)
	# Tramo final: de la reja al pilón, con su caño de piedra.
	var gate_at: Vector3 = SapSpots.SPOTS[&"sd_canal"]["gate"]
	var toward := (pool - gate_at).normalized()
	var inlet := pool - toward * 2.2
	var inlet_mid := (gate_at + inlet) * 0.5
	var inlet_yaw := atan2(inlet.x - gate_at.x, inlet.z - gate_at.z)
	forest._put(PropFactory.box(), inlet_mid + Vector3(0, 0.03, 0), Vector3(1.2, 0.06, gate_at.distance_to(inlet)), CANAL_BED, inlet_yaw, false)
	var inlet_side := Vector3(cos(inlet_yaw), 0, -sin(inlet_yaw)) * 0.68
	for s: float in [-1.0, 1.0]:
		forest._put(PropFactory.box(), inlet_mid + inlet_side * s + Vector3(0, 0.1, 0), Vector3(0.22, 0.2, gate_at.distance_to(inlet)), CANAL_STONE, inlet_yaw, false)
	forest._put(PropFactory.box(), inlet + Vector3(0, 0.32, 0), Vector3(0.9, 0.18, 0.6), CANAL_STONE.darkened(0.1), inlet_yaw)
	built.inlet_water = MeshInstance3D.new()
	var inlet_strip := BoxMesh.new()
	inlet_strip.size = Vector3(gate_at.distance_to(inlet), 0.05, 0.8)
	built.inlet_water.mesh = inlet_strip
	forest._set_water_kind(built.inlet_water, ForestBuilder.Water.CHANNEL)
	built.inlet_water.set_instance_shader_parameter(&"flow", Vector2(toward.x, toward.z))
	built.inlet_water.set_instance_shader_parameter(&"origin", inlet_mid)
	built.inlet_water.position = inlet_mid + Vector3(0, 0.09, 0)
	built.inlet_water.rotation.y = inlet_yaw - PI * 0.5
	built.inlet_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	built.inlet_water.visible = false
	forest.add_child(built.inlet_water)
	forest._river_water.append(built.inlet_water)
	built.pool_water = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 2.2
	disc.bottom_radius = 2.2
	disc.height = 0.05
	disc.radial_segments = 16
	built.pool_water.mesh = disc
	forest._set_water_kind(built.pool_water, ForestBuilder.Water.POOL)
	built.pool_water.set_instance_shader_parameter(&"origin", pool)
	built.pool_water.set_instance_shader_parameter(&"radius", 2.2)
	built.pool_water.position = pool + Vector3(0, 0.3, 0)
	built.pool_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	built.pool_water.visible = false
	forest.add_child(built.pool_water)
	forest._river_water.append(built.pool_water)
	forest._add_obstacle(pool, 2.2, 0.6)


static func _canal_gate(forest: ForestBuilder, built: Built, i: int) -> void:
	var at: Vector3 = SideQuests.CANAL_GATES[i]
	var course := SideQuests.canal_course()
	var yaw := atan2(course[i + 2].x - course[i].x, course[i + 2].z - course[i].z)
	var across := Vector3(cos(yaw), 0, -sin(yaw))
	var holder := Node3D.new()
	holder.position = at
	holder.rotation.y = yaw
	forest.add_child(holder)
	var gate := Node3D.new()
	holder.add_child(gate)
	built.canal_gates.append(gate)
	for s: float in [-1.0, 1.0]:
		forest._put(PropFactory.prism_column(i % 3), at + across * s * 0.86 + Vector3(0, 0.75, 0), Vector3(0.24, 1.5, 0.24), forest._vary(CANAL_STONE, 0.04))
	# Palanca a un lado, hacia la cámara.
	var lever_at: Vector3 = SideQuests.canal_lever(i)
	forest._put(PropFactory.blob_lite(i % 4, 0.2), lever_at + Vector3(0, 0.25, 0), Vector3(0.42, 0.42, 0.42), forest._vary(CANAL_STONE, 0.03))
	var arm := Node3D.new()
	arm.position = lever_at + Vector3(0, 0.5, 0)
	arm.rotation.z = 0.6
	forest.add_child(arm)
	built.canal_arms.append(arm)
	forest._add_obstacle(lever_at, 0.4, 1.2)
	var lever := Interactable.new()
	lever.name = "CanalLever%d" % i
	lever.prompt = "Abrir la compuerta"
	lever.glint = true
	lever.radius = 1.9
	lever.position = lever_at
	forest.add_child(lever)
	built.canal_levers.append(lever)


## Agua del canal hasta la primera compuerta cerrada (`open`: compuertas abiertas, en
## orden; `running`: el molino gira). La reja y la poza las abre `fill_pool`.
static func show_canal(built: Built, running: bool, open: int, animated: bool) -> void:
	for i in built.canal_water.size():
		var on := running and i <= open
		var water := built.canal_water[i]
		if animated and on and not water.visible:
			water.visible = true
			water.scale.x = 0.02
			water.create_tween().tween_property(water, "scale:x", 1.0, 0.8)
		else:
			water.visible = on
	for i in built.canal_gates.size():
		var up := i < open
		var gate := built.canal_gates[i]
		if animated and up and gate.position.y < 1.0:
			gate.create_tween().tween_property(gate, "position:y", 1.1, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			gate.position.y = 1.1 if up else 0.0
		built.canal_arms[i].rotation.z = -0.6 if up else 0.6
		built.canal_levers[i].enabled = not up


static func fill_pool(built: Built, animated: bool) -> void:
	built.pool_water.visible = true
	built.inlet_water.visible = true
	if animated:
		built.pool_water.scale = Vector3(0.1, 1, 0.1)
		built.pool_water.create_tween().tween_property(built.pool_water, "scale", Vector3.ONE, 2.2).set_trans(Tween.TRANS_QUAD)


# --- Miradores de Sefi -------------------------------------------------------------------

static func _lookout(forest: ForestBuilder, built: Built, id: StringName) -> void:
	var at: Vector3 = SideQuests.LOOKOUTS[id][1]
	# v1.0: en lo alto de su loma (ForestLayout.hills).
	at.y = Ground.height_at(at)
	_lookout_mark(forest, at, id)
	forest._put(PropFactory.trunk(), at + Vector3(-0.5, 0.6, -0.6), Vector3(0.09, 2.2, 0.09), LOOKOUT_POST)
	var flag := MeshInstance3D.new()
	flag.name = "Lookout_%s" % id
	var parts: Array = []
	parts.append([PropFactory.box(), Transform3D(Basis().scaled(Vector3(0.7, 0.36, 0.04)), Vector3(0.36, 0, 0)), LOOKOUT_RIBBON])
	parts.append([PropFactory.cone(3), Transform3D(Basis(Vector3(0, 0, 1), -PI * 0.5).scaled(Vector3(0.2, 0.35, 0.04)), Vector3(0.86, 0, 0)), LOOKOUT_RIBBON])
	flag.mesh = PropFactory.painted(parts)
	flag.material_override = ToonMaterials.vertex_colored(0.3, true)
	flag.position = at + Vector3(-0.5, 2.55, -0.6)
	flag.rotation.y = 0.5
	flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	forest.add_child(flag)
	forest._add_obstacle(at + Vector3(-0.5, 0, -0.6), 0.4, 2.0)
	built.lookouts[id] = flag


## Lo que distingue a cada mirador (v1.0.1), detrás del poste para no tapar al héroe. Antes
## eran seis corros iguales de losas grises.
static func _lookout_mark(forest: ForestBuilder, at: Vector3, id: StringName) -> void:
	var back := at + Vector3(-1.5, 0, -1.3)
	match id:
		&"withered":
			# Un tocón enorme: el árbol viejo del bosque.
			forest._put(PropFactory.stump(), back, Vector3.ONE * 2.1, Color.WHITE, 0.6)
			forest._add_obstacle(back, 0.9, 2.0)
		&"waterfall":
			# Una roca partida en dos.
			forest._put(PropFactory.boulder(0), back + Vector3(-0.35, 0.35, 0.3), Vector3(0.85, 1.3, 0.7), forest._vary(CANAL_STONE, 0.04), 0.4)
			forest._put(PropFactory.boulder(2), back + Vector3(0.55, 0.2, -0.75), Vector3(0.7, 0.8, 0.6), forest._vary(CANAL_STONE, 0.04), 1.9)
			forest._add_obstacle(back, 0.9, 2.0)
		&"fig_glade":
			# Un corro de flores al pie de una piedra con musgo.
			forest._put(PropFactory.boulder(1), back + Vector3(0, 0.15, 0), Vector3(0.75, 0.6, 0.65), forest._vary(CANAL_STONE, 0.04), 0.8)
			for k in 9:
				var angle := TAU * k / 9.0
				forest._put(PropFactory.flower(), back + Vector3(cos(angle), 0, sin(angle)) * (0.95 + 0.15 * (k % 2)), Vector3.ONE * 1.2, [Color(1.0, 0.86, 0.4), Color(0.95, 0.55, 0.62)][k % 2], angle, false)
			forest._add_obstacle(back, 0.7, 2.0)
		&"hollow":
			# Dos setas gigantes, como las de la Hondonada.
			forest._put(PropFactory.giant_mushroom(Color(0.5, 0.42, 0.85)), back, Vector3.ONE * 0.9, Color.WHITE, 0.3)
			forest._put(PropFactory.toadstool(Color(0.5, 0.42, 0.85)), back + Vector3(0.9, 0, -0.5), Vector3.ONE * 1.3, Color.WHITE, 1.2)
			forest._add_obstacle(back, 0.5, 2.0)
	# Cantos que calzan el poste, en todos.
	for k in 3:
		var angle := TAU * k / 3.0 + 0.4
		forest._put(PropFactory.pebble(k), at + Vector3(-0.5 + cos(angle) * 0.22, 0.06, -0.6 + sin(angle) * 0.22), Vector3(0.22, 0.2, 0.2), forest._vary(CANAL_STONE, 0.05), angle)


# --- Círculo de la Penumbra ----------------------------------------------------------------

static func _dusk_circle(forest: ForestBuilder, built: Built) -> void:
	var center: Vector3 = SideQuests.DUSK_CENTER
	# Suelo manchado de Penumbra (siempre oscuro: es lo que queda de ella).
	var ground := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 8.0
	disc.bottom_radius = 8.0
	disc.height = 0.02
	disc.radial_segments = 20
	ground.mesh = disc
	ground.material_override = ToonMaterials.toon(DUSK_GROUND, 0.1, false)
	ground.position = center + Vector3(0, 0.025, 0)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	forest.add_child(ground)
	# Seis piedras con runas, en corro (las runas brillan: material propio compartido).
	var rune := ToonMaterials.toon(DUSK_RUNE, 0.5, false, DUSK_RUNE, 0.9, 0.6)
	var stones: Array = []
	var runes: Array = []
	for k in 6:
		var angle := TAU * k / 6.0 + 0.25
		var spot := Vector3(cos(angle), 0, sin(angle)) * 6.2
		var basis := Basis(Vector3.UP, -angle).scaled(Vector3(0.5, 1.6 + 0.3 * (k % 2), 0.4))
		stones.append([PropFactory.prism_column(k % 3), Transform3D(basis, spot + Vector3(0, 0.8 + 0.15 * (k % 2), 0)), DUSK_STONE])
		var face := Vector3(cos(angle), 0, sin(angle)) * -0.42
		runes.append([PropFactory.box(), Transform3D(Basis(Vector3.UP, -angle).scaled(Vector3(0.08, 0.5, 0.18)), spot + face + Vector3(0, 1.1, 0)), Color.WHITE])
		forest._add_obstacle(center + spot, 0.5, 2.0)
	var stone_mesh := MeshInstance3D.new()
	stone_mesh.mesh = PropFactory.painted(stones)
	stone_mesh.material_override = ToonMaterials.vertex_colored(0.3, true)
	stone_mesh.position = center
	forest.add_child(stone_mesh)
	var rune_mesh := MeshInstance3D.new()
	rune_mesh.mesh = PropFactory.painted(runes)
	rune_mesh.material_override = rune
	rune_mesh.position = center
	rune_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	forest.add_child(rune_mesh)
	# La piedra de la Prueba: obelisco negro con un cristal morado encima.
	var obelisk: Array = []
	obelisk.append([PropFactory.blob_lite(1, 0.2), Transform3D(Basis().scaled(Vector3(1.3, 0.4, 1.3)), Vector3(0, 0.2, 0)), DUSK_STONE.darkened(0.2)])
	obelisk.append([PropFactory.prism_column(0), Transform3D(Basis().scaled(Vector3(0.55, 2.2, 0.55)), Vector3(0, 1.3, 0)), DUSK_STONE.darkened(0.35)])
	var body := MeshInstance3D.new()
	body.mesh = PropFactory.painted(obelisk)
	body.material_override = ToonMaterials.vertex_colored(0.3, true)
	body.position = center
	forest.add_child(body)
	built.dusk_glow = MeshInstance3D.new()
	built.dusk_glow.mesh = PropFactory.crystal()
	built.dusk_glow.material_override = rune
	built.dusk_glow.scale = Vector3(0.45, 0.7, 0.45)
	built.dusk_glow.position = center + Vector3(0, 2.75, 0)
	built.dusk_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	forest.add_child(built.dusk_glow)
	forest._add_obstacle(center, 0.9, 2.6)
	built.dusk_stone = Interactable.new()
	built.dusk_stone.name = "DuskStone"
	built.dusk_stone.prompt = "Tocar la piedra de la Penumbra"
	built.dusk_stone.glint = true
	built.dusk_stone.radius = 2.4
	built.dusk_stone.position = center
	forest.add_child(built.dusk_stone)
	# La entrada: un hueco que se cierra con barrotes mientras dura la Prueba.
	built.dusk_door = TempleDoor.new()
	built.dusk_door.name = "DuskGate"
	built.dusk_door.setup(&"dusk", &"open", Vector3.INF, true)
	built.dusk_door.position = SideQuests.DUSK_GATE
	built.dusk_door.rotation.y = SideQuests.DUSK_GATE_YAW
	forest.add_child(built.dusk_door)
