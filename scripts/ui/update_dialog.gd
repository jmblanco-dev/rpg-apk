class_name UpdateDialog
extends Control
## Aviso de actualización. Pausa el juego mientras está abierto.
##
##   OFFER        novedades, tamaño y tipo de actualización.
##   DOWNLOADING  barra de progreso. En Android la lleva el DownloadManager:
##                sigue aunque se salga del juego; «Seguir jugando» la deja
##                terminar sola y «Cancelar» la anula. Si no, el descargador
##                propio: sigue en su hilo, continúa donde iba si Android la
##                corta, y «Pausar» conserva lo bajado (ver UpdateDownloader).
##                Si había una a medias, «Continuar».
##   READY        parche: se aplicará al volver a abrir el juego.
##                APK: se abre el instalador de Android (hay que confirmar).
##   FAILED       motivo y "Reintentar".

signal closed

enum Step { OFFER, DOWNLOADING, READY, FAILED }

const MAX_NOTES_LENGTH := 420
const PANEL_WIDTH := 560.0

var _info: UpdateChecker.ReleaseInfo
var _downloader: UpdateDownloader
var _step: Step = Step.OFFER
var _downloaded: int = 0
var _total: int = -1

var _message: Label
var _progress: Control
var _progress_label: Label
var _buttons: HBoxContainer


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP


func open(info: UpdateChecker.ReleaseInfo) -> void:
	_info = info
	# Fuera de Android no se puede instalar un APK: se abre la página.
	if info.kind == UpdateChecker.Kind.APK and not OS.has_feature("android"):
		info.kind = UpdateChecker.Kind.PAGE
		info.download_url = info.page_url
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().paused = true
	_downloader = UpdateDownloader.new()
	_downloader.progress.connect(_on_progress)
	_downloader.finished.connect(_on_download_finished)
	add_child(_downloader)
	_build()
	_show(Step.OFFER)


func close() -> void:
	if _downloader:
		_downloader.cancel()
	get_tree().paused = false
	closed.emit()
	queue_free()


# --- Pasos -------------------------------------------------------------------------

func _show(step: Step, detail: String = "") -> void:
	_step = step
	_progress.visible = step == Step.DOWNLOADING
	_progress_label.visible = step == Step.DOWNLOADING
	for child in _buttons.get_children():
		_buttons.remove_child(child)
		child.queue_free()
	match step:
		Step.OFFER:
			_message.text = _offer_text()
			_add_button("Más tarde", Color(0.42, 0.42, 0.56), close)
			_add_button("Continuar" if _partial_bytes() > 0 else "Actualizar", UiStyle.GOLD, _start)
		Step.DOWNLOADING:
			if _downloader.is_system_download():
				_message.text = "Descargando la actualización…\nPuedes salir del juego: Android sigue descargando (mira la notificación)."
			else:
				_message.text = "Descargando la actualización…\nPuedes salir del juego: seguirá donde se quedó."
			_on_progress(_partial_bytes(), _info.size)
			# La del sistema no se puede pausar: se anula. La propia conserva lo bajado.
			_add_button("Cancelar" if _downloader.is_system_download() else "Pausar", Color(0.42, 0.42, 0.56), func() -> void:
				_downloader.cancel()
				_show(Step.OFFER))
			if _downloader.is_system_download():
				# Android la termina solo; al volver a abrir el juego, «Continuar» la recoge.
				_add_button("Seguir jugando", UiStyle.GOLD, func() -> void:
					_downloader.detach()
					close())
		Step.READY:
			if _info.kind == UpdateChecker.Kind.PATCH:
				_message.text = "¡Listo! La versión %s se aplicará la próxima vez que abras el juego." % _info.version
				_add_button("Seguir jugando", Color(0.42, 0.42, 0.56), close)
				_add_button("Cerrar juego", UiStyle.GOLD, func() -> void: get_tree().quit())
			else:
				_message.text = "Confirma la instalación en la ventana de Android.\nSi no aparece, pulsa «Instalar»."
				_add_button("Más tarde", Color(0.42, 0.42, 0.56), close)
				_add_button("Instalar", UiStyle.GOLD, _open_installer)
		Step.FAILED:
			_message.text = "No se pudo completar la descarga.\n%s" % detail
			_add_button("Más tarde", Color(0.42, 0.42, 0.56), close)
			_add_button("Reintentar", UiStyle.GOLD, _start)


func _offer_text() -> String:
	var partial := _partial_bytes()
	if partial > 0 and _info.size > 0:
		return "Tienes la descarga a medias (%s de %s). Continuará donde se quedó." % [_megabytes(partial), _megabytes(_info.size)]
	match _info.kind:
		UpdateChecker.Kind.PATCH:
			return "Actualización rápida%s. Se aplica al volver a abrir el juego, sin reinstalar." % _size_suffix()
		UpdateChecker.Kind.APK:
			return "Actualización completa%s. Android te pedirá confirmar la instalación." % _size_suffix()
	return "Se abrirá la página de descarga en el navegador."


func _size_suffix() -> String:
	return "" if _info.size <= 0 else " · %s" % _megabytes(_info.size)


