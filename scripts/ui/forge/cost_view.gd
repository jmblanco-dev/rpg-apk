class_name CostView
extends Control
## Lo que cuesta algo, con iconos: «Precio: (oro) 120  (gel) 3». Lo que no alcanza, en rojo.

const SHORT := Color(1.0, 0.45, 0.4)

var _cost: Wallet.Cost
var _wallet: Wallet


func _init() -> void:
	custom_minimum_size.y = 34
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_cost(cost: Wallet.Cost, wallet: Wallet) -> void:
	_cost = cost
	_wallet = wallet
	queue_redraw()


func _draw() -> void:
	if _cost == null or _wallet == null:
		return
	var y := size.y * 0.5
	if _cost.gold == 0 and _cost.materials.is_empty() and _cost.gems == 0:
		UiStyle.text(self, Vector2(0, y + 7), "Gratis", 18, Color(0.6, 1.0, 0.6), HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
		return
	UiStyle.text(self, Vector2(0, y + 7), "Precio", 16, Color(0.75, 0.74, 0.88), HORIZONTAL_ALIGNMENT_LEFT, -1, 5)
	var x := 70.0
	var entries: Array = []
	if _cost.gold > 0:
		entries.append([&"coin", LootFeed.GOLD, _cost.gold, _wallet.gold()])
	var catalog := MaterialCatalog.get_default()
	for id: StringName in _cost.materials:
		var material := catalog.find(id)
		entries.append([material.icon if material else &"ore", material.color if material else LootFeed.MATERIAL, int(_cost.materials[id]), _wallet.material(id)])
	for entry: Array in entries:
		var color: Color = entry[1]
		UiIcons.medallion(self, entry[0], Vector2(x + 13, y), 13.0, color)
		var enough: bool = int(entry[3]) >= int(entry[2])
		var text := str(entry[2])
		UiStyle.text(self, Vector2(x + 32, y + 7), text, 19, color.lightened(0.35) if enough else SHORT, HORIZONTAL_ALIGNMENT_LEFT, -1, 6)
		x += 32.0 + UiStyle.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 22.0
