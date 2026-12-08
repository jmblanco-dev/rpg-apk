class_name UpdateDownloader
extends Node
## Descarga un archivo a disco con progreso, y comprueba tamaño y SHA-256
## antes de darlo por bueno. Escribe primero en "<destino>.part" y sólo lo
## renombra al final: un archivo con el nombre definitivo está siempre completo.

signal progress(downloaded: int, total: int)
signal finished(error_message: String)

@export var timeout_seconds: float = 0.0

var _http: HTTPRequest
var _target: String
var _expected_size: int = -1
var _expected_sha256: String = ""
var _total: int = -1


func is_running() -> bool:
	return _http != null


## Empieza a descargar `url` en `target`. Tamaño y hash son opcionales (-1, "").
func start(url: String, target: String, expected_size: int = -1, expected_sha256: String = "") -> void:
	cancel()
	_target = target
	_expected_size = expected_size
	_expected_sha256 = expected_sha256.to_lower()
	_total = expected_size
	DirAccess.make_dir_recursive_absolute(target.get_base_dir())
	_remove(_part_path())
	_http = HTTPRequest.new()
	_http.use_threads = true
	_http.download_chunk_size = 256 * 1024
	_http.timeout = timeout_seconds
	_http.download_file = _part_path()
	add_child(_http)
	_http.request_completed.connect(_on_completed)
	var headers := PackedStringArray(["User-Agent: ProjectAether/%s" % UpdateChecker.current_version()])
	if _http.request(url, headers) != OK:
		_fail("No se pudo iniciar la descarga.")


func cancel() -> void:
	if _http:
		_http.cancel_request()
		_http.queue_free()
		_http = null
		_remove(_part_path())


func _process(_delta: float) -> void:
	if _http == null:
		return
	var body := _http.get_body_size()
	if body > 0:
		_total = body
	progress.emit(_http.get_downloaded_bytes(), _total)


func _on_completed(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_http.queue_free()
	_http = null
	if result != HTTPRequest.RESULT_SUCCESS:
		_fail("Sin conexión o la descarga se interrumpió.")
		return
	if code != 200:
		_fail("El servidor respondió con el código %d." % code)
		return
	var error := verify(_part_path(), _expected_size, _expected_sha256)
	if not error.is_empty():
		_fail(error)
		return
	_remove(_target)
	if DirAccess.rename_absolute(_part_path(), _target) != OK:
		_fail("No se pudo guardar la descarga.")
		return
	finished.emit("")


## Comprueba un archivo descargado. Devuelve "" si es correcto.
static func verify(path: String, expected_size: int, expected_sha256: String) -> String:
	if not FileAccess.file_exists(path):
		return "No se encontró el archivo descargado."
	if expected_size >= 0 and FileAccess.get_size(path) != expected_size:
		return "La descarga está incompleta."
	if not expected_sha256.is_empty() and FileAccess.get_sha256(path) != expected_sha256.to_lower():
		return "La descarga está dañada."
	return ""


func _fail(message: String) -> void:
	_remove(_part_path())
	finished.emit(message)


func _part_path() -> String:
	return _target + ".part"


static func _remove(path: String) -> void:
	if not path.is_empty() and FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
