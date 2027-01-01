class_name RallyStage
extends TownEvent
## One car after the other against the clock, through whatever traffic there is. The bends are called out as a
## co-driver would. `par` is the time the computer needs flat out on an empty road, in seconds; tests/drive_test.gd checks it.

const SPLITS := [0.25, 0.5, 0.75]
const UP := 7.0 # seconds before its turn that a car comes up to the line

var start := 24.0 # metres into the route
var end := 26.0 # the finish stands this far before the end of the route
var par := 240.0
var locals := []
var mine: Progress
var passed := 0
var _up := false # on the line
var _lamps := {} # headlight -> [range, angle] as they were


func prepare() -> void:
	start = data.get("start", start)
	end = data.get("end", end)
	par = data.get("par", route.length / 20.0) * CarKit.facts(game.car_id).get("slower", 1.0)
	locals = data.get("times", [])
	gate(start + 6.0, "СТАРТ", Color(0.15, 0.8, 0.25))
	gate(route.length - end, "ФИНИШ", Color(1.0, 0.35, 0.08))
	mine = Progress.new(route, game.player.at(), false, start - Meet.APART * slot)
	# A row of extra lamps on the bumper: the forest is dark and the bends come fast.
	for beam: SpotLight3D in game.headlights:
		_lamps[beam] = [beam.spot_range, beam.rotation]
		beam.spot_range *= 1.7
		beam.rotation.x += deg_to_rad(2.2)
	game.more_lamps = 3.2 / CarKit.facts(game.car_id).get("lamps", {"strength": 1.0}).strength # they are the same on every car
	game.hud.say(data.name, "%.1f km · %s · %s: %s" % [(route.length - start) / 1000.0, data.get("line", "against the clock"), locals[0].name, Look.time(par * locals[0].pace)], minf(until_go(), 5.0))


## The cars before yours go first, and then you drive up to the line by yourself.
func _waits() -> bool:
	if slot == 0 or _went:
		return false
	if clock < -UP:
		game.hud.rows = [["YOUR TURN IN", "%d" % ceili(-clock)]]
	elif not _up:
		_up = true
		game.menu.blink()
		game.player.place(route.at(start), route.heading(start), 0.0, route.level(start))
		game.last_position = game.player.pose(1.0).origin
		mine = Progress.new(route, game.player.at(), false, start)
	return not _up


## How the time so far compares with that of the quickest local.
func gap() -> float:
	return clock - par * locals[0].pace * (mine.u - start) / (route.length - end - start)


func update(_delta: float) -> void:
	if _waits():
		return
	mine.follow(game.player.at())
	var share := (mine.u - start) / (route.length - end - start)
	game.hud.rows = [["TIME", Look.time(maxf(clock, 0.0))], ["TO GO", "%.1f km" % (maxf(route.length - end - mine.u, 0.0) / 1000.0)]]
	if passed < SPLITS.size() and share >= SPLITS[passed]:
		passed += 1
		var behind := gap()
		game.hud.say("%s%.1f" % ["+" if behind > 0.0 else "−", absf(behind)], ("behind " if behind > 0.0 else "ahead of ") + locals[0].name, 3.0)
		_beep(700.0, 0.2)
	if mine.off:
		game.hud.say("", "Off the stage. Get back to it, or press %s (%d seconds)" % [Actions.called("rescue"), FreeCar.DUG_OUT], 0.6)
	call_bend(mine)
	if share >= 1.0:
		line = "Stage time " + Look.time(clock)
		finish(clock)


func leave() -> void:
	super()
	for beam: SpotLight3D in _lamps:
		beam.spot_range = _lamps[beam][0]
		beam.rotation = _lamps[beam][1]
	game.more_lamps = 1.0


func rescue() -> void:
	var u: float = game.sim.room_on(route, mine.u, game.player)
	game.player.place(route.at(u), route.heading(u), 0.0, route.level(u))
	game.player.held = clock < 0.0
