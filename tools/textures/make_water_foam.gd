extends SceneTree
## Herramienta (no forma parte del juego): genera la textura de espuma del agua
## (v0.62.1), 256×256, que se repite sin costuras.
##
##   godot --headless --path . -s res://tools/textures/make_water_foam.gd
##
## Rojo: bordes de celdas de Voronoi (la «red» de espuma del agua dibujada), con el grosor
## que varía un poco para que no parezca una malla. Verde: ruido suave de manchas (para
## deformar y romper la espuma). Las celdas se calculan con vecinos «dando la vuelta»,
## así el borde derecho casa con el izquierdo y el de arriba con el de abajo.

const OUTPUT := "res://assets/shaders/water_foam.png"
const SIZE := 256
const CELLS := 7


func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6201
	var points: Array[Vector2] = []
	for y in CELLS:
		for x in CELLS:
			points.append(Vector2(x + rng.randf_range(0.15, 0.85), y + rng.randf_range(0.15, 0.85)))
	var blobs: Array[Vector2] = []
	for i in 9:
		blobs.append(Vector2(rng.randf() * CELLS, rng.randf() * CELLS))
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for py in SIZE:
		for px in SIZE:
			var p := Vector2(px + 0.5, py + 0.5) / SIZE * CELLS
			var f1 := 99.0
			var f2 := 99.0
			for point in points:
				for oy in [-1, 0, 1]:
					for ox in [-1, 0, 1]:
						var d := p.distance_to(point + Vector2(ox, oy) * CELLS)
						if d < f1:
							f2 = f1
							f1 = d
						elif d < f2:
							f2 = d
			# Borde de celda: 1 en la línea, 0 dentro. Más gordo donde la celda es grande.
			var border := 1.0 - smoothstep(0.0, 0.11 + f1 * 0.05, f2 - f1)
			var blob := 0.0
			for b in blobs:
				for oy in [-1, 0, 1]:
					for ox in [-1, 0, 1]:
						blob = maxf(blob, 1.0 - smoothstep(0.0, 1.6, p.distance_to(b + Vector2(ox, oy) * CELLS)))
			image.set_pixel(px, py, Color(border, blob, 0.0))
	image.save_png(ProjectSettings.globalize_path(OUTPUT))
	print("OK ", OUTPUT)
	quit()
