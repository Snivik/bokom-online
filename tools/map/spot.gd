extends SceneTree
## A place from above, to find out why something stands or drives where it does: roads grey, those that
## run below blue, lanes green and yellow, the route of a gathering red.
##   godot --headless --path game -s "$PWD/tools/map/spot.gd" -- cats <x> <z> <metres to each side> out.png [gathering]

const DOTS := 900


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 5:
		print("spot.gd -- map x z metres out.png [gathering]")
		quit(1)
		return
	var plan := TownPlan.of(args[0])
	var middle := Vector2(args[1].to_float(), args[2].to_float())
	var half := args[3].to_float()
	var picture := Image.create(DOTS, DOTS, false, Image.FORMAT_RGB8)
	for y in DOTS:
		for x in DOTS:
			var p := middle + (Vector2(x, y) / DOTS * 2.0 - Vector2.ONE) * half
			var edge := plan.edge(p)
			var colour := Color(0.12, 0.14, 0.2) if edge > 0.4 else (Color(0.7, 0.7, 0.75) if edge > 0.0 else Color(0.42, 0.42, 0.45))
			for below in plan.lower:
				if below.edge(p) < 0.0:
					colour = colour.lerp(Color(0.2, 0.4, 0.9), 0.4)
			picture.set_pixel(x, y, colour)
	var dot := func(p: Vector2, colour: Color, size: int) -> void:
		var q := Vector2i(((p - middle) / half + Vector2.ONE) * 0.5 * DOTS)
		picture.fill_rect(Rect2i(q - Vector2i.ONE * size, Vector2i.ONE * (size * 2 + 1)).intersection(Rect2i(0, 0, DOTS, DOTS)), colour)
	var draw := func(way: Track, colour: Color, size: int) -> void:
		var u := 0.0
		while u < way.length:
			if way.at(u).distance_to(middle) < half * 1.5:
				dot.call(way.at(u), colour, size)
			u += half / DOTS
	for edge in plan.edges:
		for way in 2:
			for lane: Track in edge.lanes[way]:
				draw.call(lane, Color(0.8, 0.6, 0.1) if way else Color(0.2, 0.8, 0.3), 0)
	if args.size() > 5:
		var way := TownEvent.route_of(plan, plan.map.meet(args[5]))
		draw.call(way, Color(1, 0.1, 0.1), 1)
		var here := way.locate(middle)
		print("the route passes %.1f m away, %.0f m from its start" % [absf(here.y), here.x])
	dot.call(middle, Color(1, 0, 1), 4)
	picture.save_png(args[4])
	print("to the edge of the road %.2f m (below 0: on it), height %.2f" % [plan.edge(middle), plan.height(middle)])
	for road in plan.roads:
		var s := road.track.locate(middle)
		if absf(s.y) < road.half + 6.0:
			print("  %s, %s, %.1f m wide, %.0f of %.0f m along it%s" % [road.name if road.name else "-", road.kind.name, road.half * 2.0, s.x, road.track.length, ", part of it below" if road.low.y > 0.0 else ""])
	quit()
