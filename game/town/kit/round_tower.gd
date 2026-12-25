class_name KitRoundTower
extends RefCounted
## What makes an eight-sided brick tower more than a brick house (KitHouses kind "tower22"):
## white bowed balconies up the middle of its broad sides, a white belt over the second floor,
## dark courses at the corners, a granite foot.

const WHITE := Color(0.80, 0.79, 0.76)
const DARK := Color(0.17, 0.095, 0.075)
const GRANITE := Color(0.16, 0.15, 0.15)
const FRAME := Color(0.62, 0.63, 0.63)
const HALF := 3.0 # of a balcony, metres along the wall
const DEEP := 1.5
const SIDES := 8


static func dress(town: Town, ring: PackedVector2Array, base: float) -> void:
	var kind: Dictionary = KitHouses.KINDS.tower22
	var storey: float = kind.storey
	var low: float = storey + kind.plinth
	const FLOORS := 22
	var tall: float = low + (FLOORS - 1) * storey + float(kind.crown)
	if Geometry2D.is_polygon_clockwise(ring):
		ring = ring.duplicate()
		ring.reverse()
	var middle := Vector2.ZERO
	for p in ring:
		middle += p / ring.size()
	var here := PackedVector2Array()
	for p in ring: # corners that hardly bend are none
		here.append(p - middle)
	for i in range(here.size() - 1, -1, -1):
		var before := here[i - 1]
		var after := here[(i + 1) % here.size()]
		if absf((here[i] - before).normalized().cross((after - here[i]).normalized())) < 0.12:
			here.remove_at(i)
	var heap := KitMarkHeap.new().flood(0.0, 0.05) # the city lights the snow and the snow lights the walls
	var dice := RandomNumberGenerator.new()
	dice.seed = 22
	heap.use(GRANITE).prism(ring_at(ring, middle), -0.6, 1.1, 0.07)
	heap.use(WHITE).prism(ring_at(ring, middle), low + storey - 0.75, low + storey - 0.05, 0.16, true)
	heap.prism(ring_at(ring, middle), tall - 0.1, tall + 0.55, 0.14, true)
	for i in here.size():
		var a := here[i]
		var b := here[(i + 1) % here.size()]
		var wide := a.distance_to(b)
		var along := (b - a) / wide
		var out := Vector2(along.y, -along.x)
		if wide < 9.0:
			continue
		var facing := Basis.looking_at(Vector3(-out.x, 0, -out.y))
		var y := 1.6
		while y < low + storey * 7.0: # the brown courses fade out higher up
			if absf(y - low - storey + 0.4) > 0.55:
				for u: float in [0.45, wide - 0.45]:
					var at := a + along * u + out * 0.015
					heap.use(DARK).box(Vector3(at.x, y, at.y), Vector3(0.9, 0.20, 0.05), facing)
			y += 0.96
		var centre := a.lerp(b, 0.5)
		var bow := PackedVector2Array()
		for k in SIDES + 1:
			var angle := PI * k / SIDES
			bow.append(centre - along * cos(angle) * HALF + out * sin(angle) * DEEP)
		bow.append(centre + along * HALF - out * 0.3)
		bow.append(centre - along * HALF - out * 0.3)
		if Geometry2D.is_polygon_clockwise(bow):
			bow.reverse()
		for row in range(1, FLOORS - 1):
			y = low + row * storey
			heap.use(WHITE).prism(bow, y - 0.28, y + 1.02, 0.0, true)
			var at_home := dice.randf() < 0.42
			for k in SIDES:
				var from := centre - along * cos(PI * k / SIDES) * (HALF - 0.05) + out * sin(PI * k / SIDES) * (DEEP - 0.05)
				var to := centre - along * cos(PI * (k + 1) / SIDES) * (HALF - 0.05) + out * sin(PI * (k + 1) / SIDES) * (DEEP - 0.05)
				var lit := at_home and (k < 4) == (dice.randf() < 0.75)
				heap.use(Color(1.0, 0.70, 0.40) if lit else Color(0.07, 0.08, 0.095), dice.randf_range(0.022, 0.05) if lit else 0.0)
				# Seen from outside, the wall runs from right to left.
				heap.quad(Vector3(to.x, y + 1.0, to.y), Vector3(to.x, y + 2.64, to.y), Vector3(from.x, y + 2.64, from.y), Vector3(from.x, y + 1.0, from.y))
				if k > 0:
					heap.use(FRAME).box(Vector3(from.x, y + 1.82, from.y), Vector3(0.07, 1.64, 0.07), facing)
			heap.use(WHITE).prism(bow, y + storey - 0.34, y + storey - 0.27, 0.0, true)
		heap.use(WHITE).prism(bow, low + (FLOORS - 1) * storey - 0.3, low + (FLOORS - 1) * storey, 0.1, true)
	var node := MeshInstance3D.new()
	node.mesh = heap.mesh()
	node.material_override = town.shader("kit_mark_solid", {"noise": town.noise, "gloss": 0.55, "streaks": 0.22, "flood_tall": 300.0, "flood_tint": Vector3(1.0, 0.80, 0.62)})
	node.position = Vector3(middle.x, base, middle.y)
	town.home(node.position).add_child(node)


static func ring_at(ring: PackedVector2Array, middle: Vector2) -> PackedVector2Array:
	var moved := PackedVector2Array()
	for p in ring:
		moved.append(p - middle)
	return moved
