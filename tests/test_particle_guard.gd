extends "res://tests/test_case.gd"
## ParticleGuard (AUDIT §52): un emisor de partículas que nace apagado no se queda con el
## búfer sin escribir a la vista. Sin ventana no hay búferes que leer: aquí se comprueba a
## qué emisores se aplica; el efecto, con `tools/preview/check_idle_particles.gd`, y el
## emisor que se está apagando dentro del árbol, en smoke_main.gd.


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _emitter(emitting: bool) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.amount = 6
	particles.emitting = emitting
	return particles


func test_quiets_an_emitter_born_off() -> void:
	var particles := _emitter(false)
	_root().add_child(particles)
	assert_true(ParticleGuard.quiet(particles), "apagado desde que nace: se le aplica")
	assert_eq(particles.get_meta(ParticleGuard.META, false), true, "queda marcado")
	particles.free()


func test_leaves_an_emitting_one_alone() -> void:
	var particles := _emitter(true)
	_root().add_child(particles)
	assert_false(ParticleGuard.quiet(particles), "emitiendo: el motor ya escribe sus datos")
	assert_false(particles.has_meta(ParticleGuard.META))
	# Mirado al entrar en el árbol: consta, y como «no hacía falta».
	ParticleGuard._settle(particles)
	assert_eq(particles.get_meta(ParticleGuard.META, true), false, "mirado y sin tocar")
	particles.free()


func test_ignores_what_is_not_an_emitter() -> void:
	var other := Node3D.new()
	assert_false(ParticleGuard.quiet(other), "no es un emisor")
	other.free()
	assert_false(ParticleGuard.quiet(other), "ya liberado")
	assert_false(ParticleGuard.quiet(null), "nada")


func test_install_watches_the_tree_once() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	ParticleGuard.install(tree)
	var watching := tree.node_added.get_connections().size()
	assert_true(watching >= 1, "vigila los nodos que entran en el árbol")
	ParticleGuard.install(tree)
	assert_eq(tree.node_added.get_connections().size(), watching, "instalarlo otra vez no lo duplica")


func test_warm_up_instances_carry_their_data() -> void:
	# El precalentado del Bosque: cada MultiMesh de una pieza tiene escrita su instancia.
	var source := FileAccess.get_file_as_string("res://scripts/world/streaming/forest_decor.gd")
	var body := source.get_slice("func warm_up_node()", 1).get_slice("\nfunc ", 0)
	assert_true(body.contains("set_instance_transform(0"), "la instancia del precalentado lleva su transformación")
	assert_true(body.contains("set_instance_color(0"), "y su color")
