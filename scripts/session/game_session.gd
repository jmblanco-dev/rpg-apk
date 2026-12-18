class_name GameSession
extends RefCounted
## Estado de la partida que sobrevive a los cambios de escena (héroe activo y
## guardado). Es estático en lugar de un autoload para no tocar project.godot:
## así esta parte del juego se puede distribuir como parche de contenido.
##
## Política de guardado:
##   - Subida de nivel, atributos, talentos, arma y creación → se guarda al momento.
##   - Experiencia → se marca como pendiente y se guarda a los SAVE_DELAY s
##     (o al pausar/cerrar la app). Evita escribir en disco en cada enemigo.

const SAVE_DELAY_MSEC := 3000
## Partidas guardadas independientes. La 1 usa la carpeta de siempre (user://save),
## así la partida de antes de las ranuras sigue siendo la 1; las demás, «save_2», «save_3».
const SLOT_COUNT := 3
const DEFAULT_DIRECTORY := "user://save"

## Ranura activa (1..SLOT_COUNT) y carpeta base de las ranuras.
static var slot: int = 1
static var base_directory: String = DEFAULT_DIRECTORY
static var storage: SaveSystem
static var progression: CharacterProgression
static var last_load: SaveSystem.LoadResult

static var _dirty_since_msec: int = -1


static func get_storage() -> SaveSystem:
	if storage == null:
		storage = SaveSystem.new(slot_directory(slot))
	return storage


## Para tests: usa otra carpeta (la de la ranura 1) y olvida el héroe actual.
static func use_storage(save_directory: String) -> void:
	finish_background()
	base_directory = save_directory
	slot = 1
	storage = SaveSystem.new(save_directory)
	progression = null
	last_load = null
	_dirty_since_msec = -1


static func slot_directory(number: int) -> String:
	return base_directory if number <= 1 else "%s_%d" % [base_directory, number]


## Cambia de partida: guarda lo pendiente de la actual y olvida su héroe. La nueva
## se carga con ensure_loaded() (main.gd) o se crea si está vacía.
static func select_slot(number: int) -> void:
	number = clampi(number, 1, SLOT_COUNT)
	if progression != null and number != slot:
		save_blocking()
	slot = number
	storage = SaveSystem.new(slot_directory(number))
	progression = null
	last_load = null
	_dirty_since_msec = -1


## Lo guardado en una ranura sin activarla (para la pantalla de partidas). null si está vacía
## o no se puede leer.
static func peek_slot(number: int) -> CharacterProfile:
	var result := SaveSystem.new(slot_directory(number)).load_profile()
	return result.profile if result.has_profile() else null


## Borra la partida de una ranura (la activa o cualquier otra).
static func delete_slot(number: int) -> void:
	finish_background()
	SaveSystem.new(slot_directory(number)).delete_all()
	if number == slot:
		progression = null
		last_load = null
		_dirty_since_msec = -1


static func has_hero() -> bool:
	return progression != null


## Carga el héroe guardado si aún no hay uno activo. Devuelve true si hay héroe.
static func ensure_loaded() -> bool:
	if progression != null:
		return true
	last_load = get_storage().load_profile()
	if last_load.has_profile():
		_activate(last_load.profile)
		if last_load.status == SaveSystem.Status.RECOVERED_FROM_BACKUP:
			push_warning("Guardado: " + last_load.message)
			save_now()
		return true
	if last_load.status in [SaveSystem.Status.CORRUPT, SaveSystem.Status.TOO_NEW]:
		push_warning("Guardado no utilizable: " + last_load.message)
	return false


## Crea y guarda un héroe nuevo. Si había archivos ilegibles se apartan antes.
static func start_new(hero_name: String, sex: CharacterProfile.Sex, look: String = "", style: Dictionary = {}) -> Error:
	var check := NameValidator.validate(hero_name)
	if not check.ok:
		return ERR_INVALID_PARAMETER
	var save := get_storage()
	if save.has_save():
		save.quarantine()
	_activate(CharacterProfile.create(check.name, sex, look, style))
	var error := save_blocking()
	if error != OK:
		progression = null
	return error


