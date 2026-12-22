class_name UpdateStore
extends RefCounted
## Archivos de actualización en el dispositivo (user://updates):
##   state.json             estado del parche instalado (lo lee scripts/boot/boot.gd)
##   patch-<versión>.pck    parche de contenido que se monta al arrancar
##   update-<versión>.apk   APK descargado, pendiente de instalar
##   download-<versión>.pck parche descargado, antes de instalarlo
##   *.part, *.part.json    descargas a medias y lo que se espera de ellas
##                          (se conservan para continuar donde se quedaron)
##   *.dm.json              descarga encargada al sistema (DownloadManager):
##                          su id y dónde deja el archivo
##
## El formato de state.json es un contrato con boot.gd, que se ejecuta desde
## el APK (sin parches): mantenerlo compatible hacia atrás.

const PATCH_PREFIX := "patch-"
const APK_PREFIX := "update-"
const DOWNLOAD_PREFIX := "download-"

## Carpeta base. Los tests la cambian para no tocar los datos reales.
static var base_dir := "user://updates"


static func state_path() -> String:
	return base_dir.path_join("state.json")


static func patch_path(version: String) -> String:
	return base_dir.path_join("%s%s.pck" % [PATCH_PREFIX, version])


static func apk_path(version: String) -> String:
	return base_dir.path_join("%s%s.apk" % [APK_PREFIX, version])


## Donde se descarga un parche antes de instalarlo.
static func patch_download_path(version: String) -> String:
	return base_dir.path_join("%s%s.pck" % [DOWNLOAD_PREFIX, version])


static func read_state() -> Dictionary:
	if not FileAccess.file_exists(state_path()):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(state_path()))
	return data if data is Dictionary else {}


static func write_state(state: Dictionary) -> Error:
	DirAccess.make_dir_recursive_absolute(base_dir)
	# Se escribe aparte y se renombra: si el juego se cierra a medias, el estado
	# anterior sigue entero (un state.json a medias haría perder el parche).
	var temp := state_path() + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(state))
	file.close()
	var err := DirAccess.rename_absolute(temp, state_path())
	if err != OK:
		DirAccess.remove_absolute(state_path())
		err = DirAccess.rename_absolute(temp, state_path())
	return err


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


## Borra APK, parches descargados y descargas a medias que ya no son más
## nuevos que `current_version`. Las de versiones nuevas se conservan para
## continuar donde se quedaron.
static func cleanup(current_version: String) -> void:
	var dir := DirAccess.open(base_dir)
	if dir == null:
		return
	for file in dir.get_files():
		var version := download_version(file)
		if version == "-":
			continue
		if version.is_empty() or not UpdateChecker.is_newer(version, current_version):
			if file.ends_with(".dm.json"):
				_remove_system_file(base_dir.path_join(file))
			dir.remove(file)


## Versión de un archivo de descarga ("update-1.2.0.apk", "download-1.2.0.pck.part"…).
## "" si es una descarga sin versión (antigua); "-" si no es una descarga.
static func download_version(file: String) -> String:
	var name := file.trim_suffix(".json")
	var partial := name.ends_with(".part") or name.ends_with(".dm")
	name = name.trim_suffix(".dm")
	name = name.trim_suffix(".part")
	if name.begins_with(APK_PREFIX) and name.ends_with(".apk"):
		return name.trim_prefix(APK_PREFIX).trim_suffix(".apk")
	if name.begins_with(DOWNLOAD_PREFIX) and name.ends_with(".pck"):
		return name.trim_prefix(DOWNLOAD_PREFIX).trim_suffix(".pck")
	return "" if partial else "-"


## Borra el archivo que dejó el DownloadManager (fuera de user://). La entrada
## del sistema la quita UpdateDownloader cuando la recupera o termina.
static func _remove_system_file(meta_path: String) -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
	if data is Dictionary:
		var path := str(data.get("path", ""))
		if path.get_file().begins_with("brilloria-") and FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


static func _remove_matching(prefix: String, suffix: String, keep: String) -> void:
	var dir := DirAccess.open(base_dir)
	if dir == null:
		return
	for file in dir.get_files():
		if file != keep and file.begins_with(prefix) and file.ends_with(suffix):
			dir.remove(file)
