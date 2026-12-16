class_name UpdateDownloader
extends Node
## Descarga reanudable de una actualización (APK o parche), con progreso, y
## comprobación de tamaño y SHA-256 antes de darla por buena.
##
## Pensada para Android, donde el juego puede irse a segundo plano en cualquier
## momento (minimizar, bloquear el móvil):
## - Si se puede, la descarga se encarga al sistema (SystemDownloads: en Android
##   el DownloadManager), que sigue aunque Android congele o mate el juego. Su
##   id se guarda en "<destino>.dm.json" para recuperarla al volver a abrirlo.
##   Si el sistema no está disponible o la descarga falla allí, se usa el
##   descargador propio:
## - La transferencia va en un hilo propio (HTTPClient): sigue mientras Android
##   deje vivo el proceso aunque el bucle del juego esté parado.
## - Los datos se escriben en "<destino>.part" y lo que se espera en
##   "<destino>.part.json" (URL, tamaño, hash). Si la conexión se corta, el
##   sistema congela la app o la mata, la siguiente vez se pide sólo lo que
##   falta (cabecera Range) en lugar de empezar de cero.
## - Reintenta solo tras un corte (con esperas crecientes) y, en segundo plano,
##   no se rinde: espera a que vuelva la red. Al volver al juego reconecta en
##   el acto si la transferencia estaba parada.
## - El archivo con el nombre definitivo está siempre completo y verificado.

signal progress(downloaded: int, total: int)
signal finished(error_message: String)

enum Response { APPEND, RESTART, DISCARD, COMPLETE, REDIRECT, RETRY, FAIL }

const META_SUFFIX := ".json"
const SYSTEM_SUFFIX := ".dm.json"
## Cada cuánto se pregunta al sistema por su descarga.
const SYSTEM_POLL_SECONDS := 0.5
const SYSTEM_SAVE_MSEC := 3000
const MAX_REDIRECTS := 8
## Intentos seguidos sin recibir ni un byte antes de rendirse (en primer plano).
const MAX_FAILED_ATTEMPTS := 6
const FLUSH_BYTES := 512 * 1024
const READ_SLEEP_MSEC := 5
const CANCELLED := "Descarga cancelada."

## Sin datos durante este tiempo, la conexión se da por muerta y se reabre.
var stall_seconds: float = 20.0
var connect_timeout_seconds: float = 20.0
## Espera antes de cada reintento (el último se repite). Los tests la acortan.
var retry_delays: Array[float] = [1.0, 2.0, 4.0, 8.0, 15.0, 30.0]

## Descargas del sistema. Si es null se crea AndroidDownloads al empezar (en
## Android). Los tests ponen una falsa.
var system: SystemDownloads
var use_system_downloads: bool = true

var _thread: Thread
var _system_id := -1
var _system_file := ""
var _poll_left := 0.0
var _system_saved_msec := 0
var _mutex := Mutex.new()
# Compartido con el hilo (siempre bajo _mutex).
var _cancel := false
var _kick := false
var _background := false
var _downloaded := 0
var _total := -1
var _last_data_msec := 0
# Fijado antes de lanzar el hilo; el hilo sólo lo lee.
var _url := ""
var _target := ""
var _expected_size := -1
var _expected_sha256 := ""
var _keep_screen_was_on := false


func is_running() -> bool:
	return _thread != null or _system_id >= 0


## ¿La lleva el sistema (sigue aunque se cierre el juego)?
func is_system_download() -> bool:
	return _system_id >= 0


## Empieza o continúa la descarga de `url` en `target`. Tamaño y hash son
## opcionales (-1, ""), pero sin ellos no se puede reanudar con seguridad.
func start(url: String, target: String, expected_size: int = -1, expected_sha256: String = "") -> void:
	cancel()
	_prepare(url, target, expected_size, expected_sha256)
	if _start_system():
		return
	_start_thread()


