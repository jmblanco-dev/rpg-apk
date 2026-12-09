class_name DamageVignette
extends TextureRect
## Bordes rojos de la pantalla: destello al recibir daño y latido suave mientras
## la vida está baja. Ocupa toda la pantalla (fuera del marco de zona segura).

const LOW_HEALTH_ALPHA := 0.35

var _player: Player
var _flash: float = 0.0
var _time: float = 0.0


func _ready() -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.85, 0.05, 0.05, 0.0))
	gradient.set_color(1, Color(0.85, 0.05, 0.05, 0.7))
	gradient.add_point(0.55, Color(0.85, 0.05, 0.05, 0.0))
	var gradient_texture := GradientTexture2D.new()
	gradient_texture.gradient = gradient
	gradient_texture.fill = GradientTexture2D.FILL_RADIAL
	gradient_texture.fill_from = Vector2(0.5, 0.5)
	gradient_texture.fill_to = Vector2(1.05, 1.05)
	gradient_texture.width = 256
	gradient_texture.height = 256
	texture = gradient_texture
	stretch_mode = TextureRect.STRETCH_SCALE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	modulate.a = 0.0
	set_process(false)


func bind(player: Player) -> void:
	_player = player
	player.health.damaged.connect(_on_damaged)
	player.health.health_changed.connect(func(_current: int, _maximum: int) -> void: set_process(true))


func _on_damaged(_amount: int, _source: Vector3) -> void:
	_flash = 1.0
	set_process(true)


func _process(delta: float) -> void:
	_time += delta
	_flash = maxf(0.0, _flash - delta * 2.0)
	var low := _player != null and not _player.health.is_dead and _player.health.get_ratio() <= VitalsPanel.LOW_HEALTH
	var base := LOW_HEALTH_ALPHA * (0.6 + 0.4 * sin(_time * 4.5)) if low else 0.0
	modulate.a = maxf(base, 0.85 * _flash)
	if _flash <= 0.0 and not low:
		modulate.a = 0.0
		set_process(false)
