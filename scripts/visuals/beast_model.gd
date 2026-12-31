class_name BeastModel
extends Node3D
## Modelos procedurales de los enemigos de v0.48 (sin descargas): Lobo de ceniza,
## Escarabajo acorazado, Champiñón saltarín y Espectro de raíz. Misma interfaz que
## SlimeModel (rig, flash, set_overlay, apply_data). Mira hacia +Z.
##
## Pivotes para BeastAnimator: `body` (tronco), `head`, `legs` (balancean al andar,
## en pares alternos) y `tail` / `arms` según la forma.

enum Shape { WOLF, BEETLE, SHROOM, WRAITH, SENTINEL }

@export var shape: Shape = Shape.WOLF

var rig: Node3D
var body: Node3D
var head: Node3D
var tail: Node3D
var legs: Array[Node3D] = []
var arms: Array[Node3D] = []

var _meshes: Array[MeshInstance3D] = []
var _main := Color(0.35, 0.33, 0.36)
var _accent := Color(1.0, 0.55, 0.2)
var _leader := false
var _built := false


func _ready() -> void:
	# v1.0: dentro de un enemigo no se monta aquí: Enemy._ready llama a apply_data justo
	# después con sus colores, y se montaba dos veces (la mitad del coste de cada enemigo).
	if not _built and not get_parent() is Enemy:
		_build()


func apply_data(data: EnemyData) -> void:
	_main = data.body_color
	_accent = data.accent_color
	_leader = data.leader
	if _built:
		for child in get_children():
			child.free()
		_meshes.clear()
		legs.clear()
		arms.clear()
	_build()


func get_meshes() -> Array[MeshInstance3D]:
	return _meshes


func flash(color: Color, duration: float) -> void:
	set_overlay(ToonMaterials.flash(color))
	await get_tree().create_timer(duration, false).timeout
	if is_inside_tree():
		set_overlay(null)


func set_overlay(material: Material) -> void:
	for mesh in _meshes:
		mesh.material_overlay = material


func _build() -> void:
	_build_parts()
	# v1.0.1: todas las piezas en una malla, con lo propio de cada una en el vértice.
	_meshes = ModelMerger.whole(self, _meshes)


func _build_parts() -> void:
	_built = true
	rig = _pivot(self, "Rig", Vector3.ZERO)
	match shape:
		Shape.WOLF:
			add_child(ToonMaterials.make_blob_shadow(0.7))
			_build_wolf()
		Shape.BEETLE:
			add_child(ToonMaterials.make_blob_shadow(0.95))
			_build_beetle()
		Shape.SHROOM:
			add_child(ToonMaterials.make_blob_shadow(0.45))
			_build_shroom()
		Shape.WRAITH:
			add_child(ToonMaterials.make_blob_shadow(0.6))
			_build_wraith()
		Shape.SENTINEL:
			add_child(ToonMaterials.make_blob_shadow(0.8))
			_build_sentinel()
	# El Centinela no lleva corona: su pebetero ya lo señala.
	if _leader and shape != Shape.SENTINEL:
		_build_crown()


## Jefe de grupo (v0.54.0): corona de cinco púas de brasa dorada sobre la cabeza; se lee de
## lejos y no se confunde con las brasas del lomo del lobo.
const CROWN := Color(1.0, 0.78, 0.3)
const CROWN_HEIGHT := {Shape.WOLF: 0.2, Shape.BEETLE: 0.22, Shape.SHROOM: 0.52, Shape.WRAITH: 0.32}
const CROWN_RADIUS := {Shape.WOLF: 0.14, Shape.BEETLE: 0.17, Shape.SHROOM: 0.2, Shape.WRAITH: 0.17}