func _start_thread() -> void:
	# Mientras descarga, la pantalla no se apaga sola (no pide permisos).
	_keep_screen_was_on = DisplayServer.screen_is_kept_on()
	DisplayServer.screen_set_keep_on(true)
	_thread = Thread.new()
	_thread.start(_thread_main)


## Para la descarga. Con el descargador propio, lo ya bajado se conserva para
## continuar más tarde; la del sistema se anula (no se puede pausar).
func cancel() -> void:
	if _system_id >= 0:
		system.remove(_system_id)
		_remove(_target + SYSTEM_SUFFIX)
		_system_id = -1
	if _thread == null:
		return
	_set_flag("_cancel", true)
	_thread.wait_to_finish()
	_thread = null
	DisplayServer.screen_set_keep_on(_keep_screen_was_on)


## Deja de vigilar la descarga del sistema sin anularla: Android la termina y
## se recupera con start() (la próxima vez que se abra el aviso).
func detach() -> void:
	_system_id = -1


## Bytes ya descargados de una descarga a medias que se puede continuar
## (0 si no hay o es de otra versión).
static func partial_bytes(url: String, target: String, expected_size: int, expected_sha256: String) -> int:
	var bytes := 0
	var part := target + ".part"
	if FileAccess.file_exists(part) and meta_matches(_read_meta(part), url, expected_size, expected_sha256):
		bytes = FileAccess.get_size(part)
	var system_meta := _read_json(target + SYSTEM_SUFFIX)
	if meta_matches(system_meta, url, expected_size, expected_sha256):
		# Lo último que se vio; el sistema puede haber seguido después.
		bytes = maxi(bytes, maxi(int(system_meta.get("bytes", 0)), 1))
	return bytes


## Descarga en el hilo que llama, sin señales. Para los tests.
func download_blocking(url: String, target: String, expected_size: int = -1, expected_sha256: String = "") -> String:
	_prepare(url, target, expected_size, expected_sha256)
	return _session()


func _prepare(url: String, target: String, expected_size: int, expected_sha256: String) -> void:
	_url = url
	_target = target
	_expected_size = expected_size
	_expected_sha256 = expected_sha256.to_lower()
	_mutex.lock()
	_cancel = false
	_kick = false
	_downloaded = 0
	_total = expected_size
	_last_data_msec = Time.get_ticks_msec()
	_mutex.unlock()


func _process(delta: float) -> void:
	if _system_id >= 0:
		_poll_left -= delta
		if _poll_left <= 0.0:
			_poll_left = SYSTEM_POLL_SECONDS
			poll_system()
		return
	if _thread == null:
		return
	_mutex.lock()
	var downloaded := _downloaded
	var total := _total
	_mutex.unlock()
	progress.emit(downloaded, total)


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED:
			_set_flag("_background", true)
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			_set_flag("_background", false)
			_poll_left = 0.0
			# Si Android congeló la app, la conexión suele estar muerta: reabrirla ya.
			_mutex.lock()
			if Time.get_ticks_msec() - _last_data_msec > 2000:
				_kick = true
			_mutex.unlock()
		NOTIFICATION_PREDELETE:
			# La del sistema sigue sola: se recupera al volver a abrir el diálogo.
			_system_id = -1
			if _thread != null:
				_set_flag("_cancel", true)
				_thread.wait_to_finish()
				_thread = null


func _thread_main() -> void:
	var error := _session()
	_finish_from_thread.call_deferred(error)


func _finish_from_thread(error: String) -> void:
	if _thread == null:
		return  # Cancelada mientras tanto.
	_thread.wait_to_finish()
	_thread = null
	DisplayServer.screen_set_keep_on(_keep_screen_was_on)
	if error == CANCELLED:
		return
	_mutex.lock()
	var downloaded := _downloaded
	var total := _total
	_mutex.unlock()
	progress.emit(downloaded, total)
	finished.emit(error)


# --- Descarga del sistema ------------------------------------------------------------

