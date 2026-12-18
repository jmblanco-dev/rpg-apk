class_name SaveSystem
extends RefCounted
## Guardado local del perfil del héroe en JSON versionado.
##
## Archivo (user://save/profile.json):
##   {
##     "schema": 2,
##     "meta": {"save_id": "uuid", "revision": 3, "updated_at": 1765190000, "game_version": "0.1.0"},
##     "profile": { …CharacterProfile.to_dict()… }
##   }
##
## - schema: versión del formato. Al cambiarlo se añade un paso a _migrations()
##   (n → n+1) y las partidas antiguas se actualizan al cargar.
## - meta.save_id / revision / updated_at: identifican la partida y su orden.
##   Los usará la sincronización con la nube para resolver conflictos.
## - Escritura atómica: .tmp → se comprueba → la versión anterior pasa a .bak →
##   .tmp pasa a principal. Si el principal no se puede leer se usa el .bak.
## - JSON y no .tres: un .tres modificado podría ejecutar código al cargarse.

const SCHEMA_VERSION := 10
## Bandera de la historia: avisar de que la venta al recoger ya no existe (formato 10).
const AUTO_SELL_NOTICE := "notice_auto_sell_removed"
const FILE_NAME := "profile.json"

enum Status { OK, NO_SAVE, RECOVERED_FROM_BACKUP, CORRUPT, TOO_NEW }


class LoadResult:
	var status: Status = Status.NO_SAVE
	var profile: CharacterProfile
	var message: String = ""

	func has_profile() -> bool:
		return profile != null


var directory: String
## Metadatos de la última partida leída o escrita.
var meta: Dictionary = {}


func _init(save_directory: String = "user://save") -> void:
	directory = save_directory


func main_path() -> String:
	return directory.path_join(FILE_NAME)


func backup_path() -> String:
	return main_path() + ".bak"


func temp_path() -> String:
	return main_path() + ".tmp"


func has_save() -> bool:
	return FileAccess.file_exists(main_path()) or FileAccess.file_exists(backup_path())


func load_profile() -> LoadResult:
	var result := LoadResult.new()
	if not has_save():
		return result
	var main := _read(main_path())
	if main.status == Status.OK or main.status == Status.TOO_NEW:
		return main
	var backup := _read(backup_path())
	if backup.status == Status.OK:
		backup.status = Status.RECOVERED_FROM_BACKUP
		backup.message = "Se recuperó la copia de seguridad (%s)." % main.message
		return backup
	if backup.status == Status.TOO_NEW:
		return backup
	result.status = Status.CORRUPT
	result.message = main.message
	return result


func save_profile(profile: CharacterProfile) -> Error:
	var document := build_document(profile)
	var error := write_document(document, true)
	if error == OK:
		meta = document["meta"]
	return error


## Documento listo para escribir (v0.76.0): se monta en el hilo del juego con una copia
## profunda del perfil, así `write_document` puede ir en otro hilo sin tocar el perfil.
func build_document(profile: CharacterProfile) -> Dictionary:
	var next_meta := {
		"save_id": str(meta.get("save_id", "")),
		"revision": int(meta.get("revision", 0)) + 1,
		"updated_at": int(Time.get_unix_time_from_system()),
		"game_version": str(ProjectSettings.get_setting("application/config/version", "")),
	}
	if next_meta["save_id"].is_empty():
		next_meta["save_id"] = IdUtil.uuid_v4()
	return {"schema": SCHEMA_VERSION, "meta": next_meta, "profile": profile.to_dict().duplicate(true)}


