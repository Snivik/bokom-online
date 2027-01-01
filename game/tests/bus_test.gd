extends Check
## City buses. Arguments: `stops` for where they stop on every map.


func _init() -> void:
	var wanted := OS.get_cmdline_user_args()
	if wanted.is_empty() or "stops" in wanted:
		_stops()
	done()


func _stops() -> void:
	for id: String in GameMap.ids():
		var plan := TownPlan.of(id)
		var stops := BusStops.of(plan)
		var written: int = (plan.map.data.get("stops", []) + plan.map.data.get("bus_stops", [])).size()
		print("%s: %d stops of %d written down, %.1f km of bus lane from %d lines; left out %s" % [id, stops.all.size(), written, stops.metres() / 1000.0, plan.map.data.get("bus_lanes", []).size(), stops.left_out])
		for one in stops.all:
			var lane: Track = plan.edges[one.lane.x].lanes[one.lane.y][one.lane.z]
			var spot := lane.locate(one.at)
			if spot.y < 0.3 or one.u < 10.0 or one.u > lane.length - 8.0:
				check(false, "%s: the stop at %s is at the wrong place" % [id, one.at])
