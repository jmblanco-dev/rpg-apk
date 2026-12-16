class_name SystemDownloads
extends RefCounted
## Descargas hechas por el sistema operativo, fuera del proceso del juego
## (en Android, el DownloadManager: ver AndroidDownloads). Siguen aunque
## Android congele o mate el juego, o se apague la pantalla.
##
## Esta clase base no descarga nada: define la interfaz que usa
## UpdateDownloader y la que imitan los tests.

## Estados (mismos valores que DownloadManager.STATUS_*).
const STATUS_PENDING := 1
const STATUS_RUNNING := 2
const STATUS_PAUSED := 4
const STATUS_SUCCESSFUL := 8
const STATUS_FAILED := 16


## Encarga la descarga de `url` a un archivo `file_name` de la carpeta del
## sistema. Devuelve su id, o -1 si no se pudo.
func enqueue(_url: String, _file_name: String, _title: String, _description: String, _headers: Dictionary) -> int:
	return -1


## Estado de una descarga: {status, bytes, total, reason}. {} si no existe.
func query(_id: int) -> Dictionary:
	return {}


## Ruta absoluta donde queda el archivo `file_name`.
func file_path(_file_name: String) -> String:
	return ""


## Quita la descarga del sistema (y su archivo, si sigue allí).
func remove(_id: int) -> void:
	pass


## "running" | "done" | "failed" para un estado STATUS_*.
static func summarize(status: int) -> String:
	match status:
		STATUS_SUCCESSFUL:
			return "done"
		STATUS_FAILED:
			return "failed"
		STATUS_PENDING, STATUS_RUNNING, STATUS_PAUSED:
			return "running"
	return "failed"
