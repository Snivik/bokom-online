class_name RaceRun
extends TownEvent
## Your part in a race that began at the roadside: the way with its marks, your place in it. The server says who is where and when
## it is over.

const MARKS := 420.0 # metres between two pairs of hand flares along the way
const LAST := 1.7 # metres off the road where they burn

var mine: Progress
var place := 0
var _lap := 0
var _began := 0.0 # when this lap did


func prepare() -> void:
	_burn()
	var colour := Color(1.0, 0.35, 0.08)
	if route.closed:
		gate(0.0, "СТАРТ · ФИНИШ", colour)
	else:
		gate(Meet.RUN_UP, "СТАРТ", colour)
		gate(route.length - Meet.ENDS, "ФИНИШ", colour)
	place = slot + 1
	mine = Progress.new(route, game.player.at(), route.closed, Meet.place(route, slot, data.get("file", false)).x)
	game.hud.say(data.get("name", ""), "%s · %d cars" % [how_far(route, laps), of], until_go())


static func how_far(way: Track, rounds: int) -> String:
	var far := "%.1f km" % (way.length / 1000.0)
	return "%d laps of %s" % [rounds, far] if rounds > 1 else far


func update(_delta: float) -> void:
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