## Encarga la descarga al sistema, o recupera la que ya llevaba. false si no se puede.
func _start_system() -> bool:
	if not use_system_downloads:
		return false
	if system == null:
		system = AndroidDownloads.create()
	if system == null:
		return false
	var meta_path := _target + SYSTEM_SUFFIX
	var meta := _read_json(meta_path)
	if not meta.is_empty():
		var old_id := int(meta.get("id", -1))
		var row := system.query(old_id)
		if meta_matches(meta, _url, _expected_size, _expected_sha256) and not row.is_empty() \
				and SystemDownloads.summarize(int(row.get("status", 0))) != "failed":
			_system_id = old_id
			_system_file = str(meta.get("file", ""))
			_poll_left = 0.0
			return true
		system.remove(old_id)
		_remove(meta_path)
	_system_file = "brilloria-" + _target.get_file()
	_remove(system.file_path(_system_file))
	var headers := {
		"User-Agent": "ProjectAether/%s" % UpdateChecker.current_version(),
		"Accept": "application/octet-stream",
	}
	var id := system.enqueue(_url, _system_file, "Brilloria", "Descargando la actualización", headers)
	if id < 0:
		return false
	_system_id = id
	_poll_left = 0.0
	_save_system_meta(0)
	return true


## Pregunta al sistema cómo va (lo llama _process; los tests, a mano).
func poll_system() -> void:
	if _system_id < 0:
		return
	var row := system.query(_system_id)
	var state := "failed" if row.is_empty() else SystemDownloads.summarize(int(row.get("status", 0)))
	match state:
		"running":
			var total := int(row.get("total", -1))
			_set_progress(int(row.get("bytes", 0)), total if total > 0 else _expected_size)
			if Time.get_ticks_msec() - _system_saved_msec >= SYSTEM_SAVE_MSEC:
				_save_system_meta(int(row.get("bytes", 0)))
			progress.emit(_downloaded, _total)
		"done":
			_finish_system()
		_:
			# Falló en el sistema (o desapareció): sigue el descargador propio.
			push_warning("Descarga del sistema fallida (motivo %s): se sigue con la propia." % str(row.get("reason", "?")))
			system.remove(_system_id)
			_remove(_target + SYSTEM_SUFFIX)
			_system_id = -1
			_start_thread()


func _finish_system() -> void:
	var id := _system_id
	_system_id = -1
	var path := system.file_path(_system_file)
	var error := verify(path, _expected_size, _expected_sha256)
	if error.is_empty():
		_remove(_target)
		if DirAccess.rename_absolute(path, _target) != OK:
			# Otra partición (almacenamiento externo): se copia.
			if DirAccess.copy_absolute(path, _target) != OK:
				_remove(_target)
				error = "No se pudo guardar la descarga."
	system.remove(id)
	_remove(path)
	_remove(_target + SYSTEM_SUFFIX)
	if not error.is_empty():
		finished.emit(error)
		return
	_remove(_part_path())
	_remove(_part_path() + META_SUFFIX)
	var size := FileAccess.get_size(_target)
	_set_progress(size, size)
	progress.emit(size, size)
	finished.emit("")


func _save_system_meta(bytes: int) -> void:
	_system_saved_msec = Time.get_ticks_msec()
	var file := FileAccess.open(_target + SYSTEM_SUFFIX, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({
			"id": _system_id, "url": _url, "size": _expected_size, "sha256": _expected_sha256,
			"file": _system_file, "path": system.file_path(_system_file), "bytes": bytes,
		}))


# --- Sesión de descarga (hilo) -----------------------------------------------------

func _session() -> String:
	var part := _part_path()
	DirAccess.make_dir_recursive_absolute(_target.get_base_dir())
	if not meta_matches(_read_meta(part), _url, _expected_size, _expected_sha256):
		_remove(part)
	_write_meta(part)
	var failures := 0
	while true:
		var result := _attempt()
		if _flag("_cancel"):
			return CANCELLED
		if result.get("done", false):
			break
		if result.get("fatal", false):
			return result["error"]
		failures = 0 if result.get("progressed", false) else failures + 1
		var kicked := _take_kick()
		if failures >= MAX_FAILED_ATTEMPTS and not _flag("_background") and not kicked:
			return result["error"]
		if not kicked and not _sleep(retry_delay(failures)):
			return CANCELLED
	var error := verify(part, _expected_size, _expected_sha256)
	if not error.is_empty():
		_remove(part)
		_remove(part + META_SUFFIX)
		return error
	_remove(_target)
	if DirAccess.rename_absolute(part, _target) != OK:
		return "No se pudo guardar la descarga."
	_remove(part + META_SUFFIX)
	return ""


