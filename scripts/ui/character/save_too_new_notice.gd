class_name SaveTooNewNotice
extends Control
## Aviso a pantalla completa cuando la partida guardada es de una versión más nueva del
## juego (SaveSystem.Status.TOO_NEW, v1.0). Antes se pasaba directamente a crear un héroe
## y, al confirmarlo, la partida buena acababa apartada en cuarentena: el jugador la
## perdía de vista. Ahora se le pide actualizar; la partida no se toca.
##
## «Buscar actualización» pide a UpdateService que compruebe ya (si hay una, sale su
## diálogo en la pantalla de carga). «Crear otro héroe» sigue siendo posible, pero tras
## una segunda confirmación, y la partida se conserva aparte como antes.

signal dismissed

var _confirming := false
var _status: Label
var _create: Button


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.03, 0.1, 0.86)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 0)
	panel.add_theme_stylebox_override("panel", UiStyle.panel_box(Color(0.15, 0.12, 0.25, 0.97), 26, 30))
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 22)
	panel.add_child(column)
	column.add_child(UiStyle.window_title("Actualiza el juego"))
	var body := UiStyle.make_label("Tu partida se guardó con una versión más nueva de Brilloria. Actualiza el juego para seguir con tu héroe: la partida está a salvo y no se ha tocado.", 24)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(body)
	_status = UiStyle.make_label("", 20, UiStyle.GOLD)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_status)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	column.add_child(row)
	var check := UiStyle.make_button("Buscar actualización", Color(0.35, 0.6, 0.35), Vector2(300, 72))
	check.pressed.connect(_on_check)
	row.add_child(check)
	_create = UiStyle.make_button("Crear otro héroe", Color(0.32, 0.28, 0.42), Vector2(260, 72), 22)
	_create.pressed.connect(_on_create)
	row.add_child(_create)


var _waiting := false


func _process(_delta: float) -> void:
	# Lo que encuentre la búsqueda sale aquí mismo, como en la pantalla de carga.
	if UpdateService.pending != null and not get_tree().paused:
		_waiting = false
		var dialog := UpdateDialog.new()
		add_child(dialog)
		dialog.open(UpdateService.take_pending())
	elif _waiting and not UpdateService.is_checking():
		_waiting = false
		_status.text = "Aún no hay una versión nueva para este móvil. Prueba más tarde."


func _on_check() -> void:
	if not UpdateService.is_enabled():
		_status.text = "Esta versión no busca actualizaciones por sí sola."
		return
	if UpdateService.is_checking() or UpdateService.request(get_tree(), true):
		_waiting = true
		_status.text = "Buscando actualización…"


## La primera pulsación avisa; la segunda deja pasar a la creación de héroe.
func _on_create() -> void:
	if not _confirming:
		_confirming = true
		_status.text = "Si creas otro héroe, tu partida se guardará aparte y no podrás seguirla hasta actualizar. Pulsa otra vez para confirmar."
		_create.text = "Sí, crear otro"
		return
	dismissed.emit()
	queue_free()
