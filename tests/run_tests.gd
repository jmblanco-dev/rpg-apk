extends SceneTree
## Ejecutor de tests headless.
## Uso: godot --headless --path . -s res://tests/run_tests.gd
## Código de salida 0 si todo pasa, 1 si algo falla.

const SUITES: Array[String] = [
	"res://tests/test_weapon_fusion.gd",
	"res://tests/test_weapon_progression.gd",
	"res://tests/test_update_checker.gd",
	"res://tests/test_update_plan.gd",
	"res://tests/test_update_store.gd",
	"res://tests/test_update_downloader.gd",
	"res://tests/test_character_progression.gd",
	"res://tests/test_sendas.gd",
	"res://tests/test_save_system.gd",
	"res://tests/test_weapons.gd",
	"res://tests/test_animations.gd",
	"res://tests/test_performance.gd",
	"res://tests/test_hud.gd",
	"res://tests/test_mastery.gd",
	"res://tests/test_settings.gd",
	"res://tests/test_audio.gd",
	"res://tests/test_inventory.gd",
	"res://tests/test_story.gd",
	"res://tests/test_economy.gd",
	"res://tests/test_forge.gd",
	"res://tests/test_gear_passives.gd",
	"res://tests/test_advanced_weapons.gd",
	"res://tests/test_gear_sets.gd",
	"res://tests/test_advanced_sets.gd",
	"res://tests/test_chests.gd",
	"res://tests/test_boss_guard.gd",
	"res://tests/test_region.gd",
	"res://tests/test_temple_sap.gd",
	"res://tests/test_ground.gd",
	"res://tests/test_playtest_log.gd",
	"res://tests/test_streaming.gd",
	"res://tests/test_forest_layout.gd",
	"res://tests/test_potions.gd",
	"res://tests/test_water.gd",
	"res://tests/test_world_regions.gd",
	"res://tests/test_arcane_storm.gd",
	"res://tests/test_camera.gd",
	"res://tests/test_detour.gd",
	"res://tests/test_particle_guard.gd",
	"res://tests/test_quick_fusion.gd",
]


func _initialize() -> void:
	# El armario de pruebas (toda la ropa en la mochila) se comprueba en su propio test.
	StarterKit.test_wardrobe = false
	var passed := 0
	var failed := 0
	for path in SUITES:
		var script := load(path) as GDScript
		if script == null or not script.can_instantiate():
			printerr("No se pudo cargar la suite %s" % path)
			failed += 1
			continue
		print("\n== %s" % path.get_file())
		for method in script.get_script_method_list():
			var method_name: String = method["name"]
			if not method_name.begins_with("test_"):
				continue
			var suite: RefCounted = script.new()
			suite.set("current_test", method_name)
			suite.call("before_each")
			suite.call(method_name)
			var failures: Array = suite.get("failures")
			if failures.is_empty():
				passed += 1
				print("  ✓ %s" % method_name)
			else:
				failed += 1
				print("  ✗ %s" % method_name)
				for failure: String in failures:
					printerr("      %s" % failure)
	print("\nResultado: %d correctos, %d fallidos" % [passed, failed])
	quit(1 if failed > 0 else 0)