func _build_crown() -> void:
	var gold := ToonMaterials.toon(CROWN, 0.4, true, CROWN, 0.9, 0.6)
	var crown := _pivot(head, "Crown", Vector3(0, CROWN_HEIGHT[shape], 0))
	var radius: float = CROWN_RADIUS[shape]
	_part(crown, _cylinder_ring(radius), gold, Vector3.ZERO)
	for i in 5:
		var angle := TAU * i / 5.0
		_part(crown, _cone(0.045, 0.2 if i % 2 == 0 else 0.14), gold, Vector3(cos(angle) * radius, 0.08, sin(angle) * radius), Vector3.ONE, Vector3(sin(angle) * 0.25, 0, -cos(angle) * 0.25))


static func _cylinder_ring(radius: float) -> Mesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius * 1.08
	mesh.height = 0.06
	mesh.radial_segments = 10
	mesh.rings = 1
	return mesh


# --- Lobo de ceniza: cuerpo gris ceniza, brasas en el lomo y ojos encendidos --------

func _build_wolf() -> void:
	var fur := ToonMaterials.toon(_main, 0.35, true)
	var dark := ToonMaterials.toon(_main.darkened(0.35), 0.3, true)
	var ember := ToonMaterials.toon(_accent, 0.2, false, _accent, 1.6)
	body = _pivot(rig, "Body", Vector3(0, 0.62, 0))
	_part(body, _capsule(0.27, 1.05), fur, Vector3.ZERO, Vector3(1.0, 0.95, 1.0), Vector3(PI / 2, 0, 0))
	# Pecho más ancho y lomo con brasas.
	_part(body, SlimeModel._sphere(0.32, 12), fur, Vector3(0, 0.04, 0.28), Vector3(1.0, 1.0, 1.0))
	for i in 4:
		_part(body, SlimeModel._sphere(0.07, 8), ember, Vector3(0.13 * (1 if i % 2 == 0 else -1), 0.24, 0.25 - i * 0.18), Vector3(1.0, 0.6, 1.4))
	# v1.2: lomo erizado, pechera clara y grupa: deja de ser una cápsula con patas.
	var pale := ToonMaterials.toon(_main.lightened(0.3), 0.35, true)
	for i in 5:
		_part(body, _cone(0.075, 0.3 - absf(i - 1.0) * 0.035), dark, Vector3(0, 0.33, 0.42 - i * 0.2), Vector3(0.7, 1.0, 1.3), Vector3(-0.55, 0, 0))
	_part(body, SlimeModel._sphere(0.2, 8), pale, Vector3(0, -0.12, 0.42), Vector3(1.1, 1.0, 0.9))
	_part(body, SlimeModel._sphere(0.27, 8), fur, Vector3(0, 0.02, -0.36))
	head = _pivot(body, "Head", Vector3(0, 0.18, 0.55))
	_part(head, SlimeModel._sphere(0.24, 12), fur, Vector3.ZERO, Vector3(1.0, 0.92, 1.05))
	_part(head, _capsule(0.1, 0.34), dark, Vector3(0, -0.06, 0.24), Vector3(1.0, 1.0, 1.0), Vector3(PI / 2, 0, 0))
	_part(head, SlimeModel._sphere(0.05, 8), ToonMaterials.unshaded(Color(0.08, 0.06, 0.08)), Vector3(0, -0.02, 0.41))
	for side in [-1.0, 1.0]:
		_part(head, _cone(0.1, 0.3), dark, Vector3(0.14 * side, 0.24, -0.04), Vector3.ONE, Vector3(-0.2, 0, -0.35 * side))
		_part(head, SlimeModel._sphere(0.05, 8), ToonMaterials.unshaded(_accent.lightened(0.3)), Vector3(0.1 * side, 0.06, 0.2), Vector3(1.0, 0.7, 0.6))
		# Ceño, carrillos de pelo y colmillos.
		_part(head, _box(Vector3(0.13, 0.035, 0.05)), dark, Vector3(0.1 * side, 0.125, 0.2), Vector3.ONE, Vector3(0, 0, 0.45 * side))
		_part(head, _cone(0.075, 0.24), pale, Vector3(0.23 * side, -0.06, -0.02), Vector3.ONE, Vector3(0, 0, -side * (PI * 0.5 + 0.35)))
		_part(head, _cone(0.028, 0.1), ToonMaterials.unshaded(Color(1.0, 0.97, 0.9)), Vector3(0.06 * side, -0.13, 0.36), Vector3.ONE, Vector3(PI, 0, 0))
	# Mandíbula entreabierta.
	_part(head, _box(Vector3(0.13, 0.05, 0.28)), dark, Vector3(0, -0.2, 0.22), Vector3.ONE, Vector3(0.28, 0, 0))
	tail = _pivot(body, "Tail", Vector3(0, 0.12, -0.55))
	_part(tail, _cone(0.14, 0.5), dark, Vector3(0, 0.08, -0.2), Vector3.ONE, Vector3(-2.2, 0, 0))
	_part(tail, _cone(0.11, 0.42), fur, Vector3(0, 0.27, -0.44), Vector3.ONE, Vector3(-1.2, 0, 0))
	_part(tail, SlimeModel._sphere(0.08, 8), ember, Vector3(0, 0.36, -0.66))
	for at: Vector3 in [Vector3(0.17, 0.5, 0.36), Vector3(-0.17, 0.5, -0.34), Vector3(-0.17, 0.5, 0.36), Vector3(0.17, 0.5, -0.34)]:
		var leg := _pivot(rig, "Leg", at)
		_part(leg, _capsule(0.075, 0.5), dark, Vector3(0, -0.24, 0))
		# Zarpa clara.
		_part(leg, SlimeModel._sphere(0.09, 6), pale, Vector3(0, -0.46, 0.04), Vector3(1.0, 0.6, 1.35))
		legs.append(leg)


