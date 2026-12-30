class_name SafeAreaFrame
extends Control
## Marco del HUD: ocupa la pantalla menos la zona insegura (cámara frontal,
## esquinas redondeadas) y un margen mínimo. Todo lo que cuelga de él se coloca
## respecto a sus bordes, así nada queda debajo de la cámara ni pegado al borde.
##
## Los hijos que gestionan toques a mano (joystick, botones) deben convertir la
## posición del toque con `make_input_local()`, porque el marco no empieza en (0, 0).

## Margen mínimo en cada lado (unidades del lienzo, alto de referencia 720).
@export var base_margin := Vector4(28.0, 18.0, 28.0, 16.0)  # izquierda, arriba, derecha, abajo

## Ancho lógico mínimo del HUD. En pantallas más estrechas (tabletas 4:3, 16:10)
## el marco se escala hacia abajo para que las zonas no se pisen.
const MIN_LOGICAL_WIDTH := 1180.0

## Zona insegura simulada (izquierda, arriba, derecha, abajo, en píxeles de ventana).
## Sólo para pruebas y capturas; en el móvil se usa la del sistema.
static var debug_insets := Vector4.ZERO

var insets := Vector4.ZERO
## Escala aplicada al contenido (1 en móviles apaisados; menos en tabletas).
var ui_scale: float = 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(refresh)
	refresh()


## Recalcula los márgenes. Se llama sola al cambiar el tamaño de la ventana.
func refresh() -> void:
	var canvas := get_viewport().get_visible_rect().size
	insets = screen_margins(get_viewport(), base_margin)
	var available := Vector2(canvas.x - insets.x - insets.z, canvas.y - insets.y - insets.w)
	ui_scale = compute_scale(available.x)
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	position = Vector2(insets.x, insets.y)
	scale = Vector2.ONE * ui_scale
	size = available / ui_scale


## Márgenes de la pantalla de ahora mismo: la zona insegura, y nunca menos que `minimum`.
static func screen_margins(viewport: Viewport, minimum: Vector4) -> Vector4:
	var window := Vector2(DisplayServer.window_get_size())
	var system := Vector4.ZERO
	if OS.has_feature("mobile"):
		system = system_insets(DisplayServer.get_display_safe_area(), Vector2i(window))
	return compute_margins(system.max(debug_insets), window, viewport.get_visible_rect().size, minimum)


## Márgenes de un menú a pantalla completa (v1.0.1): `side` a los lados y `edge` arriba y
## abajo, o lo que pida la cámara si es más. El fondo del menú sigue llegando al borde.
static func pad(margin: MarginContainer, side: float, edge: float) -> void:
	var apply := func() -> void: apply_pad(margin, margin.get_viewport(), side, edge)
	margin.tree_entered.connect(func() -> void:
		apply.call()
		margin.get_viewport().size_changed.connect(apply))
	margin.tree_exiting.connect(func() -> void: margin.get_viewport().size_changed.disconnect(apply))


static func apply_pad(margin: MarginContainer, viewport: Viewport, side: float, edge: float) -> void:
	var margins := screen_margins(viewport, Vector4(side, edge, side, edge))
	margin.add_theme_constant_override("margin_left", ceili(margins.x))
	margin.add_theme_constant_override("margin_top", ceili(margins.y))
	margin.add_theme_constant_override("margin_right", ceili(margins.z))
	margin.add_theme_constant_override("margin_bottom", ceili(margins.w))


## Tamaño del lienzo para un panel centrado: descuenta en los dos lados lo que la cámara
## pide de más sobre el aire que el panel ya deja (`spare`).
static func centered_room(viewport: Viewport, spare: float = 20.0) -> Vector2:
	var margins := screen_margins(viewport, Vector4.ONE * spare)
	return viewport.get_visible_rect().size - 2.0 * Vector2(maxf(margins.x, margins.z) - spare, maxf(margins.y, margins.w) - spare)


## Escala para que el ancho lógico no baje de MIN_LOGICAL_WIDTH.
static func compute_scale(available_width: float) -> float:
	if available_width <= 0.0:
		return 1.0
	return minf(1.0, available_width / MIN_LOGICAL_WIDTH)


## Zona insegura (en píxeles de ventana) a partir del rectángulo seguro del sistema.
static func system_insets(safe: Rect2i, window: Vector2i) -> Vector4:
	if safe.size.x <= 0 or safe.size.y <= 0:
		return Vector4.ZERO
	return Vector4(
		maxf(0.0, safe.position.x),
		maxf(0.0, safe.position.y),
		maxf(0.0, window.x - safe.end.x),
		maxf(0.0, window.y - safe.end.y))


## Márgenes finales en unidades del lienzo: la zona insegura convertida al
## lienzo, nunca menos que el margen mínimo.
static func compute_margins(unsafe_px: Vector4, window: Vector2, canvas: Vector2, minimum: Vector4) -> Vector4:
	var scale := Vector2.ONE
	if window.x > 0.0 and window.y > 0.0:
		scale = canvas / window
	return Vector4(
		maxf(minimum.x, unsafe_px.x * scale.x),
		maxf(minimum.y, unsafe_px.y * scale.y),
		maxf(minimum.z, unsafe_px.z * scale.x),
		maxf(minimum.w, unsafe_px.w * scale.y))