## Borra la partida guardada (principal, copia y temporal) y olvida el héroe.
## Los ajustes (GameSettings) no se tocan.
static func delete_hero() -> void:
	finish_background()
	get_storage().delete_all()
	progression = null
	last_load = null
	_dirty_since_msec = -1


static func mark_dirty() -> void:
	if _dirty_since_msec < 0:
		_dirty_since_msec = Time.get_ticks_msec()


static func is_dirty() -> bool:
	return _dirty_since_msec >= 0


## Llamar cada frame (main.gd): guarda si hay cambios pendientes y ha pasado el retardo, y
## recoge los guardados en segundo plano.
static func flush_if_due() -> void:
	_poll_background()
	if is_dirty() and Time.get_ticks_msec() - _dirty_since_msec >= SAVE_DELAY_MSEC:
		save_now()


## v0.76.0: en partida (main.gd lo enciende) los guardados escriben el archivo en un hilo de
## trabajo. En el móvil escribir y releer el JSON en el hilo del juego daba tirones (cada
## baja, el autoguardado). Fuera de la partida (tests, menús) siguen siendo síncronos.
static var background := false
static var _task := -1
static var _task_storage: SaveSystem
static var _task_document: Dictionary = {}
static var _task_error: Error = OK
static var _pending := false


static func save_now() -> Error:
	if progression == null:
		return ERR_UNCONFIGURED
	if background:
		return _save_in_background()
	return save_blocking()


## Guarda ya, en este hilo (al salir de la app, cambiar de ranura, crear héroe…).
static func save_blocking() -> Error:
	if progression == null:
		return ERR_UNCONFIGURED
	finish_background()
	var error := get_storage().save_profile(progression.profile)
	if error == OK:
		_dirty_since_msec = -1
	else:
		push_error("No se pudo guardar la partida (error %d)." % error)
	return error


static func _save_in_background() -> Error:
	_dirty_since_msec = -1
	if _task >= 0:
		# Ya se está escribiendo: se repite al acabar, con el estado de entonces.
		_pending = true
		return OK
	PerfMonitor.mark(&"guardado")
	_task_storage = get_storage()
	_task_document = _task_storage.build_document(progression.profile)
	var storage := _task_storage
	var document := _task_document
	_task = WorkerThreadPool.add_task(func() -> void: _task_error = storage.write_document(document, false), false, "Guardado")
	return OK


## Recoge el guardado en segundo plano si ya acabó y lanza el que esperaba.
static func _poll_background() -> void:
	if _task < 0 or not WorkerThreadPool.is_task_completed(_task):
		return
	_complete_task()
	if _pending and progression != null:
		_pending = false
		_save_in_background()


## ¿Hay un guardado escribiéndose o esperando?
static func busy() -> bool:
	return _task >= 0 or _pending


## Espera al guardado en curso (y no lanza el pendiente: quien llama guarda después).
static func finish_background() -> void:
	if _task >= 0:
		_complete_task()
	_pending = false


static func _complete_task() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	if _task_error == OK:
		_task_storage.meta = _task_document["meta"]
	else:
		push_error("No se pudo guardar la partida (error %d)." % _task_error)
		mark_dirty()
	_task_document = {}
	_task_storage = null


static func _activate(profile: CharacterProfile) -> void:
	progression = CharacterProgression.create(profile)
	_dirty_since_msec = -1
	progression.changed.connect(mark_dirty)
	progression.leveled_up.connect(func(_level: int, _rewards: LevelRewards) -> void: save_now())
	progression.talents_changed.connect(save_now)
	progression.attributes_changed.connect(save_now)
	progression.weapon_changed.connect(func(_id: StringName) -> void: save_now())
	progression.equipment_changed.connect(save_now)
	progression.mastery_leveled_up.connect(func(_style: WeaponData.Style, _level: int) -> void: save_now())
	progression.skill_variant_changed.connect(func(_style: WeaponData.Style, _slot: int) -> void: save_now())
	progression.skills_changed.connect(func(_style: int) -> void: save_now())
