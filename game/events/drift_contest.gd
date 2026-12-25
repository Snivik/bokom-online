class_name DriftContest
extends TownEvent
## Slide round the lamp posts of the supermarket car park. Points pile up while
## you slide and are yours once you straighten out; a snowbank takes them.

const LASTS := 90.0
const LOCALS := [["Серёга", 30000], ["Толян", 21000], ["Витёк", 14000], ["Лёха", 8000], ["Михалыч", 3000]]
const BANKED_AFTER := 1.1 # seconds without sliding

var score := 0.0
var pot := 0.0 # not yours yet
var slid := 0.0 # seconds in this slide
var calm := 0.0
var longest := 0.0
var lamp := false # close to a lamp post, which counts double


func prepare() -> void:
	game.player.place(Vector2(-268, 100), Vector2(1, 0.15).normalized())
	game.traffic.awake = 4
	game.hud.say("Drift contest", "%d seconds · lamp posts count double · snowbanks take it back" % LASTS, COUNTDOWN - 1.0)
	var ring := []
	for island: Array in TownPlan.ISLANDS.slice(1, 4):
		for k in 6:
			var at: Vector2 = island[0] + Vector2.from_angle(k * TAU / 6.0) * 1.4
			ring.append(Transform3D(Basis.IDENTITY, Vector3(at.x, 0.7, at.y)))
	game.town.halo(ring, Color(1.0, 0.35, 0.08), 0.9, 1.4, props)


func multiplier() -> float:
	return minf(1.0 + floorf(slid / 2.0) * 0.5, 4.0) * (2.0 if lamp else 1.0)


func inside(at: Vector2) -> bool:
	var lot: Array = TownPlan.LOTS[0]
	return Rect2(lot[0] - lot[1], lot[1] * 2.0).grow(4.0).has_point(at)


func update(delta: float) -> void:
	if over or clock < 0.0:
		return
	count(game.player, delta)
	var left := LASTS - clock
	game.hud.rows = [["TIME LEFT", "%.1f" % maxf(left, 0.0), Look.RED if left < 10.0 else Look.PALE], ["SCORE", "%d" % score]]
	if pot > 1.0:
		game.hud.rows.append(["SLIDE  ×%.1f%s" % [multiplier(), "  LAMP POST" if lamp else ""], "+%d" % pot, Look.LAMP])
	if not inside(game.player.at()):
		game.hud.say("", "Slides only count in the car park", 0.6)
	if left <= 0.0:
		score += pot
		pot = 0.0
		_results()


func count(car: FreeCar, delta: float) -> void:
	var model := car.model
	var angle := absf(model.drift_angle)
	lamp = TownPlan.ISLANDS.slice(1, 4).any(func(island: Array) -> bool: return car.at().distance_to(island[0]) < 9.0)
	if angle > 0.17 and model.speed > 4.0 and inside(car.at()):
		calm = 0.0
		slid += delta
		longest = maxf(longest, slid)
		pot += model.speed * rad_to_deg(minf(angle, 1.0)) * 0.55 * multiplier() * delta
	else:
		calm += delta
		if calm > BANKED_AFTER:
			score += pot
			pot = 0.0
			slid = 0.0


func knocked(speed: float) -> void:
	if speed > 2.5 and pot > 1.0:
		game.hud.say("−%d" % pot, "The snowbank keeps it", 1.6)
		pot = 0.0
		slid = 0.0


func _results() -> void:
	var table := [[score, "You", true]]
	for who: Array in LOCALS:
		table.append([float(who[1]), who[0], false])
	table.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var rows := []
	var place := 1
	for i in table.size():
		rows.append([i + 1, table[i][1], "%d" % table[i][0], table[i][2]])
		if table[i][2]:
			place = i + 1
	var new_best: bool = game.records.beat("drift", score, false)
	finish(["Победа!", "Second", "Third", "Fourth", "Fifth", "Last"][place - 1], "Longest slide %.1f s%s" % [longest, " · your best so far" if new_best else ""], rows)


func rescue() -> void:
	pot = 0.0
	slid = 0.0
	game.player.place(Vector2(-268, 100), Vector2(1, 0.15).normalized())
	game.player.held = clock < 0.0
