class_name RaceRun
extends TownEvent
## Your part in a race that began at the roadside: the grid, the way with its marks, your place in it. The server says
## who is where and when it is over, and the town around goes on as before, with everybody else in it.

const MARKS := 420.0 # metres between two pairs of hand flares along the way
const LAST := 1.7 # metres off the road where they burn

var number := 0 # of the map's gatherings
var laps := 1
var starts := 0.0 # the server's time
var slot := 0 # where you stand on the grid
var mine: Progress
var place := 0
var of := 0
var _lap := 0
var _began := 0.0 # when this lap did
var _went := false


## `said`: what the server told, see Race.start_for.
func setup(on: Node3D, said: Dictionary) -> bool:
	game = on
	number = Wire.whole(said, "i")
	var grid: Variant = said.get("grid")
	if number < 0 or number >= game.plan.map.meets.size() or not grid is Array:
		return false
	data = game.plan.map.meets[number]
	laps = clampi(Wire.whole(said, "laps"), 1, Meet.LAPS)
	starts = said.get("at") if said.get("at") is float else game.online.now()
	slot = grid.map(func(id: Variant) -> int: return int(id) if id is float or id is int else 0).find(game.online.me)
	of = grid.size()
	place = slot + 1
	return slot >= 0


func begin() -> void:
	add_child(props)
	_beeps.bus = Volumes.bus("inside")
	add_child(_beeps)
	route = Meet.way_of(game.plan, data)
	notes = read_notes(route)
	game.navigator.route = route
	_mark_turns()
	_burn()
	var colour := Color(1.0, 0.35, 0.08)
	if route.closed:
		gate(0.0, "СТАРТ · ФИНИШ", colour)
	else:
		gate(Meet.RUN_UP, "СТАРТ", colour)
		gate(route.length - Meet.ENDS, "ФИНИШ", colour)
	var spot := Meet.place(route, slot, data.get("file", false))
	var at := route.beside(spot.x, spot.y)
	game.player.place(at, route.heading(spot.x), 0.0, route.level(spot.x))
	game.player.held = true
	game.last_position = game.player.pose(1.0).origin
	mine = Progress.new(route, at, route.closed, spot.x)
	clock = game.online.now() - starts
	game.hud.say(data.get("name", ""), "%s · %d cars" % [how_far(route, laps), of], maxf(-clock - 3.0, 1.5))


static func how_far(way: Track, rounds: int) -> String:
	var far := "%.1f km" % (way.length / 1000.0)
	return "%d laps of %s" % [rounds, far] if rounds > 1 else far


func tick(_delta: float) -> void:
	clock = game.online.now() - starts
	if clock < 0.0:
		var count := ceili(-clock)
		if count != _counted and count <= 3:
			_beep(520.0, 0.16)
		_counted = count
		game.hud.big = str(count) if count <= 3 else ""
	elif not _went:
		_went = true
		_beep(1040.0, 0.45)
		game.hud.big = ""
		game.hud.say("ПОЕХАЛИ!", "", 1.4)
		game.player.held = false
	mine.follow(game.player.at())
	if mine.laps > _lap:
		_lap = mine.laps
		if _lap > 0 and _lap < laps:
			game.hud.say("Lap %d" % (_lap + 1), Look.time(clock - _began), 2.5)
		_began = clock
	var left := maxf(Meet.far(route, laps) - mine.distance() + (0.0 if route.closed else Meet.RUN_UP), 0.0)
	game.hud.rows = [["PLACE", "%d / %d" % [place, of]],
		["LAP", "%d / %d" % [clampi(mine.laps + 1, 1, laps), laps]] if laps > 1 else ["TO GO", "%.1f km" % (left / 1000.0)],
		["TIME", Look.time(maxf(clock, 0.0))]]
	if mine.off and clock > 0.0:
		game.hud.say("", "Off the course. Get back to it, or press %s" % Actions.called("rescue"), 0.6)
	call_bend(mine)


func rescue() -> void:
	var u: float = game.sim.room_on(route, mine.u, game.player)
	game.player.place(route.at(u), route.heading(u), 0.0, route.level(u))
	game.player.held = clock < 0.0


## It is over for you, one way or another.
func leave() -> void:
	game.player.held = false
	game.navigator.route = null
	game.hud.rows = []
	game.hud.note = {}
	game.hud.big = ""


## Red hand flares in the snow on both sides, so that one sees from far where it goes on.
func _burn() -> void:
	var places := []
	var u := 60.0 if route.closed else Meet.RUN_UP + 60.0
	while u < route.length - 40.0:
		var on := route.level(u)
		for side: float in [-1.0, 1.0]:
			var d := 1.0
			while d < 26.0 and game.plan.edge(route.beside(u, d * side), on) < LAST:
				d += 0.5
			if d < 26.0:
				var p := route.beside(u, d * side)
				places.append(Transform3D(Basis.IDENTITY, Vector3(p.x, game.plan.height(p, on) + 0.5, p.y)))
		u += MARKS
	_flares(places, Color(1.0, 0.10, 0.06))
