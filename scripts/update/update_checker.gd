class_name UpdateChecker
extends Node
## Comprueba si hay una versión más nueva publicada como Release de GitHub.
##
## Flujo: GET /repos/<repo>/releases/latest → compara `tag_name` (v1.2.3) con
## application/config/version → si es mayor, emite update_available con la
## URL del APK. La instalación la confirma siempre el usuario (Android lo exige).
## Sólo se comprueba una vez por sesión, aunque la escena se reinicie.

signal update_available(info: ReleaseInfo)
signal check_finished(found_update: bool)

const API_URL := "https://api.github.com/repos/%s/releases/latest"

@export var repository: String = "jmblanco-dev/rpg-apk"
## Nombre fijo del APK en cada release (lo genera el workflow de GitHub Actions).
@export var apk_asset_name: String = "project-aether.apk"
@export var timeout_seconds: float = 8.0

static var _checked_this_session := false


class ReleaseInfo:
	extends RefCounted
	var version: String = ""
	var notes: String = ""
	var download_url: String = ""
	var page_url: String = ""


static func current_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))


## Lanza la comprobación. Devuelve false si ya se hizo en esta sesión.
func check(force: bool = false) -> bool:
	if _checked_this_session and not force:
		return false
	_checked_this_session = true
	var http := HTTPRequest.new()
	http.timeout = timeout_seconds
	add_child(http)
	http.request_completed.connect(_on_request_completed.bind(http))
	var headers := PackedStringArray([
		"Accept: application/vnd.github+json",
		"User-Agent: ProjectAether/%s" % current_version(),
	])
	if http.request(API_URL % repository, headers) != OK:
		_finish(null, http)
	return true


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, http: HTTPRequest) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		_finish(null, http)
		return
	var info := parse_release(body.get_string_from_utf8(), apk_asset_name)
	if info != null and is_newer(info.version, current_version()):
		_finish(info, http)
	else:
		_finish(null, http)


func _finish(info: ReleaseInfo, http: HTTPRequest) -> void:
	http.queue_free()
	if info != null:
		update_available.emit(info)
	check_finished.emit(info != null)


# --- Lógica pura (testeada en tests/test_update_checker.gd) -------------------------

## Interpreta la respuesta JSON de la API de releases. Devuelve null si no es válida.
static func parse_release(json_text: String, asset_name: String) -> ReleaseInfo:
	var json := JSON.new()
	if json.parse(json_text) != OK or not json.data is Dictionary:
		return null
	var release := json.data as Dictionary
	var tag := str(release.get("tag_name", ""))
	if tag.is_empty() or parse_version(tag).is_empty():
		return null
	var info := ReleaseInfo.new()
	info.version = tag.trim_prefix("v")
	info.notes = str(release.get("body", "")).strip_edges()
	info.page_url = str(release.get("html_url", ""))
	info.download_url = info.page_url
	var assets: Variant = release.get("assets", [])
	if assets is Array:
		for asset: Variant in assets:
			if asset is Dictionary and str(asset.get("name", "")) == asset_name:
				info.download_url = str(asset.get("browser_download_url", info.page_url))
				break
	return info


## "v1.2.3" o "1.2.3-beta" → [1, 2, 3]. Vacío si no es una versión válida.
static func parse_version(text: String) -> PackedInt32Array:
	var core := text.strip_edges().trim_prefix("v").get_slice("-", 0).get_slice("+", 0)
	var parts := core.split(".")
	if parts.is_empty() or parts.size() > 3:
		return PackedInt32Array()
	var numbers := PackedInt32Array()
	for part in parts:
		if not part.is_valid_int() or int(part) < 0:
			return PackedInt32Array()
		numbers.append(int(part))
	while numbers.size() < 3:
		numbers.append(0)
	return numbers


static func is_newer(remote: String, local: String) -> bool:
	var a := parse_version(remote)
	var b := parse_version(local)
	if a.is_empty():
		return false
	if b.is_empty():
		return true
	for i in 3:
		if a[i] != b[i]:
			return a[i] > b[i]
	return false
