extends "res://tests/test_case.gd"
## Descarga reanudable: lógica pura (Range, Content-Range, URL, redirecciones)
## y descargas reales contra un servidor HTTP local que corta la conexión,
## ignora el Range o redirige. Usa una carpeta temporal propia.

const DIR := "user://test_downloads"
const SIZE := 300_000


class FakeServer:
	extends RefCounted
	## Servidor HTTP mínimo en un hilo: sirve `data` en /file.bin (con Range)
	## y redirige /redirect → /file.bin.

	var data := PackedByteArray()
	var port := 0
	## Primera respuesta del archivo: sólo se envían estos bytes y se corta.
	var cut_first_after := -1
	var ignore_range := false
	var _server := TCPServer.new()
	var _thread := Thread.new()
	var _mutex := Mutex.new()
	var _stop := false
	var _ranges: Array[String] = []

	func start() -> bool:
		for candidate in range(18431, 18481):
			if _server.listen(candidate, "127.0.0.1") == OK:
				port = candidate
				_thread.start(_loop)
				return true
		return false

	func url(path: String = "/file.bin") -> String:
		return "http://127.0.0.1:%d%s" % [port, path]

	## Cabecera Range de cada petición al archivo ("" si no la llevaba).
	func ranges() -> Array[String]:
		_mutex.lock()
		var copy := _ranges.duplicate()
		_mutex.unlock()
		return copy

	func finish() -> void:
		_mutex.lock()
		_stop = true
		_mutex.unlock()
		_thread.wait_to_finish()
		_server.stop()

	func _loop() -> void:
		while true:
			_mutex.lock()
			var stop := _stop
			_mutex.unlock()
			if stop:
				return
			if _server.is_connection_available():
				_serve(_server.take_connection())
			else:
				OS.delay_msec(5)

	func _serve(peer: StreamPeerTCP) -> void:
		var text := ""
		var deadline := Time.get_ticks_msec() + 3000
		while not text.contains("\r\n\r\n") and Time.get_ticks_msec() < deadline:
			peer.poll()
			var available := peer.get_available_bytes()
			if available > 0:
				text += peer.get_utf8_string(available)
			else:
				OS.delay_msec(2)
		var lines := text.split("\r\n")
		var path := lines[0].get_slice(" ", 1) if not lines.is_empty() else ""
		if path == "/redirect":
			_send(peer, "HTTP/1.1 302 Found\r\nLocation: /file.bin\r\nContent-Length: 0\r\n\r\n", PackedByteArray())
			return
		var range_header := ""
		for line in lines:
			if line.to_lower().begins_with("range:"):
				range_header = line.substr(6).strip_edges()
		_mutex.lock()
		var first := _ranges.is_empty()
		_ranges.append(range_header)
		_mutex.unlock()
		var start := 0
		if not range_header.is_empty() and not ignore_range:
			start = int(range_header.trim_prefix("bytes=").get_slice("-", 0))
			if start >= data.size():
				_send(peer, "HTTP/1.1 416 Range Not Satisfiable\r\nContent-Length: 0\r\n\r\n", PackedByteArray())
				return
		var body := data.slice(start)
		var head := "HTTP/1.1 200 OK\r\n"
		if start > 0:
			head = "HTTP/1.1 206 Partial Content\r\nContent-Range: bytes %d-%d/%d\r\n" % [start, data.size() - 1, data.size()]
		head += "Content-Type: application/octet-stream\r\nContent-Length: %d\r\n\r\n" % body.size()
		if first and cut_first_after >= 0:
			body = body.slice(0, cut_first_after)
		_send(peer, head, body)

	func _send(peer: StreamPeerTCP, head: String, body: PackedByteArray) -> void:
		peer.put_data(head.to_utf8_buffer())
		if not body.is_empty():
			peer.put_data(body)
		peer.disconnect_from_host()


