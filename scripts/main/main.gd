extends Node3D
## Escena de juego: conecta los sistemas entre sí. Es el único lugar que
## conoce a todos; los sistemas no se buscan unos a otros.

@onready var arena: ArenaBuilder = $Arena
@onready var player: Player = $Player
@onready var camera: IsoCamera = $Camera
@onready var spawner: EnemySpawner = $EnemySpawner
@onready var hud: Hud = $HUD


func _ready() -> void:
	Engine.time_scale = 1.0
	# Si se arrancó con un parche, ha llegado hasta aquí: se da por bueno.
	UpdateStore.confirm_boot()
	camera.target = player
	camera.snap_to_target()
	spawner.setup(player, arena)
	spawner.enemy_killed.connect(_on_enemy_killed)
	hud.bind(player, camera)
	hud.restart_requested.connect(_restart)
	# En Android se buscan actualizaciones al arrancar. En PC sólo si se pide.
	if OS.has_feature("android") or OS.get_cmdline_user_args().has("--check-updates"):
		var checker := UpdateChecker.new()
		add_child(checker)
		checker.update_available.connect(hud.show_update)
		checker.check()
	if OS.get_cmdline_user_args().has("--demo"):
		var driver: Node = load("res://scripts/debug/demo_driver.gd").new()
		driver.set("player", player)
		add_child(driver)


func _on_enemy_killed(enemy: Enemy) -> void:
	player.level.add_xp(enemy.data.xp_reward)
	hud.register_kill()


func _restart() -> void:
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()
