class_name UpdateService
extends RefCounted
## Cuándo se buscan actualizaciones y a quién se le enseña el aviso.
##
## - Al arrancar: lo pide la pantalla de carga (antes de «Comenzar», haya o no héroe).
## - Al volver a la app desde segundo plano: como mucho una vez cada RECHECK_HOURS.
## El resultado se queda en `pending` hasta que una pantalla lo recoge con
## `take_pending()` (la de carga si sigue abierta, si no el HUD del juego).
## El comprobador vive en la raíz del árbol: sobrevive a los cambios de escena.

const RECHECK_HOURS := 3.0

static var pending: UpdateChecker.ReleaseInfo
static var _last_check_msec: int = -1
static var _checking: bool = false
## Versión ya enseñada en esta sesión: no se repite el aviso.
static var _shown_version: String = ""


## En Android siempre; en PC sólo con --check-updates.
static func is_enabled() -> bool:
	return OS.has_feature("android") or OS.get_cmdline_user_args().has("--check-updates")


## ¿Toca buscar? (primera vez en la sesión o han pasado RECHECK_HOURS).
static func is_due(now_msec: int = Time.get_ticks_msec()) -> bool:
	if _checking:
		return false
	if _last_check_msec < 0:
		return true
	return now_msec - _last_check_msec >= int(RECHECK_HOURS * 3600.0 * 1000.0)


static func is_checking() -> bool:
	return _checking


## Lanza la búsqueda si procede. Devuelve true si la ha lanzado.
static func request(tree: SceneTree, force: bool = false) -> bool:
	if tree == null or not is_enabled() or (not force and not is_due()):
		return false
	_checking = true
	_last_check_msec = Time.get_ticks_msec()
	var checker := UpdateChecker.new()
	checker.process_mode = Node.PROCESS_MODE_ALWAYS
	tree.root.add_child.call_deferred(checker)
	checker.update_available.connect(offer)
	checker.check_finished.connect(func(_found: bool) -> void:
		_checking = false
		checker.queue_free())
	checker.ready.connect(func() -> void: checker.check(true), CONNECT_ONE_SHOT)
	return true


## Guarda un resultado para enseñarlo (lo llama el comprobador; también los tests).
static func offer(info: UpdateChecker.ReleaseInfo) -> void:
	if info != null and info.version != _shown_version:
		pending = info


## Recoge el aviso pendiente (una sola vez por versión).
static func take_pending() -> UpdateChecker.ReleaseInfo:
	var info := pending
	pending = null
	if info != null:
		_shown_version = info.version
	return info


## Para tests.
static func reset() -> void:
	pending = null
	_last_check_msec = -1
	_checking = false
	_shown_version = ""
