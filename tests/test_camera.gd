extends "res://tests/test_case.gd"
## Cámara (v0.96.0): ve más por delante, sobre todo hacia arriba y abajo de la pantalla, y
## en combate encuadra al objetivo; el decorado alto se ve a través alrededor del héroe.


class FakeCombat extends RefCounted:
	var target: Node3D
	func has_valid_target() -> bool:
		return target != null


class FakeHero extends CharacterBody3D:
	var combat := FakeCombat.new()


func _camera() -> Array:
	var root := (Engine.get_main_loop() as SceneTree).root
	var hero := FakeHero.new()
	root.add_child(hero)
	var camera := IsoCamera.new()
	camera.target = hero
	root.add_child(camera)
	return [camera, hero]


func _free(nodes: Array) -> void:
	for node: Node in nodes:
		node.free()


func test_looks_further_ahead_up_and_down_the_screen() -> void:
	var nodes := _camera()
	var camera: IsoCamera = nodes[0]
	var hero: FakeHero = nodes[1]
	assert_eq(camera.ahead_offset(), Vector3.ZERO, "quieto: sin adelanto")
	var up := camera.screen_up()
	var side := up.cross(Vector3.UP).normalized()
	hero.velocity = up * 6.0
	var vertical := camera.ahead_offset().length()
	hero.velocity = side * 6.0
	var horizontal := camera.ahead_offset().length()
	assert_true(vertical > 3.0, "hacia arriba de la pantalla ve más de 3 m por delante (%.2f)" % vertical)
	assert_true(horizontal >= 1.9 and horizontal < vertical, "de lado, menos: la pantalla ya es ancha (%.2f)" % horizontal)
	assert_true(camera.ahead_offset().dot(side) > 0.0, "hacia donde camina")
	_free(nodes)


func test_frames_the_target_in_combat() -> void:
	var nodes := _camera()
	var camera: IsoCamera = nodes[0]
	var hero: FakeHero = nodes[1]
	assert_eq(camera.framing_offset(), Vector3.ZERO, "sin objetivo, nada")
	var foe := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(foe)
	foe.position = Vector3(0, 0, -6)
	hero.combat.target = foe
	var offset := camera.framing_offset()
	assert_true(offset.z < -1.5 and offset.length() <= camera.frame_max + 0.001, "se corre hacia el enemigo (%s)" % offset)
	foe.position = Vector3(0, 0, -30)
	assert_eq(camera.framing_offset(), Vector3.ZERO, "lejos: no lo persigue")
	foe.free()
	_free(nodes)


## v1.0.1: Sylvaryn y el Ciervo se salían por arriba de la pantalla, bajo su barra de vida.
func test_lifts_the_frame_for_a_tall_boss_above_the_hero() -> void:
	var nodes := _camera()
	var camera: IsoCamera = nodes[0]
	var hero: FakeHero = nodes[1]
	var boss := Enemy.new()
	boss.data = load("res://resources/enemies/sylvaryn.tres")
	hero.combat.target = boss
	var up := camera.screen_up()
	boss.position = up * 6.0
	var above := camera.framing_offset().dot(up)
	boss.position = -up * 6.0
	var below := -camera.framing_offset().dot(up)
	assert_true(above > below + 1.0, "por encima del héroe, el encuadre sube más (%.2f frente a %.2f)" % [above, below])
	assert_true(above <= camera.frame_max + camera.boss_lift_max + 0.001, "con tope: el héroe no se sale por abajo")
	boss.free()
	_free(nodes)


func test_tall_scenery_can_be_seen_through() -> void:
	var foliage := ToonMaterials.vertex_colored_sway(ToonMaterials.Sway.FOLIAGE, 0.25, true)
	ToonMaterials.set_cutaway(Vector3(3, 0, 4))
	var value: Vector4 = foliage.get_shader_parameter(&"cutaway")
	assert_eq(Vector3(value.x, value.y, value.z), Vector3(3, 0, 4), "las copas saben dónde está el héroe")
	assert_true(value.w > 1.0, "con un radio")
	var line := foliage.next_pass as ShaderMaterial
	assert_eq(line.get_shader_parameter(&"cutaway"), value, "y su contorno también")
	var grass := ToonMaterials.vertex_colored_sway(ToonMaterials.Sway.GRASS, 0.0, false)
	assert_true(grass.get_shader_parameter(&"cutaway") == null or (grass.get_shader_parameter(&"cutaway") as Vector4).w == 0.0, "la hierba no")


## v1.0.1: en un mirador el encuadre se asoma hacia lo lejos y vuelve solo; con un enemigo
## a la vista se corta.
func test_survey_looks_out_and_comes_back() -> void:
	var nodes := _camera()
	var camera: IsoCamera = nodes[0]
	var hero: FakeHero = nodes[1]
	camera.snap_to_target()
	var rest := camera.position.dot(camera.screen_up())
	camera.survey(1.8)
	for k in 90:
		camera._physics_process(1.0 / 60.0)
		camera._process(1.0 / 60.0)
	assert_true(camera.position.dot(camera.screen_up()) - rest > 3.0, "se asoma")
	assert_true(camera.size > camera.view_height * 1.05 and camera.size < camera.view_height * 1.11, "y se abre un poco (%.2f)" % camera.size)
	for k in 300:
		camera._physics_process(1.0 / 60.0)
		camera._process(1.0 / 60.0)
	assert_true(absf(camera.position.dot(camera.screen_up()) - rest) < 0.05, "vuelve al héroe")
	assert_eq(camera.size, camera.view_height, "y a su tamaño")
	var foe := Node3D.new()
	hero.add_child(foe)
	foe.position = Vector3(3, 0, 0)
	hero.combat.target = foe
	camera.survey(1.8)
	camera._physics_process(1.0 / 60.0)
	assert_eq(camera._survey_hold, 0.0, "con un enemigo delante, no")
	_free(nodes)