class FakeSystem:
	extends SystemDownloads
	## DownloadManager falso: el test decide cómo va cada descarga.

	var dir := ""
	var rows := {}
	var enqueued: Array[Dictionary] = []
	var removed: Array[int] = []
	var fail_enqueue := false
	var _next_id := 40

	func enqueue(url: String, file_name: String, _title: String, _description: String, headers: Dictionary) -> int:
		if fail_enqueue:
			return -1
		_next_id += 1
		rows[_next_id] = {"status": STATUS_PENDING, "bytes": 0, "total": -1, "reason": 0, "file": file_name}
		enqueued.append({"url": url, "file": file_name, "headers": headers})
		return _next_id

	func query(id: int) -> Dictionary:
		return rows.get(id, {})

	func file_path(file_name: String) -> String:
		return dir.path_join(file_name)

	func remove(id: int) -> void:
		removed.append(id)
		if rows.has(id) and FileAccess.file_exists(file_path(rows[id]["file"])):
			DirAccess.remove_absolute(file_path(rows[id]["file"]))
		rows.erase(id)

	func advance(id: int, bytes: int, total: int) -> void:
		rows[id]["status"] = STATUS_RUNNING
		rows[id]["bytes"] = bytes
		rows[id]["total"] = total

	func complete(id: int, data: PackedByteArray) -> void:
		var file := FileAccess.open(file_path(rows[id]["file"]), FileAccess.WRITE)
		file.store_buffer(data)
		file.close()
		rows[id]["status"] = STATUS_SUCCESSFUL
		rows[id]["bytes"] = data.size()
		rows[id]["total"] = data.size()

	func fail(id: int) -> void:
		rows[id]["status"] = STATUS_FAILED
		rows[id]["reason"] = 1008


var _data := PackedByteArray()
var _sha := ""


func before_each() -> void:
	_clear()
	DirAccess.make_dir_recursive_absolute(DIR.path_join("system"))
	if _data.is_empty():
		_data.resize(SIZE)
		for i in SIZE:
			_data[i] = (i * 31 + i / 997) % 256
		var hashing := HashingContext.new()
		hashing.start(HashingContext.HASH_SHA256)
		hashing.update(_data)
		_sha = hashing.finish().hex_encode()


func _clear() -> void:
	for path in [DIR, DIR.path_join("system")]:
		var dir := DirAccess.open(path)
		if dir:
			for file in dir.get_files():
				dir.remove(file)


func _server(cut_first_after: int = -1, ignore_range: bool = false) -> FakeServer:
	var server := FakeServer.new()
	server.data = _data
	server.cut_first_after = cut_first_after
	server.ignore_range = ignore_range
	assert_true(server.start(), "no se pudo abrir el servidor de pruebas")
	return server


func _downloader() -> UpdateDownloader:
	var downloader := UpdateDownloader.new()
	downloader.retry_delays = [0.05]
	downloader.stall_seconds = 3.0
	downloader.connect_timeout_seconds = 3.0
	return downloader


## Deja una descarga a medias como si el proceso hubiera muerto.
func _leave_partial(target: String, url: String, bytes: int, sha: String = "") -> void:
	var part := FileAccess.open(target + ".part", FileAccess.WRITE)
	part.store_buffer(_data.slice(0, bytes))
	part.close()
	var meta := FileAccess.open(target + ".part.json", FileAccess.WRITE)
	meta.store_string(JSON.stringify({"url": url, "size": SIZE, "sha256": _sha if sha.is_empty() else sha}))
	meta.close()


func _download(server: FakeServer, target: String, path: String = "/file.bin", sha: String = "") -> String:
	var downloader := _downloader()
	var error := downloader.download_blocking(server.url(path), target, SIZE, _sha if sha.is_empty() else sha)
	downloader.free()
	server.finish()
	return error


# --- Descargas reales ----------------------------------------------------------------

func test_resumes_after_the_connection_is_cut() -> void:
	var server := _server(100_000)
	var target := DIR.path_join("update-9.0.0.apk")
	assert_eq(_download(server, target), "")
	assert_eq(server.ranges(), ["", "bytes=100000-"] as Array[String], "la segunda petición sigue donde se cortó")
	assert_eq(FileAccess.get_sha256(target), _sha)
	assert_false(FileAccess.file_exists(target + ".part"))
	assert_false(FileAccess.file_exists(target + ".part.json"))


func test_continues_a_partial_download_after_the_app_was_killed() -> void:
	var server := _server()
	var target := DIR.path_join("download-9.0.0.pck")
	_leave_partial(target, server.url(), 120_000)
	assert_eq(UpdateDownloader.partial_bytes(server.url(), target, SIZE, _sha), 120_000)
	assert_eq(_download(server, target), "")
	assert_eq(server.ranges(), ["bytes=120000-"] as Array[String], "no empieza de cero")
	assert_eq(FileAccess.get_sha256(target), _sha)


