extends Node
## Arranque del juego. Antes de cargar nada más, monta el parche de contenido
## (.pck) que haya descargado el actualizador, si es válido para este APK, y
## después abre la pantalla de carga (que carga la escena de juego).
##
## IMPORTANTE: este script se ejecuta siempre desde el APK, antes de cualquier
## parche. Por eso:
##   - No usa clases del proyecto (class_name), sólo API del motor: así todas
##     las clases del juego se cargan ya desde el parche.
##   - Cambiarlo obliga a publicar un APK nuevo: forma parte de la "huella
##     nativa" que calcula el workflow de publicación.
##
## Estado (user://updates/state.json), escrito por UpdateStore:
##   {"version": "0.1.3", "native_build": "…", "file": "patch-0.1.3.pck",
##    "size": 123, "pending_boots": 0, "rejected": "0.1.2"}
## `pending_boots` cuenta arranques con el parche sin confirmar: el juego lo
## pone a 0 al cargar su escena (UpdateStore.confirm_boot, en LoadingScreen y Main). Si un parche
## falla MAX_PENDING_BOOTS veces seguidas se descarta y se vuelve al APK.

## La pantalla de carga sale ya del parche: se puede cambiar sin publicar un APK.
const MAIN_SCENE := "res://scenes/boot/loading.tscn"
const UPDATES_DIR := "user://updates"
const STATE_FILE := "user://updates/state.json"
const MAX_PENDING_BOOTS := 2


func _ready() -> void:
	apply_patch()
	get_tree().change_scene_to_file.call_deferred(MAIN_SCENE)


## Monta el parche si procede. Devuelve la versión aplicada o "".
static func apply_patch() -> String:
	var state := _read_state()
	var version := str(state.get("version", ""))
	if version.is_empty():
		return ""
	var path := UPDATES_DIR.path_join(str(state.get("file", "")).get_file())
	var pending := int(state.get("pending_boots", 0))
	var apk_version := str(ProjectSettings.get_setting("application/config/version", "0.0.0"))
	var apk_native := str(ProjectSettings.get_setting("application/config/native_build", ""))
	var problem := ""
	if str(state.get("native_build", "")) != apk_native:
		problem = "es de otro APK"
	elif not _is_newer(version, apk_version):
		problem = "el APK ya incluye esta versión"
	elif pending >= MAX_PENDING_BOOTS:
		problem = "falló en %d arranques" % pending
	elif not FileAccess.file_exists(path) or FileAccess.get_size(path) != int(state.get("size", -1)):
		problem = "falta el archivo o está incompleto"
	if not problem.is_empty():
		_discard(state, path, pending >= MAX_PENDING_BOOTS)
		print("Actualización: parche %s descartado (%s)." % [version, problem])
		return ""
	state["pending_boots"] = pending + 1
	_write_state(state)
	if not ProjectSettings.load_resource_pack(path):
		_discard(state, path, true)
		print("Actualización: no se pudo montar el parche %s." % version)
		return ""
	# Desde aquí el juego se identifica con la versión del parche.
	ProjectSettings.set_setting("application/config/version", version)
	print("Actualización: parche %s aplicado sobre el APK %s." % [version, apk_version])
	return version


static func _discard(state: Dictionary, path: String, rejected: bool) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	var next := {}
	if rejected:
		next["rejected"] = str(state.get("version", ""))
	elif state.has("rejected"):
		next["rejected"] = state["rejected"]
	_write_state(next)


static func _read_state() -> Dictionary:
	if not FileAccess.file_exists(STATE_FILE):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(STATE_FILE))
	return data if data is Dictionary else {}


static func _write_state(state: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(UPDATES_DIR)
	# Aparte y renombrado (ver UpdateStore.write_state): nunca queda un estado a medias.
	var temp := STATE_FILE + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify(state))
	file.close()
	if DirAccess.rename_absolute(temp, STATE_FILE) != OK:
		DirAccess.remove_absolute(STATE_FILE)
		DirAccess.rename_absolute(temp, STATE_FILE)


## "0.1.10" > "0.1.9". Copia mínima de UpdateChecker.is_newer (ver nota arriba).
static func _is_newer(remote: String, local: String) -> bool:
	var a := remote.trim_prefix("v").get_slice("-", 0).split(".")
	var b := local.trim_prefix("v").get_slice("-", 0).split(".")
	for i in 3:
		var x := int(a[i]) if i < a.size() else 0
		var y := int(b[i]) if i < b.size() else 0
		if x != y:
			return x > y
	return false
