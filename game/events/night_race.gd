class_name NightRace
extends TownEvent
## Laps of a closed route against the computer's drivers, with ordinary traffic about.

const APART := 9.0 # metres from car to car where they stand one behind another

static var _lines := {} # working one out takes a moment, so they are kept

var laps := 1
var lead: Track # out of the yard, if it starts in one
var mine: Progress
var theirs := [] # [Rival, Progress, finish time]
var my_lap := 0.0
var best_lap := INF
var finished_at := INF


## The line the computer's drivers take round a route.
static func line_for(plan: TownPlan, way: Track, from: Dictionary) -> Rival.Line:
	var key := hash([plan.map.id, from.stops, from.get("start", 0.0), from.get("shut", [])])
	if not _lines.has(key):
		_lines[key] = Rival.plan_line(plan, way)
	return _lines[key]


## The same for the way out of a yard, or null.
static func lead_line_for(plan: TownPlan, way: Track, from: Dictionary) -> Rival.Line:
	if not way:
		return null
	var key := hash([plan.map.id, from.out, from.get("shut", [])])
	if not _lines.has(key):
		_lines[key] = Rival.plan_line(plan, way)
	return _lines[key]


func prepare() -> void:
	route = route_of(game.plan, data)
	lead = lead_of(game.plan, data, route)
	laps = int(data.get("laps", 1))
	var line := line_for(game.plan, route, data)
	var out := lead_line_for(game.plan, lead, data)
	var file: bool = lead != null or data.get("grid", "") == "file" # one behind another, where the road is narrow
	var locals: Array = data.get("rivals", [])
	gate(0.0, "СТАРТ · ФИНИШ", Color(1.0, 0.35, 0.08))
	for i in locals.size() + 1:
		var on := lead if lead else route
		var u := route.length - 9.0 - (APART if file else 5.0) * i # staggered, you at the back
		if lead:
			u = APART * (locals.size() - i) + 0.5
		var at := on.beside(u, 0.0 if file else -2.4 if i % 2 == 0 else 2.4)
		if i == locals.size():
			game.player.place(at, on.heading(u), 0.0, on.level(u))
			break
		var who: Dictionary = locals[locals.size() - 1 - i]
		var car := FreeCar.new(game.plan)
		car.becomes(game.player.model.numbers) # a race among equals
		car.place(at, on.heading(u), 0.0, on.level(u))
		var driver := Rival.new(car, line, who.skill, out)
		driver.laps = -1
		driver.name = who.name
		game.add_rival(car, driver, who.car, paint_of(who))
		theirs.append([driver, Progress.new(route, at, true, -1.0, lead), INF])
	mine = Progress.new(route, game.player.at(), true, -1.0, lead)
	game.traffic.awake = mini(int(data.get("traffic", 5)), game.traffic.cars.size())
	for i in game.traffic.awake: # nobody parked on the grid
		game.traffic._start_afresh(game.traffic.cars[i], game.player.at(), 160.0)
	game.hud.say(data.name, "%s · %d rivals" % ["%d laps of %.1f km" % [laps, route.length / 1000.0] if laps > 1 else "%.1f km" % (route.length / 1000.0), locals.size()], COUNTDOWN - 1.0)


func on_map() -> Track:
	if not lead:
		return route
	var joins := route.locate(lead.at(lead.length)).x
	return Track.even(lead.points + route.cut(joins, joins + route.length - 2.0).points)


func place_now() -> int:
	var ahead := 1
	for rival: Array in theirs:
		ahead += int(rival[2] < INF if finished_at == INF else rival[2] < finished_at) if rival[2] < INF or finished_at < INF else int(rival[1].distance() > mine.distance())
	return ahead


func update(delta: float) -> void:
	if over:
		return
	var lap_before := mine.laps
	mine.follow(game.player.at())
	for rival: Array in theirs:
		rival[1].follow(rival[0].car.at())
		if rival[1].laps >= laps and rival[2] == INF:
			rival[2] = clock
			rival[0].done = true
		# Those far ahead ease off and those far behind push, so it stays a race.
		rival[0].pace = clampf(1.0 + (mine.distance() - rival[1].distance() - 10.0) * 0.0007, 0.86, 1.06)
	if clock > 0.0:
		my_lap += delta
	if mine.laps > lap_before and mine.laps > 0:
		best_lap = minf(best_lap, my_lap)
		if mine.laps < laps:
			game.hud.say("Lap %d" % (mine.laps + 1), Look.time(my_lap), 2.5)
		my_lap = 0.0
	game.hud.rows = [["PLACE", "%d / %d" % [place_now(), theirs.size() + 1]], ["LAP", "%d / %d" % [clampi(mine.laps + 1, 1, laps), laps]], ["TIME", Look.time(maxf(clock, 0.0))]]
	if mine.off:
		game.hud.say("", "Off the course. Get back to it, or press R", 0.6)
	if not mine.lead:
		call_bend(mine)
	if mine.laps >= laps:
		finished_at = clock
		_results()


func _results() -> void:
	var place := place_now()
	var table := [[clock, "You", true]]
	for rival: Array in theirs:
		# Whoever is still driving gets the time they are heading for at the pace they had.
		var time: float = rival[2] if rival[2] < INF else clock + maxf(laps * route.length - rival[1].distance(), 4.0) / maxf(rival[1].distance() / clock, 10.0)
		table.append([time, rival[0].name, false])
		rival[0].done = true
	table.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var rows := []
	for i in table.size():
		rows.append([i + 1, table[i][1], Look.time(table[i][0]), table[i][2]])
	var new_best: bool = game.records.beat(record_name(), clock, true)
	finish(title_for(place, table.size()), "Best lap %s%s" % [Look.time(best_lap), " · your best race so far" if new_best else ""], rows)


func rescue() -> void:
	var on := mine.lead if mine.lead else route
	var u: float = game.sim.room_on(on, mine.lead_u if mine.lead else mine.u, game.player)
	game.player.place(on.at(u), on.heading(u), 0.0, on.level(u))
	game.player.held = clock < 0.0
