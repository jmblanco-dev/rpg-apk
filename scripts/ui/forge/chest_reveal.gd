class_name ChestReveal
extends Control
## Apertura de un cofre (v0.72.0), encima de la tienda: el cofre tiembla, la tapa se
## abre, sale un haz del color de lo que trae (la calidad de la pieza) y la recompensa
## aparece con un estallido (UiBurst). Cuanto mejor la pieza, más tiembla y más brilla.
## Un toque la salta o, al final, la cierra; si nadie toca, se cierra sola.

signal finished

const SHAKE := 0.7
const OPEN := 0.25
const REVEAL := 0.35
const STAY := 3.5

var result: ChestOpening.Result
var _t := 0.0
var _revealed := false
var _tile: ItemTile
var _caption: Label
var _detail: Label
var _hint: Label


## Cofre plano para la tienda y su apertura (v0.79.0): los mismos rasgos que ChestModel
## según `tier` (0 común … 3 legendario): tapa plana o curva, esquineras, ribetes de oro,
## asas, corona y alas, y la gema. `color`: el halo y el interior.
static func draw_chest(canvas: CanvasItem, center: Vector2, width: float, color: Color, lid_open: float = 0.0, tier: int = 1) -> void:
	tier = clampi(tier, 0, 3)
	var height := width * 0.62
	var body := Rect2(center.x - width * 0.5, center.y - height * 0.15, width, height * 0.65)
	var wood: Color = ChestModel.WOODS[tier]
	var metal: Color = ChestModel.METALS[tier]
	var gem: Color = ChestModel.GEMS[tier]
	var line := maxf(2.0, width / 30.0)
	canvas.draw_style_box(UiStyle.box(Color(UiStyle.INK, 0.4), 10), Rect2(body.position + Vector2(0, 6), body.size))
	if tier == 3:
		# Alas doradas detrás del cuerpo.
		for side: float in [-1.0, 1.0]:
			var root := Vector2(center.x + side * width * 0.48, body.position.y + body.size.y * 0.35)
			var wing := PackedVector2Array([root, root + Vector2(side * width * 0.2, -height * 0.32), root + Vector2(side * width * 0.24, -height * 0.05), root + Vector2(side * width * 0.16, height * 0.12), root + Vector2(0, height * 0.18)])
			canvas.draw_colored_polygon(wing, metal)
			canvas.draw_polyline(wing + PackedVector2Array([root]), UiStyle.INK, line * 0.8, true)
	canvas.draw_style_box(UiStyle.box(wood, 8, UiStyle.INK, int(line)), body)
	# Tablas.
	for k in 2:
		var y := body.position.y + body.size.y * (0.38 + 0.3 * k)
		canvas.draw_line(Vector2(body.position.x + line, y), Vector2(body.end.x - line, y), wood.darkened(0.25), line * 0.6)
	# Tapa: plana (común) o curva; se inclina hacia atrás al abrirse (se acorta y sube).
	var lid_h := height * (0.36 if tier == 0 else 0.46) * (1.0 - lid_open * 0.75)
	var lid := Rect2(body.position.x - 4, body.position.y - lid_h + 4 - lid_open * height * 0.18, width + 8, lid_h)
	if lid_open > 0.05:
		canvas.draw_style_box(UiStyle.box(color.lightened(0.5), 6), Rect2(body.position.x + 8, body.position.y + 2, width - 16, height * 0.12))
	var top := StyleBoxFlat.new()
	top.bg_color = wood.lightened(0.08)
	var round_ := int(width * (0.08 if tier == 0 else 0.3))
	top.corner_radius_top_left = round_
	top.corner_radius_top_right = round_
	top.corner_radius_bottom_left = 4
	top.corner_radius_bottom_right = 4
	top.border_color = UiStyle.INK
	top.set_border_width_all(int(line))
	top.anti_aliasing = true
	canvas.draw_style_box(top, lid)
	# Flejes (dos; el épico y el legendario, además, uno central más ancho).
	var bands: Array = [0.2, 0.8] if tier < 2 else [0.2, 0.5, 0.8]
	for k: float in bands:
		var x: float = body.position.x + width * k
		var half_w := width * (0.05 if k == 0.5 else 0.04)
		canvas.draw_rect(Rect2(x - half_w, body.position.y, half_w * 2.0, body.size.y), metal)
		canvas.draw_rect(Rect2(x - half_w, lid.position.y + line, half_w * 2.0, lid.size.y - line), metal)
	canvas.draw_rect(Rect2(body.position.x, body.position.y - 3, width, 6), metal.darkened(0.2))
	if tier >= 1:
		# Esquineras abajo y remaches.
		for side: float in [0.0, 1.0]:
			var corner := Vector2(body.position.x + side * (width - width * 0.14), body.end.y - height * 0.2)
			canvas.draw_style_box(UiStyle.box(metal.darkened(0.1), 3, UiStyle.INK, 2), Rect2(corner, Vector2(width * 0.14, height * 0.2)))
		for k: float in [0.2, 0.8]:
			for r in 3:
				canvas.draw_circle(Vector2(body.position.x + width * k, body.position.y + body.size.y * (0.25 + 0.25 * r)), width * 0.012, metal.lightened(0.3))
	if tier >= 2:
		# Ribete de oro abajo y asas.
		canvas.draw_rect(Rect2(body.position.x, body.end.y - height * 0.07, width, height * 0.05), metal)
		for side: float in [-1.0, 1.0]:
			var handle := Vector2(center.x + side * (width * 0.5 + 4), body.position.y + body.size.y * 0.45)
			canvas.draw_arc(handle, width * 0.05, PI * 0.5 - side * PI * 0.5 - PI * 0.5, PI * 0.5 - side * PI * 0.5 + PI * 0.5, 8, metal.darkened(0.15), line, true)
	if tier == 3 and lid_open < 0.5:
		# Corona de puntas sobre la tapa.
		for k in 5:
			var x := center.x + (-0.36 + k * 0.18) * width
			var tall := height * (0.2 if k == 2 else (0.14 if k % 2 == 1 else 0.1))
			var base_y := lid.position.y + line
			var spike := PackedVector2Array([Vector2(x - width * 0.035, base_y), Vector2(x, base_y - tall), Vector2(x + width * 0.035, base_y)])
			canvas.draw_colored_polygon(spike, metal)
			canvas.draw_polyline(spike, UiStyle.INK, line * 0.6, true)
	if lid_open < 0.05:
		var lock := Vector2(center.x, body.position.y + 6)
		if tier == 0:
			canvas.draw_style_box(UiStyle.box(Color(0.78, 0.66, 0.4), 4, UiStyle.INK, 3), Rect2(lock - Vector2(width * 0.07, width * 0.06), Vector2(width * 0.14, width * 0.14)))
			canvas.draw_circle(lock + Vector2(0, width * 0.01), width * 0.022, UiStyle.INK)
		else:
			var r := width * (0.05 + 0.015 * tier)
			var diamond := PackedVector2Array([lock + Vector2(0, -r * 1.3), lock + Vector2(r, 0), lock + Vector2(0, r * 1.3), lock + Vector2(-r, 0)])
			canvas.draw_colored_polygon(diamond, gem)
			canvas.draw_colored_polygon(PackedVector2Array([lock + Vector2(0, -r * 1.3), lock + Vector2(r * 0.45, -r * 0.2), lock + Vector2(-r * 0.2, -r * 0.1)]), gem.lightened(0.5))
			canvas.draw_polyline(diamond + PackedVector2Array([diamond[0]]), UiStyle.INK, line * 0.7, true)


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tile = ItemTile.new()
	_tile.custom_minimum_size = Vector2(120, 120)
	_tile.size = Vector2(120, 120)
	_tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tile.visible = false
	add_child(_tile)
	_caption = _label(30)
	_detail = _label(17)
	_hint = _label(15)
	_hint.text = "Toca para seguir"
	_hint.modulate.a = 0.0


func _label(font_size: int) -> Label:
	var label := UiStyle.make_label("", font_size, Color.WHITE, maxi(4, font_size / 4))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(700, 0)
	label.modulate.a = 0.0
	add_child(label)
	return label


## Color del premio: el de la calidad de la pieza o, si no hay, el del cofre.
func reward_color() -> Color:
	return result.item.color() if result.item else result.chest.color


## Fuerza del efecto según la calidad (0 = poco común … 5 = mítica).
func _power() -> float:
	return 0.8 + 0.25 * float(result.item.quality) if result.item else 0.8


func _process(delta: float) -> void:
	_t += delta
	if not _revealed and _t >= SHAKE + OPEN:
		_reveal()
	if _t >= SHAKE + OPEN + REVEAL + STAY:
		_finish()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if UiStyle.is_press(event):
		accept_event()
		if not _revealed:
			_t = SHAKE + OPEN
			_reveal()
		elif _t > SHAKE + OPEN + 0.4:
			_finish()


func _draw() -> void:
	var center := size * 0.5 + Vector2(0, 30)
	var light_at := size * 0.5 + Vector2(0, -130)
	var k_reveal := clampf((_t - SHAKE - OPEN) / REVEAL, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.01, 0.05, 0.55 + 0.25 * minf(1.0, _t / 0.2)))
	var color := result.chest.color
	var glow := reward_color()
	# Haz de luz y halo detrás.
	if _t > SHAKE:
		var beam := clampf((_t - SHAKE) / OPEN, 0.0, 1.0)
		var top := center.y - 400.0
		var half := 70.0 * beam * _power()
		var mouth := center + Vector2(0, 120)
		draw_colored_polygon(PackedVector2Array([mouth + Vector2(-half * 0.6, -20), mouth + Vector2(half * 0.6, -20), Vector2(center.x + half * 1.6, top), Vector2(center.x - half * 1.6, top)]), Color(glow, 0.22 * beam))
		for i in 4:
			draw_circle(light_at, (80.0 + 40.0 * i) * beam * _power(), Color(glow, 0.06))
		# Rayos que giran despacio.
		for i in 12:
			var angle := TAU * i / 12.0 + _t * 0.4
			var dir := Vector2(cos(angle), sin(angle))
			draw_line(light_at + dir * 60.0, light_at + dir * (180.0 + 60.0 * _power()) * beam, Color(glow, 0.12), 8.0, true)
	# Cofre: tiembla cada vez más hasta abrirse.
	var shake := 0.0
	if _t < SHAKE:
		var k := _t / SHAKE
		shake = sin(_t * 55.0) * 6.0 * k * _power()
	var lid := clampf((_t - SHAKE) / OPEN, 0.0, 1.0)
	var chest_at := center + Vector2(shake, 120.0 + 40.0 * k_reveal)
	draw_chest(self, chest_at, 220.0, color, ease(lid, 0.4), result.chest.tier)
	# Sin pieza: una moneda grande en el centro de la luz.
	if _revealed and result.item == null:
		UiIcons.medallion(self, &"coin", light_at, 44.0 * ease(k_reveal, 0.4), UiStyle.GOLD)
	# Placa detrás del nombre de la recompensa, para leerlo encima del brillo.
	if _revealed:
		var plate := Rect2(size.x * 0.5 - 250.0, light_at.y + 78, 500.0, 82.0)
		draw_style_box(UiStyle.box(Color(0.04, 0.03, 0.09, 0.88), 18, Color(glow, 0.7), 2), plate)


func _reveal() -> void:
	_revealed = true
	var glow := reward_color()
	var at := size * 0.5 + Vector2(0, -130)
	UiBurst.play(self, at, glow, "", _power())
	for label: Label in [_caption, _detail, _hint]:
		move_child(label, -1)
	if result.item:
		_tile.item = result.item
		_tile.position = at - _tile.size * 0.5
		_tile.pivot_offset = _tile.size * 0.5
		_tile.visible = true
		_tile.scale = Vector2(0.2, 0.2)
		_tile.create_tween().tween_property(_tile, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_caption.text = result.item.display_name()
		_caption.add_theme_color_override("font_color", glow.lightened(0.3))
		_detail.text = "%s · Nv. %d%s" % [result.item.quality_name(), result.item.level, "  ·  ¡Garantía!" if result.guaranteed else ""]
	else:
		_caption.text = "%d de oro" % result.gold
		_caption.add_theme_color_override("font_color", UiStyle.GOLD)
		var parts: PackedStringArray = []
		for id: StringName in result.materials:
			parts.append("%d %s" % [result.materials[id], MaterialCatalog.get_default().display_name(id)])
		_detail.text = ", ".join(parts)
	if result.fragments > 0:
		_detail.text += "\n+ %d fragmento%s comodín" % [result.fragments, "s" if result.fragments > 1 else ""]
	var x := size.x * 0.5 - 350.0
	_caption.position = Vector2(x, at.y + 76)
	_detail.position = Vector2(x, at.y + 116)
	_hint.position = Vector2(x, size.y - 54)
	for label: Label in [_caption, _detail]:
		label.create_tween().tween_property(label, "modulate:a", 1.0, 0.25).set_delay(0.15)
	_hint.create_tween().tween_property(_hint, "modulate:a", 0.8, 0.3).set_delay(0.8)
	Sfx.play(Sfx.MASTERY_UP)


func _finish() -> void:
	if is_queued_for_deletion():
		return
	finished.emit()
	queue_free()
