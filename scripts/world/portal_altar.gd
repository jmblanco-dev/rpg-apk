class_name PortalAltar
extends Node3D
## Altar de portales de la Plaza del Corazón (fase D, docs/STORY.md §6.3): el viaje
## entre regiones. Un arco de piedra con un velo dorado (la luz del Corazón) y, a cada
## lado, tres pilares con el cristal de una región (WorldRegions.ORDER, alternando
## izquierda y derecha desde el arco):
##   - región cerrada: cristal gris, apagado;
##   - abierta: cristal pálido con un poco de su color y un brillo suave;
##   - restaurada: cristal de su color que brilla y un disco de luz en la base.
## El arco se enciende en cuanto hay alguna región abierta. Al cruzarlo se abre el mapa
## del mundo (lo conecta main.gd). Mira hacia +Z (girarlo con rotation.y).

signal interacted(who: Player)

const STONE := Color(0.76, 0.75, 0.76)
const STONE_DARK := Color(0.6, 0.6, 0.66)
const GOLD := Color(1.0, 0.78, 0.3)
const DIM_CRYSTAL := Color(0.55, 0.55, 0.62)
const VEIL := Color(1.0, 0.86, 0.5)
## Pilares en dos alas en V hacia atrás: [x, z] en el espacio del altar (la x se refleja).
const WING := [Vector2(2.15, -0.2), Vector2(2.75, -0.45), Vector2(3.35, -0.7)]
const PYLON_HEIGHT := 1.25

var arch: PortalArch
## id de región → cristal (MeshInstance3D) y su disco de luz.
var crystals: Dictionary = {}
var _halos: Dictionary = {}
## Estado mostrado de cada región (para animar sólo lo que cambia).
var _shown: Dictionary = {}
var _time := 0.0


func _ready() -> void:
	arch = PortalArch.new()
	arch.name = "Arch"
	add_child(arch)
	arch.setup("Altar de portales", VEIL)
	arch.interactable.interacted.connect(func(who: Player) -> void: interacted.emit(who))
	_build_pylons()


func _process(delta: float) -> void:
	_time += delta
	for id: StringName in crystals:
		var crystal: MeshInstance3D = crystals[id]
		var lit: int = _shown.get(id, WorldRegions.State.LOCKED)
		if lit == WorldRegions.State.LOCKED:
			continue
		# Los cristales vivos flotan y giran un poco (los apagados se quedan quietos).
		var phase := float(WorldRegions.ORDER.find(id)) * 1.1
		crystal.position.y = PYLON_HEIGHT + 0.42 + sin(_time * 1.5 + phase) * 0.06
		crystal.rotation.y += delta * (0.9 if lit == WorldRegions.State.RESTORED else 0.4)


## Puntos del suelo (espacio del altar) donde hay un pilar: el escenario pone obstáculos.
static func pylon_points() -> Array[Vector3]:
	var points: Array[Vector3] = []
	for i in WorldRegions.ORDER.size():
		points.append(pylon_point(i))
	return points


## Pilar de la región `index` de WorldRegions.ORDER: pares a la izquierda, impares a la derecha.
static func pylon_point(index: int) -> Vector3:
	var wing: Vector2 = WING[index / 2]
	var side := -1.0 if index % 2 == 0 else 1.0
	return Vector3(wing.x * side, 0.0, wing.y)


## Pone cada cristal según la historia y enciende el arco si hay algo abierto.
## `animated`: lo que cambia ahora se celebra (un estallido de su color).
func refresh(story: StoryProgress, animated: bool = false) -> void:
	var any_open := false
	for id in WorldRegions.ORDER:
		var state := WorldRegions.state(story, id)
		any_open = any_open or (state != WorldRegions.State.LOCKED and WorldRegions.is_built(id))
		if _shown.get(id, -1) == state:
			continue
		var before: int = _shown.get(id, -1)
		_shown[id] = state
		_paint(id, state)
		if animated and before != -1 and is_inside_tree():
			var at := (crystals[id] as MeshInstance3D).global_position
			var tint := WorldRegions.color(id)
			CombatFX.burst(at, Color(tint.r * 1.6, tint.g * 1.6, tint.b * 1.6), 20, 3.0, 0.1, 0.7, 0.0, 180.0)
	if any_open and not arch.lit:
		arch.light(animated)