## Escritura atómica (.tmp → comprobar → .bak → principal). Sólo archivos: se puede llamar
## desde un hilo de trabajo. `full_check`: relee el perfil entero con las migraciones (en el
## hilo del juego); si no, comprueba que el JSON escrito se lee.
func write_document(document: Dictionary, full_check: bool = true) -> Error:
	var error := DirAccess.make_dir_recursive_absolute(directory)
	if error != OK:
		return error
	var text := JSON.stringify(document, "\t")
	var file := FileAccess.open(temp_path(), FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var written := file.store_string(text)
	file.close()
	var readable := false
	if written:
		if full_check:
			readable = _read(temp_path()).status == Status.OK
		else:
			readable = FileAccess.get_file_as_string(temp_path()).length() == text.length()
	if not readable:
		DirAccess.remove_absolute(temp_path())
		return ERR_FILE_CANT_WRITE
	if FileAccess.file_exists(main_path()):
		if FileAccess.file_exists(backup_path()):
			DirAccess.remove_absolute(backup_path())
		error = DirAccess.rename_absolute(main_path(), backup_path())
		if error != OK:
			return error
	error = DirAccess.rename_absolute(temp_path(), main_path())
	if error != OK:
		return error
	return OK


## Aparta los archivos ilegibles (o de una versión más nueva) para no
## sobrescribirlos al crear un héroe nuevo. Devuelve el sufijo usado.
func quarantine() -> String:
	var suffix := ".unreadable-%d" % int(Time.get_unix_time_from_system())
	for path in [main_path(), backup_path()]:
		if FileAccess.file_exists(path):
			DirAccess.rename_absolute(path, path + suffix)
	meta = {}
	return suffix


func delete_all() -> void:
	for path in [main_path(), backup_path(), temp_path()]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	meta = {}


# --- Lectura y migración -------------------------------------------------------------

func _read(path: String) -> LoadResult:
	var result := LoadResult.new()
	if not FileAccess.file_exists(path):
		result.status = Status.CORRUPT
		result.message = "no existe"
		return result
	var json := JSON.new()
	var parsed: Variant = json.data if json.parse(FileAccess.get_file_as_string(path)) == OK else null
	if not parsed is Dictionary:
		result.status = Status.CORRUPT
		result.message = "JSON inválido"
		return result
	var document: Dictionary = parsed
	var schema := int(document.get("schema", 0))
	if schema > SCHEMA_VERSION:
		result.status = Status.TOO_NEW
		result.message = "partida de una versión más nueva del juego (formato %d)" % schema
		return result
	document = migrate(document)
	if document.is_empty() or not document.get("profile") is Dictionary:
		result.status = Status.CORRUPT
		result.message = "formato %d no reconocido" % schema
		return result
	var profile := CharacterProfile.from_dict(document["profile"])
	if profile.display_name.is_empty():
		result.status = Status.CORRUPT
		result.message = "perfil sin nombre"
		return result
	result.status = Status.OK
	result.profile = profile
	var stored_meta: Variant = document.get("meta", {})
	meta = stored_meta if stored_meta is Dictionary else {}
	return result


## Lleva un documento de cualquier formato anterior al actual, paso a paso.
## Devuelve {} si no hay forma de migrarlo.
static func migrate(document: Dictionary) -> Dictionary:
	var current := document.duplicate(true)
	var schema := int(current.get("schema", 0))
	var steps := _migrations()
	while schema < SCHEMA_VERSION:
		if not steps.has(schema):
			return {}
		current = (steps[schema] as Callable).call(current)
		schema += 1
		current["schema"] = schema
	return current


## {formato_origen: Callable(documento) -> documento del formato siguiente}.
## Ejemplo para un futuro formato 4:
##   3: _migrate_3_to_4  (p. ej. añadir "gold": 0 al perfil)
static func _migrations() -> Dictionary:
	return {0: _migrate_0_to_1, 1: _migrate_1_to_2, 2: _migrate_2_to_3, 3: _migrate_3_to_4, 4: _migrate_4_to_5, 5: _migrate_5_to_6, 6: _migrate_6_to_7, 7: _migrate_7_to_8, 8: _migrate_8_to_9, 9: _migrate_9_to_10}


## Formato 0: prototipo sin "schema" ni "meta" (sólo el perfil en la raíz).
static func _migrate_0_to_1(document: Dictionary) -> Dictionary:
	if document.has("profile"):
		return document
	return {"meta": {}, "profile": document}


## Formato 2: los atributos dejan de crecer solos y se reparten con puntos.
## Las partidas antiguas empiezan sin puntos asignados: reciben todos los que
## corresponden a su nivel para repartirlos como quieran.
static func _migrate_1_to_2(document: Dictionary) -> Dictionary:
	var profile: Dictionary = document.get("profile", {})
	if not profile.has("attributes"):
		profile["attributes"] = {}
	profile["bonus_attribute_points"] = int(profile.get("bonus_attribute_points", 0))
	document["profile"] = profile
	return document


## Formato 3: maestría de arma. Las partidas antiguas empiezan con todas las
## armas en maestría 1 y la habilidad original.
static func _migrate_2_to_3(document: Dictionary) -> Dictionary:
	var profile: Dictionary = document.get("profile", {})
	if not profile.has("mastery") or not profile["mastery"] is Dictionary:
		profile["mastery"] = {}
	document["profile"] = profile
	return document


## Formato 4: inventario y equipo. Las partidas antiguas reciben el equipo
## inicial al cargar (HeroInventory/StarterKit) conservando el arma que llevaban.
static func _migrate_3_to_4(document: Dictionary) -> Dictionary:
	var profile: Dictionary = document.get("profile", {})
	if not profile.get("inventory") is Dictionary:
		profile["inventory"] = {}
	document["profile"] = profile
	return document


## Formato 5: cartera (oro, gemas y materiales). Las partidas antiguas empiezan sin nada.
static func _migrate_4_to_5(document: Dictionary) -> Dictionary:
	var profile: Dictionary = document.get("profile", {})
	if not profile.get("wallet") is Dictionary:
		profile["wallet"] = {}
	document["profile"] = profile
	return document


## Formato 6: victorias contra jefes (la primera entrega el arma avanzada).
static func _migrate_5_to_6(document: Dictionary) -> Dictionary:
	var profile: Dictionary = document.get("profile", {})
	if not profile.get("boss_kills") is Dictionary:
		profile["boss_kills"] = {}
	document["profile"] = profile
	return document


## Formato 7: estado de los cofres de gemas (semilla y garantía) y gemas cobradas.
static func _migrate_6_to_7(document: Dictionary) -> Dictionary:
	var profile: Dictionary = document.get("profile", {})
	if not profile.get("chests") is Dictionary:
		profile["chests"] = {}
	if not profile.get("gem_awards") is Dictionary:
		profile["gem_awards"] = {}
	document["profile"] = profile
	return document


## Formato 8: historia (misiones e hitos). Las partidas anteriores ya conocían todas
## las funciones: llegan con todo abierto y empiezan las misiones desde el principio.
static func _migrate_7_to_8(document: Dictionary) -> Dictionary:
	var profile: Dictionary = document.get("profile", {})
	if not profile.get("story") is Dictionary:
		profile["story"] = {"legacy": true}
	document["profile"] = profile
	return document


## Rama de talentos que abre la variante de cada tipo de arma (prompt 5).
const VARIANT_TALENTS := {"sword_shield": "sw_variant", "greatsword": "gs_variant", "daggers": "dg_variant", "staff": "st_variant", "bow": "bw_variant"}


## Formato 9 (prompt 5): las variantes de habilidad ya no las abre la maestría 3 sino un
## nodo de talento. Quien tenía una elegida se queda su nodo aprendido y un punto de
## talento extra para pagarlo: no pierde nada ni tiene que volver a invertir.
static func _migrate_8_to_9(document: Dictionary) -> Dictionary:
	var profile: Dictionary = document.get("profile", {})
	var mastery: Variant = profile.get("mastery", {})
	var talents: Variant = profile.get("talents", {})
	if mastery is Dictionary and talents is Dictionary:
		for key: String in VARIANT_TALENTS:
			var entry: Variant = mastery.get(key, {})
			if not entry is Dictionary or (entry.get("variants", {}) as Dictionary).is_empty():
				continue
			var talent: String = VARIANT_TALENTS[key]
			if int(talents.get(talent, 0)) <= 0:
				talents[talent] = 1
				profile["bonus_talent_points"] = int(profile.get("bonus_talent_points", 0)) + 1
		profile["talents"] = talents
	document["profile"] = profile
	return document


## Formato 10 (v0.51.0): la mochila no tiene límite y ya no se vende nada al recoger.
## Se borra la preferencia de venta al recoger sin tocar nada más (la mochila, el oro y
## lo vendido antes se quedan como estaban). Si la tenía puesta, una bandera de la
## historia hace que Lumo le cuente una vez dónde está ahora la venta rápida.
static func _migrate_9_to_10(document: Dictionary) -> Dictionary:
	var profile: Dictionary = document.get("profile", {})
	var had_auto_sell := int(profile.get("auto_sell_quality", -1)) >= 0
	profile.erase("auto_sell_quality")
	if had_auto_sell:
		var story: Variant = profile.get("story", {})
		if not story is Dictionary:
			story = {}
		var flags: Variant = story.get("flags", {})
		if not flags is Dictionary:
			flags = {}
		flags[AUTO_SELL_NOTICE] = true
		story["flags"] = flags
		profile["story"] = story
	document["profile"] = profile
	return document
