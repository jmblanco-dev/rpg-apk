class_name MapPin
extends MinimapMarker
## Tu marca en el mapa (v0.78.0): se pone tocando el mapa grande (WorldMap) y se quita
## tocándola otra vez o al llegar (ARRIVE). Una por lugar y piso, guardada en la historia
## (`map_pin_<lugar>`). Sale en los dos mapas; en el minimapa, pegada al borde cuando está
## lejos, hace de flecha de brújula.

const ARRIVE := 2.6
## Tocar a menos de esto de la marca la quita (metros).
const TOGGLE_RADIUS := 4.0
const NODE_NAME := "MapPin"
const PIN_GROUP := &"map_pin"


func _init() -> void:
	kind = MinimapMarker.Kind.PIN
	pin_to_edge = true
	name = NODE_NAME


## Clave del lugar actual: «forest», «temple_2», «plaza»…
static func key_for(location: String, floor_: int) -> String:
	return "map_pin_%s" % (location if floor_ <= 0 else "%s_%d" % [location, floor_])


## Clave del lugar de `main` (Main): su `location` y, en la región, su piso.
static func key_here(main: Node) -> String:
	if main == null:
		return ""
	var region: Variant = main.get(&"region")
	var floor_ := int(region.floor_here) if region is RegionDirector else 0
	return key_for(str(main.get(&"location")), floor_)


static func current(tree: SceneTree) -> MapPin:
	return tree.get_first_node_in_group(PIN_GROUP) as MapPin if tree else null


## Pone la marca guardada (al montar el lugar).
static func restore(parent: Node3D, story: StoryProgress, key: String) -> MapPin:
	var saved: Variant = story.flag(key, null)
	if not saved is Array or (saved as Array).size() < 2:
		return null
	return _place(parent, story, key, Vector3(float(saved[0]), 0, float(saved[1])))


## Toque en el mapa en `point`: quita la marca si se toca cerca de ella; si no, la pone
## (o la mueve) ahí. Devuelve la marca que queda (null si se quitó).
static func toggle(parent: Node3D, story: StoryProgress, key: String, point: Vector3) -> MapPin:
	var pin := current(parent.get_tree())
	point.y = 0.0
	if pin and Vector2(pin.global_position.x - point.x, pin.global_position.z - point.z).length() <= TOGGLE_RADIUS:
		pin.clear()
		return null
	if pin:
		pin.clear()
	return _place(parent, story, key, point)


static func _place(parent: Node3D, story: StoryProgress, key: String, point: Vector3) -> MapPin:
	var pin := MapPin.new()
	pin.story = story
	pin.key = key
	parent.add_child(pin)
	pin.global_position = point
	story.set_flag(key, [snappedf(point.x, 0.1), snappedf(point.z, 0.1)])
	return pin


var story: StoryProgress
var key := ""


func _enter_tree() -> void:
	super._enter_tree()
	add_to_group(PIN_GROUP)


func clear() -> void:
	if story and key != "":
		story.set_flag(key, null)
	remove_from_group(MinimapMarker.GROUP)
	remove_from_group(PIN_GROUP)
	queue_free()


func _process(_delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player and Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length() <= ARRIVE:
		var hud: Variant = get_tree().current_scene.get(&"hud") if get_tree().current_scene else null
		if hud is Node and (hud as Node).has_method(&"show_toast"):
			hud.show_toast("Has llegado a tu marca", MinimapMarker.KIND_COLORS[MinimapMarker.Kind.PIN], 1.8)
		Sfx.play(Sfx.UI_TAP)
		clear()
