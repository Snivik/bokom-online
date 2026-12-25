extends "res://tests/check.gd"
## What stands along the streets of a map, as somebody would tell who drives along them. Every number is one
## that dress.json understands: metres from the start of the way and, in brackets, from the edge of the road.
##   godot --headless --path game -s "$PWD/tools/map/street.gd" -- cats [part of a street's name] [houses|things]

const FAR := 45.0 # metres from the road


func _init() -> void:
	var words := OS.get_cmdline_user_args()
	if words.is_empty():
		print("street.gd -- map [part of a street's name] [houses|things]")
		quit(1)
		return
	var game := await open_game(words[0])
	var plan: TownPlan = game.plan
	var only := words[-1] if words[-1] in ["houses", "things"] else ""
	var name := words[1] if words.size() > 1 and words[1] != only else ""
	for street: Dictionary in plan.map.data.get("dress", []):
		if name and not name.to_lower() in str(street.name).to_lower():
			continue
		var way := Dresser.way_of(plan, street)
		print("\n%s, %.0f m, %s" % [street.name, way.length, plan.kind_at(way.at(way.length * 0.5)).name])
		if only != "things":
			_houses(plan, way, street)
		if only != "houses":
			_things(plan, way, game.town.taken)
	await close_game(game)
	quit()


func _houses(plan: TownPlan, way: Track, street: Dictionary) -> void:
	var rows := []
	for i in plan.map.data.get("buildings", []).size():
		var house: Dictionary = plan.map.data.buildings[i]
		var ring := GameMap.line(house.at)
		var spots := []
		for k in ring.size():
			var next := ring[(k + 1) % ring.size()]
			for part in maxi(1, int(ring[k].distance_to(next) / 2.0)):
				var p := ring[k].move_toward(next, part * 2.0)
				var seen := way.locate(p)
				# Beside the way, not before its start or behind its end.
				if absf(way.at(seen.x).distance_to(p) - absf(seen.y)) < 0.5:
					spots.append([absf(seen.y), seen.x, seen.y, p])
		if spots.is_empty():
			continue
		var near: Array = spots.reduce(func(a: Array, b: Array) -> Array: return a if a[0] <= b[0] else b)
		var off := near[0] as float - plan.kind_at(way.at(near[1])).half
		if off > FAR:
			continue
		var front := spots.filter(func(spot: Array) -> bool: return spot[0] < near[0] + 8.0).map(func(spot: Array) -> float: return spot[1])
		rows.append(["R" if near[2] > 0.0 else "L", front.min(), front.max(), off, house, i])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1] if a[0] == b[0] else a[0] < b[0])
	var told: Array = street.rows.filter(func(row: Dictionary) -> bool: return row.has("house") or row.has("mark_on"))
	for row: Array in rows:
		var mine := told.filter(func(one: Dictionary) -> bool: return one.get("side", "R") == row[0] and one.at > row[1] - 3.0 and one.at < row[2] + 3.0 and absf(one.off - row[3]) < 9.0)
		print("  %s %4.0f to %4.0f  house, off %.1f, %d storeys, %s in the data%s" % [row[0], row[1], row[2], row[3], row[4].floors, row[4].style, "".join(mine.map(func(one: Dictionary) -> String: return "; told at %s: %s" % [one.at, one.get("house", one.get("mark_on"))]))])


func _things(plan: TownPlan, way: Track, taken: Taken) -> void:
	var by := {}
	var seen := {}
	for one in taken.things:
		if one.what in ["crown", "roof", "house", "rail", "deck", "porch"] or one.what != "wall" and seen.has(one.whole):
			continue
		seen[one.whole] = true
		var at := one.middle()
		var spot := way.locate(at)
		if absf(spot.y) < FAR and absf(way.at(spot.x).distance_to(at) - absf(spot.y)) < 1.0 and spot.x > 0.5 and spot.x < way.length - 0.5:
			by.get_or_add("%s %s" % ["R" if spot.y > 0.0 else "L", one.name], []).append(Vector2(spot.x, plan.edge(at)))
	var names := by.keys()
	names.sort()
	for name: String in names:
		var spots: Array = by[name]
		spots.sort()
		var runs := [] # pieces of one fence are told as from-to
		for spot: Vector2 in spots:
			if runs and spot.x - runs[-1][1].x < 3.2 and absf(spot.y - runs[-1][1].y) < 0.6:
				runs[-1][1] = spot
			else:
				runs.append([spot, spot])
		print("  %s: %s" % [name, " ".join(runs.map(func(run: Array) -> String: return ("%.0f" % run[0].x if run[1].x - run[0].x < 1.0 else "%.0f-%.0f" % [run[0].x, run[1].x]) + "(%.1f)" % run[0].y))])
