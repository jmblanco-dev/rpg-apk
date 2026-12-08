class_name WorldQuery
extends RefCounted
## Consultas al decorado sólido (capa 1: rocas, pilares, santuario y muros).
## La usan los proyectiles (del héroe y de los enemigos) para no atravesar
## obstáculos, y la IA a distancia para saber si tiene línea de tiro.

const WORLD_LAYER_MASK := 1
## Altura a la que viajan los proyectiles y se comprueba la línea de tiro.
const SHOT_HEIGHT := 1.0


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