func test_follows_redirects_keeping_the_range() -> void:
	var server := _server()
	var target := DIR.path_join("update-9.0.0.apk")
	_leave_partial(target, server.url("/redirect"), 50_000)
	assert_eq(_download(server, target, "/redirect"), "")
	assert_eq(server.ranges(), ["bytes=50000-"] as Array[String])
	assert_eq(FileAccess.get_sha256(target), _sha)


func test_starts_over_if_the_server_ignores_the_range() -> void:
	var server := _server(-1, true)
	var target := DIR.path_join("update-9.0.0.apk")
	_leave_partial(target, server.url(), 80_000)
	assert_eq(_download(server, target), "")
	assert_eq(FileAccess.get_sha256(target), _sha, "el 200 sobrescribe lo que había")


func test_a_complete_partial_only_needs_verifying() -> void:
	var server := _server()
	var target := DIR.path_join("update-9.0.0.apk")
	_leave_partial(target, server.url(), SIZE)
	assert_eq(_download(server, target), "")
	assert_eq(server.ranges(), [] as Array[String], "no hace falta pedir nada")
	assert_eq(FileAccess.get_sha256(target), _sha)


func test_a_partial_of_another_version_is_discarded() -> void:
	var server := _server()
	var target := DIR.path_join("update-9.0.0.apk")
	_leave_partial(target, server.url(), 120_000, "0".repeat(64))
	assert_eq(UpdateDownloader.partial_bytes(server.url(), target, SIZE, _sha), 0)
	assert_eq(_download(server, target), "")
	assert_eq(server.ranges(), [""] as Array[String], "empieza de cero")
	assert_eq(FileAccess.get_sha256(target), _sha)


func test_a_wrong_hash_fails_and_removes_the_partial() -> void:
	var server := _server()
	var target := DIR.path_join("update-9.0.0.apk")
	assert_eq(_download(server, target, "/file.bin", "1".repeat(64)), "La descarga está dañada.")
	assert_false(FileAccess.file_exists(target))
	assert_false(FileAccess.file_exists(target + ".part"), "el siguiente intento empieza de cero")


# --- Descarga del sistema (DownloadManager) -------------------------------------------

func _fake_system() -> FakeSystem:
	var fake := FakeSystem.new()
	fake.dir = ProjectSettings.globalize_path(DIR.path_join("system"))
	return fake


func _system_downloader(fake: FakeSystem, events: Array) -> UpdateDownloader:
	var downloader := _downloader()
	downloader.system = fake
	downloader.progress.connect(func(done: int, total: int) -> void: events.append([done, total]))
	downloader.finished.connect(func(error: String) -> void: events.append(error))
	return downloader


func test_system_download_finishes_verified_in_user_folder() -> void:
	var fake := _fake_system()
	var events := []
	var downloader := _system_downloader(fake, events)
	var target := DIR.path_join("update-9.0.0.apk")
	downloader.start("https://example.com/x.apk", target, SIZE, _sha)
	assert_true(downloader.is_system_download(), "en Android la lleva el sistema")
	assert_eq(fake.enqueued.size(), 1)
	assert_eq(fake.enqueued[0]["file"], "brilloria-update-9.0.0.apk")
	assert_true(FileAccess.file_exists(target + ".dm.json"), "se guarda el id para recuperarla")
	assert_true(UpdateDownloader.partial_bytes("https://example.com/x.apk", target, SIZE, _sha) > 0, "el aviso ofrece «Continuar»")
	var id: int = fake.enqueued.size() + 40
	fake.advance(id, 1000, SIZE)
	downloader.poll_system()
	assert_eq(events, [[1000, SIZE]], "progreso real del sistema")
	fake.complete(id, _data)
	downloader.poll_system()
	assert_eq(events.back(), "", "termina bien")
	assert_false(downloader.is_running())
	assert_eq(FileAccess.get_sha256(target), _sha)
	assert_false(FileAccess.file_exists(target + ".dm.json"))
	assert_false(FileAccess.file_exists(fake.file_path("brilloria-update-9.0.0.apk")), "no queda copia fuera")
	assert_true(fake.removed.has(id), "se quita del DownloadManager")
	downloader.free()


