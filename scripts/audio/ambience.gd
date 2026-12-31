class_name Ambience
extends Node
## Sonido ambiente de la región 1 (v0.50.4). Un fondo en bucle por lugar y sonidos
## sueltos al azar alrededor del héroe; todo generado por tools/audio/gen_ambience.py
## y por el bus SFX (el volumen de «Efectos» de Ajustes lo controla).
##
##  - Bosque: viento seco, graznidos y crujidos mientras está gris; al despertar las
##    higueras pasa poco a poco a brisa con hojas y pájaros (según `life`, 0..1).
##  - Cascada: agua en 3D junto al salto; más fuerte cuando el agua vuelve a la vida.
##  - Cueva: zumbido grave y gotas con eco. Templo: aire hueco, campanas y piedras.
## RegionDirector lo crea y le da `life_source` (cómo de vivo está el bosque).

const DIR := "res://assets/audio/ambience/"
const BED_DB := -15.0
const SILENT_DB := -60.0
const FADE := 2.5
## Cada cuánto se mira si ha cambiado la vida del bosque.
const LIFE_POLL := 1.0
const WATER_LIVE_DB := -6.0
const WATER_GREY_DB := -16.0

## Sonidos sueltos por grupo: [archivos, volumen dB]. Cuándo suena cada uno: _pick_accent.
const ACCENTS := {
	&"bird": [["bird_1", "bird_2", "bird_3", "bird_4"], -13.0],
	&"caw": [["caw_1", "caw_2"], -17.0],
	&"creak": [["creak_1", "creak_2"], -15.0],
	&"drip": [["drip_1", "drip_2", "drip_3", "drip_4"], -11.0],
	&"chime": [["chime_1", "chime_2"], -19.0],
	&"stone": [["stone_1", "stone_2"], -14.0],
	## v0.75.0: gotas graves con mucho eco (templo y gruta de la cascada).
	&"deep_drip": [["grotto_drip_1", "grotto_drip_2", "grotto_drip_3"], -13.0],
}
## Gruta tras la cascada: el agua suena más fuerte y apagada (detrás de la cortina).
const GROTTO_WATER_DB := -3.0
const GROTTO_CUTOFF := 900.0
const OPEN_CUTOFF := 5000.0
var in_grotto := false

static var _cache: Dictionary = {}

## Devuelve Vector2(vida del bosque 0..1, 1 si el agua está viva).
var life_source: Callable
var place: String = ""
var life: float = 0.0
var water_live: bool = false
## Para tests: cuántos sonidos sueltos ha lanzado cada grupo.
var played: Dictionary = {}

var _beds: Dictionary = {}
var _water: AudioStreamPlayer3D
var _accent_pool: Array[AudioStreamPlayer3D] = []
var _next_accent: int = 0
var _wait: float = 2.0
var _poll: float = 0.0
var _listener: Node3D
var _rng := RandomNumberGenerator.new()


## Un archivo del ambiente (en bucle si `looped`).
static func stream(file: String, looped: bool = false) -> AudioStream:
	var key := file + ("#loop" if looped else "")
	if not _cache.has(key):
		var path := DIR + file + ".wav"
		var loaded := load(path) as AudioStreamWAV if ResourceLoader.exists(path) else null
		if loaded and looped:
			loaded = loaded.duplicate() as AudioStreamWAV
			loaded.loop_mode = AudioStreamWAV.LOOP_FORWARD
			loaded.loop_begin = 0
			loaded.loop_end = int(round(loaded.get_length() * loaded.mix_rate))
		_cache[key] = loaded
	return _cache[key]


## `listener`: alrededor de quién suenan los sonidos sueltos (el héroe).
func setup(location: String, listener: Node3D, water_at: Vector3 = Vector3.INF) -> void:
	name = "Ambience"
	place = location
	_listener = listener
	_rng.seed = hash(location) ^ Time.get_ticks_msec()
	_refresh_life()
	match place:
		RegionOne.FOREST:
			_add_bed(&"forest_grey", 1.0 - life)
			_add_bed(&"forest_alive", life)
		RegionOne.CAVE, RegionOne.LAIR, RegionOne.GROTTO, RegionOne.DAWN, RegionOne.MILL, RegionOne.BARROW, RegionOne.TIDE:
			_add_bed(&"cave", 1.0)
		RegionOne.TEMPLE:
			_add_bed(&"temple", 1.0)
	if water_at != Vector3.INF:
		_water = AudioStreamPlayer3D.new()
		_water.name = "Water"
		_water.stream = stream("amb_water", true)
		_water.bus = GameSettings.SFX_BUS
		_water.unit_size = 7.0
		_water.max_distance = 26.0
		_water.volume_db = WATER_LIVE_DB if water_live else WATER_GREY_DB
		add_child(_water)
		_water.global_position = water_at + Vector3(0, 1.5, 0)
		_water.play(_rng.randf() * 4.0)
	for i in 3:
		var accent := AudioStreamPlayer3D.new()
		accent.bus = GameSettings.SFX_BUS
		accent.unit_size = 9.0
		accent.max_distance = 40.0
		add_child(accent)
		_accent_pool.append(accent)
	_wait = _rng.randf_range(1.0, 3.0)


