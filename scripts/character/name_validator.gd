class_name NameValidator
extends RefCounted
## Validación del nombre del héroe.
## - Se recortan los espacios de los extremos y se colapsan los dobles.
## - Entre MIN_LENGTH y MAX_LENGTH caracteres.
## - Letras (de cualquier idioma, con tildes y ñ), números, espacio, guion y apóstrofo.
##   Sin caracteres de control, comillas, barras ni símbolos que puedan dar
##   problemas en el guardado, en rutas o al mostrarlos.
## - Debe empezar por una letra.

const MIN_LENGTH := 3
const MAX_LENGTH := 16

static var _allowed: RegEx
static var _spaces: RegEx


class Result:
	var ok: bool = false
	var name: String = ""
	var error: String = ""


static func normalize(raw: String) -> String:
	if _spaces == null:
		_spaces = RegEx.create_from_string("\\s+")
	return _spaces.sub(raw.strip_edges(), " ", true)


static func validate(raw: String) -> Result:
	if _allowed == null:
		_allowed = RegEx.create_from_string("^\\p{L}[\\p{L}\\p{M}\\p{N} '\\-]*$")
	var result := Result.new()
	result.name = normalize(raw)
	var length := result.name.length()
	if length == 0:
		result.error = "Escribe un nombre para tu héroe."
	elif length < MIN_LENGTH:
		result.error = "Mínimo %d caracteres." % MIN_LENGTH
	elif length > MAX_LENGTH:
		result.error = "Máximo %d caracteres." % MAX_LENGTH
	elif _allowed.search(result.name) == null:
		result.error = "Usa letras, números, espacios, guion o apóstrofo, empezando por una letra."
	else:
		result.ok = true
	return result