func test_system_download_is_recovered_after_the_game_restarts() -> void:
	var fake := _fake_system()
	var target := DIR.path_join("download-9.0.0.pck")
	var first := _system_downloader(fake, [])
	first.start("https://example.com/x.pck", target, SIZE, _sha)
	first.free()  # El juego se cierra: la descarga sigue en Android.
	assert_true(fake.removed.is_empty(), "cerrar el juego no la anula")
	var events := []
	var second := _system_downloader(fake, events)
	second.start("https://example.com/x.pck", target, SIZE, _sha)
	assert_eq(fake.enqueued.size(), 1, "no se encarga otra vez")
	assert_true(second.is_system_download())
	fake.complete(41, _data)
	second.poll_system()
	assert_eq(events.back(), "")
	assert_eq(FileAccess.get_sha256(target), _sha)
	second.free()


func test_a_system_download_of_another_version_is_replaced() -> void:
	var fake := _fake_system()
	var target := DIR.path_join("update-9.0.0.apk")
	var first := _system_downloader(fake, [])
	first.start("https://example.com/x.apk", target, SIZE, "0".repeat(64))
	first.detach()
	first.free()
	var second := _system_downloader(fake, [])
	second.start("https://example.com/x.apk", target, SIZE, _sha)
	assert_eq(fake.enqueued.size(), 2)
	assert_true(fake.removed.has(41), "la vieja se quita")
	second.cancel()
	second.free()


func test_system_failure_falls_back_to_the_own_downloader() -> void:
	var fake := _fake_system()
	var downloader := _system_downloader(fake, [])
	var target := DIR.path_join("update-9.0.0.apk")
	downloader.start("http://127.0.0.1:9/x.apk", target, SIZE, _sha)
	fake.fail(41)
	downloader.poll_system()
	assert_false(downloader.is_system_download())
	assert_true(downloader.is_running(), "sigue con el hilo propio")
	assert_false(FileAccess.file_exists(target + ".dm.json"))
	downloader.cancel()
	downloader.free()


func test_without_system_downloads_uses_the_own_downloader() -> void:
	var fake := _fake_system()
	fake.fail_enqueue = true
	var downloader := _system_downloader(fake, [])
	downloader.start("http://127.0.0.1:9/x.apk", DIR.path_join("update-9.0.0.apk"), SIZE, _sha)
	assert_false(downloader.is_system_download())
	assert_true(downloader.is_running())
	downloader.cancel()
	downloader.free()


func test_a_damaged_system_download_fails() -> void:
	var fake := _fake_system()
	var events := []
	var downloader := _system_downloader(fake, events)
	var target := DIR.path_join("update-9.0.0.apk")
	downloader.start("https://example.com/x.apk", target, SIZE, _sha)
	var damaged := _data.duplicate()
	damaged[5] = (damaged[5] + 1) % 256
	fake.complete(41, damaged)
	downloader.poll_system()
	assert_eq(events.back(), "La descarga está dañada.")
	assert_false(FileAccess.file_exists(target))
	assert_false(FileAccess.file_exists(target + ".dm.json"), "el siguiente intento empieza de nuevo")
	downloader.free()


func test_cancel_removes_the_system_download() -> void:
	var fake := _fake_system()
	var downloader := _system_downloader(fake, [])
	var target := DIR.path_join("update-9.0.0.apk")
	downloader.start("https://example.com/x.apk", target, SIZE, _sha)
	downloader.cancel()
	assert_true(fake.removed.has(41))
	assert_false(downloader.is_running())
	assert_false(FileAccess.file_exists(target + ".dm.json"))
	downloader.free()


func test_system_status_summary() -> void:
	assert_eq(SystemDownloads.summarize(SystemDownloads.STATUS_PENDING), "running")
	assert_eq(SystemDownloads.summarize(SystemDownloads.STATUS_PAUSED), "running", "esperando red: Android sigue solo")
	assert_eq(SystemDownloads.summarize(SystemDownloads.STATUS_SUCCESSFUL), "done")
	assert_eq(SystemDownloads.summarize(SystemDownloads.STATUS_FAILED), "failed")
	assert_eq(SystemDownloads.summarize(0), "failed")


func test_android_downloads_is_off_outside_android() -> void:
	assert_eq(AndroidDownloads.create(), null)


# --- Lógica pura ---------------------------------------------------------------------

