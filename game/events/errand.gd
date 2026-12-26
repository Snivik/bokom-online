class_name Errand
extends TownEvent
## Drive somewhere, stop there for a moment, and drive back. The city does not
## wait for you, and nor do hungry cats.

const NEAR := 16.0 # metres from the place that count as being there
const STILL := 1.2 # metres per second that count as standing

var mine: Progress
var stop_u := 0.0 # where along the route the place is
var stop_at: Vector2
var needs := 5.0 # seconds to stand there
var stood := 0.0
var there_at := INF # when it was done
var bumps := 0


func prepare() -> void:
	route = route_of(game.plan, data)
	var place: Dictionary = data.place
	stop_u = route.locate(GameMap.spot(place.at)).x
	needs = place.get("seconds", needs)
	var file: bool = data.get("grid", "") == "file" # in a yard there is only room in the middle
	var u := 0.5 if file else 14.0
	game.player.place(route.beside(u, 0.0 if file else 2.05), route.heading(u), 0.0, route.level(u))
	mine = Progress.new(route, game.player.at(), false, u)
	# The bay is by the kerb, on the right.
	var side: float = place.get("side", 5.0)
	stop_at = route.beside(stop_u, side)
	_mark_bay(route.heading(stop_u), place.get("sign", ""))
	game.traffic.awake = mini(int(data.get("traffic", 14)), game.traffic.cars.size())
	game.hud.say(data.name, data.get("brief", ""), COUNTDOWN - 1.0)


func _mark_bay(f: Vector2, text: String) -> void:
	var ring := []
	for k in 14:
		var at := stop_at + f * (k - 6.5) * 1.3 + Track.right_of(f) * 1.6
		ring.append(Transform3D(Basis.IDENTITY, Vector3(at.x, game.plan.height(at) + 0.5, at.y)))
	game.town.halo(ring, Color(0.2, 1.0, 0.5), 0.9, 1.3, props)
	if text:
		var at := stop_at + Track.right_of(f) * 3.4
		var label: Label3D = game.town.sign_text(text, Transform3D(Basis.looking_at(Vector3(f.x, 0, f.y)), Vector3(at.x, game.plan.height(at) + 3.4, at.y)), Color(0.2, 1.0, 0.5), 0.9)
		label.reparent(props)


func fed() -> bool:
	return there_at < INF


func update(delta: float) -> void:
	if over:
		return
	mine.follow(game.player.at())
	var left := (route.length if fed() else stop_u) - mine.u
	game.hud.rows = [[data.get("back", "HOME") if fed() else data.place.get("name", "THERE"), "%.1f km" % maxf(left / 1000.0, 0.0)], ["TIME", Look.time(maxf(clock, 0.0))], ["BUMPS", str(bumps)]]
	if clock < 0.0:
		return
	if mine.off:
		game.hud.say("", "The phone shows the way back to the route", 0.6)
	if not fed():
		if game.player.at().distance_to(stop_at) < NEAR and game.player.model.speed < STILL:
			stood += delta
			game.hud.say(data.place.get("doing", ""), "%d" % ceili(needs - stood), 0.4)
			if stood >= needs:
				there_at = clock
				game.hud.say(data.place.get("done", ""), data.get("hint", "Now home the same evening."), 5.0)
		elif mine.u > stop_u + 60.0 and not mine.off:
			game.hud.say("You drove past the cats", "Turn round, or press %s to go back to them" % Actions.called("rescue"), 0.6)
	elif mine.laps > 0 or mine.u > route.length - (5.0 if data.get("grid", "") == "file" else 25.0):
		_results()
	call_bend(mine)


func knocked(speed: float) -> void:
	if speed > 3.0 and clock > 0.0:
		bumps += 1


func _results() -> void:
	var new_best: bool = game.records.beat(record_name(), clock, true)
	finish(data.get("ending", "Home"), "Your fastest yet" if new_best else "", [[1, "There", Look.time(there_at), false], [2, "Back", Look.time(clock - there_at), false], [3, "Together", Look.time(clock), true], [4, "Bumps", str(bumps), false]])


func rescue() -> void:
	var u: float = game.sim.room_on(route, minf(mine.u, stop_u - 70.0) if not fed() and mine.u > stop_u else mine.u, game.player)
	game.player.place(route.beside(u, 1.5 if game.plan.kind_at(route.at(u), route.level(u)).half > 3.0 else 0.0), route.heading(u), 0.0, route.level(u))
	mine = Progress.new(route, game.player.at(), false, u)
