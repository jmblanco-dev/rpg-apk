extends "res://tests/test_case.gd"
## Comparación de versiones y lectura de la respuesta de GitHub Releases.

const SAMPLE := """{
	"tag_name": "v0.2.0",
	"html_url": "https://github.com/jmblanco-dev/rpg-apk/releases/tag/v0.2.0",
	"body": "Nuevo enemigo: arquero.",
	"assets": [
		{"name": "notes.txt", "browser_download_url": "https://example.com/notes.txt"},
		{"name": "project-aether.apk", "browser_download_url": "https://example.com/project-aether.apk"}
	]
}"""


func test_newer_versions_are_detected() -> void:
	assert_true(UpdateChecker.is_newer("v0.2.0", "0.1.0"))
	assert_true(UpdateChecker.is_newer("0.1.1", "0.1.0"))
	assert_true(UpdateChecker.is_newer("1.0.0", "0.99.99"))
	assert_true(UpdateChecker.is_newer("0.10.0", "0.9.0"), "comparación numérica, no alfabética")


func test_same_or_older_versions_are_ignored() -> void:
	assert_false(UpdateChecker.is_newer("v0.1.0", "0.1.0"))
	assert_false(UpdateChecker.is_newer("0.1.0", "0.2.0"))
	assert_false(UpdateChecker.is_newer("0.1", "0.1.0"), "0.1 equivale a 0.1.0")


func test_invalid_remote_version_never_triggers_update() -> void:
	assert_false(UpdateChecker.is_newer("latest", "0.1.0"))
	assert_false(UpdateChecker.is_newer("", "0.1.0"))
	assert_false(UpdateChecker.is_newer("v1.x.0", "0.1.0"))


func test_parse_version_handles_suffixes() -> void:
	assert_eq(UpdateChecker.parse_version("v1.2.3-beta.1"), PackedInt32Array([1, 2, 3]))
	assert_eq(UpdateChecker.parse_version("2.0"), PackedInt32Array([2, 0, 0]))
	assert_eq(UpdateChecker.parse_version("1.2.3.4").size(), 0)


func test_parse_release_picks_apk_asset() -> void:
	var info := UpdateChecker.parse_release(SAMPLE, "project-aether.apk")
	assert_true(info != null)
	assert_eq(info.version, "0.2.0")
	assert_eq(info.download_url, "https://example.com/project-aether.apk")
	assert_eq(info.notes, "Nuevo enemigo: arquero.")


func test_parse_release_without_apk_falls_back_to_page() -> void:
	var info := UpdateChecker.parse_release(SAMPLE, "otro.apk")
	assert_eq(info.download_url, "https://github.com/jmblanco-dev/rpg-apk/releases/tag/v0.2.0")


func test_parse_release_rejects_invalid_payloads() -> void:
	assert_eq(UpdateChecker.parse_release("no es json", "project-aether.apk"), null)
	assert_eq(UpdateChecker.parse_release("[]", "project-aether.apk"), null)
	assert_eq(UpdateChecker.parse_release("{\"message\": \"Not Found\"}", "project-aether.apk"), null)


func test_service_checks_on_start_and_again_after_hours() -> void:
	UpdateService.reset()
	assert_true(UpdateService.is_due(0), "la primera vez siempre toca")
	UpdateService._last_check_msec = 1000
	assert_false(UpdateService.is_due(1000 + 60 * 1000), "al minuto no se repite")
	assert_true(UpdateService.is_due(1000 + int(UpdateService.RECHECK_HOURS * 3600.0 * 1000.0)), "pasadas unas horas, sí")
	UpdateService.reset()


func test_service_shows_each_version_once() -> void:
	UpdateService.reset()
	var info := UpdateChecker.ReleaseInfo.new()
	info.version = "9.9.9"
	UpdateService.offer(info)
	assert_true(UpdateService.take_pending() == info, "la pantalla recoge el aviso")
	assert_true(UpdateService.take_pending() == null, "una sola vez")
	UpdateService.offer(info)
	assert_true(UpdateService.pending == null, "la misma versión no se vuelve a avisar en la sesión")
	UpdateService.reset()
