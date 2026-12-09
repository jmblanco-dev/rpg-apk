extends "res://tests/test_case.gd"
## Ajustes de rendimiento en móvil.


func test_3d_scale_targets_900_px() -> void:
	assert_true(is_equal_approx(GraphicsSettings.scale_for(1080.0), 900.0 / 1080.0), "1080 px → 0,83")
	assert_true(is_equal_approx(GraphicsSettings.scale_for(1440.0), 0.625), "1440 px → 0,625")
	assert_true(GraphicsSettings.scale_for(720.0) == 1.0, "nunca por encima de la nativa")
	assert_true(GraphicsSettings.scale_for(3000.0) == GraphicsSettings.MIN_SCALE, "con un mínimo")
	assert_true(GraphicsSettings.scale_for(0.0) == 1.0, "tamaño desconocido → nativa")


func test_roll_pivot_turns_around_body_center() -> void:
	var model := HeroModel.new()
	model._build()
	assert_true(model.spin != null and model.spin.get_parent() == model.rig, "Rig → Spin → Character")
	# En reposo los pies siguen en el suelo: el pivote sube y el personaje baja lo mismo.
	var feet := model.spin.position + model.character.position
	assert_true(feet.is_zero_approx(), "el personaje queda a ras de suelo")
	model.free()
