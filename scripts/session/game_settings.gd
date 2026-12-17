class_name GameSettings
extends RefCounted
## Ajustes del jugador (sonido, vibración, opciones de pantalla). Se guardan en
## user://settings.cfg, aparte de la partida: borrar el héroe no los toca.
## Estático, como GameSession: no es un autoload para que todo esto pueda ir en
## un parche de contenido.

const DEFAULT_PATH := "user://settings.cfg"

## Calidad gráfica (v0.70.0: tres niveles). Qué cambia cada uno: GraphicsSettings.
enum Quality { LOW, MEDIUM, HIGH }

## Tipos de vibración: [duración ms, intensidad 0–1].
enum Haptic { HURT, DODGE, BIG_KILL, LEVEL_UP, TOGGLE }
const HAPTICS := {
	Haptic.HURT: [45, 0.7],
	Haptic.DODGE: [18, 0.35],
	Haptic.BIG_KILL: [140, 1.0],
	Haptic.LEVEL_UP: [90, 0.8],
	Haptic.TOGGLE: [30, 0.6],
}
## Separación mínima entre vibraciones (evita un zumbido continuo con muchos golpes).
const HAPTIC_GAP_MSEC := 70

const MUSIC_BUS := &"Music"
const SFX_BUS := &"SFX"

static var music_volume: float = 0.8
static var sfx_volume: float = 0.9
static var vibration: bool = true
static var damage_numbers: bool = true
static var quality: Quality = Quality.HIGH
static var show_fps: bool = false

static var _path: String = DEFAULT_PATH
static var _loaded: bool = false
static var _last_haptic_msec: int = -100000
## Para tests: cuántas veces se ha pedido vibrar (aunque el dispositivo no vibre).
static var haptic_count: int = 0


## Para tests: usa otro archivo y vuelve a los valores por defecto.
static func use_path(path: String) -> void:
	_path = path
	_loaded = false
	reset_defaults()


static func reset_defaults() -> void:
	music_volume = 0.8
	sfx_volume = 0.9
	vibration = true
	damage_numbers = true
	quality = Quality.HIGH
	show_fps = false
	haptic_count = 0
	_last_haptic_msec = -100000


## Lee el archivo una sola vez y aplica el audio. Seguro de llamar muchas veces.
static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var file := ConfigFile.new()
	if file.load(_path) == OK:
		music_volume = clampf(float(file.get_value("audio", "music", music_volume)), 0.0, 1.0)
		sfx_volume = clampf(float(file.get_value("audio", "sfx", sfx_volume)), 0.0, 1.0)
		vibration = bool(file.get_value("feel", "vibration", vibration))
		damage_numbers = bool(file.get_value("display", "damage_numbers", damage_numbers))
		quality = clampi(int(file.get_value("display", "quality", quality)), 0, Quality.size() - 1) as Quality
		show_fps = bool(file.get_value("display", "show_fps", show_fps))
	apply_audio()


static func save() -> Error:
	var file := ConfigFile.new()
	file.set_value("audio", "music", music_volume)
	file.set_value("audio", "sfx", sfx_volume)
	file.set_value("feel", "vibration", vibration)
	file.set_value("display", "damage_numbers", damage_numbers)
	file.set_value("display", "quality", quality)
	file.set_value("display", "show_fps", show_fps)
	return file.save(_path)


static func set_music_volume(value: float) -> void:
	music_volume = clampf(value, 0.0, 1.0)
	apply_audio()


static func set_sfx_volume(value: float) -> void:
	sfx_volume = clampf(value, 0.0, 1.0)
	apply_audio()


## Crea los buses Music y SFX si faltan y les pone el volumen. Los sonidos futuros
## deben salir por uno de los dos.
static func apply_audio() -> void:
	_set_bus_volume(MUSIC_BUS, music_volume)
	_set_bus_volume(SFX_BUS, sfx_volume)


static func _set_bus_volume(bus: StringName, volume: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus)
		AudioServer.set_bus_send(index, &"Master")
	AudioServer.set_bus_mute(index, volume <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume, 0.001)))


## Vibra si está activado. Devuelve true si se ha pedido la vibración.
static func vibrate(kind: Haptic) -> bool:
	ensure_loaded()
	if not vibration:
		return false
	var now := Time.get_ticks_msec()
	if now - _last_haptic_msec < HAPTIC_GAP_MSEC and kind != Haptic.BIG_KILL:
		return false
	_last_haptic_msec = now
	haptic_count += 1
	var spec: Array = HAPTICS[kind]
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(spec[0], spec[1])
	return true
