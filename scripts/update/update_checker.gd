class_name UpdateChecker
extends Node
## Comprueba si hay una versión más nueva publicada como Release de GitHub y
## decide CÓMO actualizar:
##
##   PATCH  sólo cambia el contenido del juego (escenas, scripts, gráficos…):
##          se descarga el .pck y se aplica al volver a abrir el juego.
##   APK    cambia la parte nativa (motor, permisos, configuración, icono):
##          se descarga el APK y se abre el instalador de Android.
##   PAGE   release antigua o incompleta: se abre la página de la release.
##
## La decisión sale de update.json (lo genera el workflow): si su
## `native_build` coincide con el del APK instalado, basta el parche.
## Sólo se comprueba una vez por sesión, aunque la escena se reinicie.

signal update_available(info: ReleaseInfo)
signal check_finished(found_update: bool)

enum Kind { PATCH, APK, PAGE }

const API_URL := "https://api.github.com/repos/%s/releases/latest"
const MANIFEST_ASSET := "update.json"
const PATCH_ASSET := "project-aether.pck"

@export var repository: String = "jmblanco-dev/rpg-apk"
## Nombre fijo del APK en cada release (lo genera el workflow de GitHub Actions).
@export var apk_asset_name: String = "project-aether.apk"
@export var timeout_seconds: float = 8.0

static var _checked_this_session := false


class ReleaseInfo:
	extends RefCounted
	var version: String = ""
	var notes: String = ""
	var page_url: String = ""
	## Nombre → {"url": String, "size": int} de cada archivo de la release.
	var assets: Dictionary = {}
	## Decisión (ver plan_update).
	var kind: Kind = Kind.PAGE
	var download_url: String = ""
	var size: int = -1
	var sha256: String = ""
	var native_build: String = ""


static func current_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))


## Huella de la parte nativa del APK instalado (la estampa el workflow).
static func native_build() -> String:
	return str(ProjectSettings.get_setting("application/config/native_build", ""))


## Lanza la comprobación. Devuelve false si ya se hizo en esta sesión.
func check(force: bool = false) -> bool:
	if _checked_this_session and not force:
		return false
	_checked_this_session = true
	UpdateStore.cleanup(current_version())
	_fetch(API_URL % repository, _on_release_received)
	return true


func _fetch(url: String, callback: Callable) -> void:
	var http := HTTPRequest.new()
	http.timeout = timeout_seconds
	add_child(http)
	http.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		http.queue_free()
		var ok := result == HTTPRequest.RESULT_SUCCESS and code == 200
		callback.call(body.get_string_from_utf8() if ok else ""))
	var headers := PackedStringArray([
		"Accept: application/vnd.github+json",
		"User-Agent: ProjectAether/%s" % current_version(),
	])
	if http.request(url, headers) != OK:
		http.queue_free()
		callback.call("")


func _on_release_received(text: String) -> void:
	var info := parse_release(text, apk_asset_name)
	if info == null or not is_newer(info.version, current_version()):
		_finish(null)
		return
	if not info.assets.has(MANIFEST_ASSET):
		_finish(plan_update(info, {}, native_build(), UpdateStore.rejected_version(), apk_asset_name))
		return
	_fetch(info.assets[MANIFEST_ASSET]["url"], func(manifest_text: String) -> void:
		var manifest := parse_manifest(manifest_text)
		_finish(plan_update(info, manifest, native_build(), UpdateStore.rejected_version(), apk_asset_name)))


func _finish(info: ReleaseInfo) -> void:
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
	var assets: Variant = release.get("assets", [])
	if assets is Array:
		for asset: Variant in assets:
			if asset is Dictionary and asset.has("browser_download_url"):
				info.assets[str(asset.get("name", ""))] = {
					"url": str(asset["browser_download_url"]),
					"size": int(asset.get("size", -1)),
				}
	return plan_update(info, {}, "", "", asset_name)


## Lee update.json. Devuelve {} si no es válido.
##   {"version": "0.1.3", "native_build": "ab12…",
##    "apk": {"name": "…", "size": 1, "sha256": "…"}, "pck": {…}}
static func parse_manifest(json_text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(json_text) != OK or not json.data is Dictionary:
		return {}
	var manifest := json.data as Dictionary
	if parse_version(str(manifest.get("version", ""))).is_empty() or str(manifest.get("native_build", "")).is_empty():
		return {}
	for key in ["apk", "pck"]:
		if manifest.has(key):
			var entry: Variant = manifest[key]
			if not entry is Dictionary or str(entry.get("name", "")).is_empty() or str(entry.get("sha256", "")).length() != 64:
				manifest.erase(key)
	return manifest


## Decide cómo actualizar y rellena kind/download_url/size/sha256 de `info`.
static func plan_update(info: ReleaseInfo, manifest: Dictionary, local_native: String, rejected_version: String, apk_name: String) -> ReleaseInfo:
	var matches := not manifest.is_empty() and str(manifest["version"]).trim_prefix("v") == info.version
	if matches:
		info.native_build = str(manifest["native_build"])
		var can_patch := info.native_build == local_native and info.version != rejected_version
		for kind: Kind in ([Kind.PATCH, Kind.APK] if can_patch else [Kind.APK]):
			var entry: Dictionary = manifest.get("pck" if kind == Kind.PATCH else "apk", {})
			if not entry.is_empty() and info.assets.has(entry["name"]):
				info.kind = kind
				info.download_url = info.assets[entry["name"]]["url"]
				info.size = int(entry.get("size", -1))
				info.sha256 = str(entry["sha256"]).to_lower()
				return info
	if info.assets.has(apk_name):
		info.kind = Kind.APK
		info.download_url = info.assets[apk_name]["url"]
		info.size = int(info.assets[apk_name]["size"])
		info.sha256 = ""
	else:
		info.kind = Kind.PAGE
		info.download_url = info.page_url
		info.size = -1
		info.sha256 = ""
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