# --- Escarabajo acorazado: caparazón abombado de bronce, cuerno y seis patas ------

func _build_beetle() -> void:
	var shell := ToonMaterials.toon(_main, 0.5, true, Color.BLACK, 1.0, 0.5)
	var under := ToonMaterials.toon(_main.darkened(0.45), 0.3, true)
	var stripe := ToonMaterials.toon(_accent, 0.4, false, Color.BLACK, 1.0, 0.4)
	body = _pivot(rig, "Body", Vector3(0, 0.55, 0))
	_part(body, SlimeModel._sphere(0.78, 16), shell, Vector3(0, 0.05, -0.05), Vector3(1.0, 0.68, 1.2))
	# v1.2: el caparazón va en placas (tres juntas oscuras), con púas en el borde y un
	# escudo tras la cabeza: deja de ser un óvalo liso.
	var seam := ToonMaterials.toon(_main.darkened(0.4), 0.3, false)
	# La junta es un disco: su perfil lo dan los anillos, no los lados.
	var disc := SphereMesh.new()
	disc.radius = 0.78
	disc.height = 1.56
	disc.radial_segments = 6
	disc.rings = 8
	for d: float in [0.36, -0.04, -0.46]:
		var f := sqrt(1.0 - pow(d / 0.936, 2.0))
		_part(body, disc, seam, Vector3(0, 0.05, -0.05 + d), Vector3(1.012 * f, 0.7 * f, 0.035))
		var g := sqrt(1.0 - pow((d - 0.2) / 0.936, 2.0))
		for side in [-1.0, 1.0]:
			_part(body, _cone(0.1, 0.42), stripe, Vector3(0.86 * g * side, 0.06, -0.25 + d), Vector3.ONE, Vector3(0, 0, -side * (PI * 0.5 - 0.3)))
	_part(body, SlimeModel._sphere(0.5, 10), under, Vector3(0, 0.14, 0.62), Vector3(1.2, 0.62, 0.55))
	_part(body, SlimeModel._sphere(0.72, 18), under, Vector3(0, -0.12, -0.05), Vector3(1.02, 0.35, 1.15))
	# Línea entre los élitros y motas claras.
	_part(body, _box(Vector3(0.06, 0.08, 1.5)), stripe, Vector3(0, 0.55, -0.05), Vector3.ONE, Vector3(0.12, 0, 0))
	for at: Vector3 in [Vector3(0.36, 0.42, 0.2), Vector3(-0.36, 0.42, 0.2), Vector3(0.4, 0.35, -0.35), Vector3(-0.4, 0.35, -0.35)]:
		_part(body, SlimeModel._sphere(0.1, 8), stripe, at, Vector3(1.0, 0.5, 1.0))
	head = _pivot(body, "Head", Vector3(0, -0.02, 0.86))
	_part(head, SlimeModel._sphere(0.3, 14), under, Vector3.ZERO, Vector3(1.1, 0.8, 0.9))
	# Cuerno hacia delante y arriba.
	_part(head, _cone(0.13, 0.66), stripe, Vector3(0, 0.22, 0.24), Vector3.ONE, Vector3(1.0, 0, 0))
	for side in [-1.0, 1.0]:
		_part(head, SlimeModel._sphere(0.06, 8), ToonMaterials.unshaded(Color(1.0, 0.85, 0.35)), Vector3(0.17 * side, 0.06, 0.2))
		# Cuerno en horquilla y mandíbulas.
		_part(head, _cone(0.06, 0.32), stripe, Vector3(0.09 * side, 0.44, 0.46), Vector3.ONE, Vector3(0.5, 0, -0.75 * side))
		_part(head, _cone(0.055, 0.26), under, Vector3(0.13 * side, -0.1, 0.3), Vector3.ONE, Vector3(PI * 0.5, 0, 0.35 * side))
	for i in 3:
		for side in [-1.0, 1.0]:
			var leg := _pivot(rig, "Leg", Vector3(0.6 * side, 0.35, 0.4 - i * 0.42))
			_part(leg, _capsule(0.06, 0.55), under, Vector3(0.16 * side, -0.16, 0), Vector3.ONE, Vector3(0, 0, 0.9 * side))
			legs.append(leg)