func _add_bed(id: StringName, weight: float) -> void:
	var bed := AudioStreamPlayer.new()
	bed.name = "Bed_%s" % id
	bed.stream = stream("amb_%s" % id, true)
	bed.bus = GameSettings.SFX_BUS
	bed.volume_db = SILENT_DB
	add_child(bed)
	bed.play(_rng.randf() * 6.0)
	_beds[id] = bed
	_fade_bed(id, weight, FADE)


func _fade_bed(id: StringName, weight: float, time: float) -> void:
	var bed: AudioStreamPlayer = _beds.get(id)
	if bed == null:
		return
	var target := BED_DB + linear_to_db(maxf(weight, 0.001)) if weight > 0.02 else SILENT_DB
	create_tween().tween_property(bed, "volume_db", target, time)


func bed_volume(id: StringName) -> float:
	var bed: AudioStreamPlayer = _beds.get(id)
	return bed.volume_db if bed else SILENT_DB


func _refresh_life() -> void:
	if not life_source.is_valid():
		return
	var value: Vector2 = life_source.call()
	var new_life := clampf(value.x, 0.0, 1.0)
	var new_water := value.y > 0.5
	if not is_equal_approx(new_life, life) and not _beds.is_empty():
		_fade_bed(&"forest_grey", 1.0 - new_life, FADE * 2.0)
		_fade_bed(&"forest_alive", new_life, FADE * 2.0)
	if new_water != water_live and _water and not in_grotto:
		create_tween().tween_property(_water, "volume_db", WATER_LIVE_DB if new_water else WATER_GREY_DB, FADE * 2.0)
	life = new_life
	water_live = new_water


func _process(delta: float) -> void:
	_poll -= delta
	if _poll <= 0.0:
		_poll = LIFE_POLL
		_refresh_life()
	_check_grotto()
	_wait -= delta
	if _wait > 0.0:
		return
	var pick := _pick_accent()
	_wait = pick[1]
	if pick[0] != &"":
		play_accent(pick[0])


## Qué suena ahora y cuánto esperar al siguiente: [grupo o &"", segundos].
func _pick_accent() -> Array:
	match place:
		RegionOne.FOREST:
			if in_grotto:
				return [&"deep_drip", _rng.randf_range(1.0, 2.6)]
			# Vivo: pájaros a menudo. Gris: silencio, algún graznido o crujido.
			if _rng.randf() < life:
				return [&"bird", _rng.randf_range(1.2, 4.0)]
			return [&"caw" if _rng.randf() < 0.45 else &"creak", _rng.randf_range(6.0, 13.0)]
		RegionOne.CAVE, RegionOne.LAIR, RegionOne.BARROW:
			return [&"drip", _rng.randf_range(1.2, 3.8)]
		RegionOne.GROTTO, RegionOne.DAWN, RegionOne.MILL, RegionOne.TIDE:
			return [&"deep_drip", _rng.randf_range(1.0, 2.6)]
		RegionOne.TEMPLE:
			# v0.75.0: más gotas con eco entre las campanas y las piedras.
			var roll := _rng.randf()
			var group: StringName = &"deep_drip" if roll < 0.45 else (&"chime" if roll < 0.7 else &"stone")
			return [group, _rng.randf_range(3.5, 8.0)]
	return [&"", 5.0]


## ¿Está el héroe dentro de la gruta de la cascada? Al cruzar, el agua cambia.
func _check_grotto() -> void:
	if place != RegionOne.FOREST or not is_instance_valid(_listener):
		return
	var at := _listener.global_position
	var inside := RegionOne.FALL_GROTTO.grow(0.4).has_point(Vector2(at.x, at.z))
	if inside == in_grotto:
		return
	in_grotto = inside
	_wait = minf(_wait, 0.6)
	if _water:
		var tween := create_tween().set_parallel()
		tween.tween_property(_water, "volume_db", GROTTO_WATER_DB if inside else (WATER_LIVE_DB if water_live else WATER_GREY_DB), 0.8)
		tween.tween_property(_water, "attenuation_filter_cutoff_hz", GROTTO_CUTOFF if inside else OPEN_CUTOFF, 0.8)


## Lanza un sonido suelto del grupo a unos metros del héroe, en una dirección al azar.
func play_accent(group: StringName) -> void:
	if not ACCENTS.has(group) or _accent_pool.is_empty():
		return
	var files: Array = ACCENTS[group][0]
	var sound := stream(files[_rng.randi() % files.size()])
	if sound == null:
		return
	var player := _accent_pool[_next_accent]
	_next_accent = (_next_accent + 1) % _accent_pool.size()
	player.stream = sound
	player.volume_db = float(ACCENTS[group][1]) + _rng.randf_range(-2.5, 1.5)
	player.pitch_scale = _rng.randf_range(0.9, 1.1)
	var around := _listener.global_position if is_instance_valid(_listener) else Vector3.ZERO
	var angle := _rng.randf() * TAU
	var distance := _rng.randf_range(5.0, 13.0)
	player.global_position = around + Vector3(cos(angle) * distance, 3.0 if group == &"bird" else 1.0, sin(angle) * distance)
	player.play()
	played[group] = int(played.get(group, 0)) + 1
