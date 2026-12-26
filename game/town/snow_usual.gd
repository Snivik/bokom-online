class_name SnowUsual
extends RefCounted
## What usual winter traffic makes of every road: the snow that lies there before anybody
## we know of has been. It follows from the map alone, so it is the same on every computer.
##
## Roads are cut into rows, one for each point of their track (about 2 m). All rows of one sort
## share one line of cells; only patches of ice have rows of their own. See Snow for the cells.

const CLEAN := 8 # bits of a row's sort: kept clean by ploughs
const ROOFED := 4 # under other roads, where no snow falls
const JOINED := 3 # these two: how much of a junction it is, 0 to 3
const KIND := 16 # and from here on the kind of road

var kinds: Array[RoadKind]
var first := PackedInt32Array() # for each road: the number of its first row
var rows := PackedInt32Array() # and how many it has
var wide := PackedFloat32Array() # and how many metres its cells cover from side to side
var sorts := PackedByteArray() # for each row; a map has at most 16 kinds of road
var patches := {} # row -> line, where there is ice
var _lines := {} # sort -> line


func _init(plan: TownPlan) -> void:
	kinds = plan.kinds
	var sum := 0
	for road in plan.roads:
		first.append(sum)
		rows.append(road.track.points.size() - int(road.track.closed))
		wide.append(2.0 * (road.half + Snow.SHOULDER))
		sum += rows[-1]
	sorts.resize(sum)
	var clean_names: Array = plan.map.data.get("snow", {}).get("clean", [])
	for r in plan.roads.size():
		var road := plan.roads[r]
		var plain := road.kind.index * KIND + (CLEAN if road.name in clean_names else 0)
		for i in rows[r]:
			var sort := plain
			if road.called or road.low.y > 0.0:
				var u := i * road.track.step
				if road.called and not sort & CLEAN and road.name_at(u) in clean_names:
					sort |= CLEAN
				if road.is_low(u) and plan.lower.any(func(under: TownPlan) -> bool: return under.sheltered(road.track.points[i])):
					sort |= ROOFED
			sorts[first[r] + i] = sort
	if clean_names:
		_clean_links(plan)
	_find_junctions(plan)
	_freeze(plan)


## Short pieces without a name between two clean roads are cleaned along with them.
func _clean_links(plan: TownPlan) -> void:
	var clean_at := {}
	for r in plan.roads.size():
		for end in 2:
			if plan.roads[r].name and sorts[first[r] + (0 if end == 0 else rows[r] - 1)] & CLEAN:
				for stop: Array in plan.roads[r].stops:
					clean_at[stop[1]] = true
	for r in plan.roads.size():
		var road := plan.roads[r]
		if road.name == "" and not road.called and road.stops.size() == 2 and road.kind.traffic and road.stops.all(func(stop: Array) -> bool: return clean_at.has(stop[1])):
			for i in rows[r]:
				sorts[first[r] + i] |= CLEAN


## Where three or more roads meet, wheels cross from all sides, and what they press turns to ice.
func _find_junctions(plan: TownPlan) -> void:
	for junction in plan.junctions:
		if junction.arms.size() < 3:
			continue
		for arm: Array in junction.arms:
			var edge := plan.edges[arm[0]]
			var r := plan.roads.find(edge.road)
			var track := edge.road.track
			var from := edge.from if arm[1] == 0 else edge.to
			var going := track.heading(from)
			var reach := 0.0 # half the widest road that crosses this one here
			for other: Array in junction.arms:
				var theirs := plan.edges[other[0]]
				var way := theirs.road.track.heading(theirs.from if other[1] == 0 else theirs.to)
				if theirs.road != edge.road and absf(way.cross(going)) > 0.35:
					reach = maxf(reach, theirs.road.half)
			if reach == 0.0:
				continue
			var out := 1.0 if arm[1] == 0 else -1.0
			var gone := 0.0
			while gone < reach + 9.0 and gone <= edge.length():
				var level := 3 - int(smoothstep(reach + 1.0, reach + 9.0, gone) * 3.0)
				var row := first[r] + posmod(roundi((from + gone * out) / track.step), rows[r])
				if not sorts[row] & ROOFED:
					sorts[row] = maxi(sorts[row] & JOINED, level) | (sorts[row] & ~JOINED)
				gone += track.step