## Un intento: conecta (siguiendo redirecciones), pide desde lo que ya hay y
## escribe. Devuelve {done} | {fatal, error} | {progressed, error}.
func _attempt() -> Dictionary:
	var part := _part_path()
	var offset := FileAccess.get_size(part) if FileAccess.file_exists(part) else 0
	if _expected_size >= 0 and offset > _expected_size:
		_remove(part)
		offset = 0
	_set_progress(offset, _expected_size)
	if _expected_size > 0 and offset == _expected_size:
		return {"done": true}
	var url := _url
	for _redirect in MAX_REDIRECTS + 1:
		var parts := parse_url(url)
		if parts.is_empty():
			return {"fatal": true, "error": "La dirección de descarga no es válida."}
		var client := HTTPClient.new()
		var tls: TLSOptions = TLSOptions.client() if parts["tls"] else null
		if client.connect_to_host(parts["host"], parts["port"], tls) != OK:
			return {"error": "Sin conexión."}
		if not _wait_while(client, [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING], connect_timeout_seconds):
			client.close()
			return {"error": "Sin conexión o la descarga se interrumpió."}
		if client.get_status() != HTTPClient.STATUS_CONNECTED:
			client.close()
			return {"error": "Sin conexión."}
		if client.request(HTTPClient.METHOD_GET, parts["path"], request_headers(offset)) != OK:
			client.close()
			return {"error": "Sin conexión o la descarga se interrumpió."}
		if not _wait_while(client, [HTTPClient.STATUS_REQUESTING], stall_seconds) or not client.has_response():
			client.close()
			return {"error": "Sin conexión o la descarga se interrumpió."}
		var code := client.get_response_code()
		var headers := lower_keys(client.get_response_headers_as_dictionary())
		match classify_response(code, offset, str(headers.get("content-range", ""))):
			Response.REDIRECT:
				client.close()
				url = resolve_location(url, str(headers.get("location", "")))
				continue
			Response.COMPLETE:
				client.close()
				return {"done": true}
			Response.DISCARD:
				client.close()
				_remove(part)
				return {"error": "El servidor no pudo continuar la descarga."}
			Response.RETRY:
				client.close()
				return {"error": "El servidor respondió con el código %d." % code}
			Response.FAIL:
				client.close()
				return {"fatal": true, "error": "El servidor respondió con el código %d." % code}
			Response.RESTART:
				offset = 0
		var total := -1
		var content_range := parse_content_range(str(headers.get("content-range", "")))
		if not content_range.is_empty():
			total = content_range["total"]
		elif headers.has("content-length"):
			total = offset + int(headers["content-length"])
		if total < 0:
			total = _expected_size
		var result := _read_body(client, part, offset, total)
		client.close()
		return result
	return {"fatal": true, "error": "Demasiadas redirecciones."}


