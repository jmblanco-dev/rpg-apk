class_name MergedParts
extends RefCounted
## Junta las piezas fijas de un modelo hecho con primitivas (PNJ, muñecos…) en una sola
## malla con el color en el vértice (v0.69.0). Cada pieza suelta era una llamada de dibujo
## y su contorno otra: Bram eran 29. Ahora son dos mallas por grupo, una con contorno y
## otra sin él, con el mismo sombreado toon y el mismo grosor de contorno de personaje.
##
## Las piezas que se mueven solas (el brazo del martillo) van en otro MergedParts colgado
## del nodo que se mueve.

var _rim: float
## v1.0: piezas repartidas (las matas de una zona de espinas, las piedras de una fogata):
## el contorno de cada una sale de su propio centro (tangente) y no del origen de la malla.
var piece_outline := false
var _outlined: Array = []
var _plain: Array = []


func _init(rim: float = 0.3) -> void:
	_rim = rim


## `xform`: relativa al nodo que recibirá la malla en `build`.
func add(mesh: Mesh, xform: Transform3D, color: Color, outlined: bool) -> void:
	(_outlined if outlined else _plain).append([mesh, xform, color])


## Atajo para piezas colocadas con posición, escala y giro (en ese orden: escala, giro
## YXZ y traslado, como un Node3D).
func add_part(mesh: Mesh, at: Vector3, scale_: Vector3, color: Color, outlined: bool, rotation_: Vector3 = Vector3.ZERO) -> void:
	var basis := Basis.from_euler(rotation_) * Basis.from_scale(scale_)
	add(mesh, Transform3D(basis, at), color, outlined)


## Crea las mallas como hijas de `parent` y las devuelve (para destellos y capas).
func build(parent: Node3D) -> Array[MeshInstance3D]:
	var made: Array[MeshInstance3D] = []
	for group: Array in [[_outlined, true], [_plain, false]]:
		var parts: Array = group[0]
		if parts.is_empty():
			continue
		var instance := MeshInstance3D.new()
		instance.name = "Merged" if group[1] else "MergedPlain"
		var per_piece: bool = piece_outline and group[1]
		instance.mesh = PropFactory.painted(parts, per_piece)
		instance.material_override = ToonMaterials.toon_vertex(_rim, true) if per_piece else ToonMaterials.vertex_colored(_rim, group[1], ToonMaterials.CHARACTER_OUTLINE)
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(instance)
		made.append(instance)
	_outlined.clear()
	_plain.clear()
	return made
