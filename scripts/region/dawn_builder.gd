class_name DawnBuilder
extends InteriorBuilder
## La Cámara del Alba (v1.2, RegionOne.DAWN): la sala secreta bajo la aldea que se abre al
## recomponer el Espejo del Alba (DawnMirror). Una rotonda de piedra clara: doce estelas en
## corro (una por cada Lumenari que rompió el espejo), el espejo entero al fondo, de pie
## sobre tres gradas, y el cofre legendario a su lado. Sin enemigos ni fogata.

const STONE_FLOOR := [Color(0.5, 0.44, 0.4), Color(0.58, 0.5, 0.44), Color(0.42, 0.37, 0.35), Color(0.3, 0.26, 0.27), Color(0.66, 0.58, 0.5), Color(0.72, 0.64, 0.54), Color(0.5, 0.45, 0.42)]
const WALL := Color(0.56, 0.46, 0.48)
const STELE := Color(0.74, 0.7, 0.66)
const STELE_DARK := Color(0.5, 0.46, 0.46)
const GOLD := Color(1.0, 0.78, 0.3)
const SHARD := Color(1.0, 0.6, 0.85)
const DAWN := Color(1.0, 0.84, 0.6)

## El espejo: se mira (la escena, la primera vez).
var mirror: Interactable
var _mirror_glow: MeshInstance3D
var _pulse := 0.0


func build() -> void:
	_batch.shadow_whole = true
	half_size = RegionOne.DAWN_HALF
	_place = RegionOne.DAWN
	_floor = 0
	floor_colors.assign(STONE_FLOOR)
	moss_color = Color(0.5, 0.42, 0.36)
	wall_color = WALL
	shaped = true
	_begin(127)
	_build_exit(RegionOne.DAWN_ENTRY, "Subir a la aldea", Color(1.0, 0.85, 0.6), PI * 0.25, &"exit_cave")
	_build_mirror()
	_build_steles()
	_shape_outline()
	_batch.commit(self)
	_add_light(Vector3(0, 3.8, 0), Color(1.0, 0.86, 0.72), 0.9, 13.0)
	_add_light(RegionOne.DAWN_MIRROR + Vector3(1.4, 2.4, 1.4), Color(1.0, 0.8, 0.6), 1.1, 8.0)
	var motes := _make_particles(int(16 * decor_density), 6.0, Color(1.3, 1.0, 0.7), 0.04)
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	motes.emission_sphere_radius = RegionOne.DAWN_RADIUS - 2.5
	motes.position = Vector3(0, 1.6, 0)
	motes.gravity = Vector3(0, 0.05, 0)
	add_child(motes)


func arrival_point() -> Vector3:
	return RegionOne.DAWN_ENTRY + Vector3(-2.0, 0, -2.0)


func outline_distance(point: Vector2) -> float:
	return point.length() - RegionOne.DAWN_RADIUS + _wobble(point) * 0.4


func _process(delta: float) -> void:
	_pulse += delta
	if _mirror_glow:
		_mirror_glow.scale = Vector3(1.0, 1.0, 1.3) * (1.0 + sin(_pulse * 1.4) * 0.015)


## El espejo entero, de pie sobre tres gradas y recostado hacia quien entra.
func _build_mirror() -> void:
	var at := RegionOne.DAWN_MIRROR
	var facing := atan2(-at.x, -at.z)
	var turn := Basis(Vector3.UP, facing)
	var local := func(offset: Vector3) -> Vector3: return at + turn * offset
	for k in 3:
		_put(PropFactory.box(), local.call(Vector3(0, 0.1 + k * 0.2, -0.3 * k)), Vector3(4.4 - k * 0.8, 0.2, 3.0 - k * 0.6), _vary(STELE_DARK.lightened(k * 0.08), 0.02), facing, false)
	var face := Node3D.new()
	face.position = local.call(Vector3(0, 0.6, -0.7))
	face.rotation = Vector3(-0.42, facing, 0)
	add_child(face)
	var ring: Array = []
	for k in 14:
		var angle := TAU * k / 14.0
		ring.append([PropFactory.box(), Transform3D(Basis(Vector3.BACK, angle + PI * 0.5) * Basis.from_scale(Vector3(0.72, 0.34, 0.4)), Vector3(cos(angle) * 1.3, 1.75 + sin(angle) * 1.7, 0)), STELE if k % 2 == 0 else STELE_DARK])
	ring.append([PropFactory.crystal(), Transform3D(Basis.from_scale(Vector3(0.3, 0.6, 0.3)), Vector3(0, 3.8, 0)), GOLD])
	var rim := MeshInstance3D.new()
	rim.mesh = PropFactory.painted(ring)
	rim.material_override = ToonMaterials.vertex_colored(0.3, true)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	face.add_child(rim)
	_mirror_glow = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.2
	disc.bottom_radius = 1.2
	disc.height = 0.05
	disc.radial_segments = 20
	_mirror_glow.mesh = disc
	_mirror_glow.material_override = ToonMaterials.unshaded(DAWN)
	_mirror_glow.rotation.x = PI * 0.5
	_mirror_glow.scale = Vector3(1.0, 1.0, 1.3)
	_mirror_glow.position = Vector3(0, 1.75, 0.02)
	_mirror_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	face.add_child(_mirror_glow)
	_box_collider(local.call(Vector3(0, 1.5, -0.6)), Vector3(3.4, 3.0, 1.6))
	obstacles.append({"position": local.call(Vector3(0, 0, -0.6)), "radius": 2.0})
	mirror = Interactable.new()
	mirror.name = "DawnMirror"
	mirror.prompt = "Mirar el Espejo del Alba"
	mirror.radius = 2.6
	mirror.glint = true
	mirror.position = local.call(Vector3(0, 0, 1.9))
	add_child(mirror)


## Doce estelas en corro, cada una con su esquirla engarzada. Dejan libre la salida.
func _build_steles() -> void:
	var shards: Array = []
	var skip := atan2(RegionOne.DAWN_ENTRY.z, RegionOne.DAWN_ENTRY.x)
	var back := atan2(RegionOne.DAWN_MIRROR.z, RegionOne.DAWN_MIRROR.x)
	var placed := 0
	var k := 0
	while placed < 12 and k < 40:
		var angle := skip + 0.5 + (TAU - 1.0) * (k + 0.5) / 14.0
		k += 1
		if absf(angle_difference(angle, back)) < 0.42:
			continue
		var at := Vector3(cos(angle), 0, sin(angle)) * (RegionOne.DAWN_RADIUS - 1.5)
		var yaw := atan2(-at.x, -at.z)
		var height := 1.9 + 0.25 * (placed % 3)
		_put(PropFactory.prism_column(placed % 2), at + Vector3(0, height * 0.5, 0), Vector3(0.5, height, 0.4), _vary(STELE, 0.03), yaw)
		_put(PropFactory.box(), at + Vector3(0, 0.1, 0), Vector3(0.9, 0.2, 0.8), _vary(STELE_DARK, 0.02), yaw, false)
		var inward := -at.normalized()
		shards.append([PropFactory.crystal(), Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(0.14, 0.26, 0.08)), at + inward * 0.24 + Vector3(0, height * 0.72, 0))])
		_add_obstacle(at, 0.5)
		placed += 1
	var gems := MeshInstance3D.new()
	gems.name = "SteleShards"
	gems.mesh = PropFactory.merge(shards)
	gems.material_override = ToonMaterials.toon(SHARD, 0.5, false, SHARD, 0.9, 0.7)
	gems.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(gems)
