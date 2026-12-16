class_name AndroidDownloads
extends SystemDownloads
## El DownloadManager de Android llamado desde GDScript con JavaClassWrapper y
## el singleton AndroidRuntime (Godot 4.4+). No necesita plugin, permisos ni
## cambios en el manifiesto: sólo INTERNET, que el juego ya tiene. Por eso no
## cambia la huella nativa y se puede distribuir en un parche.
##
## Descarga a la carpeta externa propia de la app
## (Android/data/<paquete>/files/Download), que el juego lee sin permisos.
## Enseña su propia notificación con el progreso.
##
## Las variables con objetos Java van sin tipo a propósito: sus métodos se
## resuelven en tiempo de ejecución.

const DIR_TYPE := "Download"
const VISIBILITY_VISIBLE := 0

var _context
var _manager
var _dir := ""


## null si no estamos en Android o el sistema no deja usar el DownloadManager.
static func create() -> AndroidDownloads:
	if not OS.has_feature("android") or not Engine.has_singleton("AndroidRuntime"):
		return null
	var downloads := AndroidDownloads.new()
	return downloads if downloads._open() else null


func _open() -> bool:
	var runtime = Engine.get_singleton("AndroidRuntime")
	if runtime == null:
		return false
	_context = runtime.getApplicationContext()
	if not _ok(_context):
		return false
	_manager = _context.getSystemService("download")
	if not _ok(_manager):
		return false
	var folder = _context.getExternalFilesDir(DIR_TYPE)
	if not _ok(folder):
		return false
	_dir = str(folder.getAbsolutePath())
	return _ok(_dir) and not _dir.is_empty()


func enqueue(url: String, file_name: String, title: String, description: String, headers: Dictionary) -> int:
	var uri = JavaClassWrapper.wrap("android.net.Uri").parse(url)
	if not _ok(uri):
		return -1
	var request = _construct("android.app.DownloadManager$Request", [uri])
	if not _ok(request):
		return -1
	for header: String in headers:
		request.addRequestHeader(header, str(headers[header]))
		_ok(true)
	# Título y texto de la notificación: si fallan no pasa nada.
	request.setTitle(title)
	_ok(true)
	request.setDescription(description)
	_ok(true)
	request.setNotificationVisibility(VISIBILITY_VISIBLE)
	_ok(true)
	request.setDestinationInExternalFilesDir(_context, DIR_TYPE, file_name)
	if not _ok(true):
		return -1
	var id = _manager.enqueue(request)
	if not _ok(id):
		return -1
	return int(id)


func query(id: int) -> Dictionary:
	# Sin filtro: el DownloadManager sólo devuelve las descargas de esta app.
	# (setFilterById recibe long..., que es más delicado de pasar desde GDScript.)
	var filter = _construct("android.app.DownloadManager$Query", [])
	if not _ok(filter):
		return {}
	var cursor = _manager.query(filter)
	if not _ok(cursor):
		return {}
	var result := {}
	if cursor.moveToFirst():
		var id_column = cursor.getColumnIndex("_id")
		var status_column = cursor.getColumnIndex("status")
		var bytes_column = cursor.getColumnIndex("bytes_so_far")
		var total_column = cursor.getColumnIndex("total_size")
		var reason_column = cursor.getColumnIndex("reason")
		while true:
			if int(cursor.getLong(id_column)) == id:
				result = {
					"status": int(cursor.getInt(status_column)),
					"bytes": int(cursor.getLong(bytes_column)),
					"total": int(cursor.getLong(total_column)),
					"reason": int(cursor.getInt(reason_column)),
				}
				break
			if not cursor.moveToNext():
				break
	cursor.close()
	if not _ok(true):
		return {}
	return result


func file_path(file_name: String) -> String:
	return _dir.path_join(file_name)


func remove(id: int) -> void:
	# remove(long... ids): se prueba con los dos tipos de lista que acepta Godot.
	_manager.remove(PackedInt64Array([id]))
	if not _ok(true):
		_manager.remove([id])
		_ok(true)


## Llama al constructor de una clase Java. Godot lo expone como un método con
## el último trozo del nombre: en las anidadas, "DownloadManager$Request".
func _construct(java_class: String, args: Array):
	var wrapped = JavaClassWrapper.wrap(java_class)
	if not _ok(wrapped):
		return null
	var simple := java_class.get_slice(".", java_class.get_slice_count(".") - 1)
	for name in [simple, "<init>", simple.get_slice("$", simple.get_slice_count("$") - 1)]:
		if wrapped.has_java_method(name):
			var instance = wrapped.callv(name, args)
			return instance if _ok(instance) else null
	push_warning("DownloadManager: no se encontró el constructor de %s" % java_class)
	return null


## ¿La última llamada a Java fue bien? Limpia y registra la excepción si la hubo.
func _ok(value: Variant) -> bool:
	var exception = JavaClassWrapper.get_exception()
	if exception != null:
		push_warning("DownloadManager: %s" % str(exception))
		return false
	return value != null
