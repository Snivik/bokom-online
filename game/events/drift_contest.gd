class_name DriftContest
extends TownEvent
## Slide round the lamp posts of an open square, all at the same time. Points pile up while
## you slide and are yours once you straighten out. Throwing the car over to the other side without
## straightening counts more. A nose in the snow takes the points; the tail may touch it.

const BANKED_AFTER := 1.1 # seconds without sliding

var lasts := 90.0
var posts := [] # lamp posts on their islands, which count double
var lot: Array
var score := 0.0
var pot := 0.0 # not yours yet
var slid := 0.0 # seconds in this slide
var calm := 0.0
var longest := 0.0
var swaps := 0 # times that the tail went over to the other side in this slide
var _side := 0.0 # where the tail is, -1 or 1
var lamp := false # close to a lamp post, which counts double


func prepare() -> void:
	lasts = data.get("seconds", lasts)
	lot = game.plan.lots[int(data.get("lot", 0))]
	posts = data.get("posts", []).map(func(i: float) -> Array: return game.plan.islands[int(i)])
	game.hud.say(data.name, "%d seconds · lamp posts count double, changing sides counts more" % lasts, until_go())
	var ring := []
	for island: Array in posts:
		for k in 6:
			var at: Vector2 = island[0] + Vector2.from_angle(k * TAU / 6.0) * 1.4
			ring.append(Transform3D(Basis.IDENTITY, Vector3(at.x, 0.7, at.y)))
	game.town.halo(ring, Color(1.0, 0.35, 0.08), 0.9, 1.4, props)


func multiplier() -> float:
	return (minf(1.0 + floorf(slid / 2.0) * 0.5, 3.0) + 0.5 * mini(swaps, 6)) * (2.0 if lamp else 1.0)


func inside(at: Vector2) -> bool:
	return Rect2(lot[0] - lot[1], lot[1] * 2.0).grow(4.0).has_point(at)


func update(delta: float) -> void:
	if clock < 0.0:
		return
	count(game.player, delta)
	if game.player.bank.held:
		_lose()
	var left := lasts - clock
	game.hud.rows = [["TIME LEFT", "%.1f" % maxf(left, 0.0), Look.RED if left < 10.0 else Look.PALE], ["SCORE", "%d" % score]]
	if pot > 1.0:
		game.hud.rows.append(["SLIDE  ×%.1f%s" % [multiplier(), "  LAMP POST" if lamp else ""], "+%d" % pot, Look.LAMP])
	if not inside(game.player.at()):
		game.hud.say("", "Slides only count in " + data.get("where", "the square"), 0.6)
	if left <= 0.0:
		score += pot
		pot = 0.0
		line = "Longest slide %.1f s" % longest
		finish(score)


func count(car: FreeCar, delta: float) -> void:
	var model := car.model
	var angle := absf(model.drift_angle)
	lamp = posts.any(func(island: Array) -> bool: return car.at().distance_to(island[0]) < 9.0)
	if angle > 0.17 and model.speed > 4.0 and inside(car.at()):
		calm = 0.0
		slid += delta
		if _side == -signf(model.drift_angle):
			swaps += 1
			game.hud.say("", "Over to the other side  ×%.1f" % multiplier(), 0.9)
		_side = signf(model.drift_angle)
		longest = maxf(longest, slid)
		pot += model.speed * rad_to_deg(minf(angle, 1.0)) * 0.55 * multiplier() * delta
	else:
		calm += delta
		if calm > BANKED_AFTER:
			score += pot
			_begin_again()


func knocked(speed: float) -> void:
	if speed > 2.5:
		_lose()


func _lose() -> void:
	if pot > 1.0:
		game.hud.say("−%d" % pot, "The snowbank keeps it", 1.6)
	_begin_again()


func _begin_again() -> void:
	pot = 0.0
	slid = 0.0
	swaps = 0
	_side = 0.0


func rescue() -> void:
	_begin_again()
	var stand := Meet.stand(game.plan, data, route, slot)
	game.player.place(stand[0], stand[1])
	game.player.held = clock < 0.0
