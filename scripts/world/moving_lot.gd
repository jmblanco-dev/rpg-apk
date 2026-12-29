class_name MovingLot
extends MultiMeshInstance3D
## Piezas iguales que se mueven cada una con su nodo (v1.0.1): las compuertas y palancas de
## la cascada y del canal. Una llamada de dibujo (más contorno y sombra) para todas, en vez de una por pieza.
## Los nodos se animan como siempre; el lote copia su posición cuando cambia.

var _pivots: Array[Node3D] = []
var _local := Transform3D.IDENTITY
var _last: Array[Transform3D] = []


## `local`: dónde va la pieza respecto a su nodo.
static func create(mesh: Mesh, material: Material, pivots: Array[Node3D], local: Transform3D) -> MovingLot:
	var lot := MovingLot.new()
	lot.multimesh = MultiMesh.new()
	lot.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	lot.multimesh.mesh = mesh
	lot.multimesh.instance_count = pivots.size()
	lot.material_override = material
	lot._pivots = pivots.duplicate()
	lot._local = local
	lot._last.resize(pivots.size())
	return lot


func _ready() -> void:
	for i in _pivots.size():
		_place(i)


func _process(_delta: float) -> void:
	for i in _pivots.size():
		if _pivots[i].global_transform != _last[i]:
			_place(i)


func _place(i: int) -> void:
	_last[i] = _pivots[i].global_transform
	multimesh.set_instance_transform(i, global_transform.affine_inverse() * _last[i] * _local)