# --- Champiñón saltarín: sombrero de campana anaranjado y patitas -----------------

func _build_shroom() -> void:
	var stem_material := ToonMaterials.toon(_accent, 0.35, true)
	var cap_material := ToonMaterials.toon(_main, 0.5, true, Color.BLACK, 1.0, 0.4)
	var dark := ToonMaterials.unshaded(Color(0.1, 0.06, 0.1))
	body = _pivot(rig, "Body", Vector3(0, 0.1, 0))
	_part(body, _capsule(0.24, 0.62), stem_material, Vector3(0, 0.3, 0), Vector3(1.0, 1.0, 0.92))
	for side in [-1.0, 1.0]:
		_part(body, SlimeModel._sphere(0.06, 8), dark, Vector3(0.09 * side, 0.38, 0.21), Vector3(1.0, 1.3, 0.5))
	_part(body, _box(Vector3(0.14, 0.03, 0.04)), dark, Vector3(0, 0.27, 0.22), Vector3.ONE, Vector3(0, 0, 0))
	head = _pivot(body, "Head", Vector3(0, 0.62, 0))
	_part(head, SlimeModel._sphere(0.46, 18), cap_material, Vector3(0, 0.12, 0), Vector3(1.0, 0.85, 1.0))
	var spot := ToonMaterials.toon(Color(1.0, 0.96, 0.85), 0.2, false)
	for at: Vector3 in [Vector3(0, 0.5, 0.0), Vector3(0.28, 0.32, 0.16), Vector3(-0.3, 0.3, 0.12), Vector3(0.1, 0.28, -0.34), Vector3(-0.15, 0.34, 0.3)]:
		_part(head, SlimeModel._sphere(0.08, 8), spot, Vector3.ZERO).transform = MushroomModel.spot_on(at, Vector3(0, 0.12, 0), Vector3(0.46, 0.391, 0.46))
	for side in [-1.0, 1.0]:
		var leg := _pivot(rig, "Leg", Vector3(0.13 * side, 0.08, 0.03))
		_part(leg, SlimeModel._sphere(0.1, 10), ToonMaterials.toon(_accent.darkened(0.25), 0.3, true), Vector3.ZERO, Vector3(1.0, 0.7, 1.3))
		legs.append(leg)