## El altar como objetivo del minimapa (toca cruzar a alguna región).
func set_objective(on: bool) -> void:
	for child in arch.interactable.get_children():
		if child is MinimapMarker:
			child.kind = MinimapMarker.Kind.OBJECTIVE if on else MinimapMarker.Kind.POINT_OF_INTEREST
			child.pin_to_edge = on


func state_of(id: StringName) -> int:
	return _shown.get(id, WorldRegions.State.LOCKED)


func _paint(id: StringName, state: WorldRegions.State) -> void:
	var crystal: MeshInstance3D = crystals[id]
	var tint := WorldRegions.color(id)
	var halo: MeshInstance3D = _halos[id]
	match state:
		WorldRegions.State.RESTORED:
			crystal.material_override = ToonMaterials.toon(tint, 0.5, true, tint, 1.0, 0.7)
			crystal.scale = Vector3(0.24, 0.42, 0.24)
			halo.visible = true
		WorldRegions.State.OPEN:
			var pale := DIM_CRYSTAL.lerp(tint, 0.4)
			crystal.material_override = ToonMaterials.toon(pale, 0.45, true, tint, 0.3, 0.6)
			crystal.scale = Vector3(0.2, 0.36, 0.2)
			halo.visible = false
		_:
			crystal.material_override = ToonMaterials.toon(DIM_CRYSTAL, 0.3, true)
			crystal.scale = Vector3(0.18, 0.32, 0.18)
			crystal.position.y = PYLON_HEIGHT + 0.36
			crystal.rotation.y = 0.0
			halo.visible = false


func _build_pylons() -> void:
	var stones: Array = []
	var trims: Array = []
	# Losa redonda bajo el arco y las dos alas.
	stones.append([PropFactory.flagstone(), Transform3D(Basis.from_scale(Vector3(3.8, 0.08, 1.05)), Vector3(0, 0.04, -0.45))])
	for i in WorldRegions.ORDER.size():
		var id: StringName = WorldRegions.ORDER[i]
		var base := pylon_point(i)
		stones.append([PropFactory.box(), Transform3D(Basis.from_scale(Vector3(0.62, 0.22, 0.62)), base + Vector3(0, 0.11, 0))])
		stones.append([PropFactory.prism_column(i % 3), Transform3D(Basis.from_scale(Vector3(0.22, PYLON_HEIGHT, 0.22)), base + Vector3(0, 0.22 + PYLON_HEIGHT * 0.5 - 0.1, 0))])
		# Cuenco dorado que sostiene el cristal.
		trims.append([PropFactory.prism_column(1), Transform3D(Basis.from_scale(Vector3(0.3, 0.1, 0.3)), base + Vector3(0, PYLON_HEIGHT + 0.12, 0))])
		var crystal := MeshInstance3D.new()
		crystal.name = "Crystal_%s" % id
		crystal.mesh = PropFactory.crystal()
		crystal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		crystal.position = base + Vector3(0, PYLON_HEIGHT + 0.36, 0)
		add_child(crystal)
		crystals[id] = crystal
		var halo := MeshInstance3D.new()
		halo.name = "Halo_%s" % id
		var disc := CylinderMesh.new()
		disc.top_radius = 0.75
		disc.bottom_radius = 0.75
		disc.height = 0.01
		disc.radial_segments = 16
		halo.mesh = disc
		var tint := WorldRegions.color(id)
		halo.material_override = ToonMaterials.unshaded(Color(tint.r, tint.g, tint.b, 0.28), true, true)
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halo.position = base + Vector3(0, 0.24, 0)
		halo.visible = false
		add_child(halo)
		_halos[id] = halo
		_paint(id, WorldRegions.State.LOCKED)
	_add_mesh(PropFactory.merge(stones), ToonMaterials.toon(STONE, 0.25, true))
	_add_mesh(PropFactory.merge(trims), ToonMaterials.toon(GOLD, 0.4, true, Color.BLACK, 1.0, 0.6))


func _add_mesh(mesh: Mesh, material: Material) -> void:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	add_child(instance)
