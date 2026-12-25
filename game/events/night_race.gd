class_name NightRace
extends TownEvent
## Laps of the estate against the computer's drivers, with ordinary traffic about.

const STOPS := [Vector2(0, -10), Vector2(400, 25), Vector2(410, -260), Vector2(-20, -260), Vector2(-420, -280), Vector2(-400, -15)]
const LAPS := 2
const LINE := 150.0 # the start line, metres after the first stop
## Name, car, paint (black: as it came), how fast (1 is as fast as the car goes).
const LOCALS := [["Михалыч", "uaz469", Color.BLACK, 0.74], ["Лёха", "2101", Color(0.62, 0.36, 0.045), 0.79], ["Толян", "2105", Color(0.34, 0.022, 0.012), 0.84],
	["Витёк", "2105", Color(0.018, 0.032, 0.095), 0.88], ["Серёга", "2108", Color.BLACK, 0.93]]

static var _line: Rival.Line # working it out takes a moment, so it is kept

var mine: Progress
var theirs := [] # [Rival, Progress, finish time]
var my_lap := 0.0
var best_lap := INF
var finished_at := INF


static func make_route(plan: TownPlan) -> Track:
	return plan.route(STOPS, true).starting_at(LINE)


func prepare() -> void:
	route = make_route(game.plan)
	if not _line:
		_line = Rival.plan_line(game.plan, route)
	gate(0.0, "СТАРТ · ФИНИШ", Color(1.0, 0.35, 0.08))
	for i in LOCALS.size() + 1:
		var u := route.length - 9.0 - 5.0 * i # staggered, you at the back
		var at := route.beside(u, -2.4 if i % 2 == 0 else 2.4)
		if i == LOCALS.size():
			game.player.place(at, route.heading(u))
			break
		var who: Array = LOCALS[LOCALS.size() - 1 - i]
		var car := FreeCar.new(game.plan)
		car.place(at, route.heading(u))
		var driver := Rival.new(car, _line, who[3])
		driver.laps = -1
		driver.name = who[0]
		game.add_rival(car, driver, who[1], who[2])
		theirs.append([driver, Progress.new(route, at, true), INF])
	mine = Progress.new(route, game.player.at(), true)
	game.traffic.awake = 5
	for i in 5: # nobody parked on the grid
		game.traffic._start_afresh(game.traffic.cars[i], game.player.at(), 160.0)
	game.hud.say("Night race", "%d laps · %.1f km each · five locals" % [LAPS, route.length / 1000.0], COUNTDOWN - 1.0)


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
		if rival[1].laps >= LAPS and rival[2] == INF:
			rival[2] = clock
			rival[0].done = true
		# Those far ahead ease off and those far behind push, so it stays a race.
		rival[0].pace = clampf(1.0 + (mine.distance() - rival[1].distance() - 10.0) * 0.0007, 0.86, 1.06)
	if clock > 0.0:
		my_lap += delta
	if mine.laps > lap_before and mine.laps > 0:
		best_lap = minf(best_lap, my_lap)
		if mine.laps < LAPS:
			game.hud.say("Lap %d" % (mine.laps + 1), Look.time(my_lap), 2.5)
		my_lap = 0.0
	game.hud.rows = [["PLACE", "%d / %d" % [place_now(), theirs.size() + 1]], ["LAP", "%d / %d" % [clampi(mine.laps + 1, 1, LAPS), LAPS]], ["TIME", Look.time(maxf(clock, 0.0))]]
	if mine.off:
		game.hud.say("", "Off the course. Get back to it, or press R", 0.6)
	call_bend(mine)
	if mine.laps >= LAPS:
		finished_at = clock
		_results()


func _results() -> void:
	var place := place_now()
	var table := [[clock, "You", true]]
	for rival: Array in theirs:
		# Whoever is still driving gets the time they are heading for.
		var time: float = rival[2] if rival[2] < INF else clock + maxf(LAPS * route.length - rival[1].distance(), 4.0) / 17.0
		table.append([time, rival[0].name, false])
		rival[0].done = true
	table.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var rows := []
	for i in table.size():
		rows.append([i + 1, table[i][1], Look.time(table[i][0]), table[i][2]])
	var new_best: bool = game.records.beat("race", clock, true)
	finish(["Победа!", "Second", "Third", "Fourth", "Fifth", "Last"][place - 1], "Best lap %s%s" % [Look.time(best_lap), " · your best race so far" if new_best else ""], rows)


func rescue() -> void:
	var u := mine.u
	game.player.place(route.at(u), route.heading(u))
	game.player.held = clock < 0.0
