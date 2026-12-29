extends "res://tests/test_case.gd"
## Agua compartida (v0.63.0): obstáculos por tramo, ondas, calidad y vadeo.

func before_each() -> void:
	GameSettings.quality = GameSettings.Quality.HIGH
	WaterFX.apply_quality()


func test_one_material_for_every_water() -> void:
	assert_true(WaterFX.material() == WaterFX.material(), "río, canal, estanque y cascada comparten material")
	assert_true(WaterFX.material().get_shader_parameter(&"foam_tex") != null, "lleva la textura de espuma")


func test_obstacles_go_to_their_nearest_segment() -> void:
	var segments := [[Vector2(0, 0), Vector2(0, 10)], [Vector2(0, 10), Vector2(0, 20)]]
	var ranges := WaterFX.set_obstacles([Vector3(0.5, 15, 0.3), Vector3(-0.5, 2, 0.3), Vector3(0, 18, 0.2)], segments)
	assert_eq(ranges[0], [0, 1], "el primer tramo tiene una piedra")
	assert_eq(ranges[1], [1, 2], "el segundo, dos, seguidas en la lista")
	var packed: PackedVector4Array = WaterFX.material().get_shader_parameter(&"obstacles")
	assert_true(packed[0].is_equal_approx(Vector4(-0.5, 2, 0.3, 0)), "ordenadas por tramo")


func test_obstacles_never_overflow_the_shader_array() -> void:
	var many: Array = []
	for i in WaterFX.MAX_OBSTACLES + 10:
		many.append(Vector3(0, i * 0.1, 0.2))
	var ranges := WaterFX.set_obstacles(many, [[Vector2(0, 0), Vector2(0, 10)]])
	assert_eq(int(ranges[0][1]), WaterFX.MAX_OBSTACLES, "se recortan a lo que cabe en el sombreador")


func test_ripples_live_and_fade() -> void:
	WaterFX.material()
	WaterFX.tick(1000.0)
	WaterFX.tick(0.0)
	var before := WaterFX.live_ripples()
	WaterFX.ripple(Vector3(1, 0, 2))
	assert_eq(WaterFX.live_ripples(), before + 1, "una onda nueva")
	WaterFX.tick(WaterFX.RIPPLE_LIFE + 0.1)
	assert_eq(WaterFX.live_ripples(), 0, "al rato se apaga")
	for i in WaterFX.RIPPLES + 3:
		WaterFX.ripple(Vector3(i, 0, 0))
	assert_eq(WaterFX.live_ripples(), WaterFX.RIPPLES, "nunca más de las que caben: la vieja se reemplaza")


func test_low_quality_turns_effects_off() -> void:
	WaterFX.material()
	GameSettings.quality = GameSettings.Quality.LOW
	WaterFX.apply_quality()
	assert_eq(float(WaterFX.material().get_shader_parameter(&"detail")), 0.0, "sin brillos, espuma de obstáculos ni ondas")
	WaterFX.tick(WaterFX.RIPPLE_LIFE + 0.1)
	WaterFX.ripple(Vector3.ZERO)
	assert_eq(WaterFX.live_ripples(), 0, "en calidad Baja no hay ondas")
	GameSettings.quality = GameSettings.Quality.HIGH
	WaterFX.apply_quality()
	assert_eq(float(WaterFX.material().get_shader_parameter(&"detail")), 1.0, "en Alta vuelven")


func test_wading_only_at_fords() -> void:
	for ford: Vector2 in ForestLayout.FORDS:
		# v1.0: sobre las piedras, en seco; a su lado, en el agua.
		assert_false(ForestLayout.wading(ford), "sobre las piedras del vado no se pisa agua")
		var flow := ForestLayout.river_direction(ford)
		assert_true(ForestLayout.wading(ford + flow * (ForestLayout.FORD_STONES_HALF + 0.3)), "junto a las piedras, sí")
		var across := ForestLayout.river_direction(ford).orthogonal()
		assert_false(ForestLayout.wading(ford + across * (ForestLayout.RIVER_WIDTH * 0.5 + 1.0)), "en la orilla, no")
	assert_false(ForestLayout.wading(ForestLayout.BRIDGES[0]), "por el puente se va por encima")
	var mouth: Vector2 = RegionOne.FALL_STREAM[2]
	assert_true(ForestLayout.in_fall_stream(mouth), "el arroyo de la cascada se vadea")
	assert_false(ForestLayout.in_fall_stream(mouth + Vector2(0, RegionOne.FALL_STREAM_WIDTH)), "fuera de su cauce, no")


## v0.97.0: la poza bulle donde cae la cascada y la cortina conoce su alto (para el labio
## de luz). Los ponen el constructor del bosque por instancia.
func test_pool_churn_and_curtain_lip_exist() -> void:
	var code := WaterFX.SHADER.code
	assert_true(code.contains("instance uniform vec3 source"), "la poza sabe dónde cae el agua")
	assert_true(code.contains("instance uniform float churn"), "y hasta dónde bulle")
	var builder := FileAccess.get_file_as_string("res://scripts/world/forest_builder.gd")
	assert_true(builder.contains("set_instance_shader_parameter(&\"churn\""), "el bosque la enciende")
	assert_true(builder.contains("_curtain.set_instance_shader_parameter(&\"radius\", CURTAIN_HEIGHT)"), "la cortina con su alto")


## v1.0.1: charcos y ceniza comparten malla y sombreador; dos triángulos por mancha.
func test_ground_patches_are_cheap_and_shared() -> void:
	assert_eq(PropFactory.ground_patch().get_faces().size() / 3, 2, "dos triángulos")
	assert_true(ToonMaterials.ground_patch(true) == ToonMaterials.ground_patch(true), "un material para todos los charcos")
	assert_true(ToonMaterials.ground_patch(true).shader == ToonMaterials.ground_patch(false).shader, "y el mismo sombreador para la ceniza")
	assert_true(ToonMaterials.ground_patch(true).render_priority < 0, "debajo de las sombras de contacto")
