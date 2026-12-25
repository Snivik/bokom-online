class_name RallyStage
extends TownEvent
## One car against the clock: forest road, garage rows, dacha lanes. The bends
## are called out as a co-driver would.

const STOPS := [Vector2(480, -760), Vector2(760, -450), Vector2(860, -60), Vector2(800, 330), Vector2(480, 740), Vector2(400, 500), Vector2(418, 362), Vector2(157, 365), Vector2(160, 470),
	Vector2(0, 480), Vector2(-420, 480), Vector2(-450, 640), Vector2(-540, 620), Vector2(-575, 545), Vector2(-560, 360), Vector2(-690, 400), Vector2(-775, 470)]
const SHUT := ["Северная улица", "Южная улица"] # or the way through town would be shorter
const START := 24.0
const END := 26.0 # the finish stands this far before the end of the route
## What the computer needs flat out, in seconds; tests/events_test.gd checks it.
const PAR := 248.0
const LOCALS := [["Серёга", 1.10], ["Витёк", 1.18], ["Толян", 1.28], ["Лёха", 1.40], ["Михалыч", 1.60]]
const SPLITS := [0.25, 0.5, 0.75]

var mine: Progress
var passed := 0
var _lamps := {} # headlight -> [energy, range, angle] as they were


static func make_route(plan: TownPlan) -> Track:
	return plan.route(STOPS, false, SHUT)


func prepare() -> void:
	route = make_route(game.plan)
	gate(START + 6.0, "СТАРТ", Color(0.15, 0.8, 0.25))
	gate(route.length - END, "ФИНИШ", Color(1.0, 0.35, 0.08))
	game.player.place(route.at(START), route.heading(START))
	mine = Progress.new(route, game.player.at())
	game.traffic.awake = 0 # the stage is closed
	# A row of extra lamps on the bumper: the forest is dark and the bends come fast.
	for beam: SpotLight3D in game.headlights:
		_lamps[beam] = [beam.light_energy, beam.spot_range, beam.rotation]
		beam.light_energy *= 3.2
		beam.spot_range *= 1.7
		beam.rotation.x += deg_to_rad(2.2)
	game.hud.say("Rally stage", "%.1f km · forest, garages, dachas · Серёга: %s" % [route.length / 1000.0, Look.time(PAR * LOCALS[0][1])], COUNTDOWN - 1.0)


## How the time so far compares with Серёга's, who is quicker in some places than in others.
func gap() -> float:
	return clock - PAR * LOCALS[0][1] * (mine.u - START) / (route.length - END - START)


func update(_delta: float) -> void:
	if over:
		return
	mine.follow(game.player.at())
	var share := (mine.u - START) / (route.length - END - START)
	game.hud.rows = [["TIME", Look.time(maxf(clock, 0.0))], ["TO GO", "%.1f km" % (maxf(route.length - END - mine.u, 0.0) / 1000.0)]]
	if passed < SPLITS.size() and share >= SPLITS[passed]:
		passed += 1
		var behind := gap()
		game.hud.say("%s%.1f" % ["+" if behind > 0.0 else "−", absf(behind)], "behind Серёга" if behind > 0.0 else "ahead of Серёга", 3.0)
		_beep(700.0, 0.2)
	if mine.off:
		game.hud.say("", "Off the stage. Get back to it, or press R (5 seconds)", 0.6)
	call_bend(mine)
	if share >= 1.0:
		_results()


func _results() -> void:
	var table := [[clock, "You", true]]
	for who: Array in LOCALS:
		table.append([PAR * who[1], who[0], false])
	table.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var rows := []
	var place := 1
	for i in table.size():
		rows.append([i + 1, table[i][1], Look.time(table[i][0]), table[i][2]])
		if table[i][2]:
			place = i + 1
	var new_best: bool = game.records.beat("rally", clock, true)
	finish(["Победа!", "Second", "Third", "Fourth", "Fifth", "Last"][place - 1], "Stage time %s%s" % [Look.time(clock), " · your best so far" if new_best else ""], rows)


func leave() -> void:
	for beam: SpotLight3D in _lamps:
		beam.light_energy = _lamps[beam][0]
		beam.spot_range = _lamps[beam][1]
		beam.rotation = _lamps[beam][2]


func rescue() -> void:
	game.player.place(route.at(mine.u), route.heading(mine.u))
	game.player.held = clock < 0.0
	if clock > 0.0:
		clock += 5.0
