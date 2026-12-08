extends "res://tests/test_case.gd"
## Archivos de actualización: instalar parche, confirmar arranque, limpieza
## y verificación de descargas. Usa una carpeta temporal propia.

const DIR := "user://test_updates"


func before_each() -> void:
	UpdateStore.base_dir = DIR
	_clear()
	DirAccess.make_dir_recursive_absolute(DIR)


func _clear() -> void:
	var dir := DirAccess.open(DIR)
	if dir:
		for file in dir.get_files():
			dir.remove(file)


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func test_install_patch_moves_file_and_writes_state() -> void:
	_write(DIR.path_join("download.pck"), "contenido")
	assert_eq(UpdateStore.install_patch(DIR.path_join("download.pck"), "0.2.0", "abc"), OK)
	assert_true(FileAccess.file_exists(UpdateStore.patch_path("0.2.0")))
	assert_false(FileAccess.file_exists(DIR.path_join("download.pck")))
	var state := UpdateStore.read_state()
	assert_eq(state["version"], "0.2.0")
	assert_eq(state["native_build"], "abc")
	assert_eq(state["file"], "patch-0.2.0.pck")
	assert_eq(int(state["size"]), 9)
	assert_eq(int(state["pending_boots"]), 0)


func test_installing_a_new_patch_removes_the_old_one() -> void:
	_write(DIR.path_join("a.pck"), "uno")
	UpdateStore.install_patch(DIR.path_join("a.pck"), "0.2.0", "abc")
	_write(DIR.path_join("b.pck"), "dos")
	UpdateStore.install_patch(DIR.path_join("b.pck"), "0.3.0", "abc")
	assert_false(FileAccess.file_exists(UpdateStore.patch_path("0.2.0")))
	assert_true(FileAccess.file_exists(UpdateStore.patch_path("0.3.0")))
	assert_eq(UpdateStore.installed_patch_version(), "0.3.0")


func test_confirm_boot_resets_pending_counter() -> void:
	UpdateStore.write_state({"version": "0.2.0", "pending_boots": 1})
	UpdateStore.confirm_boot()
	assert_eq(int(UpdateStore.read_state()["pending_boots"]), 0)


func test_rejected_version_survives_a_new_patch() -> void:
	UpdateStore.write_state({"rejected": "0.2.0"})
	assert_eq(UpdateStore.rejected_version(), "0.2.0")
	_write(DIR.path_join("download.pck"), "x")
	UpdateStore.install_patch(DIR.path_join("download.pck"), "0.3.0", "abc")
	assert_eq(UpdateStore.rejected_version(), "0.2.0")


func test_cleanup_keeps_only_newer_apks() -> void:
	_write(UpdateStore.apk_path("0.1.0"), "viejo")
	_write(UpdateStore.apk_path("0.3.0"), "nuevo")
	_write(DIR.path_join("download.pck.part"), "a medias")
	UpdateStore.cleanup("0.2.0")
	assert_false(FileAccess.file_exists(UpdateStore.apk_path("0.1.0")))
	assert_true(FileAccess.file_exists(UpdateStore.apk_path("0.3.0")), "un APK pendiente de instalar se conserva")
	assert_false(FileAccess.file_exists(DIR.path_join("download.pck.part")))


func test_verify_checks_size_and_hash() -> void:
	var path := DIR.path_join("file.bin")
	_write(path, "hola")
	var sha := FileAccess.get_sha256(path)
	assert_eq(UpdateDownloader.verify(path, 4, sha), "")
	assert_eq(UpdateDownloader.verify(path, -1, ""), "", "sin datos esperados sólo comprueba que exista")
	assert_eq(UpdateDownloader.verify(path, 5, sha), "La descarga está incompleta.")
	assert_eq(UpdateDownloader.verify(path, 4, sha.replace(sha[0], "0" if sha[0] != "0" else "1")), "La descarga está dañada.")
	assert_eq(UpdateDownloader.verify(DIR.path_join("no.bin"), -1, ""), "No se encontró el archivo descargado.")