## Patches of ice here and there: few enough to be a surprise, and none right at a junction.
func _freeze(plan: TownPlan) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 1905
	for r in plan.roads.size():
		var road := plan.roads[r]
		if road.paving:
			continue
		var u := dice.randf_range(20.0, 190.0)
		while u < road.track.length - 24.0:
			var middle := first[r] + int(u / road.track.step)
			var clean := sorts[middle] & CLEAN != 0
			var lane: float = road.kind.lanes[dice.randi() % road.kind.lanes.size()] * (1.0 if road.kind.one_way or dice.randf() < 0.5 else -1.0)
			var long := dice.randf_range(4.0, 8.0) # half sizes
			var across := dice.randf_range(1.0, 1.7)
			var d := lane + dice.randf_range(-0.9, 0.9)
			var deep := dice.randf_range(0.8, 1.0)
			if not sorts[middle] & (JOINED | ROOFED):
				var reach := ceili(long / road.track.step)
				for i in range(-reach, reach + 1):
					var row := middle + i
					if row >= first[r] and row < first[r] + rows[r] and not sorts[row] & (JOINED | ROOFED):
						var share := 1.0 - pow(i * road.track.step / long, 2.0)
						if share > 0.0:
							patches[row] = _frozen(line_of(sorts[row]), wide[r], d + 0.35 * sin(row * 1.7), across * sqrt(share), deep * minf(share * 3.0, 1.0))
			u += dice.randf_range(130.0, 330.0) * (2.4 if clean else 1.0)


static func _frozen(line: PackedByteArray, across: float, d: float, half: float, deep: float) -> PackedByteArray:
	line = line.duplicate()
	for c in Snow.ACROSS:
		var x := (c + 0.5) / Snow.ACROSS * across - across * 0.5
		var share := deep * smoothstep(1.0, 0.55, absf(x - d) / half)
		if share > 0.0:
			line[c * 4] = int(line[c * 4] * (1.0 - share))
			line[c * 4 + 2] = maxi(line[c * 4 + 2], int(share * 255.0))
	return line


## What usually lies on a row. Never write into it: many rows share one.
func line(row: int) -> PackedByteArray:
	return patches[row] if patches.has(row) else line_of(sorts[row])


## What a row comes to while no plough passes. For most that is the same.
func target(row: int) -> PackedByteArray:
	return patches[row] if patches.has(row) else line_of(sorts[row] & ~CLEAN)


func line_of(sort: int) -> PackedByteArray:
	if not _lines.has(sort):
		_lines[sort] = _lay(sort)
	return _lines[sort]


func _lay(sort: int) -> PackedByteArray:
	var kind := kinds[sort / KIND]
	var across := 2.0 * (kind.half + Snow.SHOULDER)
	var joined := (sort & JOINED) / 3.0
	var made := PackedByteArray()
	for c in Snow.ACROSS:
		var d := (c + 0.5) / Snow.ACROSS * across - across * 0.5
		var tracks := 0.0
		var lane := 0.0 # 1 in the middle of one, 0 between two
		for one: float in kind.lanes:
			for side: float in ([1.0] if kind.one_way else [1.0, -1.0]):
				var off := absf(d - one * side)
				tracks = maxf(tracks, exp(-pow((off - Snow.TRACK) / 0.31, 2.0)))
				lane = maxf(lane, smoothstep(1.55, 0.7, off))
		var kerb := smoothstep(kind.half - 1.1, kind.half + 0.2, absf(d))
		var busy := 1.0 if kind.traffic else 0.65
		var snow := Vector3.ZERO # loose, packed, ice
		if sort & ROOFED:
			snow = Vector3(0.0, 0.10 * kerb, 0.0)
		elif sort & CLEAN:
			snow = Vector3(0.05 * (1.0 - lane), 0.03 * (1.0 - tracks), 0.0).lerp(Vector3(0.55, 0.25, 0.0), kerb)
			snow = snow.lerp(Vector3(0.02, 0.12, 0.08), joined * (1.0 - kerb))
		else:
			snow = Vector3(lerpf(0.56, 0.30, lane), lerpf(0.36, 0.55, lane), 0.0).lerp(Vector3(0.05, 0.72, 0.08), tracks * busy)
			snow = snow.lerp(Vector3(0.82, 0.22, 0.0), kerb)
			snow = snow.lerp(Vector3(0.07, 0.60, 0.36), joined * (1.0 - kerb))
		for part in 3:
			made.append(roundi(snow[part] * 255.0))
		made.append(255)
	return made
