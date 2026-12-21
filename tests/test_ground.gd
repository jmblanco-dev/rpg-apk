extends "res://tests/test_case.gd"
## Lomas, escaleras y toboganes (v0.85.0, Terrace y Ground).


func before_each() -> void:
	Ground.reset()


func _hill() -> Terrace:
	# Llano de 4×4 a 1,3 m, escalera al sur y tobogán al este.
	return Terrace.make(Rect2(0, 0, 4, 4), 1.3).add_stairs(Terrace.Side.SOUTH, 0.0, 2.0, 2.6).add_slide(Terrace.Side.EAST, 0.0, 1.6, 3.0)


func test_flat_ground_is_zero() -> void:
	Ground.reset()
	assert_eq(Ground.height_at(Vector3(5, 0, 5)), 0.0)
	assert_eq(Ground.slide_at(Vector3(5, 0, 5)), Vector3.ZERO)


func test_top_of_a_hill_is_raised() -> void:
	Ground.reset()
	Ground.add(_hill())
	assert_eq(Ground.height_at(Vector3(2, 0, 2)), 1.3, "arriba, el alto de la loma")
	assert_eq(Ground.height_at(Vector3(-1, 0, 2)), 0.0, "fuera, el suelo")


func test_stairs_rise_step_by_step() -> void:
	var hill := _hill()
	var ramp := hill.ramps[0]
	var count := hill.steps()
	assert_eq(count, 5, "1,3 m en peldaños de ~0,26")
	var last := -1.0
	var distinct := {}
	for i in 26:
		var z := 6.6 - i * 0.1
		var y := hill.height_at(Vector2(2, z))
		assert_true(y >= last - 0.0001, "nunca baja al subir (%.2f en z %.1f)" % [y, z])
		last = y
		distinct[snappedf(y, 0.01)] = true
	assert_eq(distinct.size(), count + 1, "suelo y cada peldaño, planos")
	assert_true(hill.ramp_rect(ramp).has_point(Vector2(2, 5)), "la escalera sale por el sur")


func test_slide_goes_down_and_outward() -> void:
	Ground.reset()
	Ground.add(_hill())
	var top := Ground.height_at(Vector3(4.1, 0, 2))
	var foot := Ground.height_at(Vector3(6.9, 0, 2))
	assert_true(top > 1.1 and foot < 0.2, "rampa lisa: de %.2f a %.2f" % [top, foot])
	assert_eq(Ground.slide_at(Vector3(5.5, 0, 2)), Vector3(1, 0, 0), "se baja hacia fuera")
	assert_eq(Ground.slide_at(Vector3(2, 0, 5)), Vector3.ZERO, "la escalera no empuja")
	assert_true(Ground.is_raised(Vector3(5.5, 0, 2)) and not Ground.is_raised(Vector3(9, 0, 9)))


## v0.97.1: las nubes las pinta el suelo, no un Decal (en algunos móviles el decal salía
## amarillo pálido sobre todo lo que tocaba, el héroe incluido).
func test_clouds_are_painted_by_the_ground_not_a_decal() -> void:
	var clouds := CloudShadows.create(null, 0.4)
	assert_false((clouds as Object) is Decal, "sin decal")
	var ground := ShaderMaterial.new()
	ground.shader = preload("res://shaders/ground.gdshader")
	CloudShadows.track(ground)
	clouds._apply(0.4)
	var value: Vector4 = ground.get_shader_parameter(&"cloud")
	assert_true(is_equal_approx(value.z, 0.4), "el suelo recibe la fuerza de las nubes")
	assert_eq(value.w, CloudShadows.PERIOD, "y el tamaño del dibujo")
	assert_true(ground.get_shader_parameter(&"cloud_tex") != null, "con su textura")
	clouds._apply(0.0)
	assert_eq((ground.get_shader_parameter(&"cloud") as Vector4).z, 0.0, "sin nubes en la escena, nada")
	clouds.free()