# --- Espectro de raíz: tronco retorcido que sale del suelo, ojos verdes y látigos --

func _build_wraith() -> void:
	var bark := ToonMaterials.toon(_main, 0.3, true)
	var bark_dark := ToonMaterials.toon(_main.darkened(0.3), 0.25, true)
	var glow := ToonMaterials.toon(_accent, 0.1, false, _accent, 2.0)
	body = _pivot(rig, "Body", Vector3(0, 0.0, 0))
	# Base de raíces que se hunden en la tierra.
	for i in 7:
		var angle := TAU * i / 7.0 + 0.2
		_part(body, _cone(0.14, 0.95 if i % 2 == 0 else 0.7), bark_dark if i % 2 == 0 else bark, Vector3(cos(angle) * 0.42, 0.12, sin(angle) * 0.42), Vector3.ONE, Vector3(sin(angle) * 1.25, 0, -cos(angle) * 1.25))
	# Tronco en tramos que se estrechan y se tuercen.
	var widths := [0.38, 0.32, 0.26]
	for i in widths.size():
		var segment := CylinderMesh.new()
		segment.top_radius = widths[i] * 0.85
		segment.bottom_radius = widths[i]
		segment.height = 0.55
		segment.radial_segments = 8
		segment.rings = 1
		_part(body, segment, bark if i % 2 == 0 else bark_dark, Vector3(0.04 * (i - 1), 0.4 + i * 0.48, 0), Vector3.ONE, Vector3(0, i * 0.5, 0.08 * (1 - i)))
	# v1.2: hueco en el pecho con un corazón de luz, hombros con tocones rotos, cara hundida
	# y copa astillada: deja de ser un poste con dos ojos.
	var hollow := ToonMaterials.unshaded(Color(0.07, 0.05, 0.06))
	_part(body, SlimeModel._sphere(0.17, 8), hollow, Vector3(0, 1.02, 0.25), Vector3(1.0, 1.35, 0.4))
	_part(body, SlimeModel._sphere(0.085, 6), glow, Vector3(0, 1.02, 0.29))
	for side in [-1.0, 1.0]:
		_part(body, SlimeModel._sphere(0.19, 6), bark_dark, Vector3(0.31 * side, 1.3, 0.02), Vector3(1.2, 0.9, 1.0))
		_part(body, _cone(0.08, 0.46), bark, Vector3(0.46 * side, 1.52, -0.06), Vector3.ONE, Vector3(-0.2, 0, -0.75 * side))
	head = _pivot(body, "Head", Vector3(0, 1.62, 0.02))
	_part(head, SlimeModel._sphere(0.3, 12), bark, Vector3.ZERO, Vector3(1.0, 1.15, 0.9))
	_part(head, SlimeModel._sphere(0.22, 8), hollow, Vector3(0, 0.0, 0.17), Vector3(1.05, 1.0, 0.5))
	for side in [-1.0, 1.0]:
		_part(head, SlimeModel._sphere(0.085, 8), glow, Vector3(0.11 * side, 0.05, 0.26), Vector3(1.0, 1.4, 0.5), Vector3(0, 0, 0.3 * side))
		_part(head, _box(Vector3(0.07, 0.035, 0.04)), glow, Vector3(0.05 * side, -0.15, 0.27), Vector3.ONE, Vector3(0, 0, 0.5 * side))
	for i in 5:
		var angle := TAU * i / 5.0 + PI * 0.5 + 0.63
		_part(head, _cone(0.07, 0.42 if i % 2 == 0 else 0.28), bark_dark, Vector3(cos(angle) * 0.2, 0.36, sin(angle) * 0.17), Vector3.ONE, Vector3(sin(angle) * 0.4, 0, -cos(angle) * 0.4))
	# Látigos: tres tramos que el animador ondula.
	for side in [-1.0, 1.0]:
		var arm := _pivot(body, "Arm", Vector3(0.3 * side, 1.25, 0.05))
		var link := arm
		for k in 3:
			var piece := _pivot(link, "Whip", Vector3(0, 0, 0) if k == 0 else Vector3(0, -0.3, 0))
			_part(piece, _capsule(0.08 - k * 0.014, 0.36), bark_dark if k < 2 else bark, Vector3(0, -0.15, 0))
			link = piece
		# Garra: una yema de luz y tres uñas.
		_part(link, SlimeModel._sphere(0.07, 6), glow, Vector3(0, -0.34, 0))
		for claw in 3:
			var spread := (claw - 1) * 0.5
			_part(link, _cone(0.03, 0.2), bark_dark, Vector3(sin(spread) * 0.07, -0.44, 0.03), Vector3.ONE, Vector3(PI - 0.3, 0, spread))
		arm.rotation.z = 0.5 * side
		arms.append(arm)


