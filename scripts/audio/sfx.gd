class_name Sfx
extends RefCounted
## Reproductor de efectos y música. Estático (como GameSettings) para poder ir
## en un parche. Los efectos salen por el bus SFX y la música por Music, así
## que el volumen de Ajustes se aplica solo.
##
## Uso: `Sfx.play(Sfx.HIT)`. Si el evento no existe en el banco o no tiene
## archivos, no hace nada: el juego funciona igual sin sonido.

const BANK_PATH := "res://resources/audio/sound_bank.tres"
const POOL_SIZE := 12
const MUSIC_FADE := 1.2

# Eventos (ids del banco).
const SWING := &"swing"
const HIT := &"hit"
const CRIT := &"crit"
const BLOCK := &"block"
const DODGE := &"dodge"
const HURT := &"hurt"
const ENEMY_DIE := &"enemy_die"
const BOSS_DIE := &"boss_die"
const SKILL := &"skill"
const SKILL_FAIL := &"skill_fail"
## Ulti (habilidad principal); con variante por arma como SKILL (`ulti_<familia>`).
const ULTI := &"ulti"
const CHEST_OPEN := &"chest_open"
const LEVEL_UP := &"level_up"
const MASTERY_UP := &"mastery_up"
const PLAYER_DIE := &"player_die"
const UI_TAP := &"ui_tap"
const UI_OPEN := &"ui_open"
const UI_CLOSE := &"ui_close"
## Hojas que se agitan (trepar raíces).
const LEAVES := &"leaves"
## La vuelta del color: una higuera / el bosque entero.
const BLOOM_FIG := &"bloom_fig"
const BLOOM_FOREST := &"bloom_forest"
## Cofres épico y legendario (además de CHEST_OPEN).
const FANFARE_EPIC := &"fanfare_epic"
const FANFARE_LEGENDARY := &"fanfare_legendary"
## Templo y sello (v0.75.0, tools/audio/gen_dungeon_sfx.py).
const FLAME_LIGHT := &"flame_light"
const SEAL_OPEN := &"seal_open"
const LOCK_OPEN := &"lock_open"
## v0.82.0: el Draco semanal.
const DRAGON_ROAR := &"dragon_roar"
const WING_FLAP := &"wing_flap"
const DRAGON_BREATH := &"dragon_breath"
const ITEM_GET := &"item_get"
const MUSIC_TITLE := &"music_title"
const MUSIC_FIELD := &"music_field"
## Música por lugar (v0.76.0, tools/audio/gen_music.py).
const MUSIC_VILLAGE := &"music_village"
const MUSIC_TEMPLE := &"music_temple"
const MUSIC_BOSS := &"music_boss"

static var bank: SoundBank
static var _pool: Array[AudioStreamPlayer] = []
static var _next: int = 0
static var _last_play: Dictionary = {}
static var _music: AudioStreamPlayer
static var _music_id: StringName
## Para tests: veces que se ha reproducido cada evento.
static var played: Dictionary = {}
## Para tests: veces que se ha atenuado cada evento.
static var ducked: Dictionary = {}


## Para tests: usa otro banco (o ninguno) y vacía el estado.
static func use_bank(value: SoundBank) -> void:
	bank = value
	_last_play.clear()
	played.clear()
	ducked.clear()


static func _bank() -> SoundBank:
	if bank == null and ResourceLoader.exists(BANK_PATH):
		bank = load(BANK_PATH) as SoundBank
	return bank


static func _root() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root if tree else null


## Reproduce un efecto. Devuelve true si ha sonado.
static func play(id: StringName, volume_offset_db: float = 0.0) -> bool:
	var event := _event(id)
	if event == null or event.is_music:
		return false
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last_play.get(id, -100.0)) < event.min_interval:
		return false
	if _voices(event) >= event.max_voices:
		return false
	var player := _free_player()
	if player == null:
		return false
	_last_play[id] = now
	played[id] = int(played.get(id, 0)) + 1
	player.stream = event.streams.pick_random()
	if event.duck_prefix != &"":
		_duck(event.duck_prefix, event.duck_db, now)
	player.volume_db = event.volume_db + volume_offset_db + randf_range(-event.volume_jitter, event.volume_jitter)
	player.pitch_scale = event.pitch * (1.0 + randf_range(-event.pitch_jitter, event.pitch_jitter))
	player.set_meta(&"event", id)
	var length := player.stream.get_length() if player.stream else 0.0
	player.set_meta(&"until", now + length / maxf(0.01, player.pitch_scale))
	if player.is_inside_tree():
		player.play()
	else:
		player.play.call_deferred()
	return true