func _read_body(client: HTTPClient, part: String, offset: int, total: int) -> Dictionary:
	var file: FileAccess
	if offset > 0:
		file = FileAccess.open(part, FileAccess.READ_WRITE)
		if file:
			file.seek(offset)
	else:
		file = FileAccess.open(part, FileAccess.WRITE)
	if file == null:
		return {"fatal": true, "error": "No se pudo guardar la descarga."}
	var start_offset := offset
	var since_flush := 0
	var last_data := Time.get_ticks_msec()
	_set_progress(offset, total)
	while client.get_status() == HTTPClient.STATUS_BODY:
		if _flag("_cancel") or _flag("_kick"):
			break
		client.poll()
		var chunk := client.read_response_body_chunk()
		if chunk.is_empty():
			if Time.get_ticks_msec() - last_data > int(stall_seconds * 1000.0):
				break
			OS.delay_msec(READ_SLEEP_MSEC)
			continue
		file.store_buffer(chunk)
		offset += chunk.size()
		since_flush += chunk.size()
		last_data = Time.get_ticks_msec()
		if since_flush >= FLUSH_BYTES:
			file.flush()
			since_flush = 0
		_set_progress(offset, total)
	file.close()
	var progressed := offset > start_offset
	var finished_cleanly := client.get_status() == HTTPClient.STATUS_CONNECTED or client.get_status() == HTTPClient.STATUS_DISCONNECTED
	if (total >= 0 and offset >= total) or (total < 0 and finished_cleanly and not _flag("_cancel") and not _flag("_kick")):
		return {"done": true}
	return {"progressed": progressed, "error": "Sin conexión o la descarga se interrumpió."}


