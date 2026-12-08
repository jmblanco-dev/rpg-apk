class_name UpdateStore
extends RefCounted
## Archivos de actualización en el dispositivo (user://updates):
##   state.json             estado del parche instalado (lo lee scripts/boot/boot.gd)
##   patch-<versión>.pck    parche de contenido que se monta al arrancar
##   update-<versión>.apk   APK descargado, pendiente de instalar
##   *.part                 descargas en curso
##
## El formato de state.json es un contrato con boot.gd, que se ejecuta desde
## el APK (sin parches): mantenerlo compatible hacia atrás.

const PATCH_PREFIX := "patch-"
const APK_PREFIX := "update-"

## Carpeta base. Los tests la cambian para no tocar los datos reales.
static var base_dir := "user://updates"


static func state_path() -> String:
	return base_dir.path_join("state.json")


static func patch_path(version: String) -> String:
	return base_dir.path_join("%s%s.pck" % [PATCH_PREFIX, version])


static func apk_path(version: String) -> String:
	return base_dir.path_join("%s%s.apk" % [APK_PREFIX, version])


static func read_state() -> Dictionary:
	if not FileAccess.file_exists(state_path()):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(state_path()))
	return data if data is Dictionary else {}


static func write_state(state: Dictionary) -> Error:
	DirAccess.make_dir_recursive_absolute(base_dir)
	var file := FileAccess.open(state_path(), FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(state))
	return OK


## Versión del último parche que falló al arrancar (no se vuelve a ofrecer).
static func rejected_version() -> String:
	return str(read_state().get("rejected", ""))


## Versión del parche descargado (se aplicará o ya se aplicó al arrancar).
static func installed_patch_version() -> String:
	return str(read_state().get("version", ""))


## Instala un parche ya descargado y verificado: lo mueve a su sitio y lo
## deja listo para el próximo arranque. Borra parches anteriores.
static func install_patch(downloaded_file: String, version: String, native_build: String) -> Error:
	DirAccess.make_dir_recursive_absolute(base_dir)
	var target := patch_path(version)
	if FileAccess.file_exists(target):
		DirAccess.remove_absolute(target)
	var error := DirAccess.rename_absolute(downloaded_file, target)
	if error != OK:
		return error
	var state := {
		"version": version,
		"native_build": native_build,
		"file": target.get_file(),
		"size": FileAccess.get_size(target),
		"pending_boots": 0,
	}
	var rejected := rejected_version()
	if not rejected.is_empty() and rejected != version:
		state["rejected"] = rejected
	error = write_state(state)
	if error == OK:
		_remove_matching(PATCH_PREFIX, ".pck", target.get_file())
	return error


## El juego ha llegado a su escena principal: el parche arranca bien.
static func confirm_boot() -> void:
	var state := read_state()
	if int(state.get("pending_boots", 0)) > 0:
		state["pending_boots"] = 0
		write_state(state)


## Borra descargas a medias y APK que ya no son más nuevos que `current_version`.
static func cleanup(current_version: String) -> void:
	var dir := DirAccess.open(base_dir)
	if dir == null:
		return
	for file in dir.get_files():
		if file.ends_with(".part"):
			dir.remove(file)
		elif file.begins_with(APK_PREFIX) and file.ends_with(".apk"):
			var version := file.trim_prefix(APK_PREFIX).trim_suffix(".apk")
			if not UpdateChecker.is_newer(version, current_version):
				dir.remove(file)


static func _remove_matching(prefix: String, suffix: String, keep: String) -> void:
	var dir := DirAccess.open(base_dir)
	if dir == null:
		return
	for file in dir.get_files():
		if file != keep and file.begins_with(prefix) and file.ends_with(suffix):
			dir.remove(file)