## Baja rápido las voces que suenan de eventos que empiezan por `prefix`: el
## impacto manda y la cola del tajo no se emborrona con él.
static func _duck(prefix: StringName, amount_db: float, now: float) -> void:
	for player in _pool:
		if not is_instance_valid(player) or not _busy(player, now):
			continue
		if not String(player.get_meta(&"event", &"")).begins_with(prefix):
			continue
		ducked[player.get_meta(&"event")] = int(ducked.get(player.get_meta(&"event"), 0)) + 1
		if player.is_inside_tree():
			player.create_tween().tween_property(player, "volume_db", player.volume_db + amount_db, 0.05)
		else:
			player.volume_db += amount_db


## Variante de un evento para una familia de arma: "hit" + "dagger" → "hit_dagger"
## si existe en el banco; si no, el evento genérico (la espada usa los genéricos).
static func weapon_event(id: StringName, family: StringName) -> StringName:
	if family != &"":
		var specific := StringName("%s_%s" % [id, family])
		if _event(specific) != null:
			return specific
	return id


## Reproduce el sonido de `id` propio del arma `family` (o el genérico).
static func play_weapon(id: StringName, family: StringName, volume_offset_db: float = 0.0) -> bool:
	return play(weapon_event(id, family), volume_offset_db)


## Cambia la música con un fundido. Mismo id → no la reinicia. "" → silencio.
static func play_music(id: StringName) -> void:
	if id == _music_id and _music and _music.playing:
		return
	_music_id = id
	var root := _root()
	if root == null:
		return
	var event := _event(id)
	if _music and is_instance_valid(_music):
		var old := _music
		var fade := old.create_tween()
		fade.tween_property(old, "volume_db", -40.0, MUSIC_FADE)
		fade.tween_callback(old.queue_free)
		_music = null
	if event == null or not event.is_music:
		return
	GameSettings.ensure_loaded()
	var player := AudioStreamPlayer.new()
	player.bus = GameSettings.MUSIC_BUS
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	player.stream = event.streams.pick_random()
	if "loop" in player.stream:
		player.stream.set("loop", true)
	player.volume_db = -40.0
	_music = player
	root.add_child.call_deferred(player)
	# El reproductor entra en escena un instante después. Si entretanto se ha pedido otra
	# música (pasa al llegar a un sitio: la de la zona y enseguida la suya), éste ya va de
	# salida y no arranca. Antes arrancaba «la música actual», que era la nueva y aún no
	# estaba en escena: un error por cada cambio doble, y un fallo si la nueva era ninguna.
	player.ready.connect(func() -> void:
		if player != _music:
			return
		player.play()
		player.create_tween().tween_property(player, "volume_db", event.volume_db, MUSIC_FADE), CONNECT_ONE_SHOT)


## Baja la música un momento (que se oiga un sonido importante) y la devuelve.
static func duck_music(amount_db: float, hold: float) -> void:
	if _music == null or not is_instance_valid(_music) or not _music.is_inside_tree():
		return
	var event := _event(_music_id)
	var normal := event.volume_db if event else _music.volume_db
	var tween := _music.create_tween()
	tween.tween_property(_music, "volume_db", normal + amount_db, 0.25)
	tween.tween_interval(hold)
	tween.tween_property(_music, "volume_db", normal, 1.2)
	ducked[&"music"] = int(ducked.get(&"music", 0)) + 1


static func current_music() -> StringName:
	return _music_id


static func _event(id: StringName) -> SoundEvent:
	var source := _bank()
	if source == null:
		return null
	var event := source.find(id)
	if event == null or event.streams.is_empty():
		return null
	return event


## Voces de un evento que siguen sonando (por tiempo: no depende de que el nodo
## ya esté en el árbol).
static func _voices(event: SoundEvent) -> int:
	var now := Time.get_ticks_msec() / 1000.0
	var count := 0
	for player in _pool:
		if is_instance_valid(player) and player.get_meta(&"event", &"") == event.id and _busy(player, now):
			count += 1
	return count


static func _busy(player: AudioStreamPlayer, now: float) -> bool:
	return float(player.get_meta(&"until", 0.0)) > now


static func _free_player() -> AudioStreamPlayer:
	_pool = _pool.filter(func(p: AudioStreamPlayer) -> bool: return is_instance_valid(p))
	if _pool.size() < POOL_SIZE:
		var root := _root()
		if root == null:
			return null
		GameSettings.ensure_loaded()
		var player := AudioStreamPlayer.new()
		player.bus = GameSettings.SFX_BUS
		# Los sonidos de interfaz suenan también con el juego en pausa.
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		root.add_child.call_deferred(player)
		_pool.append(player)
		return player
	var now := Time.get_ticks_msec() / 1000.0
	for i in _pool.size():
		var candidate := _pool[(_next + i) % _pool.size()]
		if not _busy(candidate, now):
			_next = (_next + i + 1) % _pool.size()
			return candidate
	# Todos ocupados: se corta el más antiguo.
	_next = (_next + 1) % _pool.size()
	return _pool[_next]