## Destino de la descarga ("" si no se descarga nada).
func _download_path() -> String:
	match _info.kind:
		UpdateChecker.Kind.APK:
			return UpdateStore.apk_path(_info.version)
		UpdateChecker.Kind.PATCH:
			return UpdateStore.patch_download_path(_info.version)
	return ""


func _partial_bytes() -> int:
	var path := _download_path()
	if path.is_empty():
		return 0
	return UpdateDownloader.partial_bytes(_info.download_url, path, _info.size, _info.sha256)


func _start() -> void:
	match _info.kind:
		UpdateChecker.Kind.PAGE:
			OS.shell_open(_info.download_url)
			close()
		UpdateChecker.Kind.APK:
			# Si ya se descargó antes (y está íntegra), no se repite.
			var apk := UpdateStore.apk_path(_info.version)
			if not _info.sha256.is_empty() and UpdateDownloader.verify(apk, _info.size, _info.sha256).is_empty():
				_on_download_finished("")
			else:
				_downloader.start(_info.download_url, apk, _info.size, _info.sha256)
				_show(Step.DOWNLOADING)
		UpdateChecker.Kind.PATCH:
			_downloader.start(_info.download_url, _download_path(), _info.size, _info.sha256)
			_show(Step.DOWNLOADING)


func _on_progress(downloaded: int, total: int) -> void:
	_downloaded = downloaded
	_total = total
	if total > 0:
		_progress_label.text = "%s / %s  ·  %d %%" % [_megabytes(downloaded), _megabytes(total), int(100.0 * downloaded / total)]
	else:
		_progress_label.text = _megabytes(downloaded)
	_progress.queue_redraw()


func _on_download_finished(error_message: String) -> void:
	if not error_message.is_empty():
		_show(Step.FAILED, error_message)
		return
	if _info.kind == UpdateChecker.Kind.PATCH:
		var error := UpdateStore.install_patch(_download_path(), _info.version, _info.native_build)
		if error != OK:
			_show(Step.FAILED, "No se pudo guardar la actualización (error %d)." % error)
			return
		_show(Step.READY)
	else:
		_show(Step.READY)
		_open_installer()


func _open_installer() -> void:
	var path := ProjectSettings.globalize_path(UpdateStore.apk_path(_info.version))
	# En Android, Godot abre las rutas locales con su FileProvider: se lanza
	# el instalador del sistema (requiere REQUEST_INSTALL_PACKAGES).
	if OS.shell_open(path) != OK:
		_show(Step.FAILED, "No se pudo abrir el instalador de Android.")


static func _megabytes(bytes: int) -> String:
	return ("%.1f MB" % (bytes / 1048576.0)).replace(".", ",")


# --- Construcción ------------------------------------------------------------------

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.06, 0.7)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	var style := UiStyle.box(Color(0.17, 0.14, 0.28, 0.98), 26, UiStyle.INK, 5).duplicate() as StyleBoxFlat
	style.set_content_margin_all(28)
	style.border_width_bottom = 10
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)
	box.add_child(_label("¡Actualización disponible!", 34, UiStyle.GOLD, 12))
	box.add_child(_label("Versión %s  ·  tienes la %s" % [_info.version, UpdateChecker.current_version()], 18, Color(0.82, 0.86, 0.98), 6))
	if not _info.notes.is_empty():
		var notes := _info.notes
		if notes.length() > MAX_NOTES_LENGTH:
			notes = notes.substr(0, MAX_NOTES_LENGTH) + "…"
		var notes_label := _label(notes, 18, Color.WHITE, 6)
		notes_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		box.add_child(notes_label)
	_message = _label("", 16, Color(0.78, 0.82, 0.95), 5)
	box.add_child(_message)

	_progress = Control.new()
	_progress.custom_minimum_size = Vector2(PANEL_WIDTH - 80.0, 34)
	_progress.draw.connect(func() -> void:
		var ratio := clampf(float(_downloaded) / _total, 0.0, 1.0) if _total > 0 else 0.0
		UiStyle.bar(_progress, Rect2(Vector2(4, 5), _progress.size - Vector2(8, 10)), UiStyle.HP, ratio))
	box.add_child(_progress)
	_progress_label = _label("", 18, Color.WHITE, 6)
	box.add_child(_progress_label)

	_buttons = HBoxContainer.new()
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_buttons.add_theme_constant_override("separation", 18)
	box.add_child(_buttons)


func _label(text: String, font_size: int, color: Color, outline: int) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(PANEL_WIDTH - 60.0, 0)
	label.add_theme_font_override("font", UiStyle.font())
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_constant_override("outline_size", outline)
	label.add_theme_color_override("font_outline_color", UiStyle.INK)
	return label


func _add_button(text: String, color: Color, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(210, 70)
	button.add_theme_font_override("font", UiStyle.font())
	button.add_theme_font_size_override("font_size", 24)
	button.add_theme_constant_override("outline_size", 8)
	button.add_theme_color_override("font_outline_color", UiStyle.INK)
	var pressed := UiStyle.button_box(color.darkened(0.08))
	pressed.border_width_bottom = 4
	pressed.content_margin_top = 15
	button.add_theme_stylebox_override("normal", UiStyle.button_box(color))
	button.add_theme_stylebox_override("hover", UiStyle.button_box(color.lightened(0.12)))
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(state, Color.WHITE)
	button.pressed.connect(action)
	_buttons.add_child(button)
