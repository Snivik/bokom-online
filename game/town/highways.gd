class_name Highways
extends RefCounted
## The big roads that lead out of a map. Whoever follows one rises above the car until all maps are seen (WorldMap), and comes
## back on the same road, or on another map by the road that leads from here. `exits` in map.json, see docs/map-format.md.

const DEEP := 60.0 # metres behind the line in which one still counts as leaving
const SLOW := 2.0 # m/s: who creeps or is pushed over the line stays
const BACK := 36.0 # metres inside the line where one comes in again
const AHEAD := [120.0, 105.0, 135.0, 90.0, 150.0, 75.0, 60.0] # metres before the line where the board may stand


class Way:
	var at := Vector2.ZERO
	var out := Vector2.UP
	var half := 5.0
	var to := "" # the map it leads to; empty: into the night
	var board: Array = []


var all: Array[Way] = []
var plan: TownPlan


func _init(on: TownPlan) -> void:
	plan = on
	for row: Dictionary in plan.map.data.get("exits", []):
		var way := Way.new()
		way.at = GameMap.spot(row.at)
		way.out = GameMap.spot(row.facing).normalized()
		way.half = plan.kind_at(way.at).half
		way.to = str(row.get("to", ""))
		way.board = row.get("board", [])
		all.append(way)


## The road on which somebody leaves the map right now, or null.
func left_by(at: Vector2, velocity: Vector2) -> Way:
	for way in all:
		var off := at - way.at
		var past := off.dot(way.out)
		if past > 0.0 and past < DEEP and absf(off.dot(way.out.orthogonal())) < way.half + 2.0 + past * 0.3 and velocity.dot(way.out) > SLOW:
			return way
	return null


## The road that comes from another map, or null.
func way_from(map: String) -> Way:
	for way in all:
		if way.to == map and map:
			return way
	return null


## Where one comes in by it, and which way one looks: on the lane that leads inwards, `more` metres farther in.
func inwards(way: Way, more := 0.0) -> Array[Vector2]:
	var lane := _lane(way, -1.0)
	var spot := _along(lane, BACK + more) if lane else []
	if spot.is_empty():
		return [way.at, -way.out]
	return [spot[0].at(spot[1]), spot[0].heading(spot[1])]


## The lane on the line that leads out (1) or in (-1). The other half of a wide road may lie far to the left.
func _lane(way: Way, going: float) -> Array:
	for aside: float in ([0.0] if going > 0.0 else [0.0, 12.0, 24.0, 36.0]):
		var lane := plan.lane_at(way.at - Track.right_of(way.out) * aside, way.out * going)
		if lane and absf(lane[4]) < 14.0 and (plan.edges[lane[0]].lanes[lane[1]][lane[2]] as Track).heading(lane[3]).dot(way.out * going) > 0.8:
			return lane
	return []


## The boards at the roadside that say where it goes.
func put_boards(town: Town, props: KitProps) -> void:
	for way in all:
		var lane := _lane(way, 1.0)
		if way.board.is_empty() or lane.is_empty():
			continue
		var place := _place(town, lane, props, way.board)
		if place == Transform3D.IDENTITY:
			town.taken.left_out.append("the board of the highway at %s" % way.at)
		else:
			props.put("direction_board", place, _look(way.board))


static func _look(lines: Array) -> Dictionary:
	return {"lines": lines, "colour": "blue", "wide": 3.8}


func _place(town: Town, lane: Array, props: KitProps, lines: Array) -> Transform3D:
	for before: float in AHEAD:
		var spot := _along(lane, -before)
		if spot.is_empty():
			continue
		var track: Track = spot[0]
		var out := track.heading(spot[1])
		for off: float in [2.6, 3.2, 4.0, 5.0]:
			var d := 0.0
			while d < 30.0 and plan.edge(track.beside(spot[1], d)) < off:
				d += 0.2
			var at := track.beside(spot[1], d)
			var place := Transform3D(Basis.looking_at(Vector3(out.x, 0, out.y)), Vector3(at.x, plan.height(at) + 0.1, at.y))
			var fits := d < 30.0
			for part: Array in props.outlines("direction_board", _look(lines)):
				var ring := Taken.patch(place, part[0])
				fits = fits and town.taken.in_the_way("post", ring, part[1], part[2]) == null and Taken.on_road(plan, ring) <= -0.12
			if fits:
				return place
	return Transform3D.IDENTITY


## So many metres farther along a lane, or back if below 0, straight on over the junctions: [track, metres along it], or empty.
func _along(lane: Array, metres: float) -> Array:
	var e: int = lane[0]
	var way: int = lane[1]
	var track: Track = plan.edges[e].lanes[way][lane[2]]
	var u := float(lane[3]) + metres
	for more in 6:
		if u >= 0.0 and u <= track.length:
			return [track, u]
		var back := u < 0.0
		var junction: int = plan.edges[e].a if (way == 0) == back else plan.edges[e].b
		if junction < 0:
			return []
		var tip := 0.0 if back else track.length
		var best := 0.7
		var next: Track = null
		for arm: Array in plan.junctions[junction].arms:
			var going := 1 - int(arm[1]) if back else int(arm[1]) # towards the junction or away from it
			for one: Track in plan.edges[arm[0]].lanes[going]:
				var straight := one.heading(one.length if back else 0.0).dot(track.heading(tip))
				if straight > best:
					best = straight
					next = one
					e = arm[0]
					way = going
		if not next:
			return []
		var gap := next.at(next.length if back else 0.0).distance_to(track.at(tip))
		u = u + gap + next.length if back else maxf(u - track.length - gap, 0.0)
		track = next
	return []