# --- Centinela de ceniza (v1.2, Túmulo): una urna funeraria que anda, con un pebetero
# encendido por cabeza y dos cadenas con incensario. Usa el esqueleto del espectro
# (cuerpo que brota del suelo, `arms` de tres tramos «Whip») para compartir su animación.

func _build_sentinel() -> void:
	var ash := ToonMaterials.toon(_main, 0.35, true)
	var iron := ToonMaterials.toon(_main.darkened(0.55), 0.3, true)
	var bone := ToonMaterials.toon(_main.lightened(0.45), 0.3, true)
	var ember := ToonMaterials.toon(_accent, 0.1, false, _accent, 1.6)
	body = _pivot(rig, "Body", Vector3.ZERO)
	# Losas rotas alrededor del pie: la tumba de la que sale.
	for i in 5:
		var angle := TAU * i / 5.0 + 0.3
		_part(body, _box(Vector3(0.34, 0.5, 0.1)), iron, Vector3(cos(angle) * 0.5, 0.14, sin(angle) * 0.5), Vector3.ONE, Vector3(sin(angle) * 0.7, -angle, -cos(angle) * 0.7))
	# Urna: pie estrecho, panza ancha y cuello, con dos aros de hierro.
	_part(body, _tube(0.42, 0.3, 0.5), ash, Vector3(0, 0.3, 0))
	_part(body, SlimeModel._sphere(0.52, 12), ash, Vector3(0, 0.85, 0), Vector3(1.0, 0.82, 1.0))
	_part(body, _tube(0.3, 0.44, 0.4), ash, Vector3(0, 1.3, 0))
	_part(body, _tube(0.45, 0.45, 0.08), iron, Vector3(0, 0.52, 0))
	_part(body, _tube(0.42, 0.44, 0.08), iron, Vector3(0, 1.16, 0))
	# Grieta de brasa en la panza: lo de dentro sigue ardiendo.
	_part(body, _box(Vector3(0.07, 0.5, 0.06)), ember, Vector3(0.02, 0.86, 0.5), Vector3.ONE, Vector3(0, 0, 0.12))
	_part(body, _box(Vector3(0.06, 0.24, 0.06)), ember, Vector3(0.13, 0.98, 0.47), Vector3.ONE, Vector3(0, 0.25, -0.7))
	_part(body, _box(Vector3(0.06, 0.2, 0.06)), ember, Vector3(-0.1, 0.74, 0.47), Vector3.ONE, Vector3(0, -0.25, 0.8))
	# Hombreras de hierro: dan la silueta ancha.
	for side in [-1.0, 1.0]:
		_part(body, SlimeModel._sphere(0.24, 8), iron, Vector3(0.5 * side, 1.36, 0), Vector3(1.15, 0.7, 1.0), Vector3(0, 0, -0.35 * side))
	# Cabeza: máscara de hueso bajo un pebetero con llama.
	head = _pivot(body, "Head", Vector3(0, 1.66, 0.02))
	_part(head, SlimeModel._sphere(0.25, 12), bone, Vector3(0, 0.02, 0.03), Vector3(0.95, 1.15, 0.85))
	for side in [-1.0, 1.0]:
		_part(head, SlimeModel._sphere(0.06, 8), ember, Vector3(0.1 * side, 0.06, 0.22), Vector3(1.3, 0.6, 0.5), Vector3(0, 0, 0.3 * side))
		_part(head, _cone(0.07, 0.42), iron, Vector3(0.3 * side, 0.24, -0.02), Vector3.ONE, Vector3(0, 0, -0.85 * side))
	_part(head, _tube(0.4, 0.2, 0.24), iron, Vector3(0, 0.38, 0))
	_part(head, _cone(0.2, 0.62), ember, Vector3(0, 0.74, 0))
	for i in 3:
		var angle := TAU * i / 3.0 + 0.5
		_part(head, _cone(0.11, 0.34), ember, Vector3(cos(angle) * 0.2, 0.6, sin(angle) * 0.2), Vector3.ONE, Vector3(sin(angle) * 0.3, 0, -cos(angle) * 0.3))
	# Cadenas con un incensario en la punta: los látigos.
	for side in [-1.0, 1.0]:
		var arm := _pivot(body, "Arm", Vector3(0.56 * side, 1.3, 0.05))
		var link := arm
		for k in 3:
			var piece := _pivot(link, "Whip", Vector3.ZERO if k == 0 else Vector3(0, -0.32, 0))
			_part(piece, _capsule(0.045, 0.36), iron, Vector3(0, -0.16, 0))
			link = piece
		_part(link, SlimeModel._sphere(0.14, 8), iron, Vector3(0, -0.4, 0), Vector3(1.0, 0.9, 1.0))
		_part(link, SlimeModel._sphere(0.09, 8), ember, Vector3(0, -0.47, 0))
		arm.rotation.z = 0.45 * side
		arms.append(arm)


