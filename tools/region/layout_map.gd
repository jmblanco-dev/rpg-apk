extends SceneTree
## Planta del exterior de la región 1 (ForestLayout + RegionOne) en un PNG, para revisar el
## trazado: caminos, río, acantilados, raíces, zarzas, subzonas, lo que hay en cada sitio
## y, en rojo, lo que no se alcanza andando desde la llegada.
##   Godot --headless --path . -s res://tools/region/layout_map.gd [-- --out .preview/layout.png]

const Check := preload("res://tools/region/layout_check.gd")
const PX := 3.0


func _init() -> void:
	var out := ".preview/region/layout.png"
	var args := OS.get_cmdline_user_args()
	if args.size() >= 2 and args[0] == "--out":
		out = args[1]
	var half := RegionOne.HALF_EXTENTS
	var w := int(half.x * 2.0 * PX)
	var h := int(half.y * 2.0 * PX)
	var image := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var reached := Check.flood(Vector2(RegionOne.ENTRY.x, RegionOne.ENTRY.z))
	for py in h:
		for px in w:
			var p := Vector2(px / PX - half.x, py / PX - half.y)
			var color := Color(0.3, 0.5, 0.28)
			var style: Array = ForestLayout.style_at(p)
			color = color.lerp(_zone_color(style[0]), float(style[1]) * 0.45)
			color = color.lerp(Color(0.86, 0.76, 0.56), ForestLayout.path_amount(p.x, p.y))
			if ForestLayout.river_distance(p) < ForestLayout.RIVER_WIDTH * 0.5:
				color = Color(0.55, 0.75, 0.85) if ForestLayout.at_crossing(p) else Color(0.25, 0.45, 0.8)
			if ForestLayout.blocked(p, 0.0) and ForestLayout.river_distance(p) >= ForestLayout.RIVER_WIDTH * 0.5:
				color = Color(0.45, 0.42, 0.45)
			for bramble: Array in ForestLayout.BRAMBLES:
				if p.distance_to(bramble[0]) < bramble[1]:
					color = Color(0.6, 0.35, 0.75)
			var cell := Vector2i(roundi(p.x), roundi(p.y))
			if not reached.has(cell) and not ForestLayout.blocked(p, 0.5):
				color = color.lerp(Color(1, 0, 0), 0.35)
			image.set_pixel(px, py, color)
	for target: Array in Check.targets():
		var at: Vector3 = target[1]
		var name_: String = target[0]
		var color := Color.WHITE
		if name_.begins_with("fogata"):
			color = Color(1.0, 0.55, 0.1)
		elif name_.begins_with("higuera"):
			color = Color(0.1, 0.9, 0.3)
		elif name_.begins_with("campamento"):
			color = Color(0.9, 0.1, 0.1)
		elif name_.begins_with("shard"):
			color = Color(1.0, 0.4, 0.8)
		elif name_.begins_with("c_") or name_.begins_with("r_") or name_.begins_with("e_") or name_.begins_with("l_"):
			color = Color(1.0, 0.9, 0.2)
		_dot(image, Vector2(at.x, at.z), 1.4 if name_.begins_with("fogata") or name_.begins_with("higuera") else 0.9, color)
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	image.save_png(out)
	print("Planta guardada en %s (%d × %d)" % [out, w, h])
	var problems := Check.problems()
	for problem in problems:
		print("  ✗ ", problem)
	print("Problemas: %d" % problems.size())
	quit()


func _dot(image: Image, center: Vector2, radius: float, color: Color) -> void:
	var half := RegionOne.HALF_EXTENTS
	var c := (center + half) * PX
	var r := radius * PX
	for y in range(int(c.y - r - 1), int(c.y + r + 2)):
		for x in range(int(c.x - r - 1), int(c.x + r + 2)):
			if x < 0 or y < 0 or x >= image.get_width() or y >= image.get_height():
				continue
			var d := Vector2(x, y).distance_to(c)
			if d <= r + 0.8:
				image.set_pixel(x, y, Color.BLACK if d > r - 0.6 else color)


func _zone_color(id: StringName) -> Color:
	match id:
		&"village":
			return Color(0.75, 0.62, 0.4)
		&"withered":
			return Color(0.5, 0.5, 0.42)
		&"waterfall":
			return Color(0.45, 0.6, 0.75)
		&"fig_glade":
			return Color(0.45, 0.7, 0.35)
		&"hollow":
			return Color(0.42, 0.4, 0.75)
		&"ridge":
			return Color(0.6, 0.48, 0.38)
		&"marsh":
			return Color(0.3, 0.42, 0.38)
		&"cave", &"temple":
			return Color(0.5, 0.5, 0.55)
	return Color(0.3, 0.5, 0.28)
