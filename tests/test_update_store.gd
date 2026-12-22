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


## El estado se escribe aparte y se renombra: no queda el temporal y se puede
## sobrescribir una y otra vez.
func test_state_is_replaced_whole() -> void:
	UpdateStore.write_state({"version": "0.2.0", "pending_boots": 1})
	assert_eq(UpdateStore.write_state({"version": "0.3.0", "pending_boots": 0}), OK)
	assert_eq(str(UpdateStore.read_state()["version"]), "0.3.0")
	assert_false(FileAccess.file_exists(UpdateStore.state_path() + ".tmp"), "sin temporal suelto")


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
	assert_false(FileAccess.file_exists(DIR.path_join("download.pck.part")), "descarga a medias sin versión (antigua)")


func test_cleanup_keeps_partial_downloads_of_newer_versions() -> void:
	var new_apk := UpdateStore.apk_path("0.3.0") + ".part"
	var new_pck := UpdateStore.patch_download_path("0.3.0") + ".part"
	var old_pck := UpdateStore.patch_download_path("0.2.0") + ".part"
	for path in [new_apk, new_apk + ".json", new_pck, new_pck + ".json", old_pck, old_pck + ".json"]:
		_write(path, "x")
	_write(UpdateStore.state_path(), "{}")
	UpdateStore.cleanup("0.2.0")
	for path in [new_apk, new_apk + ".json", new_pck, new_pck + ".json"]:
		assert_true(FileAccess.file_exists(path), "se conserva para continuar: %s" % path.get_file())
	assert_false(FileAccess.file_exists(old_pck), "ya instalada: se borra")
	assert_false(FileAccess.file_exists(old_pck + ".json"))
	assert_true(FileAccess.file_exists(UpdateStore.state_path()), "state.json no es una descarga")


func test_cleanup_removes_old_system_downloads_and_their_file() -> void:
	var outside := ProjectSettings.globalize_path(DIR.path_join("brilloria-update-0.2.0.apk"))
	_write(outside, "apk viejo")
	_write(UpdateStore.apk_path("0.2.0") + ".dm.json", JSON.stringify({"id": 3, "path": outside}))
	_write(UpdateStore.apk_path("0.3.0") + ".dm.json", JSON.stringify({"id": 4, "path": "x"}))
	UpdateStore.cleanup("0.2.0")
	assert_false(FileAccess.file_exists(UpdateStore.apk_path("0.2.0") + ".dm.json"))
	assert_false(FileAccess.file_exists(outside), "también el archivo que dejó el DownloadManager")
	assert_true(FileAccess.file_exists(UpdateStore.apk_path("0.3.0") + ".dm.json"), "una nueva se conserva")


func test_download_version_reads_file_names() -> void:
	assert_eq(UpdateStore.download_version("update-1.2.0.apk.dm.json"), "1.2.0")
	assert_eq(UpdateStore.download_version("update-1.2.0.apk"), "1.2.0")
	assert_eq(UpdateStore.download_version("update-1.2.0.apk.part"), "1.2.0")
	assert_eq(UpdateStore.download_version("download-1.2.0.pck.part.json"), "1.2.0")
	assert_eq(UpdateStore.download_version("download.pck.part"), "")
	assert_eq(UpdateStore.download_version("patch-1.2.0.pck"), "-")
	assert_eq(UpdateStore.download_version("state.json"), "-")


func test_verify_checks_size_and_hash() -> void:
	var path := DIR.path_join("file.bin")
	_write(path, "hola")
	var sha := FileAccess.get_sha256(path)
	assert_eq(UpdateDownloader.verify(path, 4, sha), "")
	assert_eq(UpdateDownloader.verify(path, -1, ""), "", "sin datos esperados sólo comprueba que exista")
	assert_eq(UpdateDownloader.verify(path, 5, sha), "La descarga está incompleta.")
	assert_eq(UpdateDownloader.verify(path, 4, sha.replace(sha[0], "0" if sha[0] != "0" else "1")), "La descarga está dañada.")
	assert_eq(UpdateDownloader.verify(DIR.path_join("no.bin"), -1, ""), "No se encontró el archivo descargado.")