## Furia del Centinela (BeastAI._enrage): la llama del pebetero se dobla.
func set_fury() -> void:
	if shape != Shape.SENTINEL or head == null or head.has_node(^"Fury"):
		return
	var ember := ToonMaterials.toon(_accent, 0.1, false, _accent, 1.6)
	var fury := _pivot(head, "Fury", Vector3(0, 0.55, 0))
	_part(fury, _cone(0.32, 1.05), ember, Vector3(0, 0.5, 0))
	for i in 4:
		var angle := TAU * i / 4.0 + 0.4
		_part(fury, _cone(0.16, 0.6), ember, Vector3(cos(angle) * 0.26, 0.3, sin(angle) * 0.26), Vector3.ONE, Vector3(sin(angle) * 0.35, 0, -cos(angle) * 0.35))


static func _tube(top: float, bottom: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 10
	mesh.rings = 1
	return mesh


# --- Piezas -----------------------------------------------------------------------

func _part(parent: Node3D, mesh: Mesh, material: Material, at: Vector3, scale_: Vector3 = Vector3.ONE, rotation_: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.scale = scale_
	instance.rotation = rotation_
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	_meshes.append(instance)
	return instance


func _pivot(parent: Node3D, node_name: String, at: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = at
	parent.add_child(node)
	return node


static func _capsule(radius: float, height: float) -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = maxf(height, radius * 2.0)
	# Patas, hocicos y látigos son finos: con 8 lados se ven igual desde la cámara y
	# cuestan 144 triángulos en vez de 360 (v0.98.0, el lobo pasaba del presupuesto).
	mesh.radial_segments = 8 if radius < 0.15 else 12
	mesh.rings = 2
	return mesh


static func _cone(radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 8
	mesh.rings = 1
	return mesh


static func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh
