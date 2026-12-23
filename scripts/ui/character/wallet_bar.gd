class_name WalletBar
extends Control
## Fila con el oro y los materiales del héroe (icono + cantidad). Se redibuja sola
## cuando cambia la cartera.

const ITEM_GAP := 14.0
const ICON_RADIUS := 13.0

var _wallet: Wallet
## false: sólo oro y gemas (los materiales tienen su sección en la mochila).
var show_materials: bool = true
## false: sin las gemas (la ficha ya las muestra en su cabecera, en «Equipo»).
var show_gems: bool = true


func setup(wallet: Wallet) -> void:
	_wallet = wallet
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.y = 34
	_wallet.changed.connect(queue_redraw)
	queue_redraw()


## [icono, color, cantidad, nombre] de lo que se muestra.
func entries() -> Array:
	var list: Array = [[&"coin", LootFeed.GOLD, _wallet.gold(), "Oro"]]
	if show_gems and _wallet.gems() > 0:
		list.append([&"gem", ChestScreen.GEM_COLOR, _wallet.gems(), "Gemas"])
	if not show_materials:
		return list
	var catalog := MaterialCatalog.get_default()
	for material in catalog.materials:
		var amount := _wallet.material(material.id)
		if amount > 0:
			list.append([material.icon, material.color, amount, material.display_name])
	return list


func _draw() -> void:
	if _wallet == null:
		return
	var x := size.x
	var y := size.y * 0.5
	var entries_list := entries()
	entries_list.reverse()
	for entry: Array in entries_list:
		var text := str(entry[2])
		var width := UiStyle.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		x -= width
		UiStyle.text(self, Vector2(x, y + 7), text, 18, Color(entry[1]).lightened(0.35), HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
		x -= ICON_RADIUS + 6.0
		UiIcons.medallion(self, entry[0], Vector2(x, y), ICON_RADIUS, entry[1])
		x -= ICON_RADIUS + ITEM_GAP
