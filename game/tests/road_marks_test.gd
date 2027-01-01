extends Check
## What is painted on the roads: that it lies on them, has the sizes of ГОСТ Р 51256, stands
## where one has to stop, and that the shader's lists hold all of it.
##   godot --headless --path game -s res://tests/road_marks_test.gd

const KINDS := {RoadMarks.SOLID: "solid", RoadMarks.BROKEN: "broken", RoadMarks.BROKEN_LONG: "broken long", RoadMarks.APPROACH: "approach", RoadMarks.ZEBRA: "zebra"}


func _init() -> void:
	for id: String in ["estate", "cats"]:
		var plan := TownPlan.of(id)
		var from := Time.get_ticks_msec()
		var marks := RoadMarks.new(plan)
		var took := Time.get_ticks_msec() - from
		for sheet in marks.sheets.size():
			_look(id if sheet == 0 else "%s, under it %d" % [id, sheet], plan, marks, sheet)
		_crossings(id, plan, marks.sheets[0])
		check(took < 6000, "%s: worked out in %d ms" % [id, took]) # a second or so alone, but other tests run beside it
	done()


func _look(id: String, plan: TownPlan, marks: RoadMarks, sheet: int) -> void:
	var on := plan if sheet == 0 else plan.lower[sheet - 1]
	var things := marks.sheets[sheet]
	var count := {}
	var astray := 0
	var in_yards := 0
	var points := 0
	var odd := 0
	for i in range(0, things.size(), RoadMarks.NUMBERS):
		var kind := int(things[i + 6])
		count[kind] = count.get(kind, 0) + 1
		var a := Vector2(things[i], things[i + 1])
		var b := Vector2(things[i + 2], things[i + 3])
		for k in RoadMarks.NUMBERS:
			odd += int(not is_finite(things[i + k]))
		if kind > RoadMarks.ZEBRA:
			continue
		for share: float in [0.1, 0.5, 0.9]:
			var p := a.lerp(b, share)
			points += 1
			astray += int(on.edge(p) > 0.3)
			in_yards += int(on.kind_at(p).name in RoadMarks.PLAIN)
	check(odd == 0, "%s: every number is one" % id)
	check(count.get(RoadMarks.SOLID, 0) > 0 and count.get(RoadMarks.BROKEN, 0) + count.get(RoadMarks.BROKEN_LONG, 0) > 0, "%s: there are solid and broken lines, %s" % [id, KINDS.keys().map(func(k: int) -> String: return "%s %d" % [KINDS[k], count.get(k, 0)])])
	check(astray < points * 0.002, "%s: paint lies on the road, %d of %d spots do not" % [id, astray, points])
	check(in_yards < points * 0.01, "%s: none in yards and lanes, %d spots are" % [id, in_yards])

	# The lists: what the shader finds for a spot has to be all that lies there.
	var pictures := marks.pictures(sheet)
	var cells := pictures[0]
	var list := pictures[1]
	var corner := on.centre - Vector2(on.size) * 0.5
	var full := 0
	for y in cells.get_height():
		for x in cells.get_width():
			full += int(int(cells.get_pixel(x, y).r) % 32 >= RoadMarks.MOST)
	var missing := 0
	var asked := 0
	for i in range(0, things.size(), RoadMarks.NUMBERS):
		if i % 3 or int(things[i + 6]) == RoadMarks.TAR: # of these some may be left out
			continue
		var middle := Vector2(things[i], things[i + 1])
		if int(things[i + 6]) < RoadMarks.PATCH:
			middle = (middle + Vector2(things[i + 2], things[i + 3])) * 0.5
		var cell := Vector2i((middle - corner) / RoadMarks.CELL)
		if not Rect2i(Vector2i.ZERO, cells.get_size()).has_point(cell):
			continue
		# The same sums as in shaders/road.gdshaderinc
		var here := middle - corner - (Vector2(cell) + Vector2.ONE * 0.5) * RoadMarks.CELL
		var where := int(cells.get_pixelv(cell).r)
		var found := false
		for k in where % 32:
			var n := (where / 32 + k) * 2
			var place := list.get_pixel(n % RoadMarks.ROW, n / RoadMarks.ROW)
			var how := list.get_pixel(n % RoadMarks.ROW + 1, n / RoadMarks.ROW)
			var line := Vector2(place.r, place.g)
			var along := here.dot(line)
			found = found or int(how.b) == int(things[i + 6]) and absf(here.x * line.y - here.y * line.x - place.b) < 0.02 and along > how.r - 0.02 and along < how.g + 0.02
		asked += 1
		missing += int(not found)
	check(asked > 0 and missing == 0, "%s: the shader finds what lies at a spot, %d of %d missing" % [id, missing, asked])
	check(full < 20, "%s: hardly a list is full, %d are" % [id, full])


## Zebras: 4 m or more to walk on, across the whole road, and before them a line to stop at.
func _crossings(id: String, plan: TownPlan, things: PackedFloat32Array) -> void:
	var zebras := 0
	var narrow := 0
	var short := 0
	var stops := 0
	for i in range(0, things.size(), RoadMarks.NUMBERS):
		var a := Vector2(things[i], things[i + 1])
		var b := Vector2(things[i + 2], things[i + 3])
		if int(things[i + 6]) == RoadMarks.SOLID and is_equal_approx(things[i + 4], 0.2): # 1.12 is 0.4 m wide
			stops += 1
		if int(things[i + 6]) != RoadMarks.ZEBRA:
			continue
		zebras += 1
		narrow += int(things[i + 4] < 1.99)
		short += int(a.distance_to(b) < plan.kind_at((a + b) * 0.5).half * 2.0 - 3.0)
	check(zebras > 0 and narrow == 0, "%s: %d zebras, each at least 4 m wide" % [id, zebras])
	check(short <= zebras * 0.1, "%s: they reach across, %d do not" % [id, short])
	check(stops > 0, "%s: %d lines to stop at" % [id, stops])