## Hace poll mientras el estado esté en `states`. false si se agota el tiempo o se cancela.
func _wait_while(client: HTTPClient, states: Array, timeout: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(timeout * 1000.0)
	while client.get_status() in states:
		if _flag("_cancel") or _flag("_kick") or Time.get_ticks_msec() > deadline:
			return false
		client.poll()
		OS.delay_msec(10)
	return true


## Espera interrumpible. false si se cancela.
func _sleep(seconds: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if _flag("_cancel"):
			return false
		if _take_kick():
			return true
		OS.delay_msec(20)
	return not _flag("_cancel")


func retry_delay(failures: int) -> float:
	if retry_delays.is_empty():
		return 0.0
	return retry_delays[clampi(failures - 1, 0, retry_delays.size() - 1)]


func _set_progress(downloaded: int, total: int) -> void:
	_mutex.lock()
	if downloaded != _downloaded:
		_last_data_msec = Time.get_ticks_msec()
	_downloaded = downloaded
	_total = total
	_mutex.unlock()


func _flag(name: String) -> bool:
	_mutex.lock()
	var value: bool = get(name)
	_mutex.unlock()
	return value


func _set_flag(name: String, value: bool) -> void:
	_mutex.lock()
	set(name, value)
	_mutex.unlock()


func _take_kick() -> bool:
	_mutex.lock()
	var kicked := _kick
	_kick = false
	_mutex.unlock()
	return kicked


# --- Lógica pura (testeable) -------------------------------------------------------

## Qué hacer con la respuesta a una petición que empezaba en `offset`.
static func classify_response(code: int, offset: int, content_range: String) -> Response:
	if code in [301, 302, 303, 307, 308]:
		return Response.REDIRECT
	if code == 206:
		var span := parse_content_range(content_range)
		if span.is_empty() or span["start"] != offset:
			return Response.DISCARD
		return Response.APPEND
	if code == 200:
		# El servidor ignoró el Range (o no se pidió): llega el archivo entero.
		return Response.RESTART if offset > 0 else Response.APPEND
	if code == 416:
		# Ya no queda nada que pedir: se verifica lo que hay.
		return Response.COMPLETE if offset > 0 else Response.FAIL
	if code == 408 or code == 429 or code >= 500:
		return Response.RETRY
	return Response.FAIL


## "bytes 100-199/1000" → {start, end, total} (total -1 si es "*"). {} si no es válido.
static func parse_content_range(value: String) -> Dictionary:
	var text := value.strip_edges().to_lower()
	if not text.begins_with("bytes "):
		return {}
	var spec := text.trim_prefix("bytes ").strip_edges()
	var slash := spec.find("/")
	var dash := spec.find("-")
	if slash < 0 or dash < 0 or dash > slash:
		return {}
	var start_text := spec.substr(0, dash)
	var end_text := spec.substr(dash + 1, slash - dash - 1)
	var total_text := spec.substr(slash + 1)
	if not start_text.is_valid_int() or not end_text.is_valid_int():
		return {}
	if total_text != "*" and not total_text.is_valid_int():
		return {}
	return {"start": int(start_text), "end": int(end_text), "total": -1 if total_text == "*" else int(total_text)}


## Cabeceras de la petición: pide sólo lo que falta si ya hay algo.
static func request_headers(offset: int) -> PackedStringArray:
	var headers := PackedStringArray([
		"User-Agent: ProjectAether/%s" % UpdateChecker.current_version(),
		"Accept: application/octet-stream",
		"Accept-Encoding: identity",
	])
	if offset > 0:
		headers.append("Range: bytes=%d-" % offset)
	return headers


## "https://host:puerto/ruta?x" → {tls, host, port, path}. {} si no es válida.
static func parse_url(url: String) -> Dictionary:
	var tls: bool
	var rest: String
	if url.begins_with("https://"):
		tls = true
		rest = url.substr(8)
	elif url.begins_with("http://"):
		tls = false
		rest = url.substr(7)
	else:
		return {}
	var slash := rest.find("/")
	var authority := rest if slash < 0 else rest.substr(0, slash)
	var path := "/" if slash < 0 else rest.substr(slash)
	var port := 443 if tls else 80
	var colon := authority.rfind(":")
	if colon >= 0:
		var port_text := authority.substr(colon + 1)
		if not port_text.is_valid_int():
			return {}
		port = int(port_text)
		authority = authority.substr(0, colon)
	if authority.is_empty():
		return {}
	return {"tls": tls, "host": authority, "port": port, "path": path}


## Destino de una redirección (absoluto, sin esquema o relativo a `base`).
static func resolve_location(base: String, location: String) -> String:
	if location.begins_with("http://") or location.begins_with("https://"):
		return location
	var parts := parse_url(base)
	if parts.is_empty() or location.is_empty():
		return location
	var scheme := "https:" if parts["tls"] else "http:"
	if location.begins_with("//"):
		return scheme + location
	var default_port: int = 443 if parts["tls"] else 80
	var origin := "%s//%s" % [scheme, parts["host"]]
	if parts["port"] != default_port:
		origin += ":%d" % parts["port"]
	if location.begins_with("/"):
		return origin + location
	var path: String = parts["path"].get_slice("?", 0)
	return origin + path.get_base_dir().path_join(location)


## ¿Lo guardado junto al .part es de esta misma descarga? Con hash basta el
## hash y el tamaño (la URL de GitHub puede cambiar); sin hash, la URL.
static func meta_matches(meta: Dictionary, url: String, expected_size: int, expected_sha256: String) -> bool:
	if meta.is_empty():
		return false
	if int(meta.get("size", -1)) != expected_size:
		return false
	if not expected_sha256.is_empty():
		return str(meta.get("sha256", "")) == expected_sha256.to_lower()
	return str(meta.get("sha256", "")).is_empty() and str(meta.get("url", "")) == url


static func lower_keys(headers: Dictionary) -> Dictionary:
	var result := {}
	for key: Variant in headers:
		result[str(key).to_lower()] = headers[key]
	return result


## Comprueba un archivo descargado. Devuelve "" si es correcto.
static func verify(path: String, expected_size: int, expected_sha256: String) -> String:
	if not FileAccess.file_exists(path):
		return "No se encontró el archivo descargado."
	if expected_size >= 0 and FileAccess.get_size(path) != expected_size:
		return "La descarga está incompleta."
	if not expected_sha256.is_empty() and FileAccess.get_sha256(path) != expected_sha256.to_lower():
		return "La descarga está dañada."
	return ""


# --- Archivos ----------------------------------------------------------------------

func _part_path() -> String:
	return _target + ".part"


func _write_meta(part: String) -> void:
	var file := FileAccess.open(part + META_SUFFIX, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"url": _url, "size": _expected_size, "sha256": _expected_sha256}))


static func _read_meta(part: String) -> Dictionary:
	return _read_json(part + META_SUFFIX)


static func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


static func _remove(path: String) -> void:
	if not path.is_empty() and FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