func test_classify_response() -> void:
	var R := UpdateDownloader.Response
	assert_eq(UpdateDownloader.classify_response(200, 0, ""), R.APPEND)
	assert_eq(UpdateDownloader.classify_response(200, 500, ""), R.RESTART, "ignoró el Range")
	assert_eq(UpdateDownloader.classify_response(206, 500, "bytes 500-999/1000"), R.APPEND)
	assert_eq(UpdateDownloader.classify_response(206, 500, "bytes 400-999/1000"), R.DISCARD, "no empieza donde pedimos")
	assert_eq(UpdateDownloader.classify_response(206, 500, ""), R.DISCARD)
	assert_eq(UpdateDownloader.classify_response(416, 1000, ""), R.COMPLETE)
	assert_eq(UpdateDownloader.classify_response(416, 0, ""), R.FAIL)
	assert_eq(UpdateDownloader.classify_response(302, 0, ""), R.REDIRECT)
	assert_eq(UpdateDownloader.classify_response(503, 0, ""), R.RETRY)
	assert_eq(UpdateDownloader.classify_response(429, 0, ""), R.RETRY)
	assert_eq(UpdateDownloader.classify_response(404, 0, ""), R.FAIL)


func test_parse_content_range() -> void:
	assert_eq(UpdateDownloader.parse_content_range("bytes 100-199/1000"), {"start": 100, "end": 199, "total": 1000})
	assert_eq(UpdateDownloader.parse_content_range("Bytes 0-9/*"), {"start": 0, "end": 9, "total": -1})
	assert_eq(UpdateDownloader.parse_content_range("bytes */1000"), {})
	assert_eq(UpdateDownloader.parse_content_range(""), {})


func test_request_headers_ask_only_for_what_is_missing() -> void:
	assert_false(" ".join(UpdateDownloader.request_headers(0)).contains("Range"))
	assert_true(UpdateDownloader.request_headers(4096).has("Range: bytes=4096-"))
	assert_true(UpdateDownloader.request_headers(0).has("Accept-Encoding: identity"), "sin gzip: los bytes cuadran con el Range")


func test_parse_url() -> void:
	assert_eq(UpdateDownloader.parse_url("https://github.com/a/b/x.apk?y=1"), {"tls": true, "host": "github.com", "port": 443, "path": "/a/b/x.apk?y=1"})
	assert_eq(UpdateDownloader.parse_url("http://127.0.0.1:8080"), {"tls": false, "host": "127.0.0.1", "port": 8080, "path": "/"})
	assert_eq(UpdateDownloader.parse_url("ftp://x"), {})
	assert_eq(UpdateDownloader.parse_url("https://:80/x"), {})


func test_resolve_location() -> void:
	var base := "https://github.com/o/r/releases/download/v1/x.apk"
	assert_eq(UpdateDownloader.resolve_location(base, "https://cdn.example/x?sig=1"), "https://cdn.example/x?sig=1")
	assert_eq(UpdateDownloader.resolve_location(base, "//cdn.example/x"), "https://cdn.example/x")
	assert_eq(UpdateDownloader.resolve_location(base, "/other"), "https://github.com/other")
	assert_eq(UpdateDownloader.resolve_location(base, "y.apk"), "https://github.com/o/r/releases/download/v1/y.apk")
	assert_eq(UpdateDownloader.resolve_location("http://127.0.0.1:8080/a/b", "/c"), "http://127.0.0.1:8080/c")


func test_meta_matches() -> void:
	var sha := "ab".repeat(32)
	var meta := {"url": "https://a/x", "size": 10, "sha256": sha}
	assert_true(UpdateDownloader.meta_matches(meta, "https://otra/x", 10, sha.to_upper()), "con hash, la URL puede cambiar")
	assert_false(UpdateDownloader.meta_matches(meta, "https://a/x", 11, sha))
	assert_false(UpdateDownloader.meta_matches(meta, "https://a/x", 10, "cd".repeat(32)))
	assert_false(UpdateDownloader.meta_matches({}, "https://a/x", 10, sha))
	var no_hash := {"url": "https://a/x", "size": 10, "sha256": ""}
	assert_true(UpdateDownloader.meta_matches(no_hash, "https://a/x", 10, ""))
	assert_false(UpdateDownloader.meta_matches(no_hash, "https://b/x", 10, ""), "sin hash, sólo la misma URL")


func test_retry_delay_grows_and_caps() -> void:
	var downloader := UpdateDownloader.new()
	downloader.retry_delays = [1.0, 2.0, 4.0]
	assert_eq(downloader.retry_delay(1), 1.0)
	assert_eq(downloader.retry_delay(3), 4.0)
	assert_eq(downloader.retry_delay(9), 4.0)
	downloader.free()
