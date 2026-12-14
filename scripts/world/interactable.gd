class_name Interactable
extends Node3D
## Algo con lo que el jugador puede interactuar (cofre, puerta, personaje,
## recurso, entrada de mazmorra). El HUD muestra el botón contextual cuando el
## jugador está a menos de `radius` y llama a `interact()` al pulsarlo.
## Quien lo use conecta `interacted` para hacer lo que toque.

signal interacted(player: Player)

const GROUP := &"interactables"
const GLINT_SHADER := preload("res://shaders/interact_glint.gdshader")
const GLINT_COLOR := Color(1.0, 0.82, 0.4, 0.55)

static var _glint_material: ShaderMaterial
static var _glint_mesh: PlaneMesh

enum Kind { GENERIC, CHEST, DOOR, TALK, GATHER, DUNGEON, FORGE }

## Texto del botón («Abrir cofre», «Hablar»…).
@export var prompt: String = "Interactuar"
@export var kind: Kind = Kind.GENERIC
@export var radius: float = 2.2
## Se puede desactivar (cofre ya abierto, puerta cerrada con llave…).
@export var enabled: bool = true:
	set(value):
		enabled = value
		if _glint:
			_glint.visible = value
## Anillo dorado que late en el suelo para que se vea que se puede usar. Lo usan los
## objetos de la región 1 (cofres, palancas, semillas…): con la Penumbra, todo gris, se
## perdían. Se apaga con `enabled` y se oculta con el nodo. Material compartido y pulso
## en el shader: no cuesta CPU ni partículas.
@export var glint: bool = false
@export var glint_radius: float = 0.9

var _glint: MeshInstance3D


func _ready() -> void:
	if glint:
		_glint = make_glint(glint_radius)
		_glint.set_instance_shader_parameter(&"phase", fmod(absf(global_position.x * 1.7 + global_position.z), TAU) if is_inside_tree() else 0.0)
		_glint.visible = enabled
		add_child(_glint)


## Crea (sin añadir) el anillo de brillo con el material compartido.
static func make_glint(ring_radius: float, color: Color = GLINT_COLOR) -> MeshInstance3D:
	if _glint_material == null:
		_glint_material = ShaderMaterial.new()
		_glint_material.shader = GLINT_SHADER
		_glint_mesh = PlaneMesh.new()
		_glint_mesh.size = Vector2(2, 2)
	var mesh := MeshInstance3D.new()
	mesh.name = "Glint"
	mesh.mesh = _glint_mesh
	mesh.material_override = _glint_material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.scale = Vector3(ring_radius, 1, ring_radius)
	mesh.position = Vector3(0, 0.06, 0)
	mesh.set_instance_shader_parameter(&"tint", color)
	return mesh


func _enter_tree() -> void:
	add_to_group(GROUP)


func can_interact(player: Player) -> bool:
	if not enabled or not is_visible_in_tree() or player == null:
		return false
	var offset := player.global_position - global_position
	offset.y = 0.0
	return offset.length() <= radius


func interact(player: Player) -> void:
	if can_interact(player):
		interacted.emit(player)


## El más cercano de los disponibles para el jugador, o null.
static func find_nearest(player: Player, tree: SceneTree) -> Interactable:
	var best: Interactable = null
	var best_distance := INF
	for node in tree.get_nodes_in_group(GROUP):
		var candidate := node as Interactable
		if candidate == null or not candidate.can_interact(player):
			continue
		var distance := player.global_position.distance_squared_to(candidate.global_position)
		if distance < best_distance:
			best = candidate
			best_distance = distance
	return best
