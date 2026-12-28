class_name ParticleGuard
extends RefCounted
## Emisores de partículas apagados que no dibujan basura (v1.0).
##
## Un CPUParticles3D reserva al crearse su búfer de instancias (posición, tamaño y color de
## cada partícula) sin escribirlo y lo deja con «todas las instancias visibles». El motor
## sólo lo corrige cuando el emisor ha emitido alguna vez. Uno que nace apagado
## (`emitting = false`: las brasas de una fogata sin encender, las luciérnagas que esperan
## a que vuelva el color, el polvo de correr, las chispas de una puerta cerrada…) se dibuja
## en cada fotograma con lo que hubiera en esa memoria.
##
## En Metal y en OpenGL de escritorio la memoria nueva llega a cero y no se ve nada. En
## Vulkan (Android) se reutiliza la de búferes liberados, sobre todo después de cambiar de
## escena, y esos restos leídos como transformación son láminas de decenas de metros con
## el color del emisor: la franja de luz amarilla (luciérnagas, brasas) o blanca que
## aparecía al salir de un portal o de una cueva y cerca de las fogatas (AUDIT §52).
##
## `install` vigila cada nodo que entra en el árbol. Al acabar el fotograma, antes de
## dibujar, al emisor que sigue apagado se le escribe un búfer a cero y se le dejan cero
## instancias visibles: lo mismo que hace el motor cuando un emisor termina. Al
## encenderse, el motor vuelve a mostrarlas, ya con sus datos.
##
## Para comprobarlo con el mismo driver que Android:
##   tools/godot_bg.sh --rendering-driver vulkan --rendering-method mobile --path . \
##       -s res://tools/preview/check_idle_particles.gd

## Floats por instancia: 12 de transformación, 4 de color y 4 de datos propios.
const STRIDE := 20
## Marca de «este emisor ya se miró» (la leen las pruebas): true si se le aplicó.
const META := &"particle_guard"

static var _tree_id := 0


## Vigila el árbol (una sola vez por árbol) y repasa lo que ya hubiera dentro.
static func install(tree: SceneTree) -> void:
	if tree == null or tree.get_instance_id() == _tree_id:
		return
	_tree_id = tree.get_instance_id()
	tree.node_added.connect(_on_node_added)
	for node in tree.root.find_children("*", "CPUParticles3D", true, false):
		_settle.call_deferred(node)


static func _on_node_added(node: Node) -> void:
	# Diferido: quien lo crea suele ponerle `amount` y `emitting` después de añadirlo.
	if node is CPUParticles3D:
		_settle.call_deferred(node)


## Al acabar el fotograma en que entró: se apaga del todo si procede y queda constancia
## de que se miró (META: true = se le aplicó; false = emitía, no hacía falta).
static func _settle(node: Variant) -> void:
	if is_instance_valid(node) and not quiet(node) and not (node as Node).has_meta(META):
		(node as Node).set_meta(META, false)


## Deja sin dibujar un emisor que no emite ni está acabando de emitir. Devuelve si lo hizo.
## Hay que volver a llamarla si se le cambia `amount` estando apagado (reserva otro búfer).
static func quiet(node: Variant) -> bool:
	if not is_instance_valid(node) or not node is CPUParticles3D:
		return false
	var particles := node as CPUParticles3D
	# Emitiendo, o apagado pero con partículas vivas: el motor escribe su búfer cada
	# fotograma y lo esconde él mismo al acabar. (Fuera del árbol aún no procesa nada: lo
	# que diga `is_processing_internal` es lo que dejó el constructor.)
	if particles.emitting or (particles.is_inside_tree() and particles.is_processing_internal()):
		return false
	var multimesh := particles.get_base()
	var count := RenderingServer.multimesh_get_instance_count(multimesh)
	if count > 0:
		var zeros := PackedFloat32Array()
		zeros.resize(count * STRIDE)
		RenderingServer.multimesh_set_buffer(multimesh, zeros)
	RenderingServer.multimesh_set_visible_instances(multimesh, 0)
	particles.set_meta(META, true)
	return true
