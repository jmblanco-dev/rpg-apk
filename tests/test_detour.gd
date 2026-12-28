extends "res://tests/test_case.gd"
## Rodeo de los enemigos (v1.0, Detour): al chocar de frente con algo sólido lo bordean,
## siempre con el mismo giro, y sueltan cuando el camino queda libre.

const STEP := 1.0 / 60.0
const NORTH := Vector3(0, 0, -1)
## Un estorbo justo delante de quien va al norte: su normal mira hacia él.
const AHEAD: Array[Vector3] = [Vector3(0, 0, 1)]
const NOTHING: Array[Vector3] = []


func _hold(detour: Detour, seconds: float, contacts: Array[Vector3], distance: float = 5.0) -> Vector3:
	var out := Vector3.ZERO
	for i in int(round(seconds / STEP)):
		out = detour.steer(NORTH, contacts, distance, STEP, true)
	return out


func test_free_path_is_untouched() -> void:
	var detour := Detour.new()
	assert_eq(detour.steer(NORTH, NOTHING, 5.0, STEP, true), NORTH, "sin estorbo, a donde iba")
	assert_false(detour.is_active(), "y no rodea nada")
	# Rozar algo de lado no es chocar de frente.
	var beside: Array[Vector3] = [Vector3(1, 0, 0.1).normalized()]
	assert_eq(detour.steer(NORTH, beside, 5.0, STEP, true), NORTH, "un roce de lado no cuenta")
	assert_false(detour.is_active(), "sigue sin rodear")


func test_head_on_goes_along_the_obstacle() -> void:
	var detour := Detour.new()
	var out := detour.steer(NORTH, AHEAD, 5.0, STEP, true)
	assert_true(detour.is_active(), "de frente contra algo, empieza a bordearlo")
	assert_true(absf(out.length() - 1.0) < 0.001, "devuelve una dirección unitaria")
	assert_true(absf(out.x) > 0.9, "anda a lo largo del estorbo (%s)" % out)
	assert_true(out.dot(NORTH) > 0.1, "apretando un poco contra él, para no soltarlo")


func test_a_pack_opens_to_both_sides() -> void:
	var one := Detour.new()
	var other := Detour.new()
	var a := one.steer(NORTH, AHEAD, 5.0, STEP, true)
	var b := other.steer(NORTH, AHEAD, 5.0, STEP, false)
	assert_true(a.x * b.x < 0.0, "de frente, cada enemigo tiene su lado (%s y %s)" % [a, b])


func test_side_follows_where_it_was_going() -> void:
	for lean: float in [-1.0, 1.0]:
		var detour := Detour.new()
		var wanted := Vector3(lean * 0.6, 0, -0.8)
		var out := detour.steer(wanted, AHEAD, 5.0, STEP, lean < 0.0)
		assert_true(out.x * lean > 0.0, "bordea por el lado que le acerca al destino (%s hacia %s)" % [out, wanted])


func test_the_open_side_wins() -> void:
	var detour := Detour.new()
	var asked := [0]
	var pick := func(_normal: Vector3, liked: int) -> int:
		asked[0] = liked
		return -liked
	var out := detour.steer(NORTH, AHEAD, 5.0, STEP, true, pick)
	assert_true(asked[0] != 0 and detour.side == -asked[0], "si se sabe por dónde hay paso, por ahí")
	assert_true(out.x * float(detour.side) != 0.0, "y anda hacia ese lado")


func test_keeps_turning_the_same_way_in_a_corner() -> void:
	var detour := Detour.new()
	var along := detour.steer(NORTH, AHEAD, 5.0, STEP, true)
	var side := detour.side
	# Bordeando el muro del norte llega a un rincón: el segundo muro le corta el paso que lleva.
	var corner: Array[Vector3] = [Vector3(0, 0, 1), Vector3(-signf(along.x), 0, 0)]
	var out := detour.steer(NORTH, corner, 5.0, STEP, true)
	assert_eq(detour.side, side, "no cambia de giro al tocar otra pared")
	assert_true(out.z > 0.9, "sigue la segunda pared, saliendo del rincón (%s)" % out)


func test_lets_go_when_the_way_is_free() -> void:
	var detour := Detour.new()
	detour.steer(NORTH, AHEAD, 5.0, STEP, true)
	assert_eq(detour.steer(NORTH, NOTHING, 5.0, STEP, true), NORTH, "librada la esquina, hacia el destino")
	assert_true(detour.is_active(), "pero aún recuerda el giro un momento")
	var side := detour.side
	detour.steer(NORTH, AHEAD, 5.0, STEP, false)
	assert_eq(detour.side, side, "si vuelve a tocar enseguida, sigue por el mismo lado")
	_hold(detour, Detour.KEEP + 0.1, NOTHING)
	assert_false(detour.is_active(), "sin estorbo un rato, el rodeo ha terminado")


func test_tries_the_other_side_and_then_rests() -> void:
	var detour := Detour.new()
	detour.steer(NORTH, AHEAD, 5.0, STEP, true)
	var side := detour.side
	_hold(detour, Detour.LIMIT + 0.1, AHEAD)
	assert_eq(detour.side, -side, "tras un rato sin librarlo por un lado, prueba el otro")
	var out := _hold(detour, Detour.LIMIT + 0.1, AHEAD)
	assert_false(detour.is_active(), "y si tampoco, lo deja")
	assert_eq(out, NORTH, "mientras descansa empuja de frente, como antes")
	assert_eq(_hold(detour, Detour.REST - 0.6, AHEAD), NORTH, "el descanso dura lo suyo")
	_hold(detour, 0.9, AHEAD)
	assert_true(detour.is_active(), "y después vuelve a intentarlo")


func test_turns_back_when_it_only_gets_farther() -> void:
	var detour := Detour.new()
	detour.steer(NORTH, AHEAD, 5.0, STEP, true)
	var side := detour.side
	detour.steer(NORTH, AHEAD, 5.0 + Detour.SLACK - 0.1, STEP, true)
	assert_eq(detour.side, side, "alejarse un poco al bordear es normal")
	detour.steer(NORTH, AHEAD, 5.0 + Detour.SLACK + 0.1, STEP, true)
	assert_eq(detour.side, -side, "si bordeando se aleja del destino, da la vuelta")


func test_reset_forgets_everything() -> void:
	var detour := Detour.new()
	_hold(detour, 2.0 * Detour.LIMIT + 0.3, AHEAD)
	assert_false(detour.is_active(), "rendido")
	detour.reset()
	detour.steer(NORTH, AHEAD, 5.0, STEP, true)
	assert_true(detour.is_active(), "tras parar a atacar o ser aturdido, empieza de cero")
