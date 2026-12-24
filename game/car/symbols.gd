class_name Symbols
## The little pictures found on dashboards: warning lights and switch symbols.


## Draws a symbol around `at`. It reaches about `r` pixels to each side.
static func mark(on: CanvasItem, what: String, at: Vector2, r: float, colour: Color) -> void:
	var pen := maxf(r * 0.13, 1.6)
	var line := func(points: Array, closed := false, thick := 1.0) -> void:
		var path := PackedVector2Array()
		for p: Array in points:
			path.append(at + Vector2(p[0], p[1]) * r)
		if closed:
			path.append(path[0])
			path.append(path[0].lerp(path[1], 0.3)) # closes the corner neatly
		on.draw_polyline(path, colour, pen * thick, true)
		for p in path: # round ends and corners
			on.draw_circle(p, pen * thick * 0.5, colour, true, -1.0, true)
	var arc := func(x: float, y: float, radius: float, from: float, to: float) -> void:
		on.draw_arc(at + Vector2(x, y) * r, radius * r, deg_to_rad(from), deg_to_rad(to), 40, colour, pen, true)
	var dot := func(x: float, y: float, radius: float) -> void:
		on.draw_circle(at + Vector2(x, y) * r, radius * r, colour, true, -1.0, true)
	match what:
		"engine":
			line.call([[-0.50, -0.32], [0.14, -0.32], [0.34, -0.10], [0.56, -0.10], [0.56, 0.04], [0.70, 0.04], [0.70, -0.16], [0.92, -0.16], [0.92, 0.50], [0.70, 0.50], [0.70, 0.32], [0.56, 0.32], [0.56, 0.56], [-0.14, 0.56], [-0.36, 0.32], [-0.50, 0.32]], true)
			line.call([[-0.18, -0.32], [-0.18, -0.60]])
			line.call([[-0.46, -0.60], [0.10, -0.60]])
			line.call([[-0.50, 0.0], [-0.80, 0.0]])
			line.call([[-0.80, -0.28], [-0.80, 0.28]])
		"oil":
			line.call([[-0.46, -0.12], [0.20, -0.12], [0.40, 0.04], [0.90, -0.26], [0.34, 0.44], [-0.46, 0.44]], true)
			line.call([[-0.46, 0.02], [-0.88, -0.16], [-0.80, 0.18], [-0.46, 0.28]])
			line.call([[-0.13, -0.12], [-0.13, -0.32]])
			line.call([[-0.34, -0.34], [0.08, -0.34]])
			line.call([[0.90, 0.02], [0.84, 0.16], [0.96, 0.16]], true, 0.9)
		"battery":
			line.call([[-0.80, -0.36], [0.80, -0.36], [0.80, 0.52], [-0.80, 0.52]], true)
			line.call([[-0.58, -0.52], [-0.30, -0.52]], false, 1.5)
			line.call([[0.30, -0.52], [0.58, -0.52]], false, 1.5)
			line.call([[-0.58, 0.06], [-0.22, 0.06]])
			line.call([[0.22, 0.06], [0.58, 0.06]])
			line.call([[0.40, -0.12], [0.40, 0.24]])
		"parking", "brakes":
			arc.call(0.0, 0.0, 0.54, 0.0, 360.0)
			arc.call(0.0, 0.0, 0.84, -48.0, 48.0)
			arc.call(0.0, 0.0, 0.84, 132.0, 228.0)
			if what == "parking":
				line.call([[-0.13, 0.30], [-0.13, -0.29], [0.06, -0.29]])
				arc.call(0.05, -0.13, 0.16, -90.0, 90.0)
				line.call([[0.05, 0.03], [-0.13, 0.03]])
			else:
				line.call([[0.0, -0.30], [0.0, 0.08]], false, 1.2)
				dot.call(0.0, 0.28, 0.085)
		"lamps":
			for side: float in [-1.0, 1.0]:
				line.call([[0.16 * side, -0.30], [0.16 * side, 0.30]])
				arc.call(0.16 * side, 0.0, 0.30, -90.0 if side > 0.0 else 90.0, 90.0 if side > 0.0 else 270.0)
				for a: float in [-38.0, 0.0, 38.0]:
					var ray := Vector2(cos(deg_to_rad(a)) * side, sin(deg_to_rad(a)))
					line.call([[0.16 * side + ray.x * 0.48, ray.y * 0.48], [0.16 * side + ray.x * 0.76, ray.y * 0.76]])
		"high_beam", "low_beam", "rear_fog":
			var way := 1.0 if what != "rear_fog" else -1.0
			line.call([[0.10 * way, -0.50], [0.02 * way, 0.0], [0.10 * way, 0.50]])
			var bow := []
			for i in 15:
				var a := deg_to_rad(-90.0 + 180.0 * i / 14.0)
				bow.append([(0.10 + cos(a) * 0.72) * way, sin(a) * 0.50])
			line.call(bow)
			for i in 4:
				var y := -0.42 + i * 0.28
				line.call([[-0.18 * way, y], [-0.88 * way, y + (0.20 if what == "low_beam" else 0.0)]])
			if what == "rear_fog":
				line.call([[0.52, -0.62], [0.44, -0.30], [0.60, 0.0], [0.44, 0.30], [0.52, 0.62]])
		"left", "right":
			var way := 1.0 if what == "left" else -1.0
			var shape := PackedVector2Array()
			for p: Array in [[-0.90, 0.0], [-0.08, -0.66], [-0.08, -0.28], [0.80, -0.28], [0.80, 0.28], [-0.08, 0.28], [-0.08, 0.66]]:
				shape.append(at + Vector2(p[0] * way, p[1]) * r)
			on.draw_colored_polygon(shape, colour)
		"belt":
			dot.call(0.02, -0.66, 0.20)
			line.call([[-0.42, 0.78], [-0.42, -0.02], [-0.22, -0.28], [0.26, -0.28], [0.46, -0.02], [0.46, 0.78]])
			line.call([[0.30, -0.24], [-0.40, 0.62]], false, 1.3)
			line.call([[-0.40, 0.62], [0.44, 0.62]], false, 1.3)
		"fuel":
			line.call([[-0.52, 0.66], [-0.52, -0.66], [0.14, -0.66], [0.14, 0.66]], true)
			line.call([[-0.34, -0.44], [-0.04, -0.44], [-0.04, -0.14], [-0.34, -0.14]], true)
			line.call([[-0.68, 0.70], [0.30, 0.70]])
			line.call([[0.14, 0.02], [0.34, 0.06], [0.36, 0.40], [0.50, 0.50], [0.64, 0.38], [0.64, -0.24], [0.36, -0.54]])
		"heat":
			line.call([[0.0, -0.70], [0.0, 0.10]], false, 1.4)
			dot.call(0.0, 0.22, 0.20)
			for y: float in [-0.62, -0.36, -0.10]:
				line.call([[0.0, y], [0.34, y]])
			for side: float in [-1.0, 1.0]:
				line.call([[0.32 * side, 0.36], [0.50 * side, 0.26], [0.68 * side, 0.36], [0.86 * side, 0.26]])
			line.call([[-0.86, 0.70], [-0.64, 0.60], [-0.43, 0.70], [-0.21, 0.60], [0.0, 0.70], [0.21, 0.60], [0.43, 0.70], [0.64, 0.60], [0.86, 0.70]])
		"choke":
			line.call([[-0.46, -0.66], [-0.46, 0.66]])
			line.call([[0.46, -0.66], [0.46, 0.66]])
			line.call([[-0.30, -0.42], [0.30, 0.42]], false, 1.4)
			dot.call(0.0, 0.0, 0.13)
		"hazard":
			line.call([[0.0, -0.76], [0.84, 0.64], [-0.84, 0.64]], true)
			line.call([[0.0, -0.24], [0.40, 0.40], [-0.40, 0.40]], true)
		"wiper":
			line.call([[-0.90, 0.26], [-0.66, -0.52], [-0.30, -0.66], [0.30, -0.66], [0.66, -0.52], [0.90, 0.26]], true)
			line.call([[0.04, 0.70], [-0.40, -0.36]])
			dot.call(0.04, 0.70, 0.11)
		"rear_heater":
			line.call([[-0.86, 0.62], [-0.68, -0.62], [0.68, -0.62], [0.86, 0.62]], true)
			for x: float in [-0.36, 0.0, 0.36]:
				line.call([[x, 0.40], [x - 0.09, 0.18], [x + 0.09, -0.08], [x, -0.36]])
		"fan":
			for a: float in [45.0, 135.0, 225.0, 315.0]:
				var out := Vector2.from_angle(deg_to_rad(a))
				var across := out.orthogonal()
				var blade := []
				for i in 18:
					var b := TAU * i / 18.0
					var p := out * (0.47 + cos(b) * 0.36) + across * sin(b) * 0.21
					blade.append([p.x, p.y])
				line.call(blade, true)
			dot.call(0.0, 0.0, 0.12)
