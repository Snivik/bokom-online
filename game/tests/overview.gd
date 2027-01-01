extends SceneTree
## Draws the small picture of each map that the world map shows, see WorldMap: its roads and where its lamps burn.
## Run it after a change of roads or lamps; world_test says when one is out of date.
##   godot --headless --path game -s res://tests/overview.gd [-- cats]

const FINE := 2.5 # metres that a line may be off


func _init() -> void:
	var wanted := OS.get_cmdline_user_args()
	for id in GameMap.ids():
		if wanted.is_empty() or id in wanted:
			var at := GameMap.open(id).folder + "/overview.json"
			var made := await of(id)
			var file := FileAccess.open(at, FileAccess.WRITE)
			file.store_string(written(made))
			file.close()
			print("%s: %d roads, %d lamps, %d KB" % [id, made.roads.size(), made.lamps.values().map(func(all: Array) -> int: return all.size() / 2).reduce(func(a: int, b: int) -> int: return a + b, 0), FileAccess.get_file_as_bytes(at).size() / 1024])
	quit()


## {roads: [[half width, x, z, x, z, ...]], lamps: {colour: [x, z, x, z, ...]}}, all in whole metres.
func of(id: String) -> Dictionary:
	var plan := TownPlan.new(GameMap.open(id))
	var town := Town.new(plan)
	root.add_child(town)
	await town.build()
	var lamps := lamps_of(town)
	town.queue_free()
	await process_frame
	return {"roads": roads_of(plan), "lamps": lamps}


static func lamps_of(town: Town) -> Dictionary:
	var lamps := {}
	for i in town.lamps.size():
		var colour := kind_of(town.lamp_colours[i])
		lamps.get_or_add(colour, []).append_array([roundi(town.lamps[i].x), roundi(town.lamps[i].z)])
	return lamps


static func roads_of(plan: TownPlan) -> Array:
	var roads := []
	for road in plan.roads:
		var line := [snappedf(road.half, 0.5)]
		for p in _thinned(road.track.points, FINE):
			line.append_array([roundi(p.x), roundi(p.y)])
		if line.size() > 4:
			roads.append(line)
	return roads


## Lamps are sodium or white, which is enough from up there.
static func kind_of(colour: Color) -> String:
	return "warm" if colour.r > colour.b * 1.15 else "cold"


static func written(made: Dictionary) -> String:
	return JSON.stringify(made, "", true).replace("],[", "],\n[").replace("\"roads\"", "\n\"roads\"").replace("\"cold\"", "\n\"cold\"").replace("\"warm\"", "\n\"warm\"") + "\n"


## The points of a line that one needs to draw it, after Douglas and Peucker.
static func _thinned(points: PackedVector2Array, fine: float) -> PackedVector2Array:
	var keep := PackedByteArray()
	keep.resize(points.size())
	keep[0] = 1
	keep[-1] = 1
	var open := [[0, points.size() - 1]]
	while open:
		var part: Array = open.pop_back()
		var worst := 0.0
		var at := -1
		for i in range(part[0] + 1, part[1]):
			var off := points[i].distance_to(Geometry2D.get_closest_point_to_segment(points[i], points[part[0]], points[part[1]]))
			if off > worst:
				worst = off
				at = i
		if worst > fine:
			keep[at] = 1
			open.append([part[0], at])
			open.append([at, part[1]])
	var found := PackedVector2Array()
	for i in points.size():
		if keep[i]:
			found.append(points[i])
	return found
