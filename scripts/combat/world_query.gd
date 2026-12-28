class_name WorldQuery
extends RefCounted
## Consultas al decorado sólido (capa 1: rocas, pilares, santuario y muros).
## La usan los proyectiles (del héroe y de los enemigos) para no atravesar
## obstáculos, y la IA a distancia para saber si tiene línea de tiro.

const WORLD_LAYER_MASK := 1
## Altura a la que viajan los proyectiles y se comprueba la línea de tiro.
const SHOT_HEIGHT := 1.0
## Cuerpo con el que se prueba si alguien cabe de pie en un punto (`can_stand`): un poco
## más ancho que el héroe (0,38) y levantado del suelo, para que no cuente el propio piso.
const STAND_RADIUS := 0.42
const STAND_HEIGHT := 1.2
const STAND_LIFT := 0.3


## Punto donde el segmento `from`→`to` choca con el decorado, o null si está libre.
static func hit_point(node: Node3D, from: Vector3, to: Vector3) -> Variant:
	if not node.is_inside_tree():
		return null
	var query := PhysicsRayQueryParameters3D.create(from, to, WORLD_LAYER_MASK)
	var result := node.get_world_3d().direct_space_state.intersect_ray(query)
	return result.position if not result.is_empty() else null


## ¿Hay línea de tiro libre entre dos puntos del suelo?
static func has_line_of_sight(node: Node3D, from_ground: Vector3, to_ground: Vector3) -> bool:
	var lift := Vector3(0, SHOT_HEIGHT, 0)
	return hit_point(node, Vector3(from_ground.x, 0, from_ground.z) + lift, Vector3(to_ground.x, 0, to_ground.z) + lift) == null


## ¿Cabe alguien de pie en `at_ground`, llegando desde `from_ground`? No hay nada sólido en
## ese punto (tampoco algo bajo, como una columna caída) ni un muro entre los dos. Lo usa
## lo que coloca al héroe de golpe, sin andar: v1.0, la Ejecución del pícaro lo dejaba
## dentro del muro o al otro lado si el objetivo estaba de espaldas a una pared (AUDIT §50).
static func can_stand(node: Node3D, from_ground: Vector3, at_ground: Vector3, radius: float = STAND_RADIUS) -> bool:
	if not node.is_inside_tree():
		return true
	var body := CylinderShape3D.new()
	body.radius = radius
	body.height = STAND_HEIGHT
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = WORLD_LAYER_MASK
	query.transform = Transform3D(Basis.IDENTITY, at_ground + Vector3(0, STAND_LIFT + STAND_HEIGHT * 0.5, 0))
	if not node.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
		return false
	for height: float in [STAND_LIFT + 0.2, SHOT_HEIGHT]:
		var lift := Vector3(0, height, 0)
		if hit_point(node, from_ground + lift, at_ground + lift) != null:
			return false
	return true
